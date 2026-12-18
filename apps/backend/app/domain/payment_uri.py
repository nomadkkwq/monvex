"""``monvex:pay`` links — the same format the mobile apps generate and parse.

``monvex:pay?asset=<asset-id>&to=<address>&amount=<decimal>&ref=<public-id>``

``ref`` is optional and ignored by older app versions (they only read ``asset``, ``to`` and ``amount``).
"""

from __future__ import annotations

from urllib.parse import urlencode

SCHEME = "monvex"


def build_payment_link(asset_id: str, to: str, amount: str | None = None, ref: str | None = None) -> str:
    params: dict[str, str] = {"asset": asset_id, "to": to}
    if amount:
        params["amount"] = amount
    if ref:
        params["ref"] = ref
    return f"{SCHEME}:pay?{urlencode(params)}"
