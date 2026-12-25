"""Input and timing that used to end in ``500`` or in two outcomes for one record.

The parallel tests need row locks, which SQLite does not have; CI runs them on PostgreSQL.
"""

from __future__ import annotations

import asyncio
import base64
import os
import uuid
from datetime import timedelta
from typing import Any

import httpx
import pytest
from sqlalchemy import func, select

from app.core.config import get_settings
from app.core.pagination import encode_cursor
from app.db.models import Device, PaymentRequest, PaymentRequestEvent, TransactionEvent, TransactionRecord
from app.db.session import session_factory
from app.db.types import utcnow
from app.integrations.blockchain.base import ChainError, ChainTx, Transfer
from app.integrations.blockchain.bitcoin import EsploraClient
from app.integrations.blockchain.tron import TronClient
from app.integrations.market_data import CoinGeckoProvider
from app.main import create_app
from app.workers.tx_poller import run_once
from tests.conftest import BTC_ADDR, ETH_ADDR, OTHER_ETH, PASSWORD, TRON_ADDR, FakeChain, idem, register

needs_row_locks = pytest.mark.skipif(
    "postgresql" not in os.environ["MONVEX_DATABASE_URL"], reason="SQLite has no row locks"
)
NUL = "a\x00b"
HASH = "0x" + "ab" * 32


def pr_body(**extra: Any) -> dict[str, Any]:
    return {"asset_id": "eth-sepolia", "receive_address": ETH_ADDR, "amount": "1", **extra}


def tx_body(**extra: Any) -> dict[str, Any]:
    addresses = {"from_address": ETH_ADDR, "to_address": OTHER_ETH}
    return {"asset_id": "eth-sepolia", **addresses, "amount": "1000", "tx_hash": HASH, **extra}


def cursor(raw: str) -> str:
    return base64.urlsafe_b64encode(raw.encode()).decode().rstrip("=")


# ------------------------------------------------------------------------------------------------------ input


async def test_text_the_database_cannot_store_is_a_client_error(client: httpx.AsyncClient) -> None:
    h = (await register(client))["headers"]
    demo = {**h, "X-App-Mode": "DEMO"}
    cases = [
        ("PATCH", "/me", {"display_name": NUL}, h),
        ("POST", "/wallets", {"label": NUL}, h),
        ("POST", "/payment-requests", pr_body(memo=NUL), idem(h)),
        ("POST", "/payment-requests", pr_body(asset_id=NUL), idem(h)),
        ("POST", "/transactions", tx_body(note=NUL), idem(h)),
        ("PUT", "/notifications/push-token", {"platform": "ios", "token": "12345678\x00"}, h),
        ("POST", "/exchange/quotes", {"from_asset_id": NUL, "to_asset_id": "eth-sepolia", "amount": "1"}, demo),
    ]
    for method, url, body, headers in cases:
        res = await client.request(method, url, json=body, headers=headers)
        assert (res.status_code, res.json()["error"]["code"]) == (422, "VALIDATION_ERROR"), (url, res.text)
    for url in ("/public/payment-requests/a%00b", "/transactions?status=a%00b", "/transactions?cursor=%00"):
        res = await client.get(url, headers=h)
        assert res.status_code == 422, (url, res.text)
    surrogate = await client.patch(
        "/me", content=b'{"display_name":"\\ud800"}', headers={**h, "Content-Type": "application/json"}
    )
    assert surrogate.status_code == 422


async def test_deeply_nested_json_is_a_client_error(client: httpx.AsyncClient) -> None:
    res = await client.post(
        "/auth/login", content=b"[" * 30_000 + b"]" * 30_000, headers={"Content-Type": "application/json"}
    )
    assert res.status_code == 422


