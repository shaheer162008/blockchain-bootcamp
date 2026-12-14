# 12 — EIP-712 Typed Data

## Objective

Verify signatures over structured, human-readable data that is bound to a
specific app, chain, and contract — so it cannot be replayed elsewhere.

## What was built

- `src/PaymentVerifier.sol` — an EIP-712 verifier for
  `Payment(address recipient, uint256 amount)` inside the domain
  `{name: "BootcampPayment", version: "1", chainId, verifyingContract}`.
  The domain separator is computed dynamically from `block.chainid` and
  `address(this)` on every call. `getDigest(recipient, amount)` returns the
  final `"\x19\x01" || domainSeparator || structHash` digest a wallet signs;
  `verify(signer, recipient, amount, v, r, s)` recovers the signer with
  `ecrecover` and compares.

## Run the tests

```bash
forge test --match-path "assignments/12-*/test/*" -vv
```

## What the tests prove

- A valid signature over the payment verifies and recovers the signer.
- Tampering with the amount (or the recipient) makes verification fail — the
  signature covers every field of the struct.
- A signature made on one `chainId` fails after `vm.chainId` changes the
  chain, because the domain separator changes with it; it verifies again when
  the chain id is restored. This is the cross-chain replay protection EIP-191
  (Assignment 11) does not have.

## Real-network notes (honest)

On a real network the same code works unchanged: wallets (via
`eth_signTypedData_v4`) show the user the domain and fields before signing,
which is the whole point — users should never sign typed data whose domain
name or verifying contract they don't recognise. Production contracts usually
cache the domain separator and recompute it only if the chain id changes
(fork protection); computing it dynamically, as here, is simpler and always
correct. No secrets or private keys are stored in this repo.

## Test screenshot

![Assignment 12 test results screenshot](docs/test-screenshot.svg)

## Remix IDE screenshot

Compiled and run in Remix IDE (Solidity 0.8.26, Remix VM) using the flattened single-file version at [`remix/12-eip712-typed-data/Assignment12Remix.sol`](../../remix/12-eip712-typed-data/Assignment12Remix.sol): deploy `Assignment12Demo`, call `run()`, then read `result()`.

![Assignment 12 Remix screenshot](docs/remix-screenshot.svg)
