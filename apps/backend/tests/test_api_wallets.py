from __future__ import annotations

import httpx
from eth_account import Account
from eth_account.messages import encode_defunct

from app.modules.wallets.ownership import recover_tron_signer, tron_message_hash
from tests.conftest import BTC_ADDR, ETH_ADDR, OTHER_ETH, TRON_ADDR, register

PHRASE = "abandon abandon abandon abandon abandon abandon abandon abandon abandon abandon abandon about"
Account.enable_unaudited_hdwallet_features()
ETH_ACCOUNT = Account.from_mnemonic(PHRASE, account_path="m/44'/60'/0'/0/0")
TRON_ACCOUNT = Account.from_mnemonic(PHRASE, account_path="m/44'/195'/0'/0/0")


def _hex(sig: bytes) -> str:
    return "0x" + bytes(sig).hex()


def test_vectors_match_the_mobile_derivation() -> None:
    # Cross-check: the server's view of the public test phrase equals the app's (legacy derive.test.ts).
    assert ETH_ACCOUNT.address == ETH_ADDR
    sig = TRON_ACCOUNT.unsafe_sign_hash(tron_message_hash("hello"))
    assert recover_tron_signer("hello", _hex(sig.signature)) == TRON_ADDR


async def _wallet(client: httpx.AsyncClient, headers: dict[str, str]) -> dict[str, object]:
    res = await client.post(
        "/wallets",
        headers=headers,
        json={
            "label": "Main",
            "addresses": [
                {"network_id": "ethereum-sepolia", "address": ETH_ADDR.lower(), "derivation_path": "m/44'/60'/0'/0/0"},
                {"network_id": "tron-nile", "address": TRON_ADDR, "derivation_path": "m/44'/195'/0'/0/0"},
                {"network_id": "bitcoin-testnet4", "address": BTC_ADDR, "derivation_path": "m/84'/1'/0'/0/0"},
            ],
        },
    )
    assert res.status_code == 201, res.text
    data: dict[str, object] = res.json()
    return data


async def test_create_wallet_normalises_addresses(client: httpx.AsyncClient) -> None:
    user = await register(client)
    wallet = await _wallet(client, user["headers"])
    addresses = {a["network_id"]: a for a in wallet["addresses"]}  # type: ignore[union-attr, index]
    assert addresses["ethereum-sepolia"]["address"] == ETH_ADDR
    assert not any(a["verified"] for a in addresses.values())
    listed = (await client.get("/wallets", headers=user["headers"])).json()
    assert len(listed) == 1 and len(listed[0]["addresses"]) == 3


async def test_rejects_wrong_network_and_duplicates(client: httpx.AsyncClient) -> None:
    user = await register(client)
    bad = await client.post(
        "/wallets",
        headers=user["headers"],
        json={"label": "x", "addresses": [{"network_id": "tron-nile", "address": ETH_ADDR}]},
    )
    assert bad.status_code == 422 and bad.json()["error"]["details"]["reason"] == "network"
    mainnet_btc = await client.post(
        "/wallets",
        headers=user["headers"],
        json={
            "label": "x",
            "addresses": [{"network_id": "bitcoin-testnet4", "address": "bc1qcr8te4kr609gcawutmrza0j4xv80jy8z306fyu"}],
        },
    )
    assert mainnet_btc.status_code == 422
    wallet = await _wallet(client, user["headers"])
    dup = await client.post(
        f"/wallets/{wallet['id']}/addresses",
        headers=user["headers"],
        json={"network_id": "ethereum-sepolia", "address": ETH_ADDR},
    )
    assert dup.status_code == 409


async def test_eth_ownership_proof(client: httpx.AsyncClient) -> None:
    user = await register(client)
    await _wallet(client, user["headers"])
    challenge = (
        await client.post(
            "/wallets/address-challenges",
            headers=user["headers"],
            json={"network_id": "ethereum-sepolia", "address": ETH_ADDR},
        )
    ).json()
    assert challenge["signature_scheme"] == "eip191_personal_sign"
    signature = ETH_ACCOUNT.sign_message(encode_defunct(text=challenge["message"])).signature
    res = await client.post(
        f"/wallets/address-challenges/{challenge['id']}/verify",
        headers=user["headers"],
        json={"signature": _hex(signature)},
    )
    assert res.status_code == 200 and res.json() == {"verified": True, "addresses_updated": 1}
    replay = await client.post(
        f"/wallets/address-challenges/{challenge['id']}/verify",
        headers=user["headers"],
        json={"signature": _hex(signature)},
    )
    assert replay.status_code == 422 and replay.json()["error"]["code"] == "CHALLENGE_EXPIRED"


async def test_tron_ownership_proof_and_wrong_signer(client: httpx.AsyncClient) -> None:
    user = await register(client)
    await _wallet(client, user["headers"])
    challenge = (
        await client.post(
            "/wallets/address-challenges",
            headers=user["headers"],
            json={"network_id": "tron-nile", "address": TRON_ADDR},
        )
    ).json()
    wrong = ETH_ACCOUNT.unsafe_sign_hash(tron_message_hash(challenge["message"])).signature  # other key
    res = await client.post(
        f"/wallets/address-challenges/{challenge['id']}/verify",
        headers=user["headers"],
        json={"signature": _hex(wrong)},
    )
    assert res.status_code == 422 and res.json()["error"]["code"] == "INVALID_SIGNATURE"

    challenge = (
        await client.post(
            "/wallets/address-challenges",
            headers=user["headers"],
            json={"network_id": "tron-nile", "address": TRON_ADDR},
        )
    ).json()
    good = TRON_ACCOUNT.unsafe_sign_hash(tron_message_hash(challenge["message"])).signature
    res = await client.post(
        f"/wallets/address-challenges/{challenge['id']}/verify", headers=user["headers"], json={"signature": _hex(good)}
    )
    assert res.status_code == 200
    wallets = (await client.get("/wallets", headers=user["headers"])).json()
    verified = {a["network_id"]: a["verified"] for a in wallets[0]["addresses"]}
    assert verified == {"ethereum-sepolia": False, "tron-nile": True, "bitcoin-testnet4": False}


async def test_btc_ownership_not_supported(client: httpx.AsyncClient) -> None:
    user = await register(client)
    res = await client.post(
        "/wallets/address-challenges",
        headers=user["headers"],
        json={"network_id": "bitcoin-testnet4", "address": BTC_ADDR},
    )
    assert res.status_code == 422 and res.json()["error"]["code"] == "OWNERSHIP_PROOF_UNSUPPORTED"


async def test_wallets_are_private(client: httpx.AsyncClient) -> None:
    alice, bob = await register(client), await register(client)
    wallet = await _wallet(client, alice["headers"])
    res = await client.patch(f"/wallets/{wallet['id']}", headers=bob["headers"], json={"label": "mine"})
    assert res.status_code == 404
    assert (await client.get("/wallets", headers=bob["headers"])).json() == []
    # Different users may register the same public address (e.g. shared watch-only).
    ok = await client.post(
        "/wallets",
        headers=bob["headers"],
        json={"label": "watch", "addresses": [{"network_id": "ethereum-sepolia", "address": OTHER_ETH}]},
    )
    assert ok.status_code == 201
