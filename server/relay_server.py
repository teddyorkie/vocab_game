"""Lightweight non-blocking WebSocket relay server for WordSpark Arcade multiplayer.

Maps 6-character room codes to active rooms and relays JSON payloads between
the authoritative Host (peer_id=1) and joined Clients (peer_id>=2) using
isolated per-peer outbound mailboxes (preventing one slow peer from stalling
healthy peers) plus session-preserving reconnect slots across rounds.

Run locally:
    uv run python relay_server.py --host 127.0.0.1 --port 8765
"""

from __future__ import annotations

import argparse
import asyncio
from collections import deque
from dataclasses import dataclass, field
from http import HTTPStatus
import json
import os
import secrets
import time
from typing import Any

from websockets.asyncio.server import ServerConnection, serve
from websockets.exceptions import ConnectionClosed
from websockets.http11 import Request, Response

CODE_ALPHABET = "ABCDEFGHJKLMNPQRSTUVWXYZ23456789"
MAX_PLAYERS_PER_ROOM = 4
PEER_QUEUE_MAX = 64
PEER_SEND_TIMEOUT_SEC = 5.0
RESERVED_SLOT_TIMEOUT_SEC = 20.0


class PeerMailbox:
    """Bounded async outbound mailbox that coalesces stale sync_timer ticks."""

    def __init__(self, maxsize: int = PEER_QUEUE_MAX) -> None:
        self.maxsize = maxsize
        self.items: deque[tuple[str, str]] = deque()
        self.notify = asyncio.Event()
        self.closed = False

    def push(self, op_tag: str, raw: str) -> bool:
        if self.closed:
            return False
        if op_tag == "sync_timer":
            self.items = deque(item for item in self.items if item[0] != "sync_timer")
        if len(self.items) >= self.maxsize:
            for idx, (tag, _) in enumerate(self.items):
                if tag == "sync_timer":
                    del self.items[idx]
                    break
            if len(self.items) >= self.maxsize:
                return False
        self.items.append((op_tag, raw))
        self.notify.set()
        return True

    async def pop(self) -> tuple[str, str] | None:
        while not self.items:
            if self.closed:
                return None
            self.notify.clear()
            if not self.items:
                await self.notify.wait()
        return self.items.popleft()

    def close(self) -> None:
        self.closed = True
        self.items.clear()
        self.notify.set()


@dataclass
class Room:
    code: str
    peers: dict[int, ServerConnection] = field(default_factory=dict)
    names: dict[int, str] = field(default_factory=dict)
    mailboxes: dict[int, PeerMailbox] = field(default_factory=dict)
    writers: dict[int, asyncio.Task[None]] = field(default_factory=dict)
    reserved_names: dict[int, str] = field(default_factory=dict)
    reserved_since: dict[int, float] = field(default_factory=dict)
    match_in_progress: bool = False
    metadata: dict[str, Any] = field(default_factory=dict)
    next_peer_id: int = 2


ROOMS: dict[str, Room] = {}
CONN_META: dict[ServerConnection, tuple[str, int]] = {}
EXPLICIT_LEAVES: set[ServerConnection] = set()


def prune_stale_reservations(room: Room) -> None:
    now = time.monotonic()
    stale_pids = [
        pid for pid, since in room.reserved_since.items()
        if now - since >= RESERVED_SLOT_TIMEOUT_SEC
    ]
    for pid in stale_pids:
        room.reserved_since.pop(pid, None)
        room.reserved_names.pop(pid, None)
        room.names.pop(pid, None)
        enqueue_to_peer(room, 1, {"type": "peer_left", "peer_id": pid})


def generate_room_code() -> str:
    while True:
        code = "".join(secrets.choice(CODE_ALPHABET) for _ in range(6))
        if code not in ROOMS:
            return code


async def send_json(ws: ServerConnection, data: dict[str, Any]) -> None:
    try:
        await asyncio.wait_for(ws.send(json.dumps(data)), timeout=PEER_SEND_TIMEOUT_SEC)
    except (ConnectionClosed, asyncio.TimeoutError, OSError):
        pass


def attach_peer_writer(room: Room, pid: int, ws: ServerConnection) -> None:
    old_task = room.writers.pop(pid, None)
    if old_task is not None and not old_task.done():
        old_task.cancel()
    old_box = room.mailboxes.pop(pid, None)
    if old_box is not None:
        old_box.close()

    mailbox = PeerMailbox(PEER_QUEUE_MAX)
    room.mailboxes[pid] = mailbox
    room.writers[pid] = asyncio.create_task(_peer_writer(room, pid, ws, mailbox))


