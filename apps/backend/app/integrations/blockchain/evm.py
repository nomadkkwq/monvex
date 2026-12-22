"""Ethereum-compatible chains through web3.py (AsyncWeb3).

Only read calls are used: transaction, receipt, block number, native balance and ERC-20 ``balanceOf``. Several RPC
URLs can be configured; they are tried in order and a failure of all of them raises :class:`ChainError`.
"""

from __future__ import annotations

from collections.abc import Awaitable, Callable, Mapping
from typing import Any, Literal, TypeVar

from eth_utils.address import to_checksum_address
from web3 import AsyncHTTPProvider, AsyncWeb3
from web3.exceptions import TransactionNotFound

from app.integrations.blockchain.base import AssetRef, ChainError, ChainTx, Transfer, confirmations

T = TypeVar("T")

# keccak256("Transfer(address,address,uint256)")
ERC20_TRANSFER_TOPIC = "ddf252ad1be2c89b69c2b068fc378daa952ba7f163c4a11628f55a4df523b3ef"
BALANCE_OF_SELECTOR = "70a08231"


def _hex(value: Any) -> str:
    if isinstance(value, (bytes, bytearray)):
        return value.hex()
    text = str(value)
    return text[2:] if text.startswith(("0x", "0X")) else text


def parse_evm_transaction(
    tx: Mapping[str, Any],
    receipt: Mapping[str, Any] | None,
    latest_block: int | None,
    block_timestamp: int | None = None,
) -> ChainTx:
    """Turn ``eth_getTransactionByHash`` + ``eth_getTransactionReceipt`` results into :class:`ChainTx`."""
    sender = to_checksum_address(tx["from"]) if tx.get("from") else None
    transfers: list[Transfer] = []
    value = int(tx.get("value") or 0)
    if tx.get("to") and value > 0:
        transfers.append(Transfer(to_address=to_checksum_address(tx["to"]), amount=value, from_address=sender))
    if receipt is None or receipt.get("blockNumber") is None:
        return ChainTx(state="pending", from_address=sender, transfers=transfers)

    for log in receipt.get("logs") or []:
        topics = [_hex(t).lower().rjust(64, "0") for t in log.get("topics") or []]
        if len(topics) == 3 and topics[0] == ERC20_TRANSFER_TOPIC:
            data = _hex(log.get("data") or "0x0") or "0"
            transfers.append(
                Transfer(
                    to_address=to_checksum_address("0x" + topics[2][-40:]),
                    from_address=to_checksum_address("0x" + topics[1][-40:]),
                    amount=int(data, 16),
                    contract=to_checksum_address(log["address"]),
                )
            )
    block = int(receipt["blockNumber"])
    state: Literal["success", "failed"] = "success" if int(receipt.get("status", 0)) == 1 else "failed"
    return ChainTx(
        state=state,
        block_number=block,
        confirmations=confirmations(latest_block, block),
        from_address=sender,
        transfers=transfers if state == "success" else [],
        timestamp=block_timestamp,
    )


class EvmClient:
    def __init__(self, rpc_urls: list[str], expected_chain_id: int, timeout: float = 12.0) -> None:
        if not rpc_urls:
            raise ValueError("at least one RPC URL is required")
        self._w3 = [AsyncWeb3(AsyncHTTPProvider(url, request_kwargs={"timeout": timeout})) for url in rpc_urls]
        self.expected_chain_id = expected_chain_id
        self._verified: set[int] = set()

    async def _with_rpc(self, fn: Callable[[AsyncWeb3[Any]], Awaitable[T]]) -> T:
        last: Exception | None = None
        for index, w3 in enumerate(self._w3):
            try:
                if index not in self._verified:
                    # Refuse to read from a node that serves another chain (misconfiguration or hijack).
                    chain_id = await w3.eth.chain_id
                    if chain_id != self.expected_chain_id:
                        raise ChainError(f"RPC chain id {chain_id} != expected {self.expected_chain_id}")
                    self._verified.add(index)
                return await fn(w3)
            except TransactionNotFound:
                raise
            except ChainError as exc:
                last = exc
            except Exception as exc:
                last = exc
        raise ChainError("all RPC endpoints failed") from last

    async def get_transaction(self, tx_hash: str) -> ChainTx:
        async def read(w3: AsyncWeb3[Any]) -> ChainTx:
            try:
                tx = await w3.eth.get_transaction(tx_hash)  # type: ignore[arg-type]
            except TransactionNotFound:
                return ChainTx.not_found()
            try:
                receipt: Mapping[str, Any] | None = await w3.eth.get_transaction_receipt(tx_hash)  # type: ignore[arg-type]
            except TransactionNotFound:
                receipt = None
            latest = await w3.eth.block_number
            mined_at: int | None = None
            if receipt and receipt.get("blockNumber") is not None:
                mined_at = int((await w3.eth.get_block(receipt["blockNumber"]))["timestamp"])
            return parse_evm_transaction(dict(tx), dict(receipt) if receipt else None, int(latest), mined_at)

        return await self._with_rpc(read)

    async def get_balance(self, address: str, asset: AssetRef) -> int:
        checksum = to_checksum_address(address)

        async def read(w3: AsyncWeb3[Any]) -> int:
            if asset.kind == "native":
                return int(await w3.eth.get_balance(checksum))
            if not asset.contract:
                raise ChainError(f"asset {asset.id} has no contract on this network")
            data = "0x" + BALANCE_OF_SELECTOR + checksum[2:].lower().rjust(64, "0")
            result = await w3.eth.call({"to": to_checksum_address(asset.contract), "data": data})  # type: ignore[typeddict-item]
            return int(_hex(result) or "0", 16)

        return await self._with_rpc(read)
