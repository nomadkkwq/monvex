"""Cross-cutting behaviour: error envelope, request ids, body guard, modes, catalogue, integrations."""

from __future__ import annotations

import httpx

from tests.conftest import register

PHRASE = "abandon abandon abandon abandon abandon abandon abandon abandon abandon abandon abandon about"


async def test_health_and_request_id_echo(client: httpx.AsyncClient) -> None:
    res = await client.get("/system/health", headers={"X-Request-Id": "client-req-12345"})
    assert res.json() == {"status": "ok"}
    assert res.headers["x-request-id"] == "client-req-12345"
    assert res.headers["x-content-type-options"] == "nosniff"


async def test_unknown_route_uses_error_envelope(client: httpx.AsyncClient) -> None:
    res = await client.get("/nope")
    body = res.json()["error"]
    assert res.status_code == 404 and body["code"] == "NOT_FOUND" and body["request_id"]


async def test_mnemonic_in_body_is_rejected_before_handlers(client: httpx.AsyncClient) -> None:
    res = await client.post("/auth/register", json={"email": "a@example.com", "password": "x" * 12, "mnemonic": PHRASE})
    assert res.status_code == 400
    error = res.json()["error"]
    assert error["code"] == "FORBIDDEN_FIELD" and error["details"]["field"] == "$.mnemonic"
    assert PHRASE not in res.text


async def test_nested_private_key_rejected(client: httpx.AsyncClient) -> None:
    user = await register(client)
    res = await client.post(
        "/wallets",
        headers=user["headers"],
        json={"label": "x", "addresses": [{"network_id": "tron-nile", "private_key": "00"}]},
    )
    assert res.status_code == 400 and res.json()["error"]["code"] == "FORBIDDEN_FIELD"


async def test_oversized_body(client: httpx.AsyncClient) -> None:
    res = await client.post(
        "/auth/login", content=b"{" + b" " * 70_000 + b"}", headers={"Content-Type": "application/json"}
    )
    assert res.status_code == 413 and res.json()["error"]["code"] == "PAYLOAD_TOO_LARGE"


async def test_production_mode_refused(client: httpx.AsyncClient) -> None:
    user = await register(client)
    res = await client.get("/assets", headers={**user["headers"], "X-App-Mode": "PRODUCTION"})
    assert res.status_code == 403 and res.json()["error"]["code"] == "MODE_DISABLED"
    bad = await client.get("/assets", headers={"X-App-Mode": "MAINNET"})
    assert bad.status_code == 422


async def test_environment_lists_blockers(client: httpx.AsyncClient) -> None:
    env = (await client.get("/system/environment")).json()
    assert env["available_modes"] == ["DEMO", "TESTNET"]
    assert "legal" in env["production_blockers"]


async def test_assets_per_mode(client: httpx.AsyncClient) -> None:
    testnet = {a["id"] for a in (await client.get("/assets", headers={"X-App-Mode": "TESTNET"})).json()}
    demo = {a["id"] for a in (await client.get("/assets", headers={"X-App-Mode": "DEMO"})).json()}
    assert "usdt-sepolia" not in testnet and "usdt-sepolia" in demo
    assert {"usdt-nile", "eth-sepolia", "trx-nile", "btc-testnet"} <= testnet
    networks = (await client.get("/networks")).json()
    assert {n["id"] for n in networks} == {"ethereum-sepolia", "tron-nile", "bitcoin-testnet4"}


async def test_integrations_never_claim_ready_without_provider(client: httpx.AsyncClient) -> None:
    testnet = {i["id"]: i["status"] for i in (await client.get("/system/integrations?mode=TESTNET")).json()}
    demo = {i["id"]: i["status"] for i in (await client.get("/system/integrations?mode=DEMO")).json()}
    for unavailable in ("on_ramp", "off_ramp", "apple_pay", "google_pay", "bank_transfers", "exchange", "kyc"):
        assert testnet[unavailable] == "NOT_CONFIGURED"
    assert demo["apple_pay"] == "DEMO" and demo["bank_transfers"] == "NOT_CONFIGURED"
    assert testnet["chain_verification"] == "READY"


async def test_openapi_document(client: httpx.AsyncClient) -> None:
    spec = (await client.get("/openapi.json")).json()
    assert spec["info"]["title"] == "MONVEX API"
    assert "/v1/transactions" in spec["paths"] and "/v1/payment-requests" in spec["paths"]
