"""Payment requests ("pay me X of asset Y to address Z") and their on-chain settlement.

``paid`` is reached only through :func:`verify_payment_request`, which reads the chain and checks that a successful
transaction with enough confirmations moved at least the requested amount of the right asset to the request's
address. DEMO requests can only become ``simulated_paid``.
"""

from __future__ import annotations

import secrets
import uuid
from datetime import timedelta
from typing import Any

from sqlalchemy import select
from sqlalchemy.exc import IntegrityError
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.config import AppMode, Settings
from app.core.errors import Conflict, NotFound, ProviderUnavailable, ValidationFailed
from app.db.models import Asset, Merchant, PaymentRequest, PaymentRequestEvent, PaymentRequestStatus
from app.db.types import utcnow
from app.domain.addresses import check_address, same_address
from app.domain.amounts import AmountError, from_base_units, to_base_units
from app.domain.payment_uri import build_payment_link
from app.domain.status import check_pr_transition
from app.integrations.blockchain.base import ChainError, ChainTx
from app.integrations.blockchain.gateway import ChainGateway
from app.modules.assets.router import load_asset
from app.modules.notifications.service import notify
from app.modules.payment_requests.schemas import PaymentRequestCreate, PaymentRequestOut, PublicPaymentRequestOut

PR = PaymentRequestStatus


def _public_id() -> str:
    return "pr_" + secrets.token_urlsafe(12)


def _transition(
    db: AsyncSession, pr: PaymentRequest, new: str, source: str, details: dict[str, Any] | None = None
) -> None:
    check_pr_transition(pr.status, new, source)
    db.add(
        PaymentRequestEvent(
            payment_request_id=pr.id, from_status=pr.status, to_status=new, source=source, details=details
        )
    )
    pr.status = new


async def _lock(db: AsyncSession, pr: PaymentRequest) -> None:
    """Re-reads the request and holds its row until commit, so two requests cannot both leave the same status."""
    await db.refresh(pr, with_for_update=True)


async def expire_overdue(db: AsyncSession, pr: PaymentRequest) -> bool:
    if not _is_overdue(pr):
        return False
    await _lock(db, pr)
    return expire_if_needed(db, pr)


def _is_overdue(pr: PaymentRequest) -> bool:
    return pr.status in (PR.OPEN, PR.PENDING_VERIFICATION) and pr.expires_at <= utcnow() and pr.pending_tx_hash is None


def expire_if_needed(db: AsyncSession, pr: PaymentRequest) -> bool:
    """The caller holds the row (or has just read it under a lock)."""
    if _is_overdue(pr):
        _transition(db, pr, PR.EXPIRED, "system")
        return True
    return False


def to_out(pr: PaymentRequest, asset: Asset) -> PaymentRequestOut:
    amount = from_base_units(pr.amount, asset.decimals)
    return PaymentRequestOut(
        id=pr.id,
        public_id=pr.public_id,
        mode=pr.mode,
        network_id=pr.network_id,
        asset_id=pr.asset_id,
        symbol=asset.symbol,
        receive_address=pr.receive_address,
        amount=str(pr.amount),
        amount_display=amount,
        memo=pr.memo,
        external_reference=pr.external_reference,
        status=pr.status,
        simulated=pr.mode == AppMode.DEMO,
        expires_at=pr.expires_at,
        paid_at=pr.paid_at,
        paid_tx_hash=pr.paid_tx_hash,
        pending_tx_hash=pr.pending_tx_hash,
        merchant_id=pr.merchant_id,
        payment_link=build_payment_link(pr.asset_id, pr.receive_address, amount, pr.public_id),
        created_at=pr.created_at,
    )


