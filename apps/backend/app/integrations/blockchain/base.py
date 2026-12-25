"""Read-only chain access used to *verify* what clients report.

The server never signs and never holds keys. Each client returns facts read from the chain in a chain-neutral shape
(:class:`ChainTx`); the transaction and payment-request services decide what those facts mean.
"""

from __future__ import annotations

import functools
from collections.abc import Awaitable, Callable, Coroutine
from dataclasses import dataclass, field
from typing import Any, Literal, Protocol

ChainTxState = Literal["not_found", "pending", "success", "failed"]


@dataclass(frozen=True, slots=True)
class AssetRef:
    id: str
    kind: str  # native | erc20 | trc20
    decimals: int
    contract: str | None = None


@dataclass(frozen=True, slots=True)
class Transfer:
    """A value movement inside a transaction. ``contract`` is ``None`` for the native coin."""

    to_address: str
    amount: int
    contract: str | None = None
    from_address: str | None = None


@dataclass(frozen=True, slots=True)
class ChainTx:
    state: ChainTxState
    block_number: int | None = None
    confirmations: int = 0
    from_address: str | None = None
    transfers: list[Transfer] = field(default_factory=list)
    timestamp: int | None = None  # block time, unix seconds; None while not in a block

    @staticmethod
    def not_found() -> ChainTx:
        return ChainTx(state="not_found")


class ChainError(Exception):
    """Upstream node / indexer failure. Never interpreted as "transaction failed"."""


def upstream_errors[**P, T](fn: Callable[P, Awaitable[T]]) -> Callable[P, Coroutine[Any, Any, T]]:
    """A node that answers with an HTML page or a changed format is a node failure, not a bug in the request."""

    @functools.wraps(fn)
    async def wrapper(*args: P.args, **kwargs: P.kwargs) -> T:
        try:
            return await fn(*args, **kwargs)
        except (ValueError, KeyError, TypeError, AttributeError, IndexError) as exc:
            raise ChainError("unexpected answer from the node") from exc

    return wrapper


class ChainClient(Protocol):
    async def get_transaction(self, tx_hash: str) -> ChainTx: ...

    async def get_balance(self, address: str, asset: AssetRef) -> int: ...


def confirmations(latest_block: int | None, tx_block: int | None) -> int:
    if latest_block is None or tx_block is None:
        return 0
    return max(0, latest_block - tx_block + 1)
