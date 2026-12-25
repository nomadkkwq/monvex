"""Chain response parsers, fed with payloads shaped like real node / indexer responses."""

from __future__ import annotations

import httpx

from app.domain.addresses import b58check_decode
from app.integrations.blockchain.base import AssetRef
from app.integrations.blockchain.bitcoin import EsploraClient, parse_esplora_transaction
from app.integrations.blockchain.evm import ERC20_TRANSFER_TOPIC, parse_evm_transaction
from app.integrations.blockchain.tron import TronClient, parse_tron_transaction
from tests.conftest import BTC_ADDR, ETH_ADDR, NILE_USDT, OTHER_ETH, TRON_ADDR

USDC = "0x1c7D4B196Cb0C7B01d743Fbc6116a902379C7238"


def test_evm_native_transfer() -> None:
    tx = {"from": ETH_ADDR.lower(), "to": OTHER_ETH.lower(), "value": 10**18}
    parsed = parse_evm_transaction(tx, {"blockNumber": 100, "status": 1, "logs": []}, latest_block=102)
    assert parsed.state == "success" and parsed.confirmations == 3
    assert parsed.transfers[0].to_address == OTHER_ETH and parsed.transfers[0].amount == 10**18


def test_evm_pending_and_reverted() -> None:
    tx = {"from": ETH_ADDR, "to": OTHER_ETH, "value": 1}
    assert parse_evm_transaction(tx, None, 10).state == "pending"
    reverted = parse_evm_transaction(tx, {"blockNumber": 5, "status": 0, "logs": []}, 10)
    assert reverted.state == "failed" and reverted.transfers == []


def test_evm_erc20_log() -> None:
    topics = [
        "0x" + ERC20_TRANSFER_TOPIC,
        "0x" + ETH_ADDR[2:].lower().rjust(64, "0"),
        "0x" + OTHER_ETH[2:].lower().rjust(64, "0"),
    ]
    receipt = {
        "blockNumber": 50,
        "status": 1,
        "logs": [{"address": USDC.lower(), "topics": topics, "data": "0x" + hex(2_500_000)[2:].rjust(64, "0")}],
    }
    parsed = parse_evm_transaction({"from": ETH_ADDR, "to": USDC, "value": 0}, receipt, 50)
    assert len(parsed.transfers) == 1
    transfer = parsed.transfers[0]
    assert (transfer.contract, transfer.to_address, transfer.amount) == (USDC, OTHER_ETH, 2_500_000)


def _tron_hex(address: str) -> str:
    return b58check_decode(address).hex()


def test_tron_trx_and_trc20() -> None:
    trx = {
        "txID": "aa",
        "ret": [{"contractRet": "SUCCESS"}],
        "raw_data": {
            "contract": [
                {
                    "type": "TransferContract",
                    "parameter": {"value": {"owner_address": TRON_ADDR, "to_address": NILE_USDT, "amount": 1_500_000}},
                }
            ]
        },
    }
    parsed = parse_tron_transaction(trx, {"blockNumber": 10}, 30)
    assert parsed.state == "success" and parsed.confirmations == 21
    assert parsed.transfers[0].to_address == NILE_USDT and parsed.transfers[0].contract is None

    data = "a9059cbb" + _tron_hex(TRON_ADDR)[2:].rjust(64, "0") + hex(25_000_000)[2:].rjust(64, "0")
    trc20 = {
        "txID": "bb",
        "ret": [{"contractRet": "SUCCESS"}],
        "raw_data": {
            "contract": [
                {
                    "type": "TriggerSmartContract",
                    "parameter": {
                        "value": {
                            "owner_address": _tron_hex(TRON_ADDR),
                            "contract_address": _tron_hex(NILE_USDT),
                            "data": data,
                        }
                    },
                }
            ]
        },
    }
    parsed = parse_tron_transaction(trc20, {"blockNumber": 10, "receipt": {"result": "SUCCESS"}}, 10)
    transfer = parsed.transfers[0]
    assert (transfer.contract, transfer.to_address, transfer.amount) == (NILE_USDT, TRON_ADDR, 25_000_000)
    failed = parse_tron_transaction(trc20, {"blockNumber": 10, "receipt": {"result": "OUT_OF_ENERGY"}}, 10)
    assert failed.state == "failed"
    assert parse_tron_transaction({}, {}, None).state == "not_found"
    assert parse_tron_transaction(trx, {}, None).state == "pending"


def test_esplora() -> None:
    tx = {
        "status": {"confirmed": True, "block_height": 100},
        "vin": [{"prevout": {"scriptpubkey_address": "tb1qsender"}}],
        "vout": [{"scriptpubkey_address": BTC_ADDR, "value": 5000}, {"value": 0}],
    }
    parsed = parse_esplora_transaction(tx, 101)
    assert parsed.confirmations == 2 and parsed.transfers[0].amount == 5000 and parsed.from_address == "tb1qsender"
    assert parse_esplora_transaction({**tx, "status": {"confirmed": False}}, None).state == "pending"


async def test_tron_client_over_http() -> None:
    calls: list[str] = []

    def handler(request: httpx.Request) -> httpx.Response:
        calls.append(request.url.path)
        assert request.headers["TRON-PRO-API-KEY"] == "k"
        if request.url.path == "/wallet/getaccount":
            return httpx.Response(200, json={"address": TRON_ADDR, "balance": 7})
        if request.url.path == "/wallet/triggerconstantcontract":
            return httpx.Response(
                200, json={"result": {"result": True}, "constant_result": [hex(99)[2:].rjust(64, "0")]}
            )
        return httpx.Response(500)

    client = TronClient("https://nile.example", api_key="k", transport=httpx.MockTransport(handler))
    assert await client.get_balance(TRON_ADDR, AssetRef("trx-nile", "native", 6)) == 7
    assert await client.get_balance(TRON_ADDR, AssetRef("usdt-nile", "trc20", 6, NILE_USDT)) == 99
    await client.aclose()


async def test_esplora_failover_and_404() -> None:
    def handler(request: httpx.Request) -> httpx.Response:
        if request.url.host == "down.example":
            return httpx.Response(503)
        if request.url.path.endswith("/tx/" + "00" * 32):
            return httpx.Response(404)
        return httpx.Response(
            200,
            json={
                "chain_stats": {"funded_txo_sum": 10, "spent_txo_sum": 3},
                "mempool_stats": {"funded_txo_sum": 1, "spent_txo_sum": 0},
            },
        )

    client = EsploraClient(
        ["https://down.example/api", "https://up.example/api"], transport=httpx.MockTransport(handler)
    )
    assert await client.get_balance(BTC_ADDR, AssetRef("btc-testnet", "native", 8)) == 8
    assert (await client.get_transaction("00" * 32)).state == "not_found"
    await client.aclose()
