"""Allowed status transitions.

Financial records only move forward. ``confirmed`` / ``paid`` can only be reached from the chain verifier; clients can
report a transaction but never declare it successful.
"""

from __future__ import annotations

from app.db.models import PaymentRequestStatus as PRStatus
from app.db.models import TxStatus

TX_TRANSITIONS: dict[str, set[str]] = {
    TxStatus.PENDING: {TxStatus.CONFIRMED, TxStatus.FAILED, TxStatus.DROPPED},
    # A dropped transaction can still appear later (e.g. slow mempool propagation).
    TxStatus.DROPPED: {TxStatus.PENDING, TxStatus.CONFIRMED, TxStatus.FAILED},
    TxStatus.CONFIRMED: set(),
    TxStatus.FAILED: set(),
    TxStatus.SIMULATED: set(),
}

# Sources allowed to produce each terminal success state.
VERIFIED_ONLY = {TxStatus.CONFIRMED}

PR_TRANSITIONS: dict[str, set[str]] = {
    PRStatus.OPEN: {
        PRStatus.PENDING_VERIFICATION,
        PRStatus.PAID,
        PRStatus.EXPIRED,
        PRStatus.CANCELLED,
        PRStatus.SIMULATED_PAID,
    },
    PRStatus.PENDING_VERIFICATION: {PRStatus.PAID, PRStatus.OPEN, PRStatus.EXPIRED},
    PRStatus.PAID: set(),
    PRStatus.EXPIRED: set(),
    PRStatus.CANCELLED: set(),
    PRStatus.SIMULATED_PAID: set(),
}


class InvalidTransitionError(ValueError):
    pass


def check_tx_transition(current: str, new: str, source: str) -> None:
    if new not in TX_TRANSITIONS.get(current, set()):
        raise InvalidTransitionError(f"{current} -> {new}")
    if new in VERIFIED_ONLY and source != "chain_verifier":
        raise InvalidTransitionError(f"{new} requires on-chain verification")


def check_pr_transition(current: str, new: str, source: str) -> None:
    if new not in PR_TRANSITIONS.get(current, set()):
        raise InvalidTransitionError(f"{current} -> {new}")
    if new == PRStatus.PAID and source != "chain_verifier":
        raise InvalidTransitionError("paid requires on-chain verification")
    if new == PRStatus.SIMULATED_PAID and source != "demo":
        raise InvalidTransitionError("simulated_paid is DEMO only")
