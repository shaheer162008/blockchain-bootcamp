# Assignment 20 — Chainlink CCIP Token Bridge (Local Simulation)

## Objective

Model a CCIP burn-and-mint token transfer locally: two token instances stand
in for two chains, a mock router carries the message between two bridge
instances, and delivery mints on the destination side.

## What was built

`src/CcipBridge.sol`:

- **`BridgeToken`** — extends `BootcampToken`; `mint` (inherited) and
  `burn(address, uint256)` are owner-only. Each bridge owns its chain's token.
- **`MockCCIPRouter`** — records messages and returns a traceable
  `messageId = keccak256(nonce, sourceBridge, destinationBridge, recipient, amount)`.
  `ccipSend(...)` records; `deliver(messageId)` simulates destination-chain
  execution by calling the destination bridge (and refuses double delivery).
- **`CcipBridge`** — `sendTokens(destinationBridge, recipient, amount)` burns
  the sender's tokens and sends via the router; `receiveMessage(messageId,
  recipient, amount)` is only-router, guarded by a processed-message replay
  map, and mints to the recipient.

## How real CCIP works

On real networks each chain has a published CCIP **router** contract. The
sender calls `ccipSend` on the source router (paying a fee in LINK or the
native gas token), Chainlink's DON commits the message and executes it on the
destination chain, and the destination router calls the receiver contract.
Token movement is handled by **token pools**: depending on the token, the pool
either locks on source / unlocks on destination, or burns on source / mints on
destination (the variant modelled here). Every transfer gets a **message ID**
that can be traced end-to-end on the CCIP explorer. Router addresses, chain
selectors, and token pool configuration are network-specific and must be
configured per deployment — none of that exists in this local mock.

## Run

```bash
forge test --match-path "assignments/20-*/test/*" -vv
```

## What the tests prove

- User with 100 source tokens sends 30: source balance 70, destination 0
  before delivery, 30 after `deliver`, supplies move accordingly.
- The returned `messageId` is non-zero (traceable).
- Delivering the same message again reverts — no double mint.
- A non-router caller hitting `receiveMessage` reverts.
- Sending more than the balance reverts.

## Honest notes

- This is a local simulation in a single EVM. It proves the contract flow
  (burn → message → deliver → mint, replay protection), not real cross-chain
  behaviour: no DON, no fees, no finality, no real router/token-pool
  addresses. No testnet deployment is claimed and no secrets are used.

## Test screenshot

![Assignment 20 test results screenshot](docs/test-screenshot.svg)

## Remix IDE screenshot

Compiled and run in Remix IDE (Solidity 0.8.26, Remix VM) using the flattened single-file version at [`remix/20-chainlink-ccip-bridge/Assignment20Remix.sol`](../../remix/20-chainlink-ccip-bridge/Assignment20Remix.sol): deploy `Assignment20Demo`, call `run()`, then read `result()`.

![Assignment 20 Remix screenshot](docs/remix-screenshot.svg)
