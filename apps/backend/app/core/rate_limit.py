"""Sliding-window rate limiting.

The in-memory backend is correct for a single process. With more than one API instance set ``MONVEX_REDIS_URL`` so
limits are shared (Redis sorted-set sliding window). Limits are applied per route bucket + client key (IP and, for
authenticated routes, user id).
"""

from __future__ import annotations

import asyncio
import hashlib
import ipaddress
import math
import time
import uuid
from collections import defaultdict, deque
from collections.abc import Awaitable, Callable
from typing import Any, Protocol

from fastapi import Request

from app.core.config import Settings, get_settings
from app.core.errors import RateLimited


class RateLimitBackend(Protocol):
    async def hit(self, key: str, limit: int, window_seconds: int) -> float | None:
        """Register a hit. Returns ``None`` when allowed, otherwise the seconds until a slot frees up."""

    async def clear(self, key: str) -> None:
        """Forget all hits of a key."""


class MemoryRateLimitBackend:
    SWEEP_EVERY_SECONDS = 60

    def __init__(self) -> None:
        self._hits: dict[str, deque[float]] = defaultdict(deque)
        self._windows: dict[str, int] = {}
        self._swept_at = time.monotonic()
        self._lock = asyncio.Lock()

    def _sweep(self, now: float) -> None:
        """Drops keys whose window has passed. Without this every new address would stay in memory forever."""
        if now - self._swept_at < self.SWEEP_EVERY_SECONDS:
            return
        self._swept_at = now
        for key in [k for k, hits in self._hits.items() if not hits or hits[-1] <= now - self._windows.get(k, 0)]:
            del self._hits[key]
            self._windows.pop(key, None)

    async def hit(self, key: str, limit: int, window_seconds: int) -> float | None:
        now = time.monotonic()
        async with self._lock:
            self._sweep(now)
            self._windows[key] = window_seconds
            hits = self._hits[key]
            while hits and hits[0] <= now - window_seconds:
                hits.popleft()
            if len(hits) >= limit:
                return max(0.0, hits[0] + window_seconds - now)
            hits.append(now)
            return None

    async def clear(self, key: str) -> None:
        async with self._lock:
            self._hits.pop(key, None)
            self._windows.pop(key, None)

    def reset(self) -> None:
        self._hits.clear()
        self._windows.clear()


class RedisRateLimitBackend:
    def __init__(self, url: str, client: Any = None) -> None:
        from redis.asyncio import Redis

        self._redis = client or Redis.from_url(url)

    async def hit(self, key: str, limit: int, window_seconds: int) -> float | None:
        now = time.time()
        redis_key = f"monvex:rl:{key}"
        member = uuid.uuid4().hex
        # One transaction that counts after adding: parallel requests cannot all see the same free slot.
        pipe = self._redis.pipeline(transaction=True)
        pipe.zremrangebyscore(redis_key, 0, now - window_seconds)
        pipe.zadd(redis_key, {member: now})
        pipe.zcard(redis_key)
        pipe.zrange(redis_key, 0, 0, withscores=True)
        pipe.expire(redis_key, window_seconds)
        _, _, count, oldest, _ = await pipe.execute()
        if int(count) <= limit:
            return None
        await self._redis.zrem(redis_key, member)
        first = float(oldest[0][1]) if oldest else now
        return max(0.0, first + window_seconds - now)

    async def clear(self, key: str) -> None:
        await self._redis.delete(f"monvex:rl:{key}")


_backend: RateLimitBackend = MemoryRateLimitBackend()


def set_backend(backend: RateLimitBackend) -> None:
    global _backend
    _backend = backend


def get_backend() -> RateLimitBackend:
    return _backend


def client_ip(request: Request, settings: Settings) -> str:
    """The caller's address.

    Each proxy *appends* the address it saw to ``X-Forwarded-For``, and everything before that was written by the
    client. Only the entry added by our outermost proxy can be believed: the N-th from the right, where N is
    ``MONVEX_TRUSTED_PROXY_COUNT``.
    """
    if settings.trust_proxy_headers:
        hops = [h.strip() for h in ",".join(request.headers.getlist("x-forwarded-for")).split(",") if h.strip()]
        if len(hops) >= settings.trusted_proxy_count:
            candidate = hops[-settings.trusted_proxy_count]
            try:
                return str(ipaddress.ip_address(candidate))
            except ValueError:
                pass
    return request.client.host if request.client else "unknown"


def rate_limit_address(address: str) -> str:
    """One IPv6 customer usually controls a whole /64, so that is what gets counted."""
    try:
        ip = ipaddress.ip_address(address)
    except ValueError:
        return address
    return str(ipaddress.ip_network(f"{ip}/64", strict=False)) if ip.version == 6 else str(ip)


def rate_limit(
    bucket: str, limit: int | Callable[[], int], window_seconds: int = 60
) -> Callable[[Request], Awaitable[None]]:
    """FastAPI dependency factory: ``Depends(rate_limit("auth.login", 10))``."""

    async def dependency(request: Request) -> None:
        settings = get_settings()
        max_hits = limit() if callable(limit) else limit
        identity = getattr(request.state, "user_id", None) or rate_limit_address(client_ip(request, settings))
        retry_after = await _backend.hit(f"{bucket}:{identity}", max_hits, window_seconds)
        if retry_after is not None:
            raise RateLimited(headers={"Retry-After": str(max(1, math.ceil(retry_after)))})

    return dependency


async def register_login_attempt(settings: Settings, email: str, address: str) -> list[str]:
    """Slows down password guessing against one account, also when it comes from many addresses.

    The attempt is counted before the password is checked, so parallel guesses do not slip through. Returns the keys
    to clear after a successful sign-in.
    """
    account = hashlib.sha256(email.encode()).hexdigest()[:32]  # no e-mail addresses in the limiter storage
    limits = (
        (f"login:{account}:{rate_limit_address(address)}", settings.login_attempts_per_address, 15 * 60),
        (f"login:{account}", settings.login_attempts_per_account, 60 * 60),
    )
    for key, limit, window in limits:
        retry_after = await _backend.hit(key, limit, window)
        if retry_after is not None:
            raise RateLimited(headers={"Retry-After": str(max(1, math.ceil(retry_after)))})
    return [key for key, _, _ in limits]


async def clear_attempts(keys: list[str]) -> None:
    for key in keys:
        await _backend.clear(key)