@pytest.mark.parametrize("path", ["/transactions", "/payment-requests", "/notifications"])
async def test_forged_cursors_are_a_client_error(client: httpx.AsyncClient, path: str) -> None:
    h = (await register(client))["headers"]
    for raw in (
        f"2026-01-01T00:00:00|{uuid.uuid4()}",  # no time zone
        "2026-01-01T00:00:00+00:00|not-a-uuid",
        f"0001-01-01T00:00:00+14:00|{uuid.uuid4()}",
        "junk",
    ):
        res = await client.get(path, params={"cursor": cursor(raw)}, headers=h)
        assert (res.status_code, res.json()["error"]["code"]) == (422, "INVALID_CURSOR"), raw
    fine = await client.get(path, params={"cursor": encode_cursor(utcnow(), uuid.uuid4())}, headers=h)
    assert fine.status_code == 200


async def test_required_profile_fields_cannot_be_cleared(client: httpx.AsyncClient) -> None:
    h = (await register(client))["headers"]
    for field in ("locale", "fiat_currency"):
        assert (await client.patch("/me", json={field: None}, headers=h)).status_code == 422
    assert (await client.patch("/me", json={"display_name": None}, headers=h)).status_code == 200


async def test_impossible_signatures_are_rejected_and_use_up_the_challenge(client: httpx.AsyncClient) -> None:
    h = (await register(client))["headers"]
    for network, address in (("ethereum-sepolia", ETH_ADDR), ("tron-nile", TRON_ADDR)):
        for signature in ("0x" + "00" * 65, "0x" + "ff" * 64 + "1b"):
            res = await client.post(
                "/wallets/address-challenges", json={"network_id": network, "address": address}, headers=h
            )
            url = f"/wallets/address-challenges/{res.json()['id']}/verify"
            first = await client.post(url, json={"signature": signature}, headers=h)
            assert (first.status_code, first.json()["error"]["code"]) == (422, "INVALID_SIGNATURE")
            again = await client.post(url, json={"signature": signature}, headers=h)
            assert again.json()["error"]["code"] == "CHALLENGE_EXPIRED"


async def test_one_address_twice_in_a_new_wallet_is_a_conflict(client: httpx.AsyncClient) -> None:
    h = (await register(client))["headers"]
    entry = {"network_id": "ethereum-sepolia", "address": ETH_ADDR}
    res = await client.post("/wallets", json={"label": "Main", "addresses": [entry, entry]}, headers=h)
    assert (res.status_code, res.json()["error"]["code"]) == (409, "ADDRESS_EXISTS")
    assert (await client.get("/wallets", headers=h)).json() == []


async def test_merchant_website_must_fit_after_encoding(client: httpx.AsyncClient) -> None:
    h = (await register(client))["headers"]
    for path in ("a" * 300, "\u0451" * 60):
        res = await client.post("/merchants", json={"name": "Shop", "website": f"https://a.test/{path}"}, headers=h)
        assert res.status_code == 422


async def test_body_guard_covers_every_way_to_send_a_body(client: httpx.AsyncClient) -> None:
    h = (await register(client))["headers"]
    secret = b'{"label":"w","mnemonic":"x"}'
    assert (await client.post("/wallets", content=secret, headers=h)).json()["error"]["code"] == "FORBIDDEN_FIELD"
    json_type = {**h, "Content-Type": "application/json"}
    res = await client.request("DELETE", "/me", content=b'{"password":"x","pin":"1"}', headers=json_type)
    assert res.json()["error"]["code"] == "FORBIDDEN_FIELD"
    res = await client.request("DELETE", "/me", content=b" " * 70_000, headers=json_type)
    assert res.status_code == 413


async def test_unexpected_errors_reach_the_browser(client: httpx.AsyncClient, monkeypatch: pytest.MonkeyPatch) -> None:
    def broken(*_: Any) -> None:
        raise RuntimeError("password=hunter2")

    monkeypatch.setattr("app.modules.assets.router.network_out", broken)
    res = await client.get("/networks", headers={"Origin": "http://localhost:3000"})
    assert res.status_code == 500
    assert res.headers["access-control-allow-origin"] == "http://localhost:3000"
    assert res.headers["x-request-id"] == res.json()["error"]["request_id"]
    assert "hunter2" not in res.text


