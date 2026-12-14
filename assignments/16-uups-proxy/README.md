# Assignment 16 — UUPS Proxy

## Objective

Build an upgradeable contract from scratch (no OpenZeppelin): a proxy that
delegatecalls to an implementation, and an upgrade path that swaps the logic
while keeping the same address and the same stored state.

## What was built

`src/UUPSCounter.sol` contains four contracts:

- **`UUPSUpgradeable`** (abstract) — the upgrade logic that lives in the
  *implementation*: `owner`, an `initializer` modifier, `_initOwner(address)`,
  `proxiableUUID()` returning the EIP-1967 implementation slot
  `bytes32(uint256(keccak256("eip1967.proxy.implementation")) - 1)`,
  `upgradeToAndCall(address newImplementation, bytes data)` (owner-only,
  verifies the new implementation's `proxiableUUID`, writes the EIP-1967
  slot, then delegatecalls `data` if non-empty), and the
  `_authorizeUpgrade(address)` hook.
- **`ERC1967Proxy`** — a minimal proxy. Its constructor stores the
  implementation address in the EIP-1967 slot and delegatecalls the init
  data; its `fallback()` delegatecalls every call to the current
  implementation and returns/reverts with the result verbatim.
- **`CounterV1`** — `value`, `setValue`, `increment`, `version()` → 1, and
  `initialize(address owner_)`. Its constructor disables initializers on the
  implementation itself.
- **`CounterV2`** — inherits V1's exact storage layout, adds `doubleValue()`,
  and overrides `version()` → 2.

### Key ideas

- **UUPS vs transparent proxy** — in a *transparent* proxy the upgrade
  functions live in the proxy, guarded by an admin. In *UUPS* (EIP-1822) the
  upgrade functions live in the **implementation**, so the proxy is a tiny,
  cheap shell — but if you ever upgrade to an implementation without upgrade
  logic, the proxy is bricked forever. That is why `upgradeToAndCall` checks
  `proxiableUUID()` (EIP-1822) before accepting a new implementation.
- **Storage lives in the proxy** — the implementation is just code. Every
  call is a `delegatecall`, so `value` and `owner` are read/written in the
  proxy's storage (Assignment 15). Upgrading only rewrites the EIP-1967 slot,
  a pseudo-random slot chosen so it can never collide with the
  implementation's own slots 0, 1, 2, …
- **Initializer instead of constructor** — a constructor runs in the
  implementation's context at deploy time, not the proxy's, so it cannot set
  proxy state. `initialize(...)` is a normal function run once through the
  proxy (atomically, inside the proxy's constructor), guarded by the
  `initializer` modifier. The implementation's own constructor disables
  initializers so nobody can claim ownership of the bare implementation.
- **Layout rule** — a new version must keep every existing variable in the
  same slot and only *append* new ones. `CounterV2` inherits V1, so this
  holds by construction.

## Run the tests

```bash
forge test --match-path "assignments/16-*/test/*" -vv
```

## What the tests prove

- Deploying V1 + proxy with `initialize(owner)` sets the owner in proxy
  storage, `version()` answers 1, and the EIP-1967 slot holds the V1 address.
- State written through the proxy (`setValue`/`increment`) lives in the
  proxy — the implementation's own storage stays at zero.
- The owner upgrades through the proxy to V2: **same proxy address**, old
  `value` and `owner` preserved, `version()` now returns 2, the EIP-1967
  slot points at V2, and the new `doubleValue()` works on the preserved
  state.
- `upgradeToAndCall` with non-empty data runs the setup call against proxy
  storage in the same transaction.
- A non-owner upgrade attempt reverts and the proxy stays on V1.
- `initialize` cannot run twice on the proxy, nor at all on the bare
  implementation, and `proxiableUUID()` returns the EIP-1967 slot.

## Test screenshot

![Assignment 16 test results screenshot](docs/test-screenshot.svg)

## Remix IDE screenshot

Compiled and run in Remix IDE (Solidity 0.8.26, Remix VM) using the flattened single-file version at [`remix/16-uups-proxy/Assignment16Remix.sol`](../../remix/16-uups-proxy/Assignment16Remix.sol): deploy `Assignment16Demo`, call `run()`, then read `result()`.

![Assignment 16 Remix screenshot](docs/remix-screenshot.svg)
