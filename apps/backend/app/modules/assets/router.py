"""Supported networks and assets (public catalogue)."""

from __future__ import annotations

from fastapi import APIRouter
from pydantic import BaseModel
from sqlalchemy import select
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.config import AppMode
from app.core.deps import DbDep, ModeDep
from app.core.errors import ValidationFailed
from app.db.models import Asset, Network
from app.integrations.blockchain.base import AssetRef

router = APIRouter(tags=["assets"])


class NetworkOut(BaseModel):
    id: str
    chain: str
    name: str
    tier: str
    evm_chain_id: int | None
    required_confirmations: int
    explorer_tx_url: str
    explorer_address_url: str


class AssetOut(BaseModel):
    id: str
    network_id: str
    symbol: str
    name: str
    decimals: int
    kind: str
    contract_address: str | None
    coingecko_id: str | None
    demo_only: bool


def network_out(n: Network) -> NetworkOut:
    return NetworkOut(
        id=n.id,
        chain=n.chain,
        name=n.name,
        tier=n.tier,
        evm_chain_id=n.evm_chain_id,
        required_confirmations=n.required_confirmations,
        explorer_tx_url=n.explorer_tx_url,
        explorer_address_url=n.explorer_address_url,
    )


def asset_out(a: Asset) -> AssetOut:
    return AssetOut(
        id=a.id,
        network_id=a.network_id,
        symbol=a.symbol,
        name=a.name,
        decimals=a.decimals,
        kind=a.kind,
        contract_address=a.contract_address,
        coingecko_id=a.coingecko_id,
        demo_only=a.demo_only,
    )


def asset_ref(a: Asset) -> AssetRef:
    return AssetRef(id=a.id, kind=a.kind, decimals=a.decimals, contract=a.contract_address)


async def load_asset(db: AsyncSession, asset_id: str, mode: AppMode) -> Asset:
    """Resolve an asset usable in ``mode``. Demo-only assets (e.g. USDT on Sepolia) are refused outside DEMO."""
    asset = await db.get(Asset, asset_id)
    if asset is None or not asset.enabled or not asset.network.enabled:
        raise ValidationFailed("Unknown or disabled asset", code="UNKNOWN_ASSET", details={"asset_id": asset_id})
    if asset.demo_only and mode is not AppMode.DEMO:
        raise ValidationFailed("This asset exists only in DEMO mode", code="ASSET_NOT_AVAILABLE_IN_MODE")
    if mode is AppMode.PRODUCTION and asset.network.tier != "mainnet":
        raise ValidationFailed("Testnet assets cannot be used in PRODUCTION", code="WRONG_NETWORK_TIER")
    if mode is not AppMode.PRODUCTION and asset.network.tier == "mainnet":
        raise ValidationFailed("Mainnet assets are only available in PRODUCTION", code="WRONG_NETWORK_TIER")
    return asset


@router.get("/networks", response_model=list[NetworkOut])
async def list_networks(db: DbDep) -> list[NetworkOut]:
    rows = (await db.scalars(select(Network).where(Network.enabled.is_(True)).order_by(Network.id))).all()
    return [network_out(n) for n in rows]


@router.get("/assets", response_model=list[AssetOut])
async def list_assets(db: DbDep, mode: ModeDep) -> list[AssetOut]:
    """Assets available in the requested mode (``X-App-Mode``)."""
    query = select(Asset).join(Network).where(Asset.enabled.is_(True), Network.enabled.is_(True))
    if mode is not AppMode.DEMO:
        query = query.where(Asset.demo_only.is_(False))
    rows = (await db.scalars(query.order_by(Asset.sort_order))).all()
    return [asset_out(a) for a in rows]
