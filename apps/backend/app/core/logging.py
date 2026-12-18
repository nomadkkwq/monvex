"""Structured logging with defence-in-depth redaction.

The server never receives recovery phrases or private keys (the body guard rejects them), but a misbehaving client
could still put one in a free-text field. Every log record is therefore scrubbed for things that look like secrets
before it is emitted: 12+ word lowercase phrases, 64-hex-character strings (private keys), bearer tokens and
``password=``-style pairs.
"""

from __future__ import annotations

import json
import logging
import re
import sys
from datetime import UTC, datetime
from typing import Any

REDACTED = "[redacted]"

_HEX64 = re.compile(r"\b(?:0x)?[0-9a-fA-F]{64}\b")
_PHRASE = re.compile(r"\b(?:[a-z]{3,8}\s+){11,23}[a-z]{3,8}\b")
_BEARER = re.compile(r"(?i)bearer\s+[a-z0-9._~+/=-]+")
_KV = re.compile(r"(?i)\b(password|passwd|secret|token|api[_-]?key|mnemonic|seed|private[_-]?key)\s*[=:]\s*\S+")

_SENSITIVE_KEYS = {
    "password",
    "new_password",
    "current_password",
    "token",
    "access_token",
    "refresh_token",
    "authorization",
    "api_key",
    "secret",
    "mnemonic",
    "seed",
    "private_key",
    "signature",
}


def redact_text(value: str) -> str:
    value = _HEX64.sub(REDACTED, value)
    value = _PHRASE.sub(REDACTED, value)
    value = _BEARER.sub("Bearer " + REDACTED, value)
    return _KV.sub(lambda m: f"{m.group(1)}={REDACTED}", value)


def redact(value: Any) -> Any:
    if isinstance(value, str):
        return redact_text(value)
    if isinstance(value, dict):
        return {k: (REDACTED if str(k).lower() in _SENSITIVE_KEYS else redact(v)) for k, v in value.items()}
    if isinstance(value, (list, tuple)):
        return [redact(v) for v in value]
    return value


class JsonFormatter(logging.Formatter):
    _STANDARD = set(vars(logging.makeLogRecord({})).keys()) | {"message", "asctime"}

    def format(self, record: logging.LogRecord) -> str:
        payload: dict[str, Any] = {
            "ts": datetime.fromtimestamp(record.created, UTC).isoformat(),
            "level": record.levelname,
            "logger": record.name,
            "msg": redact_text(record.getMessage()),
        }
        for key, val in record.__dict__.items():
            if key not in self._STANDARD and not key.startswith("_"):
                payload[key] = REDACTED if key.lower() in _SENSITIVE_KEYS else redact(val)
        if record.exc_info:
            payload["exc"] = redact_text(self.formatException(record.exc_info))
        return json.dumps(payload, default=str)


def configure_logging(level: str = "INFO") -> None:
    handler = logging.StreamHandler(sys.stdout)
    handler.setFormatter(JsonFormatter())
    root = logging.getLogger()
    root.handlers[:] = [handler]
    root.setLevel(level)
    # Access logs from uvicorn contain query strings; keep them but at warning level in production.
    logging.getLogger("uvicorn.access").setLevel(level)
