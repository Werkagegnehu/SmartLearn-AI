import math
import threading
import time
from collections import defaultdict, deque
from fastapi import HTTPException, status


class SlidingWindowRateLimiter:
    def __init__(self) -> None:
        self._lock = threading.Lock()
        self._buckets: dict[str, deque[float]] = defaultdict(deque)
        self._last_event: dict[str, float] = {}

    def check(
        self,
        key: str,
        max_requests: int,
        window_seconds: int,
        detail: str = "Too many attempts. Please wait and try again.",
    ) -> None:
        now = time.monotonic()
        with self._lock:
            q = self._buckets[key]
            cutoff = now - window_seconds
            while q and q[0] <= cutoff:
                q.popleft()
            if len(q) >= max_requests:
                retry_after = max(1, int(math.ceil(q[0] + window_seconds - now)))
                raise HTTPException(
                    status_code=status.HTTP_429_TOO_MANY_REQUESTS,
                    detail=f"{detail} Try again in {retry_after}s.",
                    headers={"Retry-After": str(retry_after)},
                )
            q.append(now)

    def check_cooldown(
        self,
        key: str,
        cooldown_seconds: int,
        detail: str = "Please wait before requesting another code.",
    ) -> None:
        now = time.monotonic()
        with self._lock:
            prev = self._last_event.get(key)
            if prev is not None and (now - prev) < cooldown_seconds:
                retry_after = max(1, int(math.ceil(cooldown_seconds - (now - prev))))
                raise HTTPException(
                    status_code=status.HTTP_429_TOO_MANY_REQUESTS,
                    detail=f"{detail} Try again in {retry_after}s.",
                    headers={"Retry-After": str(retry_after)},
                )
            self._last_event[key] = now

    def reset(self, prefix: str = "") -> None:
        with self._lock:
            if not prefix:
                self._buckets.clear()
                self._last_event.clear()
            else:
                for k in [k for k in self._buckets if k.startswith(prefix)]:
                    del self._buckets[k]
                for k in [k for k in self._last_event if k.startswith(prefix)]:
                    del self._last_event[k]


rate_limiter = SlidingWindowRateLimiter()
