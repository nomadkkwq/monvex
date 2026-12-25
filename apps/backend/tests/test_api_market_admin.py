from __future__ import annotations

import httpx

from app.integrations.blockchain.base import ChainTx
from tests.conftest import ETH_ADDR, PASSWORD, TRON_ADDR, FakeChain, FakeMarket, idem, register


async def test_prices_live_and_outage(client: httpx.AsyncClient, market: FakeMarket) -> None:
    live = (await client.get("/market/prices", headers={"X-App-Mode": "TESTNET"})).json()
    assert live["synthetic"] is False and live["source"] == "fake"
    market.down = True
    outage = await client.get("/market/prices", headers={"X-App-Mode": "TESTNET"})
    assert outage.status_code == 503 and outage.json()["error"]["code"] == "PROVIDER_UNAVAILABLE"
    demo = (await client.get("/market/prices", headers={"X-App-Mode": "DEMO"})).json()
    assert demo["synthetic"] is True and demo["source"] == "synthetic-demo"


async def test_chart_synthetic_only_in_demo(client: httpx.AsyncClient) -> None:
    res = await client.get("/market/charts/ethereum?range=1W", headers={"X-App-Mode": "TESTNET"})
    assert res.status_code == 503
    demo = (await client.get("/market/charts/ethereum?range=1W", headers={"X-App-Mode": "DEMO"})).json()
    assert demo["synthetic"] and len(demo["points"]) == 60
    assert (await client.get("/market/charts/dogecoin", headers={"X-App-Mode": "DEMO"})).status_code == 422


async def test_exchange_not_configured_outside_demo(client: httpx.AsyncClient) -> None:
    user = await register(client)
    res = await client.post(
        "/exchange/quotes",
        headers=user["headers"],
        json={"from_asset_id": "usdt-nile", "to_asset_id": "eth-sepolia", "amount": "100"},
    )
    assert res.status_code == 503 and res.json()["error"]["code"] == "NOT_CONFIGURED"


async def test_demo_exchange_quote_and_execute(client: httpx.AsyncClient) -> None:
    user = await register(client)
    demo = {**user["headers"], "X-App-Mode": "DEMO"}
    quote = (
        await client.post(
            "/exchange/quotes",
            headers=demo,
            json={"from_asset_id": "usdt-nile", "to_asset_id": "eth-sepolia", "amount": "100"},
        )
    ).json()
    assert quote["simulated"] is True and quote["fee"] == "0.5"
    assert quote["amount_out"] == "0.04975"  # (100 - 0.5%) USDT at 2000 USD/ETH
    executed = await client.post(f"/exchange/quotes/{quote['id']}/execute", headers=idem(demo, "swap-key-0001"))
    assert executed.status_code == 200 and executed.json()["status"] == "executed"
    replay = await client.post(f"/exchange/quotes/{quote['id']}/execute", headers=idem(demo, "swap-key-0001"))
    assert replay.json()["status"] == "executed"
    second = await client.post(f"/exchange/quotes/{quote['id']}/execute", headers=idem(demo, "swap-key-0002"))
    assert second.status_code == 409 and second.json()["error"]["code"] == "QUOTE_USED"


async def test_balances_watch_only(client: httpx.AsyncClient, chain: FakeChain) -> None:
    user = await register(client)
    chain.balances[(TRON_ADDR, "trx-nile")] = 5_000_000
    chain.balances[(TRON_ADDR, "usdt-nile")] = 12_340_000
    res = (
        await client.get(f"/blockchain/balances?network_id=tron-nile&address={TRON_ADDR}", headers=user["headers"])
    ).json()
    shown = {b["asset_id"]: b["balance_display"] for b in res["balances"]}
    assert shown == {"usdt-nile": "12.34", "trx-nile": "5"}
    demo = await client.get(
        f"/blockchain/balances?network_id=tron-nile&address={TRON_ADDR}",
        headers={**user["headers"], "X-App-Mode": "DEMO"},
    )
    assert demo.json()["error"]["code"] == "NOT_AVAILABLE_IN_DEMO"
    wrong = await client.get(f"/blockchain/balances?network_id=tron-nile&address={ETH_ADDR}", headers=user["headers"])
    assert wrong.status_code == 422


async def test_chain_tx_lookup(client: httpx.AsyncClient, chain: FakeChain) -> None:
    user = await register(client)
    chain.txs["aa" * 32] = ChainTx(state="success", block_number=3, confirmations=20)
    res = (await client.get(f"/blockchain/transactions/tron-nile/{'AA' * 32}", headers=user["headers"])).json()
    assert res["state"] == "success" and res["explorer_url"].endswith("aa" * 32)


async def test_notifications_flow(client: httpx.AsyncClient) -> None:
    user = await register(client)
    await client.post("/auth/login", json={"email": user["email"], "password": PASSWORD})  # creates "new sign-in"
    count = (await client.get("/notifications/unread-count", headers=user["headers"])).json()["unread"]
    assert count == 1
    items = (await client.get("/notifications", headers=user["headers"])).json()["items"]
    assert (await client.post(f"/notifications/{items[0]['id']}/read", headers=user["headers"])).status_code == 204
    assert (await client.get("/notifications/unread-count", headers=user["headers"])).json()["unread"] == 0
    prefs = (
        await client.put(
            "/notifications/preferences",
            headers=user["headers"],
            json={"transactions": False, "payment_requests": True, "security": False, "product_updates": False},
        )
    ).json()
    assert prefs["transactions"] is False and prefs["security"] is True  # security cannot be muted
    push = (
        await client.put(
            "/notifications/push-token", headers=user["headers"], json={"platform": "ios", "token": "apns-token-123456"}
        )
    ).json()
    assert push == {"stored": True, "delivery_status": "NOT_CONFIGURED"}


async def _make_admin(email: str) -> None:
    from sqlalchemy import update

    from app.db.models import User
    from app.db.session import session_factory

    async with session_factory()() as db:
        await db.execute(update(User).where(User.email == email).values(role="admin"))
        await db.commit()


async def test_admin_access_control_and_user_disable(client: httpx.AsyncClient) -> None:
    admin, target = await register(client), await register(client)
    assert (await client.get("/admin/users", headers=admin["headers"])).status_code == 403
    await _make_admin(admin["email"])
    users = (await client.get("/admin/users", headers=admin["headers"])).json()["items"]
    assert len(users) == 2
    res = await client.patch(
        f"/admin/users/{target['user']['id']}", headers=admin["headers"], json={"status": "disabled"}
    )
    assert res.status_code == 200 and res.json()["status"] == "disabled"
    assert (await client.get("/me", headers=target["headers"])).status_code == 401
    events = (await client.get("/admin/audit-events?action=admin.user_status", headers=admin["headers"])).json()
    assert events["items"][0]["details"] == {"from": "active", "to": "disabled"}
    stats = (await client.get("/admin/stats", headers=admin["headers"])).json()
    assert stats["users"] == 2
    self_change = await client.patch(
        f"/admin/users/{admin['user']['id']}", headers=admin["headers"], json={"status": "disabled"}
    )
    assert self_change.status_code == 409
