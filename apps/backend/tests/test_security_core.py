from __future__ import annotations

import logging
import uuid

import pytest

from app.core.config import Settings, get_settings
from app.core.errors import TokenExpired, Unauthorized
from app.core.logging import JsonFormatter, redact, redact_text
from app.core.middleware import find_forbidden_field
from app.core.modes import production_blockers
from app.core.security import create_access_token, decode_access_token, hash_password, verify_password

PHRASE = "abandon abandon abandon abandon abandon abandon abandon abandon abandon abandon abandon about"


def test_password_hash_roundtrip() -> None:
    hashed = hash_password("a-long-password-1")
    assert hashed.startswith("$argon2id$")
    assert verify_password("a-long-password-1", hashed)
    assert not verify_password("wrong", hashed)
    assert not verify_password("anything", None)


def test_access_token_roundtrip_and_tamper() -> None:
    settings = get_settings()
    user, session = uuid.uuid4(), uuid.uuid4()
    token, _ = create_access_token(settings, user, session, "user")
    claims = decode_access_token(settings, token)
    assert (claims.user_id, claims.session_id, claims.role) == (user, session, "user")
    with pytest.raises(Unauthorized):
        decode_access_token(settings, token[:-2] + ("A" if token[-2] != "A" else "B") + token[-1])


def test_expired_access_token() -> None:
    settings = get_settings().model_copy(update={"access_token_ttl_seconds": -10})
    token, _ = create_access_token(settings, uuid.uuid4(), uuid.uuid4(), "user")
    with pytest.raises(TokenExpired):
        decode_access_token(get_settings(), token)


def test_redaction_of_secrets() -> None:
    key = "4604b4b710fe91f584fff084e1a9159fe4f8408fff380596a604948474ce4fa3"
    assert "abandon" not in redact_text(f"user typed {PHRASE} by mistake")
    assert key not in redact_text(f"pk={key}")
    assert "secret-value" not in redact_text("Authorization: Bearer secret-value")
    assert redact({"password": "hunter22", "nested": {"refresh_token": "x"}, "ok": 1}) == {
        "password": "[redacted]",
        "nested": {"refresh_token": "[redacted]"},
        "ok": 1,
    }


def test_json_formatter_redacts_extra_fields() -> None:
    record = logging.makeLogRecord(
        {"msg": "login %s", "args": ("ok",), "levelname": "INFO", "name": "t", "password": "hunter22", "note": PHRASE}
    )
    out = JsonFormatter().format(record)
    assert "hunter22" not in out and "abandon" not in out


@pytest.mark.parametrize(
    ("payload", "field"),
    [
        ({"mnemonic": PHRASE}, "$.mnemonic"),
        ({"wallet": {"privateKey": "0x01"}}, "$.wallet.privateKey"),
        ({"items": [{"ok": 1}, {"seed_phrase": "x"}]}, "$.items[1].seed_phrase"),
        ({"PIN": "123456"}, "$.PIN"),
        ({"address": "0xabc", "signature": "0x01"}, None),
    ],
)
def test_forbidden_field_detection(payload: object, field: str | None) -> None:
    assert find_forbidden_field(payload) == field


def test_production_blocked_by_default() -> None:
    blockers = production_blockers(get_settings())
    assert {b.value for b in blockers} >= {"mode_not_enabled", "mainnet_config", "security_audit", "legal"}


def test_staging_rejects_weak_secret() -> None:
    with pytest.raises(ValueError, match="JWT_SECRET"):
        Settings(env="staging", database_url="postgresql+asyncpg://x/y", jwt_secret="change-me")  # type: ignore[arg-type]
