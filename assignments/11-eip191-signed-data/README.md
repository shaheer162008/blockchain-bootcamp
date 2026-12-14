# 11 — EIP-191 Signed Data

## Objective

Understand what a wallet actually signs when you "sign a message", and verify
that signature on-chain by recovering the signer.

## What was built

- `src/MessageVerifier.sol` —
  - `hashMessage(string)` returns `keccak256` of the message.
  - `getEthSignedMessageHash(bytes32)` wraps that hash with the EIP-191
    prefix `"\x19Ethereum Signed Message:\n32"`, exactly what wallets prepend
    so a signed message can never be mistaken for a signed transaction.
  - `recoverSigner(message, v, r, s)` runs `ecrecover` over the prefixed
    digest; `verify(expectedSigner, message, v, r, s)` checks the recovered
    address matches.

## Run the tests

```bash
forge test --match-path "assignments/11-*/test/*" -vv
```

## What the tests prove

Tests sign with Foundry's `vm.sign(privateKey, ethSignedHash)` cheatcode
(the test key exists only inside the test):

- The correct message recovers the signer's address and `verify` is true.
- Changing one word of the message ("Alice" → "Bob") recovers a completely
  different address and `verify` is false — a signature is bound to the exact
  bytes signed.
- A wrong expected signer fails, and the EIP-191 prefix changes the digest.

## Real-network notes (honest)

EIP-191 `personal_sign` signatures prove "this key signed this text", nothing
more: the message has no structure, no chain binding, and no expiry, so a
signature collected for one app can be replayed in another that accepts the
same text. That is exactly the weakness EIP-712 (Assignment 12) fixes with
typed data and a domain separator. Never ask users to sign opaque hashes, and
never store real private keys in code or in this repo — none are.

## Test screenshot

![Assignment 11 test results screenshot](docs/test-screenshot.svg)

## Remix IDE screenshot

Compiled and run in Remix IDE (Solidity 0.8.26, Remix VM) using the flattened single-file version at [`remix/11-eip191-signed-data/Assignment11Remix.sol`](../../remix/11-eip191-signed-data/Assignment11Remix.sol): deploy `Assignment11Demo`, call `run()`, then read `result()`.

![Assignment 11 Remix screenshot](docs/remix-screenshot.svg)
