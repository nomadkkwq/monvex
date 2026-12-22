"""Attacks found in the 2026-12-22 audit (docs/SECURITY_AUDIT.md). Each test fails on the code before that audit."""

from __future__ import annotations

import asyncio
import time
from datetime import timedelta
from typing import Any

import fakeredis
import httpx
import pytest
from sqlalchemy import func, select, update
from starlette.requests import Request

from app.core.config import Settings, get_settings
from app.core.rate_limit import MemoryRateLimitBackend, RedisRateLimitBackend, client_ip, rate_limit_address
from app.db.models import AuthSession, IdempotencyRecord, PaymentRequest, UsedRefreshToken
from app.db.session import get_engine, session_factory
from app.db.types import utcnow
from app.integrations.blockchain.base import ChainTx, Transfer
from app.integrations.blockchain.gateway import get_gateway
from app.integrations.blockchain.tron import parse_tron_transaction
from app.main import create_app
from app.workers.tx_poller import BATCH, cleanup, run_once
from tests.conftest import NILE_USDT, PASSWORD, TRON_ADDR, FakeChain, idem, register

HASH_A, HASH_B, HASH_C = "a1" * 32, "b2" * 32, "c3" * 32


def paid(amount: int = 25_000_000, confirmations: int = 40, **over: Any) -> ChainTx:
    return ChainTx(
        state="success",
        block_number=9,
        confirmations=confirmations,
        transfers=[Transfer(TRON_ADDR, amount, contract=NILE_USDT)],
        **over,
    )


async def create(client: httpx.AsyncClient, headers: dict[str, str]) -> dict[str, Any]:
    res = await client.post(
        "/payment-requests",
        headers=idem(headers),
        json={"asset_id": "usdt-nile", "receive_address": TRON_ADDR, "amount": "25"},
    )
    assert res.status_code == 201, res.text
    data: dict[str, Any] = res.json()
    return data


async def submit(client: httpx.AsyncClient, pr: dict[str, Any], tx_hash: str) -> httpx.Response:
    return await client.post(f"/public/payment-requests/{pr['public_id']}/payments", json={"tx_hash": tx_hash})


# ----------------------------------------------------------------------------------------------- payment requests


async def test_one_transaction_pays_one_request(client: httpx.AsyncClient, chain: FakeChain) -> None:
    user = await register(client)
    first, second = await create(client, user["headers"]), await create(client, user["headers"])
    chain.txs[HASH_A] = paid()
    assert (await submit(client, first, HASH_A)).json()["status"] == "paid"
    assert (await submit(client, second, HASH_A)).json()["status"] == "open"
    # Different letter case is still the same transaction.
    assert (await submit(client, second, HASH_A.upper())).json()["status"] == "open"


async def test_two_requests_waiting_for_the_same_transaction(client: httpx.AsyncClient, chain: FakeChain) -> None:
    user = await register(client)
    first, second = await create(client, user["headers"]), await create(client, user["headers"])
    chain.txs[HASH_A] = paid(confirmations=1)
    for pr in (first, second):
        assert (await submit(client, pr, HASH_A)).json()["status"] == "pending_verification"
    chain.txs[HASH_A] = paid()
    await run_once(get_gateway(), min_age=timedelta(0))
    statuses = [
        (await client.get(f"/payment-requests/{pr['id']}", headers=user["headers"])).json()["status"]
        for pr in (first, second)
    ]
    assert sorted(statuses) == ["open", "paid"]


async def test_database_refuses_the_same_transaction_twice(client: httpx.AsyncClient) -> None:
    from sqlalchemy.exc import IntegrityError

    user = await register(client)
    ids = [(await create(client, user["headers"]))["public_id"] for _ in range(2)]
    async with session_factory()() as db:
        with pytest.raises(IntegrityError):
            await db.execute(
                update(PaymentRequest).where(PaymentRequest.public_id.in_(ids)).values(paid_tx_hash=HASH_A)
            )


