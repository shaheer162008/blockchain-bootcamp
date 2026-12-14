# Assignment 21 — Custom Bridge with Authorised Relayer

## Objective

Build the "roll your own" bridge: burn on the source chain, let an authorised
backend relayer watch the event, and mint the matching amount on the
destination chain — with replay protection.

## What was built

`src/CustomBridge.sol` (reusing `BridgeToken` from Assignment 20):

- **`SourceBridge`** — `lockAndBurn(amount, destinationRecipient)` burns the
  caller's tokens and emits
  `TransferInitiated(transferId, sender, recipient, amount)` with
  incrementing transfer IDs starting at 1.
- **`DestinationBridge`** — constructed with an authorised `relayer`;
  `mintOnDestination(transferId, recipient, amount)` is relayer-only and
  guarded by a `processedTransferIds` replay map; `setRelayer` is owner-only
  so the relayer can be rotated.

## The relay flow (off-chain part)

1. User calls `lockAndBurn` on the source chain.
2. The backend relayer watches for `TransferInitiated` events.
3. It waits for enough block confirmations that the burn can't be reorged away.
4. It submits `mintOnDestination` with the same transfer ID, recipient, amount.
5. If the submission times out, it can safely retry: the processed-ID guard
   makes the mint idempotent, so a transfer can never be minted twice.

Security notes: the relayer key is the entire security model — whoever holds
it can mint arbitrary amounts on the destination. It must live in a hardened
signer (HSM/KMS, least-privilege, monitoring), and rotation via `setRelayer`
is the incident-response lever. Compare Assignment 20 (CCIP), where a
decentralised oracle network attests to the source event instead of one
trusted backend: far less trust in a single key, at the cost of fees and
dependence on the CCIP network and its token-pool configuration.

## Run

```bash
forge test --match-path "assignments/21-*/test/*" -vv
```

## What the tests prove

- Burn 40 on source, relayer mints the matching 40 on destination.
- The same `transferId` submitted twice reverts — no double mint.
- A non-relayer calling `mintOnDestination` reverts.
- Transfer IDs increment 1, 2, 3…
- `setRelayer` is owner-only, and the old relayer loses access after rotation.

## Honest notes

- Local simulation: both "chains" are contracts in one EVM and the relayer is
  just an address in the tests — there is no actual backend process here.
  The README flow above describes what that backend must do in production.
- No testnet deployment is claimed and no secrets are used.

## Test screenshot

![Assignment 21 test results screenshot](docs/test-screenshot.svg)

## Remix IDE screenshot

Compiled and run in Remix IDE (Solidity 0.8.26, Remix VM) using the flattened single-file version at [`remix/21-custom-bridge/Assignment21Remix.sol`](../../remix/21-custom-bridge/Assignment21Remix.sol): deploy `Assignment21Demo`, call `run()`, then read `result()`.

![Assignment 21 Remix screenshot](docs/remix-screenshot.svg)
