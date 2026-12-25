"""Transaction records and their on-chain verification.

Rules enforced here (and by database CHECK constraints):
* A client can *report* a transaction; it is stored as ``pending`` (or ``simulated`` in DEMO).
* Only :func:`verify_transaction` — which reads the chain — can move it to ``confirmed``, and only when the
  transaction succeeded, carries the recorded sender, recipient, asset and amount, and has the network's required
  confirmations. Any mismatch marks it ``failed`` with ``details_mismatch`` instead of trusting the client.
* Every change is written to ``transaction_events`` with its source.
"""

from __future__ import annotations

import logging
import re
import uuid
from datetime import timedelta
from typing import Any

from sqlalchemy import select
from sqlalchemy.exc import IntegrityError
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.config import AppMode
from app.core.errors import Conflict, NotFound, ValidationFailed
from app.db.models import Asset, PaymentRequest, TransactionEvent, TransactionRecord, TxStatus
from app.db.types import utcnow
from app.domain.addresses import check_address, same_address
from app.domain.amounts import from_base_units
from app.domain.status import check_tx_transition
from app.integrations.blockchain.base import ChainError, ChainTx
from app.integrations.blockchain.gateway import ChainGateway
from app.modules.assets.router import load_asset
from app.modules.notifications.service import notify
from app.modules.transactions.schemas import TransactionCreate, TransactionEventOut, TransactionOut

log = logging.getLogger("monvex.transactions")

DROP_AFTER = timedelta(hours=2)
_HASH_FORMATS = {
    "eth": re.compile(r"^0x[0-9a-fA-F]{64}$"),
    "tron": re.compile(r"^[0-9a-fA-F]{64}$"),
    "btc": re.compile(r"^[0-9a-fA-F]{64}$"),
}


def normalize_hash(chain: str, tx_hash: str) -> str:
    value = tx_hash.strip()
    if not _HASH_FORMATS[chain].match(value):
        raise ValidationFailed("Transaction hash has the wrong format for this network", code="INVALID_TX_HASH")
    return value.lower()


def to_out(tx: TransactionRecord, asset: Asset, events: list[TransactionEvent] | None = None) -> TransactionOut:
    explorer = None if tx.mode == AppMode.DEMO else asset.network.explorer_tx_url.format(hash=tx.tx_hash)
    return TransactionOut(
        id=tx.id,
        mode=tx.mode,
        network_id=tx.network_id,
        asset_id=tx.asset_id,
        symbol=asset.symbol,
        decimals=asset.decimals,
        direction=tx.direction,
        from_address=tx.from_address,
        to_address=tx.to_address,
        amount=str(tx.amount),
        amount_display=from_base_units(tx.amount, asset.decimals),
        fee=str(tx.fee) if tx.fee is not None else None,
        fee_asset_id=tx.fee_asset_id,
        tx_hash=tx.tx_hash,
        status=tx.status,
        status_reason=tx.status_reason,
        simulated=tx.status == TxStatus.SIMULATED,
        confirmations=tx.confirmations,
        required_confirmations=asset.network.required_confirmations,
        block_number=tx.block_number,
        explorer_url=explorer,
        note=tx.note,
        created_at=tx.created_at,
        updated_at=tx.updated_at,
        confirmed_at=tx.confirmed_at,
        events=[TransactionEventOut.model_validate(e) for e in events] if events is not None else None,
    )


def _transition(
    db: AsyncSession,
    tx: TransactionRecord,
    new: str,
    source: str,
    reason: str | None = None,
    details: dict[str, Any] | None = None,
) -> None:
    check_tx_transition(tx.status, new, source)
    db.add(
        TransactionEvent(
            transaction_id=tx.id,
            from_status=tx.status,
            to_status=new,
            source=source,
            details={**(details or {}), **({"reason": reason} if reason else {})} or None,
        )
    )
    tx.status = new
    tx.status_reason = reason


async def create_transaction(
    db: AsyncSession, user_id: uuid.UUID, mode: AppMode, body: TransactionCreate
) -> TransactionOut:
    asset = await load_asset(db, body.asset_id, mode)
    network = asset.network
    mainnet = network.tier == "mainnet"
    sender = check_address(network.chain, body.from_address, mainnet=mainnet)
    recipient = check_address(network.chain, body.to_address, mainnet=mainnet)
    if not sender.ok or not recipient.ok or sender.address is None or recipient.address is None:
        raise ValidationFailed(
            "Address is not valid for this network",
            code="INVALID_ADDRESS",
            details={"from": sender.error, "to": recipient.error},
        )
    if mode is AppMode.DEMO:
        tx_hash = body.tx_hash.strip().lower()
        if not re.fullmatch(r"(0x)?[0-9a-f]{16,64}", tx_hash):
            raise ValidationFailed("Invalid demo transaction id", code="INVALID_TX_HASH")
        status = TxStatus.SIMULATED
    else:
        tx_hash = normalize_hash(network.chain, body.tx_hash)
        status = TxStatus.PENDING

    payment_request: PaymentRequest | None = None
    if body.payment_request_id:
        payment_request = await db.scalar(
            select(PaymentRequest).where(PaymentRequest.public_id == body.payment_request_id).with_for_update()
        )
        if payment_request is None or payment_request.mode != mode or payment_request.asset_id != asset.id:
            raise ValidationFailed("Payment request does not match this transaction", code="PAYMENT_REQUEST_MISMATCH")

    tx = TransactionRecord(
        user_id=user_id,
        mode=mode.value,
        network_id=network.id,
        asset_id=asset.id,
        direction=body.direction,
        from_address=sender.address,
        to_address=recipient.address,
        amount=int(body.amount),
        fee=int(body.fee) if body.fee is not None else None,
        fee_asset_id=(await _native_asset_id(db, network.id)) if body.fee is not None else None,
        tx_hash=tx_hash,
        status=status,
        note=body.note,
        payment_request_id=payment_request.id if payment_request else None,
    )
    db.add(tx)
    try:
        await db.flush()
    except IntegrityError as exc:
        await db.rollback()
        raise Conflict("This transaction is already recorded", code="TX_ALREADY_RECORDED") from exc
    db.add(
        TransactionEvent(
            transaction_id=tx.id,
            from_status=None,
            to_status=status,
            source="demo" if status == TxStatus.SIMULATED else "client",
        )
    )
    if payment_request is not None and status == TxStatus.PENDING:
        from app.modules.payment_requests.service import attach_pending_tx

        attach_pending_tx(db, payment_request, tx_hash, source="client")
    await db.commit()
    return to_out(tx, asset)


