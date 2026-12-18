"""Read-only chain access for clients without their own node access (e.g. the web dashboard's watch-only view).

The API keys for the RPC providers stay on the server. Nothing here signs or broadcasts.
"""

from __future__ import annotations

from fastapi import APIRouter, Depends
from pydantic import BaseModel
from sqlalchemy import select

from app.core.config import AppMode
from app.core.deps import DbDep, ModeDep, UserDep
from app.core.errors import ValidationFailed
from app.core.rate_limit import rate_limit
from app.db.models import Asset, Network
from app.domain.addresses import check_address
from app.domain.amounts import from_base_units
from app.integrations.blockchain.base import ChainError
from app.integrations.blockchain.gateway import ChainGateway, get_gateway
from app.modules.assets.router import asset_ref
from app.modules.transactions.service import normalize_hash

router = APIRouter(prefix="/blockchain", tags=["blockchain"], dependencies=[Depends(rate_limit("chain", 60))])


class BalanceOut(BaseModel):
    asset_id: str
    symbol: str
    decimals: int
    balance: str | None
    balance_display: str | None
    error: str | None = None


class AddressBalancesOut(BaseModel):
    network_id: str
    address: str
    balances: list[BalanceOut]


class ChainTxOut(BaseModel):
    network_id: str
    tx_hash: str
    state: str
    confirmations: int
    required_confirmations: int
    block_number: int | None
    explorer_url: str


async def _network(db: DbDep, network_id: str, mode: AppMode) -> Network:
    if mode is AppMode.DEMO:
        raise ValidationFailed(
            "DEMO balances live on the device and are not on any blockchain", code="NOT_AVAILABLE_IN_DEMO"
        )
    network = await db.get(Network, network_id)
    if network is None or not network.enabled:
        raise ValidationFailed("Unknown network", code="UNKNOWN_NETWORK")
    if (network.tier == "mainnet") != (mode is AppMode.PRODUCTION):
        raise ValidationFailed("Network tier does not match the app mode", code="WRONG_NETWORK_TIER")
    return network


@router.get("/balances", response_model=AddressBalancesOut)
async def balances(
    network_id: str, address: str, user: UserDep, mode: ModeDep, db: DbDep, gateway: ChainGateway = Depends(get_gateway)
) -> AddressBalancesOut:
    network = await _network(db, network_id, mode)
    check = check_address(network.chain, address, mainnet=network.tier == "mainnet")
    if not check.ok or check.address is None:
        raise ValidationFailed(
            "Invalid address for this network", code="INVALID_ADDRESS", details={"reason": check.error}
        )
    assets = (
        await db.scalars(
            select(Asset)
            .where(Asset.network_id == network.id, Asset.enabled.is_(True), Asset.demo_only.is_(False))
            .order_by(Asset.sort_order)
        )
    ).all()
    client = gateway.client(network.id)
    out: list[BalanceOut] = []
    for asset in assets:
        try:
            raw = await client.get_balance(check.address, asset_ref(asset))
            out.append(
                BalanceOut(
                    asset_id=asset.id,
                    symbol=asset.symbol,
                    decimals=asset.decimals,
                    balance=str(raw),
                    balance_display=from_base_units(raw, asset.decimals),
                )
            )
        except ChainError:
            # Partial failures are reported per asset; never shown as a zero balance.
            out.append(
                BalanceOut(
                    asset_id=asset.id,
                    symbol=asset.symbol,
                    decimals=asset.decimals,
                    balance=None,
                    balance_display=None,
                    error="PROVIDER_UNAVAILABLE",
                )
            )
    return AddressBalancesOut(network_id=network.id, address=check.address, balances=out)


@router.get("/transactions/{network_id}/{tx_hash}", response_model=ChainTxOut)
async def chain_transaction(
    network_id: str, tx_hash: str, user: UserDep, mode: ModeDep, db: DbDep, gateway: ChainGateway = Depends(get_gateway)
) -> ChainTxOut:
    network = await _network(db, network_id, mode)
    normalized = normalize_hash(network.chain, tx_hash)
    try:
        chain_tx = await gateway.client(network.id).get_transaction(normalized)
    except ChainError as exc:
        from app.core.errors import ProviderUnavailable

        raise ProviderUnavailable("Blockchain node unavailable") from exc
    return ChainTxOut(
        network_id=network.id,
        tx_hash=normalized,
        state=chain_tx.state,
        confirmations=chain_tx.confirmations,
        required_confirmations=network.required_confirmations,
        block_number=chain_tx.block_number,
        explorer_url=network.explorer_tx_url.format(hash=normalized),
    )