async def test_general_rate_limit_is_applied(engine: Any, monkeypatch: pytest.MonkeyPatch) -> None:
    monkeypatch.setattr(get_settings(), "rate_limit_default_per_minute", 3)
    transport = httpx.ASGITransport(app=create_app(get_settings()))
    async with httpx.AsyncClient(transport=transport, base_url="http://test/v1") as c:
        codes = [(await c.get("/networks")).status_code for _ in range(4)]
        assert codes == [200, 200, 200, 429]
        assert (await c.get("/system/health")).status_code == 200


async def test_push_token_is_removed_with_the_session(client: httpx.AsyncClient) -> None:
    async def tokens() -> list[str | None]:
        async with session_factory()() as db:
            return list((await db.scalars(select(Device.push_token))).all())

    h = (await register(client))["headers"]
    push = {"platform": "ios", "token": "device-token-1"}
    assert (await client.put("/notifications/push-token", json=push, headers=h)).status_code == 200
    assert await tokens() == ["device-token-1"]
    await client.post("/auth/logout", headers=h)
    assert await tokens() == [None]

    h = (await register(client))["headers"]
    await client.put("/notifications/push-token", json=push, headers=h)
    res = await client.request("DELETE", "/me", json={"password": PASSWORD, "confirm": "DELETE"}, headers=h)
    assert res.status_code == 204
    assert await tokens() == [None, None]


# ------------------------------------------------------------------------------------------------- upstream nodes


async def test_a_web_page_instead_of_data_is_a_provider_failure() -> None:
    page = httpx.MockTransport(lambda _: httpx.Response(200, text="<html>maintenance</html>"))
    btc = EsploraClient(["https://node.test"], transport=page)
    with pytest.raises(ChainError):
        await btc.get_transaction("ab" * 32)
    odd = httpx.MockTransport(lambda _: httpx.Response(200, json={"txID": "x", "blockNumber": "?", "raw_data": []}))
    with pytest.raises(ChainError):
        await TronClient("https://node.test", transport=odd).get_transaction("ab" * 32)

    from app.core.errors import ProviderUnavailable

    with pytest.raises(ProviderUnavailable):
        await CoinGeckoProvider(get_settings(), transport=page).prices()


async def test_one_broken_record_does_not_stop_the_poller(client: httpx.AsyncClient, chain: FakeChain) -> None:
    h = (await register(client))["headers"]
    good = "0x" + "cd" * 32
    for tx_hash in (HASH, good):
        assert (await client.post("/transactions", json=tx_body(tx_hash=tx_hash), headers=idem(h))).status_code == 201
    transfer = Transfer(to_address=OTHER_ETH, amount=1000, from_address=ETH_ADDR)
    chain.txs[good] = ChainTx("success", 1, 50, ETH_ADDR, [transfer])
    original = chain.get_transaction

    async def flaky(tx_hash: str) -> ChainTx:
        if tx_hash == HASH:
            raise RuntimeError("unexpected")
        return await original(tx_hash)

    chain.get_transaction = flaky  # type: ignore[method-assign]
    from app.integrations.blockchain.gateway import get_gateway

    assert (await run_once(get_gateway(), timedelta(0)))["transactions"] == 1
    statuses = {t["tx_hash"]: t["status"] for t in (await client.get("/transactions", headers=h)).json()["items"]}
    assert statuses == {HASH: "pending", good: "confirmed"}


# ------------------------------------------------------------------------------------------------- parallel requests


def ok(responses: list[httpx.Response]) -> int:
    assert all(r.status_code < 500 for r in responses), [r.text for r in responses]
    return sum(r.is_success for r in responses)


