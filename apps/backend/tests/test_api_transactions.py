from __future__ import annotations

import uuid
from typing import Any

import httpx
import pytest
from sqlalchemy import update
from sqlalchemy.exc import IntegrityError

from app.db.models import TransactionRecord
from app.db.session import session_factory
from app.integrations.blockchain.base import ChainTx, Transfer
from tests.conftest import ETH_ADDR, NILE_USDT, OTHER_ETH, TRON_ADDR, FakeChain, idem, register

ETH_HASH = "0x" + "ab" * 32
TRON_HASH = "cd" * 32
TRON_TO = "TXYZopYRdj2D9XRtbG411XZZ3kM5VkAeBf"


def eth_body(**over: Any) -> dict[str, Any]:
    return {
        "asset_id": "eth-sepolia",
        "from_address": ETH_ADDR,
        "to_address": OTHER_ETH,
        "amount": "1500000000000000000",
        "fee": "21000000000000",
        "tx_hash": ETH_HASH,
        **over,
    }


async def _report(
    client: httpx.AsyncClient,
    headers: dict[str, str],
    body: dict[str, Any],
    key: str | None = None,
    mode: str | None = None,
) -> httpx.Response:
    return await client.post("/transactions", headers=idem(headers, key, mode), json=body)


async def test_report_is_pending_and_idempotent(client: httpx.AsyncClient) -> None:
    user = await register(client)
    first = await _report(client, user["headers"], eth_body(), key="key-0001-abcdef")
    assert first.status_code == 201
    tx = first.json()
    assert tx["status"] == "pending" and not tx["simulated"] and tx["amount_display"] == "1.5"
    assert tx["explorer_url"] == f"https://sepolia.etherscan.io/tx/{ETH_HASH}"
    replay = await _report(client, user["headers"], eth_body(), key="key-0001-abcdef")
    assert replay.status_code == 201 and replay.json()["id"] == tx["id"]
    assert replay.headers["idempotent-replayed"] == "true"
    reused = await _report(client, user["headers"], eth_body(amount="1"), key="key-0001-abcdef")
    assert reused.status_code == 409 and reused.json()["error"]["code"] == "IDEMPOTENCY_KEY_REUSED"
    listed = (await client.get("/transactions", headers=user["headers"])).json()
    assert len(listed["items"]) == 1


async def test_idempotency_key_required(client: httpx.AsyncClient) -> None:
    user = await register(client)
    res = await client.post("/transactions", headers=user["headers"], json=eth_body())
    assert res.status_code == 422 and res.json()["error"]["code"] == "IDEMPOTENCY_KEY_REQUIRED"


async def test_status_cannot_be_set_by_client(client: httpx.AsyncClient) -> None:
    user = await register(client)
    res = await _report(client, user["headers"], eth_body(status="confirmed"))
    assert res.status_code == 422


async def test_rejects_wrong_network_address_and_hash(client: httpx.AsyncClient) -> None:
    user = await register(client)
    assert (await _report(client, user["headers"], eth_body(to_address=TRON_ADDR))).status_code == 422
    bad_hash = await _report(client, user["headers"], eth_body(tx_hash="0x1234567890"))
    assert bad_hash.json()["error"]["code"] == "INVALID_TX_HASH"
    demo_asset = await _report(client, user["headers"], eth_body(asset_id="usdt-sepolia"))
    assert demo_asset.json()["error"]["code"] == "ASSET_NOT_AVAILABLE_IN_MODE"


async def test_demo_transactions_are_simulated(client: httpx.AsyncClient, chain: FakeChain) -> None:
    user = await register(client)
    res = await _report(
        client, user["headers"], eth_body(asset_id="usdt-sepolia", tx_hash="0x" + "11" * 32), mode="DEMO"
    )
    tx = res.json()
    assert res.status_code == 201 and tx["status"] == "simulated" and tx["simulated"] and tx["explorer_url"] is None
    verified = await client.post(f"/transactions/{tx['id']}/verify", headers={**user["headers"], "X-App-Mode": "DEMO"})
    assert verified.json()["status"] == "simulated"
    # Modes never mix.
    assert (await client.get("/transactions", headers=user["headers"])).json()["items"] == []


async def test_database_refuses_confirmed_demo_records(client: httpx.AsyncClient) -> None:
    user = await register(client)
    tx = (await _report(client, user["headers"], eth_body(tx_hash="0x" + "22" * 32), mode="DEMO")).json()
    async with session_factory()() as db:
        with pytest.raises(IntegrityError):
            await db.execute(
                update(TransactionRecord).where(TransactionRecord.id == uuid.UUID(tx["id"])).values(status="confirmed")
            )
            await db.commit()


async def test_verification_confirms_matching_transaction(client: httpx.AsyncClient, chain: FakeChain) -> None:
    user = await register(client)
    tx = (await _report(client, user["headers"], eth_body())).json()
    chain.txs[ETH_HASH] = ChainTx(
        state="success",
        block_number=100,
        confirmations=1,
        from_address=ETH_ADDR,
        transfers=[Transfer(OTHER_ETH, 1_500_000_000_000_000_000)],
    )
    res = (await client.post(f"/transactions/{tx['id']}/verify", headers=user["headers"])).json()
    assert res["status"] == "pending" and res["confirmations"] == 1  # Sepolia needs 3
    chain.txs[ETH_HASH] = ChainTx(
        state="success",
        block_number=100,
        confirmations=3,
        from_address=ETH_ADDR,
        transfers=[Transfer(OTHER_ETH, 1_500_000_000_000_000_000)],
    )
    res = (await client.post(f"/transactions/{tx['id']}/verify", headers=user["headers"])).json()
    assert res["status"] == "confirmed" and res["confirmed_at"]
    detail = (await client.get(f"/transactions/{tx['id']}", headers=user["headers"])).json()
    assert [e["to_status"] for e in detail["events"]] == ["pending", "confirmed"]
    assert detail["events"][1]["source"] == "chain_verifier"
    notes = (await client.get("/notifications", headers=user["headers"])).json()["items"]
    assert notes[0]["kind"] == "transaction.confirmed"


