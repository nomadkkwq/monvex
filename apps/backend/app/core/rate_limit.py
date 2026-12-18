"""Sliding-window rate limiting.

The in-memory backend is correct for a single process. With more than one API instance set ``MONVEX_REDIS_URL`` so
limits are shared (Redis sorted-set sliding window). Limits are applied per route bucket + client key (IP and, for
authenticated routes, user id).
"""

from __future__ import annotations

import asyncio
import math
import time
from collections import defaultdict, deque
from collections.abc import Awaitable, Callable
from typing import Protocol

from fastapi import Request

from app.core.errors import RateLimited


class RateLimitBackend(Protocol):
    async def hit(self, key: str, limit: int, window_seconds: int) -> float | None:
        """Register a hit. Returns ``None`` when allowed, otherwise the seconds until a slot frees up."""


class MemoryRateLimitBackend:
    def __init__(self) -> None:
        self._hits: dict[str, deque[float]] = defaultdict(deque)
        self._lock = asyncio.Lock()

    async def hit(self, key: str, limit: int, window_seconds: int) -> float | None:
        now = time.monotonic()
        async with self._lock:
            hits = self._hits[key]
            while hits and hits[0] <= now - window_seconds:
                hits.popleft()
            if len(hits) >= limit:
                return max(0.0, hits[0] + window_seconds - now)
            hits.append(now)
            return None

    def reset(self) -> None:
        self._hits.clear()


class RedisRateLimitBackend:
    def __init__(self, url: str) -> None:
        from redis.asyncio import Redis

        self._redis = Redis.from_url(url)

    async def hit(self, key: str, limit: int, window_seconds: int) -> float | None:
        now = time.time()
        redis_key = f"monvex:rl:{key}"
        pipe = self._redis.pipeline()
        pipe.zremrangebyscore(redis_key, 0, now - window_seconds)
        pipe.zcard(redis_key)
        pipe.zrange(redis_key, 0, 0, withscores=True)
        _, count, oldest = await pipe.execute()
        if int(count) >= limit:
            first = float(oldest[0][1]) if oldest else now
            return max(0.0, first + window_seconds - now)
        await self._redis.zadd(redis_key, {f"{now}:{id(self)}": now})
        await self._redis.expire(redis_key, window_seconds)
        return None


_backend: RateLimitBackend = MemoryRateLimitBackend()


def set_backend(backend: RateLimitBackend) -> None:
    global _backend
    _backend = backend


def get_backend() -> RateLimitBackend:
    return _backend


def client_ip(request: Request, trust_proxy: bool) -> str:
    if trust_proxy:
        forwarded = request.headers.get("x-forwarded-for", "")
        if forwarded:
            return forwarded.split(",")[0].strip()
    return request.client.host if request.client else "unknown"


def rate_limit(
    bucket: str, limit: int | Callable[[], int], window_seconds: int = 60
) -> Callable[[Request], Awaitable[None]]:
    """FastAPI dependency factory: ``Depends(rate_limit("auth.login", 10))``."""

    async def dependency(request: Request) -> None:
        from app.core.config import get_settings

        settings = get_settings()
        max_hits = limit() if callable(limit) else limit
        identity = getattr(request.state, "user_id", None) or client_ip(request, settings.trust_proxy_headers)
        retry_after = await _backend.hit(f"{bucket}:{identity}", max_hits, window_seconds)
        if retry_after is not None:
            raise RateLimited(headers={"Retry-After": str(max(1, math.ceil(retry_after)))})

    return dependency