@needs_row_locks
async def test_a_quote_is_executed_once(client: httpx.AsyncClient) -> None:
    demo = {**(await register(client))["headers"], "X-App-Mode": "DEMO"}
    body = {"from_asset_id": "eth-sepolia", "to_asset_id": "btc-testnet", "amount": "1"}
    for _ in range(5):  # the first round also opens the database connections, which hides the race
        quote = (await client.post("/exchange/quotes", json=body, headers=demo)).json()
        url = f"/exchange/quotes/{quote['id']}/execute"
        assert ok(await asyncio.gather(*(client.post(url, headers=idem(demo)) for _ in range(6)))) == 1


@needs_row_locks
async def test_limits_hold_for_parallel_requests(client: httpx.AsyncClient) -> None:
    h = (await register(client))["headers"]
    merchants = await asyncio.gather(*(client.post("/merchants", json={"name": "Shop"}, headers=h) for _ in range(5)))
    assert ok(list(merchants)) == 1
    keys = (client.post("/merchants/me/api-keys", json={"label": str(i)}, headers=h) for i in range(9))
    assert ok(await asyncio.gather(*keys)) == 5
    wallets = (client.post("/wallets", json={"label": str(i)}, headers=h) for i in range(14))
    assert ok(await asyncio.gather(*wallets)) == 10
    wallet = (await client.get("/wallets", headers=h)).json()[0]
    entry = {"network_id": "bitcoin-testnet4", "address": BTC_ADDR}
    same = (client.post(f"/wallets/{wallet['id']}/addresses", json=entry, headers=h) for _ in range(5))
    assert ok(await asyncio.gather(*same)) == 1


@needs_row_locks
async def test_a_request_is_either_paid_or_cancelled(client: httpx.AsyncClient) -> None:
    h = (await register(client))["headers"]
    for _ in range(5):
        pr = (await client.post("/payment-requests", json=pr_body(), headers=idem(h, mode="DEMO"))).json()
        pay = f"/public/payment-requests/{pr['public_id']}/payments"
        responses = await asyncio.gather(
            client.post(pay, json={"tx_hash": HASH}),
            client.post(f"/payment-requests/{pr['id']}/cancel", headers=h),
            client.post(pay, json={"tx_hash": HASH}),
        )
        assert ok(list(responses)) == 1


@needs_row_locks
async def test_a_payment_is_settled_once(client: httpx.AsyncClient, chain: FakeChain) -> None:
    h = (await register(client))["headers"]
    pr = (await client.post("/payment-requests", json=pr_body(), headers=idem(h))).json()
    now = int(utcnow().timestamp())
    amount = 10**18
    chain.txs[HASH] = ChainTx("success", 1, 1, OTHER_ETH, [Transfer(ETH_ADDR, amount, None, OTHER_ETH)], now)
    await client.post(f"/public/payment-requests/{pr['public_id']}/payments", json={"tx_hash": HASH})
    body = tx_body(from_address=OTHER_ETH, to_address=ETH_ADDR, amount=str(amount))
    tx = (await client.post("/transactions", json=body, headers=idem(h))).json()
    chain.txs[HASH] = ChainTx("success", 1, 50, OTHER_ETH, [Transfer(ETH_ADDR, amount, None, OTHER_ETH)], now)
    responses = await asyncio.gather(
        *(client.post(f"/payment-requests/{pr['id']}/verify", headers=h) for _ in range(5)),
        *(client.post(f"/transactions/{tx['id']}/verify", headers=h) for _ in range(5)),
    )
    ok(list(responses))
    async with session_factory()() as db:
        paid = select(func.count()).select_from(PaymentRequestEvent).where(PaymentRequestEvent.to_status == "paid")
        confirmed = select(func.count()).select_from(TransactionEvent).where(TransactionEvent.to_status == "confirmed")
        assert (await db.scalar(paid), await db.scalar(confirmed)) == (1, 1)
        assert await db.scalar(select(PaymentRequest.status)) == "paid"
        assert await db.scalar(select(TransactionRecord.status)) == "confirmed"
