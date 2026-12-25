"""TRON through the TronGrid HTTP API (read-only).

Evaluation note: TronPy was considered; we only need four read endpoints, so a thin ``httpx`` client avoids a second
blocking HTTP stack. The API key stays on the server (``MONVEX_TRONGRID_API_KEY``).
"""

from __future__ import annotations

from typing import Any

import httpx

from app.domain.addresses import b58check_decode, tron_address_from_evm_bytes
from app.integrations.blockchain.base import (
    AssetRef,
    ChainError,
    ChainTx,
    Transfer,
    confirmations,
    upstream_errors,
)

TRC20_TRANSFER_SELECTOR = "a9059cbb"


def _tron_from_hex(value: str) -> str:
    """Accepts ``41…`` hex (21 bytes) or an already base58 address."""
    if value.startswith("T"):
        return value
    raw = bytes.fromhex(value)
    if len(raw) == 21 and raw[0] == 0x41:
        return tron_address_from_evm_bytes(raw[1:])
    if len(raw) == 20:
        return tron_address_from_evm_bytes(raw)
    raise ValueError("not a TRON address")


def parse_tron_transaction(tx: dict[str, Any], info: dict[str, Any], latest_block: int | None) -> ChainTx:
    if not tx or not tx.get("txID"):
        return ChainTx.not_found()
    contracts = (tx.get("raw_data") or {}).get("contract") or []
    transfers: list[Transfer] = []
    sender: str | None = None
    if len(contracts) == 1:
        contract = contracts[0]
        value = (contract.get("parameter") or {}).get("value") or {}
        sender = _tron_from_hex(value["owner_address"]) if value.get("owner_address") else None
        if contract.get("type") == "TransferContract" and value.get("to_address"):
            transfers.append(
                Transfer(
                    to_address=_tron_from_hex(value["to_address"]),
                    amount=int(value.get("amount", 0)),
                    from_address=sender,
                )
            )
        elif contract.get("type") == "TriggerSmartContract":
            data = str(value.get("data") or "")
            if data.startswith(TRC20_TRANSFER_SELECTOR) and len(data) >= 8 + 128 and value.get("contract_address"):
                to_hex = data[8 : 8 + 64][-40:]
                transfers.append(
                    Transfer(
                        to_address=tron_address_from_evm_bytes(bytes.fromhex(to_hex)),
                        amount=int(data[8 + 64 : 8 + 128], 16),
                        contract=_tron_from_hex(value["contract_address"]),
                        from_address=sender,
                    )
                )

    block = info.get("blockNumber")
    if not info or block is None:
        return ChainTx(state="pending", from_address=sender, transfers=transfers)
    ret = ((tx.get("ret") or [{}])[0] or {}).get("contractRet", "SUCCESS")
    receipt_result = (info.get("receipt") or {}).get("result")
    failed = info.get("result") == "FAILED" or ret != "SUCCESS" or (receipt_result not in (None, "SUCCESS"))
    return ChainTx(
        state="failed" if failed else "success",
        block_number=int(block),
        confirmations=confirmations(latest_block, int(block)),
        from_address=sender,
        transfers=[] if failed else transfers,
        timestamp=int(info["blockTimeStamp"]) // 1000 if info.get("blockTimeStamp") else None,
    )


class TronClient:
    def __init__(
        self,
        api_url: str,
        api_key: str | None = None,
        timeout: float = 12.0,
        transport: httpx.AsyncBaseTransport | None = None,
    ) -> None:
        headers = {"Accept": "application/json"}
        if api_key:
            headers["TRON-PRO-API-KEY"] = api_key
        self._http = httpx.AsyncClient(base_url=api_url, headers=headers, timeout=timeout, transport=transport)

    async def _post(self, path: str, body: dict[str, Any]) -> dict[str, Any]:
        try:
            res = await self._http.post(path, json=body)
            res.raise_for_status()
            data = res.json()
        except (httpx.HTTPError, ValueError) as exc:
            raise ChainError(f"TronGrid {path} failed") from exc
        if not isinstance(data, dict):
            raise ChainError(f"TronGrid {path} returned unexpected payload")
        return data

    @upstream_errors
    async def get_transaction(self, tx_hash: str) -> ChainTx:
        tx = await self._post("/wallet/gettransactionbyid", {"value": tx_hash, "visible": True})
        if not tx.get("txID"):
            return ChainTx.not_found()
        info = await self._post("/wallet/gettransactioninfobyid", {"value": tx_hash})
        latest = None
        if info.get("blockNumber") is not None:
            block = await self._post("/wallet/getnowblock", {})
            latest = int(((block.get("block_header") or {}).get("raw_data") or {}).get("number", 0)) or None
        return parse_tron_transaction(tx, info, latest)

    @upstream_errors
    async def get_balance(self, address: str, asset: AssetRef) -> int:
        if asset.kind == "native":
            account = await self._post("/wallet/getaccount", {"address": address, "visible": True})
            return int(account.get("balance", 0))
        if not asset.contract:
            raise ChainError(f"asset {asset.id} has no contract")
        param = b58check_decode(address)[1:].hex().rjust(64, "0")
        res = await self._post(
            "/wallet/triggerconstantcontract",
            {
                "owner_address": address,
                "contract_address": asset.contract,
                "function_selector": "balanceOf(address)",
                "parameter": param,
                "visible": True,
            },
        )
        results = res.get("constant_result") or []
        if not (res.get("result") or {}).get("result") or not results:
            raise ChainError("balanceOf call failed")
        return int(results[0] or "0", 16)

    async def aclose(self) -> None:
        await self._http.aclose()
