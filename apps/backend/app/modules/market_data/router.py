"""Prices and charts. Live data comes from CoinGecko with the server's key; synthetic data is DEMO-only and labelled."""

from __future__ import annotations

from datetime import UTC, datetime
from typing import Literal

from fastapi import APIRouter, Depends, Query
from pydantic import BaseModel

from app.core.config import AppMode
from app.core.deps import ModeDep
from app.core.errors import ProviderUnavailable, ValidationFailed
from app.core.rate_limit import rate_limit
from app.integrations.market_data import COINGECKO_IDS, FIATS, live_provider, synthetic_provider

router = APIRouter(prefix="/market", tags=["market data"], dependencies=[Depends(rate_limit("market", 120))])

Range = Literal["1D", "1W", "1M", "1Y"]
_DAYS = {"1D": 1, "1W": 7, "1M": 30, "1Y": 365}


class AssetPrice(BaseModel):
    coingecko_id: str
    prices: dict[str, str]
    change_24h_pct: str | None


class PricesOut(BaseModel):
    source: str
    synthetic: bool
    as_of: datetime
    assets: list[AssetPrice]


class ChartOut(BaseModel):
    coingecko_id: str
    fiat: str
    range: Range
    source: str
    synthetic: bool
    points: list[tuple[int, str]]


@router.get("/prices", response_model=PricesOut)
async def prices(mode: ModeDep) -> PricesOut:
    """All supported assets in all supported fiat currencies (lower-case keys). Amounts are decimal strings."""
    try:
        snapshot = await live_provider().prices()
    except ProviderUnavailable:
        if mode is not AppMode.DEMO:
            raise
        snapshot = await synthetic_provider().prices()
    return PricesOut(
        source=snapshot.source,
        synthetic=snapshot.synthetic,
        as_of=datetime.fromtimestamp(snapshot.as_of, UTC),
        assets=[
            AssetPrice(
                coingecko_id=q.coingecko_id,
                prices={k: str(v) for k, v in q.prices.items()},
                change_24h_pct=str(q.change_24h_pct) if q.change_24h_pct is not None else None,
            )
            for q in snapshot.quotes.values()
        ],
    )


@router.get("/charts/{coingecko_id}", response_model=ChartOut)
async def chart(
    coingecko_id: str,
    mode: ModeDep,
    fiat: str = Query(default="usd"),
    range_: Range = Query(default="1W", alias="range"),
) -> ChartOut:
    if coingecko_id not in COINGECKO_IDS or fiat.lower() not in FIATS:
        raise ValidationFailed("Unsupported asset or currency", code="UNSUPPORTED_MARKET")
    try:
        series = await live_provider().chart(coingecko_id, fiat.lower(), _DAYS[range_])
    except ProviderUnavailable:
        if mode is not AppMode.DEMO:
            raise
        series = await synthetic_provider().chart(coingecko_id, fiat.lower(), _DAYS[range_])
    step = max(1, len(series.points) // 120)  # at most ~120 points: enough for a phone chart, small payload
    return ChartOut(
        coingecko_id=coingecko_id,
        fiat=fiat.lower(),
        range=range_,
        source=series.source,
        synthetic=series.synthetic,
        points=[(t, str(p)) for t, p in series.points[::step]],
    )
