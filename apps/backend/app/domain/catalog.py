"""Supported networks and assets.

Ids are shared with the mobile app (``apps/mobile/lib/core/config/networks.dart``) and the legacy Expo app
(``src/config.ts``) so records, payment links and caches line up across clients. The initial Alembic migration seeds
these rows; changing them later requires a new migration.

Only test networks are listed. Mainnet rows are added together with the production configuration once every
production blocker is closed.
"""

from __future__ import annotations

from typing import Any

NETWORKS: list[dict[str, Any]] = [
    {
        "id": "ethereum-sepolia",
        "chain": "eth",
        "name": "Ethereum Sepolia",
        "tier": "testnet",
        "evm_chain_id": 11155111,
        "required_confirmations": 3,
        "explorer_tx_url": "https://sepolia.etherscan.io/tx/{hash}",
        "explorer_address_url": "https://sepolia.etherscan.io/address/{address}",
        "enabled": True,
    },
    {
        "id": "tron-nile",
        "chain": "tron",
        "name": "TRON Nile",
        "tier": "testnet",
        "evm_chain_id": None,
        # TRON blocks become irreversible ("solidified") after ~19 confirmations.
        "required_confirmations": 19,
        "explorer_tx_url": "https://nile.tronscan.org/#/transaction/{hash}",
        "explorer_address_url": "https://nile.tronscan.org/#/address/{address}",
        "enabled": True,
    },
    {
        "id": "bitcoin-testnet4",
        "chain": "btc",
        "name": "Bitcoin Testnet4",
        "tier": "testnet",
        "evm_chain_id": None,
        "required_confirmations": 1,
        "explorer_tx_url": "https://mempool.space/testnet4/tx/{hash}",
        "explorer_address_url": "https://mempool.space/testnet4/address/{address}",
        "enabled": True,
    },
]

# Nile USDT contract as used by the legacy app; verify on nile.tronscan.org before demos.
TRON_NILE_USDT = "TXYZopYRdj2D9XRtbG411XZZ3kM5VkAeBf"

ASSETS: list[dict[str, Any]] = [
    {
        "id": "usdt-nile",
        "network_id": "tron-nile",
        "symbol": "USDT",
        "name": "Tether USD",
        "decimals": 6,
        "kind": "trc20",
        "contract_address": TRON_NILE_USDT,
        "coingecko_id": "tether",
        "demo_only": False,
        "sort_order": 1,
    },
    # There is no official USDT on Sepolia: this asset exists only on the simulated DEMO ledger.
    {
        "id": "usdt-sepolia",
        "network_id": "ethereum-sepolia",
        "symbol": "USDT",
        "name": "Tether USD",
        "decimals": 6,
        "kind": "erc20",
        "contract_address": None,
        "coingecko_id": "tether",
        "demo_only": True,
        "sort_order": 2,
    },
    {
        "id": "eth-sepolia",
        "network_id": "ethereum-sepolia",
        "symbol": "ETH",
        "name": "Ethereum",
        "decimals": 18,
        "kind": "native",
        "contract_address": None,
        "coingecko_id": "ethereum",
        "demo_only": False,
        "sort_order": 3,
    },
    {
        "id": "trx-nile",
        "network_id": "tron-nile",
        "symbol": "TRX",
        "name": "TRON",
        "decimals": 6,
        "kind": "native",
        "contract_address": None,
        "coingecko_id": "tron",
        "demo_only": False,
        "sort_order": 4,
    },
    {
        "id": "btc-testnet",
        "network_id": "bitcoin-testnet4",
        "symbol": "BTC",
        "name": "Bitcoin",
        "decimals": 8,
        "kind": "native",
        "contract_address": None,
        "coingecko_id": "bitcoin",
        "demo_only": False,
        "sort_order": 5,
    },
]

SUPPORTED_FIATS = ("USD", "EUR", "AED", "CNY", "KZT")