def to_public(pr: PaymentRequest, asset: Asset, merchant_name: str | None) -> PublicPaymentRequestOut:
    amount = from_base_units(pr.amount, asset.decimals)
    return PublicPaymentRequestOut(
        public_id=pr.public_id,
        mode=pr.mode,
        network_id=pr.network_id,
        network_name=asset.network.name,
        asset_id=pr.asset_id,
        symbol=asset.symbol,
        decimals=asset.decimals,
        receive_address=pr.receive_address,
        amount=str(pr.amount),
        amount_display=amount,
        memo=pr.memo,
        merchant_name=merchant_name,
        status=pr.status,
        simulated=pr.mode == AppMode.DEMO,
        expires_at=pr.expires_at,
        paid_at=pr.paid_at,
        payment_link=build_payment_link(pr.asset_id, pr.receive_address, amount, pr.public_id),
        explorer_url=asset.network.explorer_tx_url.format(hash=pr.paid_tx_hash) if pr.paid_tx_hash else None,
    )


async def create(
    db: AsyncSession,
    settings: Settings,
    user_id: uuid.UUID,
    mode: AppMode,
    body: PaymentRequestCreate,
    merchant: Merchant | None = None,
) -> PaymentRequestOut:
    asset = await load_asset(db, body.asset_id, mode)
    check = check_address(asset.network.chain, body.receive_address, mainnet=asset.network.tier == "mainnet")
    if not check.ok or check.address is None:
        raise ValidationFailed(
            "Receive address is not valid for this network", code="INVALID_ADDRESS", details={"reason": check.error}
        )
    try:
        amount = to_base_units(body.amount, asset.decimals)
    except AmountError as exc:
        raise ValidationFailed("Invalid amount", code="INVALID_AMOUNT", details={"reason": str(exc)}) from exc
    if amount <= 0:
        raise ValidationFailed("Amount must be positive", code="INVALID_AMOUNT")
    ttl = min(body.expires_in_seconds, settings.payment_request_max_ttl_seconds)
    pr = PaymentRequest(
        public_id=_public_id(),
        user_id=user_id,
        merchant_id=merchant.id if merchant else None,
        mode=mode.value,
        network_id=asset.network_id,
        asset_id=asset.id,
        receive_address=check.address,
        amount=amount,
        memo=body.memo,
        external_reference=body.external_reference,
        status=PR.OPEN,
        expires_at=utcnow() + timedelta(seconds=ttl),
    )
    db.add(pr)
    await db.flush()
    db.add(
        PaymentRequestEvent(
            payment_request_id=pr.id,
            from_status=None,
            to_status=PR.OPEN,
            source="merchant_api" if merchant else "client",
        )
    )
    await db.commit()
    return to_out(pr, asset)


async def get_owned(db: AsyncSession, user_id: uuid.UUID, pr_id: uuid.UUID) -> PaymentRequest:
    pr = await db.scalar(select(PaymentRequest).where(PaymentRequest.id == pr_id, PaymentRequest.user_id == user_id))
    if pr is None:
        raise NotFound("Payment request not found")
    if await expire_overdue(db, pr):
        await db.commit()
    return pr


async def get_public(db: AsyncSession, public_id: str) -> PaymentRequest:
    pr = await db.scalar(select(PaymentRequest).where(PaymentRequest.public_id == public_id))
    if pr is None:
        raise NotFound("Payment request not found")
    if await expire_overdue(db, pr):
        await db.commit()
    return pr


async def cancel(db: AsyncSession, pr: PaymentRequest) -> None:
    await _lock(db, pr)
    if pr.status != PR.OPEN:
        raise Conflict("Only open requests can be cancelled", code="INVALID_STATE")
    _transition(db, pr, PR.CANCELLED, "client")
    await db.commit()


# How far a block's clock may run behind ours. Bitcoin only requires block times to exceed a median of past blocks.
_CLOCK_TOLERANCE = {"btc": timedelta(hours=2)}
_DEFAULT_TOLERANCE = timedelta(minutes=2)


def _paid_amount(pr: PaymentRequest, asset: Asset, chain_tx: ChainTx) -> int:
    chain = asset.network.chain
    contract = asset.contract_address if asset.kind != "native" else None
    return sum(
        t.amount
        for t in chain_tx.transfers
        if same_address(chain, t.to_address, pr.receive_address)
        and (
            (t.contract is None and contract is None)
            or (t.contract is not None and contract is not None and same_address(chain, t.contract, contract))
        )
    )


