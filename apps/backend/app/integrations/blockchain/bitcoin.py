"""Bitcoin through an Esplora-compatible REST API (mempool.space / Blockstream). Read-only.

A Bitcoin Core node can replace this behind the same :class:`ChainClient` interface when self-hosting.
"""

from __future__ import annotations

from typing import Any

import httpx

from app.integrations.blockchain.base import (
    AssetRef,
    ChainError,
    ChainTx,
    Transfer,
    confirmations,
    upstream_errors,
)


def parse_esplora_transaction(tx: dict[str, Any], tip_height: int | None) -> ChainTx:
    transfers = [
        Transfer(to_address=str(out["scriptpubkey_address"]), amount=int(out.get("value", 0)))
        for out in tx.get("vout") or []
        if out.get("scriptpubkey_address")
    ]
    sender = next(
        (
            vin["prevout"]["scriptpubkey_address"]
            for vin in tx.get("vin") or []
            if (vin.get("prevout") or {}).get("scriptpubkey_address")
        ),
        None,
    )
    status = tx.get("status") or {}
    if not status.get("confirmed"):
        return ChainTx(state="pending", from_address=sender, transfers=transfers)
    height = int(status["block_height"])
    return ChainTx(
        state="success",
        block_number=height,
        confirmations=confirmations(tip_height, height),
        from_address=sender,
        transfers=transfers,
        timestamp=int(status["block_time"]) if status.get("block_time") else None,
    )


class EsploraClient:
    def __init__(
        self, base_urls: list[str], timeout: float = 12.0, transport: httpx.AsyncBaseTransport | None = None
    ) -> None:
        if not base_urls:
            raise ValueError("at least one Esplora URL is required")
        self._urls = [u.rstrip("/") for u in base_urls]
        self._http = httpx.AsyncClient(timeout=timeout, transport=transport, headers={"Accept": "application/json"})

    async def _get(self, path: str) -> httpx.Response | None:
        last: Exception | None = None
        for base in self._urls:
            try:
                res = await self._http.get(base + path)
                if res.status_code == 404:
                    return None
                res.raise_for_status()
                return res
            except httpx.HTTPError as exc:
                last = exc
        raise ChainError(f"Esplora {path} failed") from last

    @upstream_errors
    async def get_transaction(self, tx_hash: str) -> ChainTx:
        res = await self._get(f"/tx/{tx_hash}")
        if res is None:
            return ChainTx.not_found()
        tx = res.json()
        tip: int | None = None
        if (tx.get("status") or {}).get("confirmed"):
            tip_res = await self._get("/blocks/tip/height")
            tip = int(tip_res.text) if tip_res is not None else None
        return parse_esplora_transaction(tx, tip)

    @upstream_errors
    async def get_balance(self, address: str, asset: AssetRef) -> int:
        res = await self._get(f"/address/{address}")
        if res is None:
            return 0
        info = res.json()
        chain, mempool = info.get("chain_stats") or {}, info.get("mempool_stats") or {}
        funded = int(chain.get("funded_txo_sum", 0)) + int(mempool.get("funded_txo_sum", 0))
        spent = int(chain.get("spent_txo_sum", 0)) + int(mempool.get("spent_txo_sum", 0))
        return funded - spent

    async def aclose(self) -> None:
        await self._http.aclose()
