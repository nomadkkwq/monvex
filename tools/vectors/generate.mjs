// Generates cross-implementation test vectors from the legacy TypeScript stack (ethers v6, @noble, @scure).
// The Flutter tests (apps/mobile/test/crypto_vectors_test.dart) must reproduce every value byte for byte.
//
//   node tools/vectors/generate.mjs > apps/mobile/test/fixtures/vectors.json
//
// Uses only the public BIP-39 test mnemonic. Never put a real recovery phrase here.
import { mnemonicToSeedSync } from "@scure/bip39";
import { HDKey } from "@scure/bip32";
import { secp256k1 } from "@noble/curves/secp256k1.js";
import { keccak_256 } from "@noble/hashes/sha3.js";
import { sha256 } from "@noble/hashes/sha2.js";
import { scrypt } from "@noble/hashes/scrypt.js";
import { createBase58check } from "@scure/base";
import { TEST_NETWORK, NETWORK, p2wpkh } from "@scure/btc-signer";
import { Transaction, Wallet, hashMessage } from "ethers";

const MNEMONIC = "abandon abandon abandon abandon abandon abandon abandon abandon abandon abandon abandon about";
const hex = (b) => Buffer.from(b).toString("hex");
const b58 = createBase58check(sha256);

const seed = mnemonicToSeedSync(MNEMONIC);
const root = HDKey.fromMasterSeed(seed);
const key = (path) => root.derive(path).privateKey;

const ethKey = key("m/44'/60'/0'/0/0");
const tronKey = key("m/44'/195'/0'/0/0");
const btcKey = key("m/84'/1'/0'/0/0");
const btcMainKey = key("m/84'/0'/0'/0/0");

const evmAddr = (k) => keccak_256(secp256k1.getPublicKey(k, false).subarray(1)).subarray(12);
const ethAddress = new Wallet("0x" + hex(ethKey)).address;
const tronAddress = b58.encode(Uint8Array.from([0x41, ...evmAddr(tronKey)]));

// EIP-1559 transfer on Sepolia, fixed fields.
const wallet = new Wallet("0x" + hex(ethKey));
const ethTx = {
  type: 2,
  chainId: 11155111,
  nonce: 7,
  to: "0x5aAeb6053F3E94C9b9A09f33669435E7Ef1BeAed",
  value: 1234567890000000n,
  gasLimit: 21000n,
  maxFeePerGas: 30000000000n,
  maxPriorityFeePerGas: 1500000000n,
  data: "0x",
};
const signedEth = await wallet.signTransaction(ethTx);

// TRON: sign a txID exactly like src/core/chains/tronTx.ts (r || s || recovery+27).
const txId = hex(sha256(new TextEncoder().encode("monvex-tron-vector")));
const sig = secp256k1.sign(Buffer.from(txId, "hex"), tronKey, { prehash: false, format: "recovered" });
const tronSignature = hex(Uint8Array.from([...sig.subarray(1, 65), sig[0] + 27]));

// EIP-191 personal_sign (used for address-ownership proofs).
const message = "MONVEX address ownership\nnonce: 00112233";
const personalSig = await wallet.signMessage(message);

// PIN key derivation parameters used by the app (scrypt N=2^14, r=8, p=1, dkLen=32).
const pinSalt = Uint8Array.from({ length: 16 }, (_, i) => i);
const pinKey = scrypt(new TextEncoder().encode("483915"), pinSalt, { N: 2 ** 14, r: 8, p: 1, dkLen: 32 });

console.log(
  JSON.stringify(
    {
      generatedBy: "tools/vectors/generate.mjs",
      mnemonic: MNEMONIC,
      seed: hex(seed),
      eth: { path: "m/44'/60'/0'/0/0", privateKey: hex(ethKey), address: ethAddress },
      tron: { path: "m/44'/195'/0'/0/0", privateKey: hex(tronKey), address: tronAddress },
      btcTestnet: { path: "m/84'/1'/0'/0/0", address: p2wpkh(secp256k1.getPublicKey(btcKey, true), TEST_NETWORK).address },
      btcMainnet: { path: "m/84'/0'/0'/0/0", address: p2wpkh(secp256k1.getPublicKey(btcMainKey, true), NETWORK).address },
      ethTransaction: {
        ...Object.fromEntries(Object.entries(ethTx).map(([k, v]) => [k, typeof v === "bigint" ? v.toString() : v])),
        signed: signedEth,
        hash: Transaction.from(signedEth).hash,
      },
      tronSignature: { txId, signature: tronSignature },
      personalSign: { message, messageHash: hashMessage(message), signature: personalSig },
      pinKdf: { pin: "483915", salt: hex(pinSalt), key: hex(pinKey) },
    },
    null,
    2,
  ),
);
