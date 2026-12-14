# Assignment 19 — Stablecoin Mint Fee via UUPS Upgrade

## Objective

Take the Assignment 18 collateral stablecoin, put the engine behind a UUPS
proxy, then upgrade it in place to a V2 that charges a flat $1 mint fee —
without moving user positions or changing the engine address.

## What was built

`src/FeeStablecoin.sol` is self-contained (it reuses `MockPriceFeed` and
`DecentralizedStableCoin` from Assignment 18):

- **`ERC1967Proxy`** — minimal proxy storing the implementation in the
  standard ERC-1967 slot, delegatecalling everything else.
- **`UUPSUpgradeable`** — owner, `initializer` modifier, `_initOwner`,
  `proxiableUUID()`, and owner-only `upgradeToAndCall` that verifies the new
  implementation's `proxiableUUID()` before swapping the slot. The
  implementation contract locks itself in its constructor so only the proxy
  can be initialised.
- **`FeeEngineV1`** — `initialize(owner, collateral, priceFeed, dsc, treasury)`,
  `depositCollateral`, fee-free virtual `mintDsc`, and the same 50%-threshold
  health-factor math as Assignment 18.
- **`FeeEngineV2 is FeeEngineV1`** — overrides `mintDsc` to charge a flat
  `MINT_FEE = 1e18` ($1): the borrower's debt increases by `amount + 1e18`,
  the borrower receives `amount` DSC, the treasury receives exactly `1e18`
  DSC, and the health factor is checked on the total debt. V2 adds no storage
  variables (the fee is a constant), so the layout is upgrade-safe.

Important wiring: the DSC token's owner must be the **proxy** address, because
mint calls originate from the proxy, not the implementation.

## Run

```bash
forge test --match-path "assignments/19-*/test/*" -vv
```

## What the tests prove

- V1: deposit 10 collateral at $2,000, mint 5,000 DSC — treasury gets 0,
  debt is exactly 5,000, health factor `2e18`.
- Upgrade through the same proxy: proxy address unchanged, implementation
  swapped, collateral still 10 and debt still 5,000 afterwards.
- V2 mint of 1,000: user balance +1,000, treasury +`1e18` exactly, debt
  becomes `6001 ether` (6000 + $1 fee).
- A non-owner calling `upgradeToAndCall` reverts.
- Calling `initialize` a second time reverts.

## Honest notes

- Local only: mock price feed and mock WETH collateral, same caveats as
  Assignment 18. No testnet deployment is claimed, no secrets used.
- The fee is charged as extra debt rather than taken from the minted amount,
  so the borrower always receives the full amount they asked for.
- A production UUPS setup would also consider storage gaps, timelocks /
  multisig ownership of upgrades, and a reinitializer if V2 needed new state.

## Test screenshot

![Assignment 19 test results screenshot](docs/test-screenshot.svg)

## Remix IDE screenshot

Compiled and run in Remix IDE (Solidity 0.8.26, Remix VM) using the flattened single-file version at [`remix/19-stablecoin-fee-uups/Assignment19Remix.sol`](../../remix/19-stablecoin-fee-uups/Assignment19Remix.sol): deploy `Assignment19Demo`, call `run()`, then read `result()`.

![Assignment 19 Remix screenshot](docs/remix-screenshot.svg)