async def test_mismatching_chain_data_is_never_confirmed(client: httpx.AsyncClient, chain: FakeChain) -> None:
    user = await register(client)
    tx = (await _report(client, user["headers"], eth_body())).json()
    chain.txs[ETH_HASH] = ChainTx(
        state="success", block_number=5, confirmations=50, from_address=ETH_ADDR, transfers=[Transfer(OTHER_ETH, 1)]
    )  # client claimed 1.5 ETH
    res = (await client.post(f"/transactions/{tx['id']}/verify", headers=user["headers"])).json()
    assert res["status"] == "failed" and res["status_reason"] == "details_mismatch"


async def test_reverted_and_provider_outage(client: httpx.AsyncClient, chain: FakeChain) -> None:
    user = await register(client)
    tx = (await _report(client, user["headers"], eth_body())).json()
    chain.fail = True
    res = (await client.post(f"/transactions/{tx['id']}/verify", headers=user["headers"])).json()
    assert res["status"] == "pending"  # an outage is never interpreted as failure
    chain.fail = False
    chain.txs[ETH_HASH] = ChainTx(state="failed", block_number=7, confirmations=10)
    res = (await client.post(f"/transactions/{tx['id']}/verify", headers=user["headers"])).json()
    assert res["status"] == "failed" and res["status_reason"] == "reverted_on_chain"


async def test_trc20_verification(client: httpx.AsyncClient, chain: FakeChain) -> None:
    user = await register(client)
    body = {
        "asset_id": "usdt-nile",
        "from_address": TRON_ADDR,
        "to_address": TRON_TO,
        "amount": "25000000",
        "tx_hash": TRON_HASH,
    }
    tx = (await _report(client, user["headers"], body)).json()
    chain.txs[TRON_HASH] = ChainTx(
        state="success",
        block_number=1,
        confirmations=19,
        from_address=TRON_ADDR,
        transfers=[Transfer(TRON_TO, 25_000_000, contract=NILE_USDT)],
    )
    res = (await client.post(f"/transactions/{tx['id']}/verify", headers=user["headers"])).json()
    assert res["status"] == "confirmed"


async def test_trx_transfer_does_not_satisfy_usdt_record(client: httpx.AsyncClient, chain: FakeChain) -> None:
    user = await register(client)
    body = {
        "asset_id": "usdt-nile",
        "from_address": TRON_ADDR,
        "to_address": TRON_TO,
        "amount": "25000000",
        "tx_hash": TRON_HASH,
    }
    tx = (await _report(client, user["headers"], body)).json()
    chain.txs[TRON_HASH] = ChainTx(
        state="success",
        block_number=1,
        confirmations=30,
        from_address=TRON_ADDR,
        transfers=[Transfer(TRON_TO, 25_000_000)],
    )  # native TRX, not USDT
    res = (await client.post(f"/transactions/{tx['id']}/verify", headers=user["headers"])).json()
    assert res["status"] == "failed"


async def test_other_users_cannot_see_transactions(client: httpx.AsyncClient) -> None:
    alice, bob = await register(client), await register(client)
    tx = (await _report(client, alice["headers"], eth_body())).json()
    assert (await client.get(f"/transactions/{tx['id']}", headers=bob["headers"])).status_code == 404


async def test_poller_processes_pending(client: httpx.AsyncClient, chain: FakeChain) -> None:
    from datetime import timedelta

    from app.integrations.blockchain.gateway import get_gateway
    from app.workers.tx_poller import run_once

    user = await register(client)
    await _report(client, user["headers"], eth_body())
    chain.txs[ETH_HASH] = ChainTx(
        state="success",
        block_number=1,
        confirmations=12,
        from_address=ETH_ADDR,
        transfers=[Transfer(OTHER_ETH, 1_500_000_000_000_000_000)],
    )
    counts = await run_once(get_gateway(), min_age=timedelta(seconds=0))
    assert counts["transactions"] == 1
    items = (await client.get("/transactions", headers=user["headers"])).json()["items"]
    assert items[0]["status"] == "confirmed"


async def test_pagination(client: httpx.AsyncClient) -> None:
    user = await register(client)
    for i in range(5):
        await _report(client, user["headers"], eth_body(tx_hash="0x" + f"{i:02d}" * 32))
    page1 = (await client.get("/transactions?limit=2", headers=user["headers"])).json()
    page2 = (await client.get(f"/transactions?limit=2&cursor={page1['next_cursor']}", headers=user["headers"])).json()
    page3 = (await client.get(f"/transactions?limit=2&cursor={page2['next_cursor']}", headers=user["headers"])).json()
    ids = [t["id"] for t in page1["items"] + page2["items"] + page3["items"]]
    assert len(ids) == len(set(ids)) == 5 and page3["next_cursor"] is None
