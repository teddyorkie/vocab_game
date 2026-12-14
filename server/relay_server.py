"""Lightweight WebSocket relay server for WordSpark ESL Anagram multiplayer.

Maps 6-character room codes to active rooms and relays JSON payloads between
the authoritative Host (peer_id=1) and joined Clients (peer_id>=2) without
requiring port forwarding or direct P2P NAT traversal.

Run locally:
    uv run python relay_server.py --host 127.0.0.1 --port 8765
"""

from __future__ import annotations

import argparse
import asyncio
from dataclasses import dataclass, field
from http import HTTPStatus
import json
import os
import secrets
from typing import Any

from websockets.asyncio.server import ServerConnection, serve
from websockets.exceptions import ConnectionClosed
from websockets.http11 import Request, Response

CODE_ALPHABET = "ABCDEFGHJKLMNPQRSTUVWXYZ23456789"
MAX_PLAYERS_PER_ROOM = 4


@dataclass
class Room:
    code: str
    peers: dict[int, ServerConnection] = field(default_factory=dict)
    names: dict[int, str] = field(default_factory=dict)
    metadata: dict[str, Any] = field(default_factory=dict)
    next_peer_id: int = 2


ROOMS: dict[str, Room] = {}
CONN_META: dict[ServerConnection, tuple[str, int]] = {}


def generate_room_code() -> str:
    while True:
        code = "".join(secrets.choice(CODE_ALPHABET) for _ in range(6))
        if code not in ROOMS:
            return code


async def send_json(ws: ServerConnection, data: dict[str, Any]) -> None:
    try:
        await ws.send(json.dumps(data))
    except ConnectionClosed:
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
                await cleanup_connection(ws)
                code = generate_room_code()
                name = str(msg.get("name", "Host")).strip() or "Host"
                raw_meta = msg.get("metadata", {})
                metadata = raw_meta if isinstance(raw_meta, dict) else {}
                room = Room(code=code, peers={1: ws}, names={1: name}, metadata=metadata)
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
                await send_json(
                    ws,
                    {
                        "type": "room_info",
                        "code": code,
                        "found": True,
                        "host_name": room.names.get(1, "Host"),
                        "player_count": len(room.peers),
                        "max_players": MAX_PLAYERS_PER_ROOM,
                        "metadata": room.metadata,
                    },
                )

            elif msg_type == "join_room":
                await cleanup_connection(ws)
                code = str(msg.get("code", "")).strip().upper()
                name = str(msg.get("name", "Guest")).strip() or "Guest"
                room = ROOMS.get(code)
                if room is None:
                    await send_json(ws, {"type": "error", "message": f"Room {code} not found."})
                    continue
                if len(room.peers) >= MAX_PLAYERS_PER_ROOM:
                    await send_json(ws, {"type": "error", "message": f"Room {code} is full."})
                    continue
                pid = room.next_peer_id
                room.next_peer_id += 1
                room.peers[pid] = ws
                room.names[pid] = name
                CONN_META[ws] = (code, pid)
                await send_json(ws, {"type": "joined_room", "code": code, "peer_id": pid})
                host_ws = room.peers.get(1)
                if host_ws is not None:
                    await send_json(host_ws, {"type": "peer_joined", "peer_id": pid, "name": name})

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
                envelope = {"type": "relay", "sender": sender_id, "payload": payload}
                if target > 0:
                    dest = room.peers.get(target)
                    if dest is not None:
                        await send_json(dest, envelope)
                else:
                    for pid, dest in list(room.peers.items()):
                        if pid != sender_id:
                            await send_json(dest, envelope)
    except ConnectionClosed:
        pass
    finally:
        await cleanup_connection(ws)


async def cleanup_connection(ws: ServerConnection) -> None:
    meta = CONN_META.pop(ws, None)
    if meta is None:
        return
    code, pid = meta
    room = ROOMS.get(code)
    if room is None:
        return
    room.peers.pop(pid, None)
    room.names.pop(pid, None)
    if pid == 1:
        # Host left -> close the room for all guests
        for guest_ws in list(room.peers.values()):
            CONN_META.pop(guest_ws, None)
            await send_json(guest_ws, {"type": "room_closed", "reason": "Host disconnected."})
        ROOMS.pop(code, None)
    else:
        host_ws = room.peers.get(1)
        if host_ws is not None:
            await send_json(host_ws, {"type": "peer_left", "peer_id": pid})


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
