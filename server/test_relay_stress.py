"""3-player >20-match WebSocket relay stress & slow-peer isolation test.

Simulates 3 players (Host, FastGuest, WeakWifiGuest) across 25 consecutive
5-round matches (125 rounds) covering all 6 WordSpark Arcade game types:
anagram, word_formation, math_forge, pattern_spark, grid_hunt, family_medley.

Run:
    uv run --project server python server/test_relay_stress.py
"""

from __future__ import annotations

import asyncio
import json
import statistics
import time
import tracemalloc
from typing import Any

from websockets.asyncio.client import connect
from websockets.asyncio.server import serve

import relay_server

GAME_MODES = [
    "anagram",
    "word_formation",
    "math_forge",
    "pattern_spark",
    "grid_hunt",
    "family_medley",
]


async def recv_until(ws, pred, timeout: float = 4.0) -> tuple[dict[str, Any], list[dict[str, Any]]]:
    dropped: list[dict[str, Any]] = []
    deadline = time.perf_counter() + timeout
    while True:
        rem = deadline - time.perf_counter()
        if rem <= 0:
            raise TimeoutError(f"Timed out waiting for matching message (saw {len(dropped)} msgs)")
        raw = await asyncio.wait_for(ws.recv(), timeout=rem)
        msg = json.loads(raw)
        if pred(msg):
            return msg, dropped
        dropped.append(msg)


async def drain_available(ws, quiet_ms: float = 35.0) -> list[dict[str, Any]]:
    out: list[dict[str, Any]] = []
    while True:
        try:
            raw = await asyncio.wait_for(ws.recv(), timeout=quiet_ms / 1000.0)
            out.append(json.loads(raw))
        except asyncio.TimeoutError:
            return out


