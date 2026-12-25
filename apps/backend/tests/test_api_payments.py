from __future__ import annotations

from datetime import timedelta

import httpx
from sqlalchemy import update

from app.db.models import PaymentRequest
from app.db.session import session_factory
from app.db.types import utcnow
from app.integrations.blockchain.base import ChainTx, Transfer
from tests.conftest import NILE_USDT, TRON_ADDR, FakeChain, idem, register

PAY_HASH = "ef" * 32


async def _create(
    client: httpx.AsyncClient, headers: dict[str, str], mode: str | None = None, **over: object
) -> dict[str, object]:
    body = {"asset_id": "usdt-nile", "receive_address": TRON_ADDR, "amount": "25", "memo": "Order 42", **over}
    res = await client.post("/payment-requests", headers=idem(headers, mode=mode), json=body)
    assert res.status_code == 201, res.text
    data: dict[str, object] = res.json()
    return data


async def test_create_and_public_view(client: httpx.AsyncClient) -> None:
    user = await register(client)
    pr = await _create(client, user["headers"])
    assert pr["status"] == "open" and pr["amount"] == "25000000"
    assert pr["payment_link"] == f"monvex:pay?asset=usdt-nile&to={TRON_ADDR}&amount=25&ref={pr['public_id']}"
    public = (await client.get(f"/public/payment-requests/{pr['public_id']}")).json()
    assert public["amount_display"] == "25" and public["network_name"] == "TRON Nile"
    assert "user_id" not in public and "id" not in public


async def test_payment_verified_on_chain(client: httpx.AsyncClient, chain: FakeChain) -> None:
    user = await register(client)
    pr = await _create(client, user["headers"])
    chain.txs[PAY_HASH] = ChainTx(
        state="success",
        block_number=9,
        confirmations=2,
        transfers=[Transfer(TRON_ADDR, 25_000_000, contract=NILE_USDT)],
    )
    res = (await client.post(f"/public/payment-requests/{pr['public_id']}/payments", json={"tx_hash": PAY_HASH})).json()
    assert res["status"] == "pending_verification"  # Nile needs 19 confirmations
    chain.txs[PAY_HASH] = ChainTx(
        state="success",
        block_number=9,
        confirmations=19,
        transfers=[Transfer(TRON_ADDR, 25_000_000, contract=NILE_USDT)],
    )
    res = (await client.post(f"/payment-requests/{pr['id']}/verify", headers=user["headers"])).json()
    assert res["status"] == "paid" and res["paid_tx_hash"] == PAY_HASH
    notes = (await client.get("/notifications", headers=user["headers"])).json()["items"]
    assert notes[0]["kind"] == "payment_request.paid"


async def test_underpayment_reopens_request(client: httpx.AsyncClient, chain: FakeChain) -> None:
    user = await register(client)
    pr = await _create(client, user["headers"])
    chain.txs[PAY_HASH] = ChainTx(
        state="success",
        block_number=9,
        confirmations=40,
        transfers=[Transfer(TRON_ADDR, 24_000_000, contract=NILE_USDT)],
    )
    res = (await client.post(f"/public/payment-requests/{pr['public_id']}/payments", json={"tx_hash": PAY_HASH})).json()
    assert res["status"] == "open"


async def test_wrong_token_does_not_pay(client: httpx.AsyncClient, chain: FakeChain) -> None:
    user = await register(client)
    pr = await _create(client, user["headers"])
    chain.txs[PAY_HASH] = ChainTx(
        state="success",
        block_number=9,
        confirmations=40,
        transfers=[Transfer(TRON_ADDR, 25_000_000, contract="TFakeTokenContract0000000000000000")],
    )
    res = (await client.post(f"/public/payment-requests/{pr['public_id']}/payments", json={"tx_hash": PAY_HASH})).json()
    assert res["status"] == "open"


async def test_demo_request_can_only_be_simulated(client: httpx.AsyncClient) -> None:
    user = await register(client)
    pr = await _create(client, user["headers"], mode="DEMO")
    assert pr["simulated"] is True
    res = (await client.post(f"/public/payment-requests/{pr['public_id']}/payments", json={"tx_hash": PAY_HASH})).json()
    assert res["status"] == "simulated_paid" and res["simulated"] is True and res["explorer_url"] is None


async def test_cancel_and_expiry(client: httpx.AsyncClient) -> None:
    user = await register(client)
    pr = await _create(client, user["headers"])
    assert (await client.post(f"/payment-requests/{pr['id']}/cancel", headers=user["headers"])).status_code == 204
    again = await client.post(f"/payment-requests/{pr['id']}/cancel", headers=user["headers"])
    assert again.status_code == 409
    pr2 = await _create(client, user["headers"])
    async with session_factory()() as db:
        await db.execute(
            update(PaymentRequest)
            .where(PaymentRequest.public_id == pr2["public_id"])
            .values(expires_at=utcnow() - timedelta(minutes=1))
        )
        await db.commit()
    public = (await client.get(f"/public/payment-requests/{pr2['public_id']}")).json()
    assert public["status"] == "expired"


async def test_invalid_amount_and_address(client: httpx.AsyncClient) -> None:
    user = await register(client)
    res = await client.post(
        "/payment-requests",
        headers=idem(user["headers"]),
        json={"asset_id": "usdt-nile", "receive_address": TRON_ADDR, "amount": "1.1234567"},
    )
    assert res.status_code == 422 and res.json()["error"]["code"] == "INVALID_AMOUNT"
    res = await client.post(
        "/payment-requests",
        headers=idem(user["headers"]),
        json={"asset_id": "eth-sepolia", "receive_address": TRON_ADDR, "amount": "1"},
    )
    assert res.json()["error"]["code"] == "INVALID_ADDRESS"


async def test_merchant_api_flow(client: httpx.AsyncClient) -> None:
    owner = await register(client)
    assert (await client.get("/merchants/me", headers=owner["headers"])).status_code == 404
    merchant = await client.post(
        "/merchants", headers=owner["headers"], json={"name": "Coffee Bar", "website": "https://coffee.example"}
    )
    assert merchant.status_code == 201
    key = (await client.post("/merchants/me/api-keys", headers=owner["headers"], json={"label": "server"})).json()
    assert key["secret"].startswith("mvx_sk_") and key["prefix"] == key["secret"][:12]
    listed = (await client.get("/merchants/me/api-keys", headers=owner["headers"])).json()
    assert "secret" not in listed[0]

    api_headers = {"X-API-Key": key["secret"], "X-App-Mode": "TESTNET", "Idempotency-Key": "order-1001-abc"}
    body = {"asset_id": "usdt-nile", "receive_address": TRON_ADDR, "amount": "9.99", "external_reference": "1001"}
    created = await client.post("/merchant-api/payment-requests", headers=api_headers, json=body)
    assert created.status_code == 201
    replay = await client.post("/merchant-api/payment-requests", headers=api_headers, json=body)
    assert replay.json()["public_id"] == created.json()["public_id"]
    public = (await client.get(f"/public/payment-requests/{created.json()['public_id']}")).json()
    assert public["merchant_name"] == "Coffee Bar"

    await client.delete(f"/merchants/me/api-keys/{key['id']}", headers=owner["headers"])
    denied = await client.post(
        "/merchant-api/payment-requests", headers={**api_headers, "Idempotency-Key": "order-1002"}, json=body
    )
    assert denied.status_code == 401