async def _rejection(db: AsyncSession, pr: PaymentRequest, asset: Asset, tx_hash: str, chain_tx: ChainTx) -> str | None:
    """Why a mined transaction cannot settle this request, or ``None`` if it can."""
    if chain_tx.state == "failed":
        return "failed"
    if _paid_amount(pr, asset, chain_tx) < pr.amount:
        return "amount_or_recipient_mismatch"
    tolerance = _CLOCK_TOLERANCE.get(asset.network.chain, _DEFAULT_TOLERANCE)
    if chain_tx.timestamp is not None and chain_tx.timestamp < (pr.created_at - tolerance).timestamp():
        return "older_than_request"
    if await _settled_elsewhere(db, pr, tx_hash):
        return "transaction_already_used"
    return None


async def _settled_elsewhere(db: AsyncSession, pr: PaymentRequest, tx_hash: str) -> bool:
    other = await db.scalar(
        select(PaymentRequest.id).where(
            PaymentRequest.network_id == pr.network_id,
            PaymentRequest.paid_tx_hash == tx_hash,
            PaymentRequest.id != pr.id,
        )
    )
    return other is not None


def _reopen(db: AsyncSession, pr: PaymentRequest, reason: str, **details: Any) -> None:
    _transition(db, pr, PR.OPEN, "chain_verifier", {"rejected_tx": pr.pending_tx_hash, "reason": reason, **details})
    pr.pending_tx_hash = None
    expire_if_needed(db, pr)


def attach_pending_tx(db: AsyncSession, pr: PaymentRequest, tx_hash: str, source: str) -> None:
    """Starts verification of ``tx_hash``. A transaction already being verified is not replaced here."""
    if pr.status == PR.OPEN:
        _transition(db, pr, PR.PENDING_VERIFICATION, source, {"tx_hash": tx_hash})
        pr.pending_tx_hash = tx_hash


async def submit_payment(db: AsyncSession, gateway: ChainGateway, pr: PaymentRequest, tx_hash: str) -> PaymentRequest:
    """A payer (or the app) says "I paid with this transaction". Verified against the chain, never trusted."""
    from app.modules.transactions.service import normalize_hash

    if pr.mode == AppMode.DEMO:
        await _lock(db, pr)
        if pr.status != PR.OPEN:
            raise Conflict("Payment request is not open", code="INVALID_STATE")
        _transition(db, pr, PR.SIMULATED_PAID, "demo", {"note": "DEMO — no blockchain transaction"})
        pr.paid_at = utcnow()
        await db.commit()
        return pr
    if pr.status not in (PR.OPEN, PR.PENDING_VERIFICATION):
        raise Conflict("Payment request is not open", code="INVALID_STATE")
    asset = await db.get(Asset, pr.asset_id)
    assert asset is not None
    submitted = normalize_hash(asset.network.chain, tx_hash)
    examined = pr.pending_tx_hash
    client = gateway.client(pr.network_id)
    await db.commit()  # gives the connection back to the pool while the node answers
    try:
        chain_tx = await client.get_transaction(submitted)
    except ChainError as exc:
        raise ProviderUnavailable("Blockchain node unavailable, please try again") from exc
    # This endpoint is public. A transaction that cannot pay this request changes nothing …
    if chain_tx.state in ("success", "failed") and await _rejection(db, pr, asset, submitted, chain_tx) is not None:
        return pr
    replaces = pr.status == PR.PENDING_VERIFICATION and examined is not None and examined != submitted
    if replaces and examined is not None and chain_tx.state != "success":
        # … and one that the network does not confirm cannot push out one that it knows.
        try:
            current = await client.get_transaction(examined)
        except ChainError as exc:
            raise ProviderUnavailable("Blockchain node unavailable, please try again") from exc
        if current.state in ("pending", "success"):
            raise Conflict("Another payment is already being verified", code="PAYMENT_ALREADY_SUBMITTED")
    # The chain was read without a lock; make sure nobody changed the request in the meantime.
    await _lock(db, pr)
    if pr.status not in (PR.OPEN, PR.PENDING_VERIFICATION):
        raise Conflict("Payment request is not open", code="INVALID_STATE")
    if pr.pending_tx_hash not in (examined, submitted):
        raise Conflict("Another payment is already being verified", code="PAYMENT_ALREADY_SUBMITTED")
    if replaces and pr.pending_tx_hash != submitted:
        db.add(
            PaymentRequestEvent(
                payment_request_id=pr.id,
                from_status=pr.status,
                to_status=pr.status,
                source="payer",
                details={"replaced_tx": pr.pending_tx_hash, "tx_hash": submitted},
            )
        )
        pr.pending_tx_hash = submitted
    else:
        attach_pending_tx(db, pr, submitted, "payer")
    await db.commit()
    return await verify_payment_request(db, gateway, pr)