async def test_payment_older_than_the_request_is_refused(client: httpx.AsyncClient, chain: FakeChain) -> None:
    user = await register(client)
    pr = await create(client, user["headers"])
    chain.txs[HASH_A] = paid(timestamp=int(time.time()) - 3600)
    assert (await submit(client, pr, HASH_A)).json()["status"] == "open"
    chain.txs[HASH_B] = paid(timestamp=int(time.time()))
    assert (await submit(client, pr, HASH_B)).json()["status"] == "paid"


async def test_a_stranger_cannot_push_out_a_real_payment(client: httpx.AsyncClient, chain: FakeChain) -> None:
    user = await register(client)
    pr = await create(client, user["headers"])
    chain.txs[HASH_A] = paid(confirmations=1)
    await submit(client, pr, HASH_A)
    refused = await submit(client, pr, HASH_B)  # does not exist on chain
    assert refused.status_code == 409 and refused.json()["error"]["code"] == "PAYMENT_ALREADY_SUBMITTED"
    chain.txs[HASH_A] = paid()
    res = await client.post(f"/payment-requests/{pr['id']}/verify", headers=user["headers"])
    assert res.json()["status"] == "paid"


async def test_a_real_payment_replaces_a_made_up_one(client: httpx.AsyncClient, chain: FakeChain) -> None:
    user = await register(client)
    pr = await create(client, user["headers"])
    assert (await submit(client, pr, HASH_B)).json()["status"] == "pending_verification"
    chain.txs[HASH_A] = paid()
    assert (await submit(client, pr, HASH_A)).json()["status"] == "paid"


async def test_poller_reaches_submitted_payments_behind_many_open_requests(
    client: httpx.AsyncClient, chain: FakeChain
) -> None:
    user = await register(client)
    template = await create(client, user["headers"])
    async with session_factory()() as db:
        row = await db.scalar(select(PaymentRequest).where(PaymentRequest.public_id == template["public_id"]))
        assert row is not None
        for i in range(BATCH + 10):
            db.add(
                PaymentRequest(
                    public_id=f"pr_fill{i}",
                    user_id=row.user_id,
                    mode="TESTNET",
                    network_id=row.network_id,
                    asset_id=row.asset_id,
                    receive_address=row.receive_address,
                    amount=row.amount,
                    status="open",
                    expires_at=row.expires_at,
                )
            )
        await db.commit()
    pr = await create(client, user["headers"])
    await submit(client, pr, HASH_A)
    chain.txs[HASH_A] = paid()
    await run_once(get_gateway(), min_age=timedelta(0))
    res = await client.get(f"/payment-requests/{pr['id']}", headers=user["headers"])
    assert res.json()["status"] == "paid"


def test_tron_block_time_is_read_in_seconds() -> None:
    tx = {"txID": HASH_A, "raw_data": {"contract": []}, "ret": [{"contractRet": "SUCCESS"}]}
    assert parse_tron_transaction(tx, {"blockNumber": 5, "blockTimeStamp": 1766400000000}, 9).timestamp == 1766400000


# --------------------------------------------------------------------------------------------------------- sign-in


async def test_password_guessing_against_one_account_is_slowed(client: httpx.AsyncClient) -> None:
    user = await register(client)
    codes = [
        (await client.post("/auth/login", json={"email": user["email"], "password": f"wrong-password-{i}"})).status_code
        for i in range(10)
    ]
    assert codes == [401] * 8 + [429] * 2
    blocked = await client.post("/auth/login", json={"email": user["email"].upper(), "password": PASSWORD})
    assert blocked.status_code == 429 and int(blocked.headers["Retry-After"]) > 0
    other = await register(client)  # other accounts are not affected
    ok = await client.post("/auth/login", json={"email": other["email"], "password": PASSWORD})
    assert ok.status_code == 200


async def test_successful_sign_in_clears_the_count(client: httpx.AsyncClient) -> None:
    user = await register(client)
    for _ in range(3):
        for i in range(5):
            await client.post("/auth/login", json={"email": user["email"], "password": f"wrong-password-{i}"})
        ok = await client.post("/auth/login", json={"email": user["email"], "password": PASSWORD})
        assert ok.status_code == 200


