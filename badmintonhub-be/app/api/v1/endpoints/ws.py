"""WebSocket ``/api/v1/ws`` (API-CONVENTIONS §6). Frames are documented in ``app.core.realtime``.

Client -> server: ``{"type":"auth","token":"<access>"}`` first (within 10 s), then
``{"type":"sub"|"unsub","channel":"..."}`` and ``{"type":"ping"}`` (every 25 s; the server drops
a socket that was silent for 60 s). ``user:{id}`` is subscribed automatically after auth.
"""

import asyncio
import uuid
from typing import Any

from fastapi import APIRouter, WebSocket, WebSocketDisconnect

from app.core import realtime
from app.core.config import settings
from app.core.deps import DbSession, RedisDep, authenticate_token
from app.core.errors import AppError
from app.core.realtime import Hub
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


async def _recv(ws: WebSocket, wait_s: float) -> dict[str, Any] | None:
    try:
        msg = await asyncio.wait_for(ws.receive_json(), wait_s)
    except (TimeoutError, ValueError):
        return None
    return msg if isinstance(msg, dict) else None


@router.websocket("/ws")
async def ws_endpoint(ws: WebSocket, db: DbSession, redis: RedisDep) -> None:
    hub: Hub = ws.app.state.hub
    await ws.accept()
    conn = WsConn(ws)
    first = await _recv(ws, AUTH_TIMEOUT_S)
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
    try:
        while True:
            msg = await _recv(ws, IDLE_TIMEOUT_S)
            if msg is None:
                # silence for 60 s or unparseable frame
                await ws.close(code=4408)
                return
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
