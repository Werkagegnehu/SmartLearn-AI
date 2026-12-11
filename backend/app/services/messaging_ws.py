import asyncio
import json
import secrets
import threading
import time
from typing import Any, Dict, Iterable, Optional, Set, Tuple
from fastapi import WebSocket


class MessagingConnectionManager:
    """
    Manages authenticated WebSocket connections per user ID, tracks each socket's
    owning event loop, issues short-lived opaque WS handshake tickets, and broadcasts safely.
    """

    def __init__(self) -> None:
        self._lock = threading.Lock()
        self._connections: Dict[int, Set[WebSocket]] = {}
        self._socket_loops: Dict[WebSocket, asyncio.AbstractEventLoop] = {}
        self._ws_tickets: Dict[str, Tuple[int, str, int, float]] = {}
        self._loop: Optional[asyncio.AbstractEventLoop] = None

    def capture_loop(self) -> Optional[asyncio.AbstractEventLoop]:
        try:
            loop = asyncio.get_running_loop()
            self._loop = loop
            return loop
        except RuntimeError:
            return None

    def create_ws_ticket(self, user_id: int, role: str, token_version: int, ttl_seconds: int = 45) -> str:
        ticket = secrets.token_urlsafe(24)
        now = time.monotonic()
        with self._lock:
            expired = [k for k, (_, _, _, exp) in self._ws_tickets.items() if exp < now]
            for k in expired:
                del self._ws_tickets[k]
            self._ws_tickets[ticket] = (user_id, role, token_version, now + ttl_seconds)
        return ticket

    def consume_ws_ticket(self, ticket: str) -> Optional[Tuple[int, str, int]]:
        if not ticket:
            return None
        now = time.monotonic()
        with self._lock:
            entry = self._ws_tickets.pop(ticket, None)
        if not entry:
            return None
        uid, role, tv, exp = entry
        if exp < now:
            return None
        return uid, role, tv

    async def connect(self, user_id: int, websocket: WebSocket) -> None:
        loop = self.capture_loop()
        await websocket.accept()
        with self._lock:
            self._connections.setdefault(user_id, set()).add(websocket)
            if loop is not None:
                self._socket_loops[websocket] = loop

    def disconnect(self, user_id: int, websocket: WebSocket) -> bool:
        """Removes socket; returns True if user now has zero remaining active sockets."""
        with self._lock:
            self._socket_loops.pop(websocket, None)
            bucket = self._connections.get(user_id)
            if not bucket:
                return True
            bucket.discard(websocket)
            if not bucket:
                self._connections.pop(user_id, None)
                return True
            return False

    def is_online(self, user_id: int) -> bool:
        with self._lock:
            return bool(self._connections.get(user_id))

    async def _send_json_safe(self, user_id: int, payload_text: str) -> None:
        with self._lock:
            sockets = [(ws, self._socket_loops.get(ws)) for ws in self._connections.get(user_id, ())]
        current_loop = self.capture_loop()
        dead = []
        for ws, sock_loop in sockets:
            try:
                if sock_loop is None or sock_loop is current_loop:
                    await ws.send_text(payload_text)
                elif not sock_loop.is_closed():
                    fut = asyncio.run_coroutine_threadsafe(ws.send_text(payload_text), sock_loop)
                    await asyncio.wrap_future(fut)
            except Exception:
                dead.append(ws)
        if dead:
            with self._lock:
                bucket = self._connections.get(user_id)
                for ws in dead:
                    self._socket_loops.pop(ws, None)
                    if bucket:
                        bucket.discard(ws)
                if bucket is not None and not bucket:
                    self._connections.pop(user_id, None)

    async def broadcast_async(self, user_ids: Iterable[int], event: Dict[str, Any]) -> None:
        self.capture_loop()
        payload_text = json.dumps(event, default=str)
        for uid in set(user_ids):
            await self._send_json_safe(uid, payload_text)

    def broadcast_sync(self, user_ids: Iterable[int], event: Dict[str, Any]) -> None:
        """Schedules WebSocket delivery safely when called from sync FastAPI endpoints."""
        payload_text = json.dumps(event, default=str)
        unique_ids = list(set(user_ids))
        with self._lock:
            targets = [
                (uid, ws, self._socket_loops.get(ws) or self._loop)
                for uid in unique_ids
                for ws in self._connections.get(uid, ())
            ]
        for _, ws, sock_loop in targets:
            if sock_loop is None or sock_loop.is_closed():
                continue
            try:
                asyncio.run_coroutine_threadsafe(ws.send_text(payload_text), sock_loop)
            except Exception:
                pass


ws_manager = MessagingConnectionManager()