async def _peer_writer(room: Room, pid: int, ws: ServerConnection, mailbox: PeerMailbox) -> None:
    try:
        while not mailbox.closed:
            entry = await mailbox.pop()
            if entry is None:
                break
            _, raw = entry
            await asyncio.wait_for(ws.send(raw), timeout=PEER_SEND_TIMEOUT_SEC)
    except (ConnectionClosed, asyncio.TimeoutError, OSError):
        try:
            await ws.close()
        except Exception:
            pass
    except asyncio.CancelledError:
        pass
    finally:
        if room.mailboxes.get(pid) is mailbox:
            mailbox.close()


def enqueue_to_peer(room: Room, pid: int, data: dict[str, Any], raw: str | None = None, op_tag: str = "") -> None:
    mailbox = room.mailboxes.get(pid)
    if mailbox is None or mailbox.closed:
        return
    payload_raw = raw if raw is not None else json.dumps(data)
    if not mailbox.push(op_tag, payload_raw):
        # Peer queue saturated by non-timer traffic -> drop stalled socket so healthy peers stay unaffected
        ws = room.peers.get(pid)
        mailbox.close()
        if ws is not None:
            asyncio.create_task(_safe_close_ws(ws))


async def _safe_close_ws(ws: ServerConnection) -> None:
    try:
        await ws.close()
    except Exception:
        pass


async def handle_client(ws: ServerConnection) -> None:
    try:
        async for raw in ws:
            if not isinstance(raw, str):
                continue
            try:
                msg = json.loads(raw)
            except json.JSONDecodeError:
                await send_json(ws, {"type": "error", "message": "Invalid JSON"})
                continue

            msg_type = str(msg.get("type", ""))
            if msg_type == "create_room":
                await cleanup_connection(ws, explicit_leave=True)
                code = generate_room_code()
                name = str(msg.get("name", "Host")).strip() or "Host"
                raw_meta = msg.get("metadata", {})
                metadata = raw_meta if isinstance(raw_meta, dict) else {}
                room = Room(code=code, peers={1: ws}, names={1: name}, metadata=metadata)
                attach_peer_writer(room, 1, ws)
                ROOMS[code] = room
                CONN_META[ws] = (code, 1)
                await send_json(ws, {"type": "room_created", "code": code, "peer_id": 1})

            elif msg_type == "update_room_meta":
                meta = CONN_META.get(ws)
                if meta is None:
                    continue
                code, sender_id = meta
                room = ROOMS.get(code)
                if room is not None and sender_id == 1:
                    raw_meta = msg.get("metadata", {})
                    if isinstance(raw_meta, dict):
                        room.metadata = raw_meta

            elif msg_type == "room_info":
                code = str(msg.get("code", "")).strip().upper()
                room = ROOMS.get(code)
                if room is None:
                    await send_json(
                        ws,
                        {
                            "type": "room_info",
                            "code": code,
                            "found": False,
                            "message": f"Room {code} not found.",
                        },
                    )
                    continue
                prune_stale_reservations(room)
                active_plus_reserved = len(room.peers) + len(room.reserved_names)
                await send_json(
                    ws,
                    {
                        "type": "room_info",
                        "code": code,
                        "found": True,
                        "host_name": room.names.get(1, "Host"),
                        "player_count": min(MAX_PLAYERS_PER_ROOM, active_plus_reserved),
                        "max_players": MAX_PLAYERS_PER_ROOM,
                        "metadata": room.metadata,
                    },
                )

            elif msg_type == "join_room":
                await cleanup_connection(ws, explicit_leave=True)
                code = str(msg.get("code", "")).strip().upper()
                name = str(msg.get("name", "Guest")).strip() or "Guest"
                resume_pid_raw = msg.get("resume_peer_id", 0)
                resume_pid = int(resume_pid_raw) if isinstance(resume_pid_raw, (int, float)) else 0
                room = ROOMS.get(code)
                if room is None:
                    await send_json(ws, {"type": "error", "code": "room_not_found", "message": f"Room {code} not found."})
                    continue

                prune_stale_reservations(room)

                if resume_pid > 1:
                    if resume_pid not in room.reserved_names and resume_pid not in room.peers:
                        await send_json(ws, {"type": "error", "code": "match_over", "message": "Match already ended."})
                        continue
                    old_ws = room.peers.get(resume_pid)
                    if old_ws is not None and old_ws is not ws:
                        CONN_META.pop(old_ws, None)
                        asyncio.create_task(_safe_close_ws(old_ws))
                    room.reserved_names.pop(resume_pid, None)
                    room.reserved_since.pop(resume_pid, None)
                    room.peers[resume_pid] = ws
                    room.names[resume_pid] = name
                    attach_peer_writer(room, resume_pid, ws)
                    CONN_META[ws] = (code, resume_pid)
                    await send_json(ws, {"type": "joined_room", "code": code, "peer_id": resume_pid, "reconnected": True})
                    enqueue_to_peer(room, 1, {"type": "peer_rejoined", "peer_id": resume_pid, "name": name})
                    continue

                if len(room.peers) + len(room.reserved_names) >= MAX_PLAYERS_PER_ROOM:
                    await send_json(ws, {"type": "error", "code": "room_full", "message": f"Room {code} is full."})
                    continue
                pid = room.next_peer_id
                room.next_peer_id += 1
                room.peers[pid] = ws
                room.names[pid] = name
                attach_peer_writer(room, pid, ws)
                CONN_META[ws] = (code, pid)
                await send_json(ws, {"type": "joined_room", "code": code, "peer_id": pid, "reconnected": False})
                enqueue_to_peer(room, 1, {"type": "peer_joined", "peer_id": pid, "name": name})

            elif msg_type == "leave_room":
                EXPLICIT_LEAVES.add(ws)
                await cleanup_connection(ws, explicit_leave=True)

            elif msg_type == "relay":
                meta = CONN_META.get(ws)
                if meta is None:
                    continue
                code, sender_id = meta
                room = ROOMS.get(code)
                if room is None:
                    continue
                target = int(msg.get("target", 0))
                payload = msg.get("payload", {})
                op_name = str(payload.get("op", "")) if isinstance(payload, dict) else ""

                if sender_id == 1:
                    if op_name == "start_round":
                        room.match_in_progress = True
                    elif op_name == "match_ended":
                        room.match_in_progress = False
                        room.reserved_names.clear()
                        room.reserved_since.clear()

                envelope = {"type": "relay", "sender": sender_id, "payload": payload}
                encoded = json.dumps(envelope)
                if target > 0:
                    enqueue_to_peer(room, target, envelope, encoded, op_name)
                else:
                    for pid in list(room.peers.keys()):
                        if pid != sender_id:
                            enqueue_to_peer(room, pid, envelope, encoded, op_name)
    except ConnectionClosed:
        pass
    finally:
        was_explicit = ws in EXPLICIT_LEAVES
        EXPLICIT_LEAVES.discard(ws)
        await cleanup_connection(ws, explicit_leave=was_explicit)


