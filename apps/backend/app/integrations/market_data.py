"""Market data: CoinGecko with a server-side key, plus a clearly-labelled synthetic source for DEMO only.

Prices are cached in-process for ``MONVEX_MARKET_CACHE_TTL_SECONDS`` so many clients cause one upstream request.
"""

from __future__ import annotations

import asyncio
import hashlib
import math
import time
from dataclasses import dataclass
from decimal import Decimal
from typing import Any, Protocol

import httpx

from app.core.config import Settings
from app.core.errors import ProviderUnavailable

FIATS = ("usd", "eur", "aed", "cny", "kzt")
COINGECKO_IDS = ("ethereum", "tron", "tether", "bitcoin")


@dataclass(frozen=True, slots=True)
class PriceQuote:
    coingecko_id: str
    prices: dict[str, Decimal]  # fiat (lowercase) -> price
    change_24h_pct: Decimal | None


@dataclass(frozen=True, slots=True)
class PriceSnapshot:
    quotes: dict[str, PriceQuote]
    source: str
    as_of: float
    synthetic: bool


@dataclass(frozen=True, slots=True)
class ChartSeries:
    coingecko_id: str
    fiat: str
    points: list[tuple[int, Decimal]]  # (unix ms, price)
    source: str
    synthetic: bool


class MarketDataProvider(Protocol):
    async def prices(self) -> PriceSnapshot: ...

    async def chart(self, coingecko_id: str, fiat: str, days: int) -> ChartSeries: ...


class CoinGeckoProvider:
    def __init__(self, settings: Settings, transport: httpx.AsyncBaseTransport | None = None) -> None:
        headers = {"Accept": "application/json"}
        if settings.coingecko_api_key:
            header = "x-cg-pro-api-key" if "pro-api" in settings.coingecko_api_url else "x-cg-demo-api-key"
            headers[header] = settings.coingecko_api_key.get_secret_value()
        self._http = httpx.AsyncClient(
            base_url=settings.coingecko_api_url, headers=headers, timeout=10.0, transport=transport
        )
        self._ttl = settings.market_cache_ttl_seconds
        self._cache: dict[str, tuple[float, Any]] = {}
        self._lock = asyncio.Lock()

    async def _cached(self, key: str, loader: Any) -> Any:
        now = time.monotonic()
        hit = self._cache.get(key)
        if hit and now - hit[0] < self._ttl:
            return hit[1]
        async with self._lock:
            hit = self._cache.get(key)
            if hit and time.monotonic() - hit[0] < self._ttl:
                return hit[1]
            try:
                value = await loader()
            except (ValueError, KeyError, TypeError, AttributeError, ArithmeticError) as exc:
                raise ProviderUnavailable("Market data provider sent an unexpected answer") from exc
            self._cache[key] = (time.monotonic(), value)
            return value

    async def _get(self, path: str, params: dict[str, str]) -> Any:
        try:
            res = await self._http.get(path, params=params)
            if res.status_code == 429:
                raise ProviderUnavailable("Market data rate limited", headers={"Retry-After": "30"})
            res.raise_for_status()
            return res.json()
        except httpx.HTTPError as exc:
            raise ProviderUnavailable("Market data provider unavailable") from exc

    async def prices(self) -> PriceSnapshot:
        async def load() -> PriceSnapshot:
            data = await self._get(
                "/simple/price",
                {"ids": ",".join(COINGECKO_IDS), "vs_currencies": ",".join(FIATS), "include_24hr_change": "true"},
            )
            quotes: dict[str, PriceQuote] = {}
            for cg_id in COINGECKO_IDS:
                row = data.get(cg_id) if isinstance(data, dict) else None
                if not row or "usd" not in row:
                    raise ProviderUnavailable("Market data incomplete")
                change = row.get("usd_24h_change")
                quotes[cg_id] = PriceQuote(
                    coingecko_id=cg_id,
                    prices={f: Decimal(str(row[f])) for f in FIATS if f in row},
                    change_24h_pct=Decimal(str(change)) if change is not None else None,
                )
            return PriceSnapshot(quotes=quotes, source="coingecko", as_of=time.time(), synthetic=False)

        result: PriceSnapshot = await self._cached("prices", load)
        return result

    async def chart(self, coingecko_id: str, fiat: str, days: int) -> ChartSeries:
        async def load() -> ChartSeries:
            data = await self._get(f"/coins/{coingecko_id}/market_chart", {"vs_currency": fiat, "days": str(days)})
            points = [(int(p[0]), Decimal(str(p[1]))) for p in (data.get("prices") or []) if len(p) == 2]
            if not points:
                raise ProviderUnavailable("Market chart unavailable")
            return ChartSeries(coingecko_id, fiat, points, "coingecko", synthetic=False)

        result: ChartSeries = await self._cached(f"chart:{coingecko_id}:{fiat}:{days}", load)
        return result

    async def aclose(self) -> None:
        await self._http.aclose()


# Same reference prices as the legacy demo (src/services/prices.ts) so both clients show the same DEMO numbers.
DEMO_USD = {"ethereum": Decimal("3000"), "tron": Decimal("0.25"), "tether": Decimal("1"), "bitcoin": Decimal("90000")}
DEMO_FX = {
    "usd": Decimal("1"),
    "eur": Decimal("0.95"),
    "aed": Decimal("3.6725"),
    "cny": Decimal("7.2"),
    "kzt": Decimal("510"),
}


class SyntheticProvider:
    """DEMO-only. Every payload is marked ``synthetic: true`` and the clients label it on screen."""

    async def prices(self) -> PriceSnapshot:
        quotes = {
            cg: PriceQuote(cg, {f: (usd * fx).quantize(Decimal("0.000001")) for f, fx in DEMO_FX.items()}, Decimal("0"))
            for cg, usd in DEMO_USD.items()
        }
        return PriceSnapshot(quotes=quotes, source="synthetic-demo", as_of=time.time(), synthetic=True)

    async def chart(self, coingecko_id: str, fiat: str, days: int) -> ChartSeries:
        base = DEMO_USD.get(coingecko_id, Decimal("1")) * DEMO_FX.get(fiat, Decimal("1"))
        now_ms = int(time.time() // 3600 * 3600 * 1000)
        span = days * 86_400_000
        seed = int(hashlib.sha256(f"{coingecko_id}:{days}".encode()).hexdigest()[:8], 16)
        amplitude = Decimal("0.0005") if coingecko_id == "tether" else Decimal("0.04")
        points = []
        for i in range(60):
            phase = (seed % 1000) / 100 + i / 6
            wave = Decimal(str(round(math.sin(phase) * 0.6 + math.sin(phase / 3.1) * 0.4, 6)))
            points.append(
                (now_ms - span + i * span // 59, (base * (1 + amplitude * wave)).quantize(Decimal("0.000001")))
            )
        return ChartSeries(coingecko_id, fiat, points, "synthetic-demo", synthetic=True)


_live: MarketDataProvider | None = None
_synthetic: MarketDataProvider = SyntheticProvider()


def set_market_provider(provider: MarketDataProvider | None) -> None:
    global _live
    _live = provider


def live_provider() -> MarketDataProvider:
    global _live
    if _live is None:
        from app.core.config import get_settings

        _live = CoinGeckoProvider(get_settings())
    return _live


def synthetic_provider() -> MarketDataProvider:
    return _synthetic
