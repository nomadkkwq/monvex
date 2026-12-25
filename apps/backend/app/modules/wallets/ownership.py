"""Proof that a device controls an address, without the key ever leaving the device.

* Ethereum: EIP-191 ``personal_sign`` — keccak256("\\x19Ethereum Signed Message:\\n" + len + message).
* TRON: ``signMessageV2`` — keccak256("\\x19TRON Signed Message:\\n" + len + message), same secp256k1 recovery.
* Bitcoin: BIP-322 is not implemented; BTC addresses stay *unverified* (documented limitation).

Only public-key recovery is performed here (eth-account / eth-keys); nothing is signed server-side.
"""

from __future__ import annotations

import secrets
from datetime import datetime

from eth_account import Account
from eth_account.messages import encode_defunct
from eth_keys.datatypes import Signature
from eth_keys.exceptions import BadSignature
from eth_utils.crypto import keccak
from eth_utils.exceptions import ValidationError

from app.domain.addresses import same_address, tron_address_from_evm_bytes

TRON_PREFIX = b"\x19TRON Signed Message:\n"


def build_challenge_message(address: str, network_id: str, issued_at: datetime) -> str:
    nonce = secrets.token_hex(16)
    return (
        "MONVEX wallet ownership\n"
        f"Address: {address}\n"
        f"Network: {network_id}\n"
        f"Nonce: {nonce}\n"
        f"Issued: {issued_at.isoformat(timespec='seconds')}\n"
        "This signature does not authorise any transaction."
    )


def _signature_bytes(signature: str) -> bytes:
    raw = bytes.fromhex(signature[2:] if signature.startswith(("0x", "0X")) else signature)
    if len(raw) != 65:
        raise ValueError("signature must be 65 bytes (r || s || v)")
    v = raw[64]
    if v in (27, 28):
        v -= 27
    if v not in (0, 1):
        raise ValueError("invalid recovery id")
    return raw[:64] + bytes([v])


def recover_eth_signer(message: str, signature: str) -> str:
    sig = _signature_bytes(signature)
    # eth-account expects v in {27, 28}
    return str(Account.recover_message(encode_defunct(text=message), signature=sig[:64] + bytes([sig[64] + 27])))


def tron_message_hash(message: str) -> bytes:
    data = message.encode("utf-8")
    return bytes(keccak(TRON_PREFIX + str(len(data)).encode() + data))


def recover_tron_signer(message: str, signature: str) -> str:
    sig = Signature(_signature_bytes(signature))
    public_key = sig.recover_public_key_from_msg_hash(tron_message_hash(message))
    return tron_address_from_evm_bytes(public_key.to_canonical_address())


def verify_ownership(chain: str, address: str, message: str, signature: str) -> bool:
    try:
        if chain == "eth":
            return same_address("eth", recover_eth_signer(message, signature), address)
        if chain == "tron":
            return same_address("tron", recover_tron_signer(message, signature), address)
    except (ValueError, TypeError, BadSignature, ValidationError):
        return False
    return False