async def cleanup_connection(ws: ServerConnection, explicit_leave: bool = False) -> None:
    meta = CONN_META.pop(ws, None)
    if meta is None:
        return
    code, pid = meta
    room = ROOMS.get(code)
    if room is None:
        return

    # Guard against stale cleanup firing after the same peer_id already reconnected on a newer socket
    if room.peers.get(pid) is not ws:
        return

    room.peers.pop(pid, None)
    box = room.mailboxes.pop(pid, None)
    if box is not None:
        box.close()
    task = room.writers.pop(pid, None)
    if task is not None and not task.done():
        task.cancel()

    if pid == 1:
        room.reserved_names.clear()
        room.reserved_since.clear()
        for guest_pid, guest_box in list(room.mailboxes.items()):
            guest_box.close()
        for guest_task in list(room.writers.values()):
            if not guest_task.done():
                guest_task.cancel()
        for guest_ws in list(room.peers.values()):
            CONN_META.pop(guest_ws, None)
            await send_json(guest_ws, {"type": "room_closed", "reason": "Host disconnected."})
        ROOMS.pop(code, None)
        return

    guest_name = room.names.get(pid, f"Player {pid}")
    if room.match_in_progress and not explicit_leave:
        room.reserved_names[pid] = guest_name
        room.reserved_since[pid] = time.monotonic()
        enqueue_to_peer(room, 1, {"type": "peer_reconnecting", "peer_id": pid, "name": guest_name})
    else:
        room.names.pop(pid, None)
        room.reserved_names.pop(pid, None)
        room.reserved_since.pop(pid, None)
        enqueue_to_peer(room, 1, {"type": "peer_left", "peer_id": pid})


def handle_health_check(connection: ServerConnection, request: Request) -> Response | None:
    if request.headers.get("Upgrade", "").lower() != "websocket":
        return connection.respond(HTTPStatus.OK, "WordSpark Relay OK\n")
    return None


async def run_server(host: str, port: int) -> None:
    async with serve(handle_client, host, port, process_request=handle_health_check):
        print(f"RELAY_READY ws://{host}:{port}", flush=True)
        await asyncio.Future()


def main() -> None:
    parser = argparse.ArgumentParser(description="WordSpark WebSocket Relay Server")
    parser.add_argument("--host", default=os.environ.get("RELAY_HOST", "0.0.0.0"))
    parser.add_argument("--port", type=int, default=int(os.environ.get("PORT", "8765")))
    args = parser.parse_args()
    asyncio.run(run_server(args.host, args.port))


if __name__ == "__main__":
    main()