async def test_any_earlier_refresh_token_ends_the_session(client: httpx.AsyncClient) -> None:
    user = await register(client)
    tokens = [user["refresh_token"]]
    for _ in range(3):
        res = await client.post("/auth/refresh", json={"refresh_token": tokens[-1]})
        tokens.append(res.json()["refresh_token"])
    stolen = await client.post("/auth/refresh", json={"refresh_token": tokens[0]})  # three rotations old
    assert stolen.json()["error"]["code"] == "REFRESH_TOKEN_REUSED"
    current = await client.post("/auth/refresh", json={"refresh_token": tokens[-1]})
    assert current.status_code == 401


async def test_a_refresh_can_be_repeated_after_a_lost_answer(
    client: httpx.AsyncClient, monkeypatch: pytest.MonkeyPatch
) -> None:
    monkeypatch.setattr(get_settings(), "refresh_retry_seconds", 10)
    user = await register(client)
    lost = (await client.post("/auth/refresh", json={"refresh_token": user["refresh_token"]})).json()
    repeated = await client.post("/auth/refresh", json={"refresh_token": user["refresh_token"]})
    assert repeated.status_code == 200
    assert repeated.json()["refresh_token"] != lost["refresh_token"]

    # Once the time is over, both the first token and the one from the lost answer count as stolen.
    async with session_factory()() as db:
        await db.execute(update(UsedRefreshToken).values(created_at=utcnow() - timedelta(seconds=11)))
        await db.commit()
    stolen = await client.post("/auth/refresh", json={"refresh_token": lost["refresh_token"]})
    assert stolen.json()["error"]["code"] == "REFRESH_TOKEN_REUSED"
    owner = await client.post("/auth/refresh", json={"refresh_token": repeated.json()["refresh_token"]})
    assert owner.status_code == 401


async def test_a_signed_out_session_cannot_be_refreshed_again(
    client: httpx.AsyncClient, monkeypatch: pytest.MonkeyPatch
) -> None:
    monkeypatch.setattr(get_settings(), "refresh_retry_seconds", 10)
    user = await register(client)
    fresh = (await client.post("/auth/refresh", json={"refresh_token": user["refresh_token"]})).json()
    await client.post("/auth/logout", headers={"Authorization": f"Bearer {fresh['access_token']}"})
    again = await client.post("/auth/refresh", json={"refresh_token": user["refresh_token"]})
    assert again.status_code == 401


async def test_simultaneous_refreshes_do_not_both_succeed(client: httpx.AsyncClient) -> None:
    if get_engine().dialect.name != "postgresql":
        pytest.skip("SQLite has no row locks")
    user = await register(client)
    results = await asyncio.gather(
        *[client.post("/auth/refresh", json={"refresh_token": user["refresh_token"]}) for _ in range(5)]
    )
    assert [r.status_code for r in results].count(200) == 1


async def test_sign_ins_do_not_stop_other_requests(client: httpx.AsyncClient) -> None:
    users = [await register(client) for _ in range(6)]
    longest, done = 0.0, False

    async def watch() -> None:
        nonlocal longest
        while not done:
            started = time.perf_counter()
            await asyncio.sleep(0.001)
            longest = max(longest, time.perf_counter() - started)

    watcher = asyncio.create_task(watch())
    started = time.perf_counter()
    await asyncio.gather(*[client.post("/auth/login", json={"email": u["email"], "password": PASSWORD}) for u in users])
    total = time.perf_counter() - started
    done = True
    await watcher
    assert longest < total / 2, "hashing ran on the event loop"