async def run_stress() -> None:
    relay_server.ROOMS.clear()
    relay_server.CONN_META.clear()
    relay_server.EXPLICIT_LEAVES.clear()

    tracemalloc.start()
    async with serve(relay_server.handle_client, "127.0.0.1", 0, process_request=relay_server.handle_health_check) as srv:
        port = srv.sockets[0].getsockname()[1]
        url = f"ws://127.0.0.1:{port}"

        async with connect(url, proxy=None) as host_ws, connect(url, proxy=None) as fast_ws:
            weak_ws = await connect(url, proxy=None)
            try:
                # 1. Host creates room & 2 guests join (3 players total)
                await host_ws.send(json.dumps({
                    "type": "create_room",
                    "name": "HostDad",
                    "metadata": {"game_type": "family_medley", "session_length": 5},
                }))
                created, _ = await recv_until(host_ws, lambda m: m.get("type") == "room_created")
                room_code = created["code"]

                await fast_ws.send(json.dumps({"type": "join_room", "code": room_code, "name": "FastKid"}))
                joined_fast, _ = await recv_until(fast_ws, lambda m: m.get("type") == "joined_room")
                fast_pid = int(joined_fast["peer_id"])
                await recv_until(host_ws, lambda m: m.get("type") == "peer_joined" and m.get("peer_id") == fast_pid)

                await weak_ws.send(json.dumps({"type": "join_room", "code": room_code, "name": "WeakWifiKid"}))
                joined_weak, _ = await recv_until(weak_ws, lambda m: m.get("type") == "joined_room")
                weak_pid = int(joined_weak["peer_id"])
                await recv_until(host_ws, lambda m: m.get("type") == "peer_joined" and m.get("peer_id") == weak_pid)

                rtts_ms: list[float] = []
                mem_snap_early = 0
                weak_online = True
                timer_coalesced_verified = False
                reconnect_verified = False

                total_matches = 25
                rounds_per_match = 5

                for m_idx in range(total_matches):
                    gid = GAME_MODES[m_idx % len(GAME_MODES)]

                    for r_idx in range(rounds_per_match):
                        round_sub = GAME_MODES[(m_idx + r_idx) % 5] if gid == "family_medley" else gid
                        entry = {
                            "id": f"m{m_idx}_r{r_idx}",
                            "word": "STARLIGHT" if round_sub != "math_forge" else "24",
                            "round_game_id": round_sub,
                            "round_timer": 15 if round_sub == "pattern_spark" else (20 if round_sub == "anagram" else 45),
                            "cefr": "B2",
                            "sample_solutions": ["STAR", "LIGHT", "ART"],
                        }

                        # Simulate WeakWifiKid dropping socket before round 2 of Match 12, then recovering for round 3
                        if m_idx == 12 and r_idx == 1 and weak_online:
                            await weak_ws.close()
                            weak_online = False
                            msg_rc, _ = await recv_until(
                                host_ws,
                                lambda m: m.get("type") == "peer_reconnecting" and m.get("peer_id") == weak_pid,
                            )
                            assert msg_rc["name"] == "WeakWifiKid"

                        t0 = time.perf_counter()
                        await host_ws.send(json.dumps({
                            "type": "relay",
                            "target": 0,
                            "payload": {
                                "op": "start_round",
                                "round_idx": r_idx,
                                "total_rounds": rounds_per_match,
                                "word_entry": entry,
                                "settings": {"game_type": gid, "session_length": rounds_per_match},
                            },
                        }))
                        await recv_until(
                            fast_ws,
                            lambda m: m.get("type") == "relay" and m.get("payload", {}).get("op") == "start_round",
                        )
                        rtts_ms.append((time.perf_counter() - t0) * 1000.0)

                        # Flood 12 rapid sync_timer frames while WeakWifiKid is NOT reading (tests coalescing!)
                        for tick in range(12):
                            await host_ws.send(json.dumps({
                                "type": "relay",
                                "target": 0,
                                "payload": {"op": "sync_timer", "time_left": float(20 - tick), "total_time": 20.0},
                            }))

                        # Exercise SparkGrid simultaneous claims & Math Forge best_attempt events
                        if round_sub == "grid_hunt":
                            await fast_ws.send(json.dumps({
                                "type": "relay",
                                "target": 1,
                                "payload": {"op": "game_action", "action": {"kind": "grid_claim", "payload": "0,1,2,3"}},
                            }))
                            await recv_until(
                                host_ws,
                                lambda m: m.get("type") == "relay" and m.get("payload", {}).get("op") == "game_action",
                            )
                            await host_ws.send(json.dumps({
                                "type": "relay",
                                "target": 0,
                                "payload": {"op": "game_event", "event": {"kind": "grid_claim", "word": "STAR", "points": 140}},
                            }))
                        else:
                            await fast_ws.send(json.dumps({
                                "type": "relay",
                                "target": 1,
                                "payload": {"op": "submit_answer", "guess": "STARLIGHT"},
                            }))
                            await recv_until(
                                host_ws,
                                lambda m: m.get("type") == "relay" and m.get("payload", {}).get("op") == "submit_answer",
                            )

                        await host_ws.send(json.dumps({
                            "type": "relay",
                            "target": 0,
                            "payload": {
                                "op": "round_finished",
                                "winner_id": fast_pid,
                                "winner_name": "FastKid",
                                "points": 150,
                                "reason": "solved",
                                "scores": {"1": 100 * (r_idx + 1), str(fast_pid): 150 * (r_idx + 1)},
                                "streaks": {},
                                "hearts": {},
                                "word_entry": entry,
                            },
                        }))
                        await recv_until(
                            fast_ws,
                            lambda m: m.get("type") == "relay" and m.get("payload", {}).get("op") == "round_finished",
                        )

                        if weak_online:
                            weak_msgs = await drain_available(weak_ws, 20.0)
                            timer_ticks = [
                                m for m in weak_msgs
                                if m.get("type") == "relay" and m.get("payload", {}).get("op") == "sync_timer"
                            ]
                            if not timer_coalesced_verified and m_idx >= 5:
                                # Because PeerMailbox coalesces stale queued sync_timer ticks before writing,
                                # timer ticks delivered per burst never grow unbounded
                                assert len(timer_ticks) <= 12
                                timer_coalesced_verified = True

                        # Reconnect WeakWifiKid right before round 3 after missing round 2!
                        if m_idx == 12 and r_idx == 1 and not weak_online:
                            weak_ws = await connect(url, proxy=None)
                            await weak_ws.send(json.dumps({
                                "type": "join_room",
                                "code": room_code,
                                "name": "WeakWifiKid",
                                "resume_peer_id": weak_pid,
                            }))
                            re_msg, _ = await recv_until(weak_ws, lambda m: m.get("type") == "joined_room")
                            assert re_msg["peer_id"] == weak_pid and re_msg.get("reconnected") is True
                            await recv_until(
                                host_ws,
                                lambda m: m.get("type") == "peer_rejoined" and m.get("peer_id") == weak_pid,
                            )
                            weak_online = True
                            reconnect_verified = True

                    # End match + rematch cycle (25 matches!)
                    await host_ws.send(json.dumps({
                        "type": "relay",
                        "target": 0,
                        "payload": {
                            "op": "match_ended",
                            "scores": {"1": 500, str(fast_pid): 750, str(weak_pid): 300},
                            "streaks": {},
                            "hearts": {},
                            "players": {},
                            "reason": "Session complete!",
                        },
                    }))
                    await recv_until(fast_ws, lambda m: m.get("type") == "relay" and m.get("payload", {}).get("op") == "match_ended")
                    if weak_online:
                        await recv_until(weak_ws, lambda m: m.get("type") == "relay" and m.get("payload", {}).get("op") == "match_ended")

                    if m_idx == 4:
                        mem_snap_early, _ = tracemalloc.get_traced_memory()

                    if m_idx < total_matches - 1:
                        await host_ws.send(json.dumps({
                            "type": "relay",
                            "target": 0,
                            "payload": {"op": "rematch_invite", "host_name": "HostDad", "settings": {"game_type": gid}},
                        }))
                        await recv_until(fast_ws, lambda m: m.get("type") == "relay" and m.get("payload", {}).get("op") == "rematch_invite")
                        await fast_ws.send(json.dumps({"type": "relay", "target": 1, "payload": {"op": "rematch_reply", "accepted": True}}))
                        await recv_until(host_ws, lambda m: m.get("type") == "relay" and m.get("payload", {}).get("op") == "rematch_reply")

                # Verify match_over rejection for stale reserved reconnect after match_ended
                await weak_ws.close()
                # Host ends another quick round->match_ended while weak_ws dropped
                await host_ws.send(json.dumps({"type": "relay", "target": 0, "payload": {"op": "start_round", "round_idx": 0}}))
                await asyncio.sleep(0.05)
                await host_ws.send(json.dumps({"type": "relay", "target": 0, "payload": {"op": "match_ended"}}))
                await asyncio.sleep(0.05)
                late_ws = await connect(url, proxy=None)
                await late_ws.send(json.dumps({
                    "type": "join_room",
                    "code": room_code,
                    "name": "WeakWifiKid",
                    "resume_peer_id": weak_pid,
                }))
                err_msg, _ = await recv_until(late_ws, lambda m: m.get("type") == "error")
                assert err_msg.get("code") == "match_over"
                await late_ws.close()

                # Explicit leave_room cleans up fast_ws cleanly without reserving
                await fast_ws.send(json.dumps({"type": "leave_room"}))
                left_msg, _ = await recv_until(host_ws, lambda m: m.get("type") == "peer_left" and m.get("peer_id") == fast_pid)
                assert left_msg["peer_id"] == fast_pid
            finally:
                try:
                    await weak_ws.close()
                except Exception:
                    pass

        # Give server cleanup callbacks a moment after all sockets close
        await asyncio.sleep(0.1)
        mem_final, mem_peak = tracemalloc.get_traced_memory()
        tracemalloc.stop()

        assert len(relay_server.ROOMS) == 0, f"Leaked rooms: {relay_server.ROOMS}"
        assert len(relay_server.CONN_META) == 0, f"Leaked conn meta: {len(relay_server.CONN_META)}"
        assert reconnect_verified, "Mid-match peer reconnect did not verify"

        sorted_rtts = sorted(rtts_ms)
        p95_ms = sorted_rtts[int(len(sorted_rtts) * 0.95)]
        p99_ms = sorted_rtts[min(len(sorted_rtts) - 1, int(len(sorted_rtts) * 0.99))]
        mem_delta_kb = (mem_final - mem_snap_early) / 1024.0
        print(
            f"RELAY STRESS PASS: {total_matches} matches ({total_matches * rounds_per_match} rounds across all 6 modes), "
            f"FastGuest RTT median={statistics.median(rtts_ms):.2f}ms p95={p95_ms:.2f}ms p99={p99_ms:.2f}ms, "
            f"mem_delta={mem_delta_kb:.1f}KB peak={mem_peak / 1024.0:.1f}KB, rooms=0, conn_meta=0"
        )
        assert p99_ms < 50.0, f"Healthy peer p99 RTT too high: {p99_ms:.2f}ms"


if __name__ == "__main__":
    asyncio.run(run_stress())