async def _native_asset_id(db: AsyncSession, network_id: str) -> str | None:
    return await db.scalar(select(Asset.id).where(Asset.network_id == network_id, Asset.kind == "native"))


def _matches(chain: str, tx: TransactionRecord, asset: Asset, chain_tx: ChainTx) -> bool:
    if chain != "btc" and chain_tx.from_address and not same_address(chain, chain_tx.from_address, tx.from_address):
        return False
    contract = asset.contract_address if asset.kind != "native" else None
    for transfer in chain_tx.transfers:
        same_contract = (transfer.contract is None and contract is None) or (
            transfer.contract is not None and contract is not None and same_address(chain, transfer.contract, contract)
        )
        if same_contract and same_address(chain, transfer.to_address, tx.to_address) and transfer.amount == tx.amount:
            return True
    return False


async def verify_transaction(db: AsyncSession, gateway: ChainGateway, tx: TransactionRecord) -> TransactionRecord:
    """Read the chain and advance the record. Commits. Upstream errors leave the record unchanged."""
    if tx.status in (TxStatus.SIMULATED, TxStatus.CONFIRMED, TxStatus.FAILED):
        return tx
    asset = await db.get(Asset, tx.asset_id)
    assert asset is not None
    await db.commit()  # gives the connection back to the pool while the node answers
    try:
        chain_tx: ChainTx | None = await gateway.client(tx.network_id).get_transaction(tx.tx_hash)
    except ChainError:
        log.warning("chain lookup failed", extra={"transaction_id": str(tx.id), "network": tx.network_id})
        chain_tx = None
    # Read again under a lock: the poller and "check now" may have asked the node at the same time.
    await db.refresh(tx, with_for_update=True)
    now = utcnow()
    tx.last_checked_at = now
    tx.check_attempts += 1
    if chain_tx is None or tx.status not in (TxStatus.PENDING, TxStatus.DROPPED):
        await db.commit()
        return tx

    source = "chain_verifier"
    if chain_tx.state == "not_found":
        if tx.status == TxStatus.PENDING and now - tx.created_at > DROP_AFTER:
            _transition(db, tx, TxStatus.DROPPED, source, "not_found_on_chain")
    elif chain_tx.state == "failed":
        tx.block_number = chain_tx.block_number
        _transition(db, tx, TxStatus.FAILED, source, "reverted_on_chain", {"block": chain_tx.block_number})
        await notify(
            db,
            tx.user_id,
            kind="transaction.failed",
            title="Transaction failed",
            body=f"Your {asset.symbol} transaction failed on {asset.network.name}.",
            data={"transaction_id": str(tx.id)},
            mode=tx.mode,
            dedupe_key=f"tx-failed:{tx.id}",
        )
    elif chain_tx.state == "success":
        tx.block_number = chain_tx.block_number
        tx.confirmations = chain_tx.confirmations
        if not _matches(asset.network.chain, tx, asset, chain_tx):
            _transition(
                db,
                tx,
                TxStatus.FAILED,
                source,
                "details_mismatch",
                {"note": "on-chain sender/recipient/asset/amount differ from the reported values"},
            )
        elif chain_tx.confirmations >= asset.network.required_confirmations:
            _transition(
                db,
                tx,
                TxStatus.CONFIRMED,
                source,
                None,
                {"block": chain_tx.block_number, "confirmations": chain_tx.confirmations},
            )
            tx.confirmed_at = now
            await notify(
                db,
                tx.user_id,
                kind="transaction.confirmed",
                title="Transaction confirmed",
                body=f"{from_base_units(tx.amount, asset.decimals)} {asset.symbol} confirmed on {asset.network.name}.",
                data={"transaction_id": str(tx.id)},
                mode=tx.mode,
                dedupe_key=f"tx-confirmed:{tx.id}",
            )
        elif tx.status == TxStatus.DROPPED:
            # Reappeared on-chain; back to pending until it has enough confirmations.
            _transition(db, tx, TxStatus.PENDING, source, "reappeared_on_chain")
    else:  # pending in mempool
        tx.confirmations = 0
        if tx.status == TxStatus.DROPPED:
            _transition(db, tx, TxStatus.PENDING, source, "reappeared_in_mempool")
    await db.commit()

    if tx.status == TxStatus.CONFIRMED and tx.payment_request_id:
        from app.modules.payment_requests.service import settle_from_transaction

        pr = await db.get(PaymentRequest, tx.payment_request_id)
        if pr is not None:
            await settle_from_transaction(db, gateway, pr, tx.tx_hash)
    return tx


async def get_owned(db: AsyncSession, user_id: uuid.UUID, tx_id: uuid.UUID, mode: AppMode) -> TransactionRecord:
    tx = await db.scalar(
        select(TransactionRecord).where(
            TransactionRecord.id == tx_id, TransactionRecord.user_id == user_id, TransactionRecord.mode == mode.value
        )
    )
    if tx is None:
        raise NotFound("Transaction not found")
    return tx