async def settle_from_transaction(
    db: AsyncSession, gateway: ChainGateway, pr: PaymentRequest, tx_hash: str
) -> PaymentRequest:
    """A linked wallet transaction was confirmed on chain: it takes precedence over any hash someone else submitted."""
    await _lock(db, pr)
    if pr.status not in (PR.OPEN, PR.PENDING_VERIFICATION):
        return pr
    attach_pending_tx(db, pr, tx_hash, "chain_verifier")
    pr.pending_tx_hash = tx_hash
    await db.commit()
    return await verify_payment_request(db, gateway, pr)


async def verify_payment_request(db: AsyncSession, gateway: ChainGateway, pr: PaymentRequest) -> PaymentRequest:
    if pr.status != PR.PENDING_VERIFICATION or not pr.pending_tx_hash:
        return pr
    asset = await db.get(Asset, pr.asset_id)
    assert asset is not None
    tx_hash = pr.pending_tx_hash
    await db.commit()
    try:
        chain_tx = await gateway.client(pr.network_id).get_transaction(tx_hash)
    except ChainError:
        return pr
    await _lock(db, pr)
    if pr.status != PR.PENDING_VERIFICATION or pr.pending_tx_hash != tx_hash:
        return pr  # settled, reopened or replaced while the node was answering
    if chain_tx.state == "pending":
        return pr
    if chain_tx.state == "not_found":
        if utcnow() > pr.expires_at:
            _reopen(db, pr, "not_found")
            await db.commit()
        return pr
    # A wrong or failed transaction reopens the request at once so the payer can try again.
    reason = await _rejection(db, pr, asset, tx_hash, chain_tx)
    if reason is not None:
        _reopen(db, pr, reason, paid=str(_paid_amount(pr, asset, chain_tx)))
        await db.commit()
        return pr
    if chain_tx.confirmations < asset.network.required_confirmations:
        return pr
    _transition(
        db,
        pr,
        PR.PAID,
        "chain_verifier",
        {
            "tx_hash": tx_hash,
            "paid": str(_paid_amount(pr, asset, chain_tx)),
            "confirmations": chain_tx.confirmations,
        },
    )
    pr.paid_tx_hash = tx_hash
    pr.paid_at = utcnow()
    try:
        await db.flush()
    except IntegrityError:
        # Another request was settled with this transaction a moment ago; the database allows only one.
        await db.rollback()
        await _lock(db, pr)
        if pr.status == PR.PENDING_VERIFICATION:
            _reopen(db, pr, "transaction_already_used")
            await db.commit()
        return pr
    await notify(
        db,
        pr.user_id,
        kind="payment_request.paid",
        title="Payment received",
        body=f"{from_base_units(pr.amount, asset.decimals)} {asset.symbol} received and verified.",
        data={"payment_request_id": str(pr.id)},
        mode=pr.mode,
        dedupe_key=f"pr-paid:{pr.id}",
    )
    await db.commit()
    return pr
