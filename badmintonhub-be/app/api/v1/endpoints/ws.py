"""WebSocket ``/api/v1/ws`` (API-CONVENTIONS §6). Frames are documented in ``app.core.realtime``.

Client -> server: ``{"type":"auth","token":"<access>"}`` first (within 10 s), then
``{"type":"sub"|"unsub","channel":"..."}`` and ``{"type":"ping"}`` (every 25 s; the server drops
a socket that was silent for 60 s). ``user:{id}`` is subscribed automatically after auth.
Caps (``app.core.ws_guard``, O-3): sockets per user, frame size, frames per minute.
"""

import asyncio
import json
import uuid
from typing import Any

from fastapi import APIRouter, WebSocket, WebSocketDisconnect

from app.core import realtime
from app.core.config import settings
from app.core.deps import DbSession, RedisDep, authenticate_token
from app.core.errors import AppError
from app.core.realtime import Hub
from app.core.ws_guard import (
    CLOSE_RATE_LIMITED,
    CLOSE_TOO_BIG,
    ConnectionSlot,
    FrameBudget,
    frame_too_large,
)
from app.services.notifications.service import NotificationService
from app.services.realtime_access import can_subscribe

router = APIRouter(tags=["realtime"])
AUTH_TIMEOUT_S = 10
IDLE_TIMEOUT_S = 60


class WsConn:
    def __init__(self, ws: WebSocket) -> None:
        self.ws = ws
        self.user_id: uuid.UUID = uuid.UUID(int=0)
        self.channels: set[str] = set()

    async def send_json(self, data: dict[str, Any]) -> None:
        await self.ws.send_json(data)


class _FrameTooLarge(Exception):
    pass


async def _recv(ws: WebSocket, wait_s: float) -> dict[str, Any] | None:
    """Next client frame as a JSON object; None on silence or an unparseable frame."""
    try:
        message = await asyncio.wait_for(ws.receive(), wait_s)
    except TimeoutError:
        return None
    if message["type"] == "websocket.disconnect":
        raise WebSocketDisconnect(message.get("code", 1000))
    raw: str | bytes = message.get("text") or message.get("bytes") or b""
    if frame_too_large(len(raw.encode()) if isinstance(raw, str) else len(raw)):
        raise _FrameTooLarge
    try:
        msg = json.loads(raw)
    except ValueError:
        return None
    return msg if isinstance(msg, dict) else None


async def _refuse(ws: WebSocket, code: str, close_code: int) -> None:
    await ws.send_json({"type": "error", "code": code})
    await ws.close(code=close_code)


@router.websocket("/ws")
async def ws_endpoint(ws: WebSocket, db: DbSession, redis: RedisDep) -> None:
    hub: Hub = ws.app.state.hub
    await ws.accept()
    conn = WsConn(ws)
    try:
        first = await _recv(ws, AUTH_TIMEOUT_S)
    except _FrameTooLarge:
        await _refuse(ws, "FRAME_TOO_LARGE", CLOSE_TOO_BIG)
        return
    except WebSocketDisconnect:
        return
    try:
        if not first or first.get("type") != "auth" or not isinstance(first.get("token"), str):
            raise AppError(401, "UNAUTHORIZED", "auth required")
        auth = await authenticate_token(db, redis, first["token"])
        conn.user_id = auth.user.id
        unread = (await NotificationService(db).unread_count(auth.user.id)).model_dump()
        await db.rollback()
    except AppError as e:
        await ws.send_json({"type": "error", "code": "UNAUTHORIZED", "detail": e.code})
        await ws.close(code=4401)
        return
    slot = ConnectionSlot(redis, conn.user_id)
    if not await slot.acquire():
        # O-3: WS_MAX_CONNECTIONS_PER_USER sockets per user across every instance
        await _refuse(ws, "TOO_MANY_CONNECTIONS", CLOSE_RATE_LIMITED)
        return
    try:
        budget = FrameBudget()
        hub.subscribe(conn, realtime.user_channel(conn.user_id))
        conn.channels.add(realtime.user_channel(conn.user_id))
        await ws.send_json({"type": "auth_ok", "user_id": str(conn.user_id)})
        await ws.send_json(
            {
                "type": "event",
                "channel": realtime.user_channel(conn.user_id),
                "event": "unread_count",
                "data": unread,
            }
        )
        while True:
            try:
                msg = await _recv(ws, IDLE_TIMEOUT_S)
            except _FrameTooLarge:
                await _refuse(ws, "FRAME_TOO_LARGE", CLOSE_TOO_BIG)
                return
            if msg is None:
                # silence for 60 s or unparseable frame
                await ws.close(code=4408)
                return
            if not budget.allow():
                await _refuse(ws, "RATE_LIMITED", CLOSE_RATE_LIMITED)
                return
            await slot.touch()
            kind, channel = msg.get("type"), msg.get("channel")
            if kind == "ping":
                await ws.send_json({"type": "pong"})
            elif kind in ("sub", "unsub") and isinstance(channel, str):
                if kind == "unsub":
                    hub.unsubscribe(conn, channel)
                    conn.channels.discard(channel)
                    await ws.send_json({"type": "unsubscribed", "channel": channel})
                elif (
                    channel not in conn.channels and len(conn.channels) >= settings.ws_max_channels
                ):
                    # API4: one socket cannot pin an unbounded number of channels
                    await ws.send_json(
                        {"type": "error", "code": "TOO_MANY_CHANNELS", "channel": channel}
                    )
                elif await can_subscribe(db, conn.user_id, channel):
                    hub.subscribe(conn, channel)
                    conn.channels.add(channel)
                    await ws.send_json({"type": "subscribed", "channel": channel})
                else:
                    await ws.send_json({"type": "error", "code": "FORBIDDEN", "channel": channel})
                await db.rollback()
            else:
                await ws.send_json({"type": "error", "code": "BAD_MESSAGE"})
    except WebSocketDisconnect:
        pass
    finally:
        hub.drop(conn)
        await slot.release()
