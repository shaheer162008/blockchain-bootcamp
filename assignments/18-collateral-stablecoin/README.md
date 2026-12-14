# Assignment 18 — Collateralised Stablecoin (DSC)

## Objective

Build a Patrick Collins–style decentralised stablecoin: users lock collateral,
mint DSC against it at a maximum 50% loan-to-value, and get liquidated (with a
10% bonus to the liquidator) if their position becomes under-collateralised.

## What was built

`src/Stablecoin.sol` contains three contracts:

- **`MockPriceFeed`** — local stand-in for a Chainlink AggregatorV3 feed.
  8-decimal answers (`$2,000` = `2000e8`), `updateAnswer`, `latestRoundData`.
- **`DecentralizedStableCoin`** — extends the Assignment 4 `BootcampToken`.
  `mint` (inherited) and `burn(address, uint256)` are owner-only; the engine
  is made the owner, so only the engine creates/destroys DSC.
- **`StablecoinEngine`** — `depositCollateral`, `mintDsc`, `depositAndMint`,
  `burnDsc`, `redeemCollateral`, `liquidate(user, debtToCover)`, plus
  `getHealthFactor`, `getUsdValue`, `getTokenAmountFromUsd`.
  Constants: `LIQUIDATION_THRESHOLD = 50` (%), `LIQUIDATION_BONUS = 10` (%),
  `MIN_HEALTH_FACTOR = 1e18`.

Health factor math:

```
healthFactor = (collateralUsd * 50 / 100) * 1e18 / debt     (zero debt => max)
```

Example: 10 collateral at $2,000 = $20,000; minting 5,000 DSC gives
`(20000 * 50%) / 5000 = 2e18`. If the price drops to $900 the health factor
falls to `0.9e18` and anyone may liquidate: covering 1,000 DSC of debt pays
out `1000/900 ≈ 1.111` collateral plus a 10% bonus (`≈ 1.222` total), the
liquidator's DSC is burned, and the user's debt drops to 4,000.

Minting or redeeming reverts if it would push the health factor below `1e18`;
liquidating a healthy user reverts. `burnDsc`/`liquidate` pull DSC via
`transferFrom`, so the caller approves the engine first.

## Run

```bash
forge test --match-path "assignments/18-*/test/*" -vv
```

## What the tests prove

- USD conversion math both ways at $2,000.
- Deposit 10 / mint 5,000 ⇒ health factor exactly `2e18`.
- Minting 10,001 DSC against $20,000 of collateral reverts (over the 50% cap);
  redeeming collateral that would break the health factor reverts.
- Burn-all + redeem-all happy path; zero debt ⇒ max health factor.
- Liquidating a healthy user reverts.
- Price drop to $900 ⇒ health factor `0.9e18`; a liquidator who first opens
  their own healthy position covers 1,000 of debt, receives > 0.5 collateral
  including the bonus, and the user's debt becomes 4,000.

## Honest notes

- Everything is local: the price feed and the collateral (a `BootcampToken`
  acting as mock WETH) are test mocks. The mock feed lets anyone move the
  price — a real deployment would use a Chainlink feed and check staleness.
- Single collateral type and a simplified liquidation (no partial-liquidation
  cap, no stability fee) to keep the math readable.
- No testnet deployment is claimed and no secrets are used anywhere.

## Test screenshot

![Assignment 18 test results screenshot](docs/test-screenshot.svg)

## Remix IDE screenshot

Compiled and run in Remix IDE (Solidity 0.8.26, Remix VM) using the flattened single-file version at [`remix/18-collateral-stablecoin/Assignment18Remix.sol`](../../remix/18-collateral-stablecoin/Assignment18Remix.sol): deploy `Assignment18Demo`, call `run()`, then read `result()`.

![Assignment 18 Remix screenshot](docs/remix-screenshot.svg)
