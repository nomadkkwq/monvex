from __future__ import annotations

import httpx

from tests.conftest import PASSWORD, register


async def test_register_login_and_me(client: httpx.AsyncClient) -> None:
    user = await register(client, "Alice@Example.com")
    assert user["user"]["email"] == "alice@example.com"
    assert user["refresh_token"].startswith("mvx_rt_")
    me = await client.get("/me", headers=user["headers"])
    assert me.status_code == 200 and me.json()["email"] == "alice@example.com"
    login = await client.post("/auth/login", json={"email": "alice@example.com", "password": PASSWORD})
    assert login.status_code == 200


async def test_duplicate_email(client: httpx.AsyncClient) -> None:
    await register(client, "dup@example.com")
    res = await client.post("/auth/register", json={"email": "dup@example.com", "password": PASSWORD})
    assert res.status_code == 409 and res.json()["error"]["code"] == "EMAIL_TAKEN"


async def test_weak_password_rejected(client: httpx.AsyncClient) -> None:
    res = await client.post("/auth/register", json={"email": "w@example.com", "password": "aaaaaaaaaaaa"})
    assert res.status_code == 422 and res.json()["error"]["code"] == "VALIDATION_ERROR"


async def test_wrong_password_is_generic_and_audited(client: httpx.AsyncClient) -> None:
    await register(client, "bob@example.com")
    bad = await client.post("/auth/login", json={"email": "bob@example.com", "password": "nope-nope-nope"})
    missing = await client.post("/auth/login", json={"email": "nobody@example.com", "password": "nope-nope-nope"})
    assert bad.status_code == missing.status_code == 401
    assert bad.json()["error"]["code"] == missing.json()["error"]["code"] == "INVALID_CREDENTIALS"


async def test_unauthenticated_and_garbage_token(client: httpx.AsyncClient) -> None:
    assert (await client.get("/me")).status_code == 401
    res = await client.get("/me", headers={"Authorization": "Bearer not-a-jwt"})
    assert res.status_code == 401 and res.json()["error"]["request_id"]


async def test_refresh_rotation_and_reuse_detection(client: httpx.AsyncClient) -> None:
    user = await register(client)
    first = await client.post("/auth/refresh", json={"refresh_token": user["refresh_token"]})
    assert first.status_code == 200
    rotated = first.json()
    assert rotated["refresh_token"] != user["refresh_token"]
    # Presenting the old token again means it was copied: the session is revoked.
    reuse = await client.post("/auth/refresh", json={"refresh_token": user["refresh_token"]})
    assert reuse.status_code == 401 and reuse.json()["error"]["code"] == "REFRESH_TOKEN_REUSED"
    after = await client.post("/auth/refresh", json={"refresh_token": rotated["refresh_token"]})
    assert after.status_code == 401
    me = await client.get("/me", headers={"Authorization": f"Bearer {rotated['access_token']}"})
    assert me.status_code == 401
    notes = (await client.get("/notifications", headers=(await _login(client, user["email"])))).json()["items"]
    assert any(n["kind"] == "security.session_revoked" for n in notes)


async def _login(client: httpx.AsyncClient, email: str) -> dict[str, str]:
    res = await client.post("/auth/login", json={"email": email, "password": PASSWORD})
    return {"Authorization": f"Bearer {res.json()['access_token']}"}


async def test_logout_revokes_access_token(client: httpx.AsyncClient) -> None:
    user = await register(client)
    assert (await client.post("/auth/logout", headers=user["headers"])).status_code == 204
    assert (await client.get("/me", headers=user["headers"])).status_code == 401


async def test_sessions_list_and_revoke(client: httpx.AsyncClient) -> None:
    user = await register(client)
    other = await _login(client, user["email"])
    sessions = (await client.get("/auth/sessions", headers=user["headers"])).json()
    assert len(sessions) == 2 and sum(s["current"] for s in sessions) == 1
    other_id = next(s["id"] for s in sessions if not s["current"])
    assert (await client.delete(f"/auth/sessions/{other_id}", headers=user["headers"])).status_code == 204
    assert (await client.get("/me", headers=other)).status_code == 401


async def test_password_change_revokes_other_sessions(client: httpx.AsyncClient) -> None:
    user = await register(client)
    other = await _login(client, user["email"])
    res = await client.post(
        "/me/password",
        headers=user["headers"],
        json={"current_password": PASSWORD, "new_password": "another-strong-pass-7"},
    )
    assert res.status_code == 204
    assert (await client.get("/me", headers=other)).status_code == 401
    assert (await client.get("/me", headers=user["headers"])).status_code == 200


async def test_profile_update_and_security_events(client: httpx.AsyncClient) -> None:
    user = await register(client)
    res = await client.patch("/me", headers=user["headers"], json={"locale": "ru", "fiat_currency": "AED"})
    assert res.json()["locale"] == "ru" and res.json()["fiat_currency"] == "AED"
    bad = await client.patch("/me", headers=user["headers"], json={"fiat_currency": "XYZ"})
    assert bad.status_code == 422
    events = (await client.get("/me/security-events", headers=user["headers"])).json()
    assert events[0]["action"] == "auth.register"


async def test_account_deletion(client: httpx.AsyncClient) -> None:
    user = await register(client)
    res = await client.request(
        "DELETE", "/me", headers=user["headers"], json={"password": PASSWORD, "confirm": "DELETE"}
    )
    assert res.status_code == 204
    assert (await client.get("/me", headers=user["headers"])).status_code == 401
    relogin = await client.post("/auth/login", json={"email": user["email"], "password": PASSWORD})
    assert relogin.status_code == 401


async def test_login_rate_limited(client: httpx.AsyncClient, monkeypatch: object) -> None:
    from app.core.config import get_settings

    settings = get_settings()
    original = settings.rate_limit_auth_per_minute
    settings.rate_limit_auth_per_minute = 3
    try:
        codes = [
            (await client.post("/auth/login", json={"email": "x@example.com", "password": "nope-nope-1"})).status_code
            for _ in range(4)
        ]
    finally:
        settings.rate_limit_auth_per_minute = original
    assert codes[:3] == [401, 401, 401] and codes[3] == 429
