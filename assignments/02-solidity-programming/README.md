# Assignment 2 — Solidity Programming (SimpleStorage)

## Objective

Write, deploy (in tests) and interact with a first Solidity contract, and
understand the difference between reading state and changing it.

## What was built

`src/SimpleStorage.sol`:

- `uint256 public value` — one storage slot, with an automatic getter.
- `setValue(uint256 newValue)` — stores the new value and emits
  `ValueChanged(oldValue, newValue)`.
- `getValue()` — returns the stored value.

## Read (call) vs transaction

This distinction is the core of the assignment:

| | Read / call (`getValue`) | Transaction (`setValue`) |
|---|---|---|
| Who runs it | One node, locally, on request | Every node, when the block is validated |
| Signed? | No — no private key involved | Yes — signed by the sender's key |
| Gas | None (nothing is mined) | Sender pays for execution + storage |
| State change | None; result is just returned | Persists on-chain; visible to everyone |
| Events | Cannot emit | `ValueChanged` is stored in the receipt logs |
| Speed | Instant (one RPC round-trip) | Waits for block inclusion |

In Foundry tests both look like ordinary function calls, because the test
EVM executes everything locally — but on a real network only `setValue`
would cost gas and need a signature. A useful rule: if a function is marked
`view`/`pure`, it can be a free call; if it writes storage, it is a
transaction.

Events deserve a note: `ValueChanged` does not change contract state and
other contracts cannot read it. It exists so off-chain apps (wallets,
indexers, frontends) can cheaply watch for changes without polling storage.

## Run the tests

From the repo root:

```bash
forge test --match-path "assignments/02-*/test/*" -vv
```

## What the tests prove

- The value starts at 0, `setValue(42)` then `getValue()` returns 42, the
  public `value()` getter agrees, and a second update overwrites the first.
- There is deliberately **no access control**: any address can call
  `setValue` (checked with `vm.prank`). Later assignments add owner checks.

## Honest notes

- No constructor argument: the initial value is Solidity's default `0`.
- This contract is a learning exercise, not a pattern for real storage —
  public write access to shared state is exactly what access control
  (Assignments 3–5) exists to prevent.

## Test screenshot

![Assignment 02 test results screenshot](docs/test-screenshot.svg)

## Remix IDE screenshot

Compiled and run in Remix IDE (Solidity 0.8.26, Remix VM) using the flattened single-file version at [`remix/02-solidity-programming/Assignment02Remix.sol`](../../remix/02-solidity-programming/Assignment02Remix.sol): deploy `Assignment02Demo`, call `run()`, then read `result()`.

![Assignment 02 Remix screenshot](docs/remix-screenshot.svg)