async def test_cleanup_removes_only_what_expired(client: httpx.AsyncClient) -> None:
    old, live = await register(client), await register(client)
    for user in (old, live):
        await client.post("/auth/refresh", json={"refresh_token": user["refresh_token"]})
        await create(client, user["headers"])
    async with session_factory()() as db:
        past = utcnow() - timedelta(minutes=1)
        first = await db.scalar(select(IdempotencyRecord.id).limit(1))
        await db.execute(update(IdempotencyRecord).where(IdempotencyRecord.id == first).values(expires_at=past))
        session = await db.scalar(select(AuthSession.id).limit(1))
        await db.execute(update(AuthSession).where(AuthSession.id == session).values(expires_at=past))
        await db.commit()
    await cleanup()
    async with session_factory()() as db:
        assert await db.scalar(select(func.count()).select_from(IdempotencyRecord)) == 1
        assert await db.scalar(select(func.count()).select_from(UsedRefreshToken)) == 1


# ------------------------------------------------------------------------------------------- limits and configuration


def _settings(**over: Any) -> Settings:
    base: dict[str, Any] = {"database_url": "postgresql+asyncpg://u@h/d", "jwt_secret": "x" * 40}
    return Settings(_env_file=None, **{**base, **over})


def _request(forwarded: str | None, peer: str = "10.0.0.1") -> Request:
    headers = [(b"x-forwarded-for", forwarded.encode())] if forwarded else []
    return Request({"type": "http", "headers": headers, "client": (peer, 1)})


def test_forwarded_address_written_by_the_client_is_ignored() -> None:
    one, two = _settings(trust_proxy_headers=True), _settings(trust_proxy_headers=True, trusted_proxy_count=2)
    assert client_ip(_request("6.6.6.6, 203.0.113.7"), one) == "203.0.113.7"
    assert client_ip(_request("6.6.6.6, 203.0.113.7, 10.0.0.9"), two) == "203.0.113.7"
    assert client_ip(_request("203.0.113.7"), two) == "10.0.0.1"  # did not pass both proxies
    assert client_ip(_request("not-an-address"), one) == "10.0.0.1"
    assert client_ip(_request("6.6.6.6"), _settings()) == "10.0.0.1"


def test_ipv6_customers_are_counted_per_network() -> None:
    assert rate_limit_address("2001:db8:1:2::1") == rate_limit_address("2001:db8:1:2:ffff::9")
    assert rate_limit_address("203.0.113.7") == "203.0.113.7"


async def test_memory_limiter_forgets_old_keys(monkeypatch: pytest.MonkeyPatch) -> None:
    clock = [1000.0]
    monkeypatch.setattr("app.core.rate_limit.time.monotonic", lambda: clock[0])
    backend = MemoryRateLimitBackend()
    for i in range(500):
        await backend.hit(f"k{i}", 5, 60)
    clock[0] += 120
    await backend.hit("new", 5, 60)
    assert len(backend._hits) == 1


async def test_redis_limiter_counts_parallel_requests() -> None:
    backend = RedisRateLimitBackend("redis://unused", client=fakeredis.FakeAsyncRedis())
    results = await asyncio.gather(*[backend.hit("k", 5, 60) for _ in range(20)])
    assert results.count(None) == 5
    await backend.clear("k")
    assert await backend.hit("k", 5, 60) is None


def test_production_configuration_is_checked() -> None:
    with pytest.raises(ValueError, match="CORS"):
        _settings(env="production", cors_origins=["http://app.example.com"])
    with pytest.raises(ValueError, match="CORS"):
        _settings(env="production", cors_origins=["*"])
    production = _settings(env="production", cors_origins=["https://app.example.com"])
    assert production.docs_enabled is False
    assert _settings().docs_enabled is True


async def test_unknown_host_names_are_refused_when_configured() -> None:
    app = create_app(_settings(env="test", allowed_hosts=["api.example.com"]))
    async with httpx.AsyncClient(transport=httpx.ASGITransport(app=app), base_url="http://evil.example") as c:
        assert (await c.get("/v1/system/health")).status_code == 400
    async with httpx.AsyncClient(transport=httpx.ASGITransport(app=app), base_url="http://api.example.com") as c:
        assert (await c.get("/v1/system/health")).status_code == 200
