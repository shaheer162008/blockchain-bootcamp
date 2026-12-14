# 10 — Multisig Wallet

## Objective

Build a wallet that no single key controls: funds move only when a threshold
of owners agree — the classic 2-of-3 setup.

## What was built

- `src/MultiSigWallet.sol` — deployed in the tests with 3 owners and a
  threshold of 2 (the constructor validates the owner set: non-empty, no zero
  address, no duplicates, and `1 <= threshold <= owners`). Any owner can
  `submitTransaction(to, value, data)`, owners `approveTransaction(txId)`
  (each owner at most once per transaction), and `executeTransaction(txId)`
  runs the call only with at least `threshold` distinct approvals. The
  transaction is marked executed **before** the external call, so it can run
  exactly once even against a re-entering target. The wallet receives ETH via
  `receive()`.

## Run the tests

```bash
forge test --match-path "assignments/10-*/test/*" -vv
```

## What the tests prove

- The wallet can be funded and receives plain ETH transfers.
- One approval is not enough to execute; nothing is paid.
- The same owner approving twice reverts (approvals must be distinct).
- Two distinct approvals execute the payment exactly as submitted.
- Re-executing an executed transaction reverts — paid exactly once.
- A non-owner can neither submit nor approve.
- Arbitrary calldata executes on a target contract, not just ETH payments.
- The constructor rejects a threshold above the owner count, a zero
  threshold, and duplicate owners.

## Real-network notes (honest)

This is a teaching implementation of the core multisig logic. Production
wallets (e.g. Safe) add owner/threshold management, signature-based approvals
so owners don't each pay gas, modules, and years of auditing. Before putting
real funds in any multisig: verify every owner address on the target network,
test with a small amount first, and make sure owners' keys are backed up —
losing 2 of 3 keys locks the funds forever. No secrets or private keys are
stored in this repo.

## Test screenshot

![Assignment 10 test results screenshot](docs/test-screenshot.svg)

## Remix IDE screenshot

Compiled and run in Remix IDE (Solidity 0.8.26, Remix VM) using the flattened single-file version at [`remix/10-multisig-wallet/Assignment10Remix.sol`](../../remix/10-multisig-wallet/Assignment10Remix.sol): deploy `Assignment10Demo`, call `run()`, then read `result()`.

![Assignment 10 Remix screenshot](docs/remix-screenshot.svg)
