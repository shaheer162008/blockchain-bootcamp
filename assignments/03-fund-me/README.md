# Assignment 3 — FundMe

## Objective

Build a crowdfunding contract that accepts ETH above a minimum, tracks who
funded how much, and lets only the owner withdraw — covering payable
functions, mappings, arrays, `msg.sender`/`msg.value`, modifiers, and
`receive`/`fallback`.

## What was built

`src/FundMe.sol`:

- `MINIMUM_FUND = 0.01 ether`; `fund()` is `payable` and reverts with
  `BelowMinimum` if `msg.value` is smaller.
- Each funder's total is recorded in `addressToAmountFunded`; first-time
  funders are also pushed onto the `funders` array (repeat funding adds to
  the total without duplicating the entry).
- `withdraw()` is `onlyOwner` (the deployer). It zeroes every funder's
  record, clears the array, then sends the full contract balance to the
  owner with a low-level `call`, reverting if the transfer fails.
- `receive()` (plain ETH transfer, empty calldata) and `fallback()` (unknown
  calldata) both route into `fund()`, so sending ETH directly to the
  contract address still counts as funding — and still enforces the minimum.
- `Funded` / `Withdrawn` events for off-chain tracking.

## Run the tests

From the repo root:

```bash
forge test --match-path "assignments/03-*/test/*" -vv
```

## What the tests prove

- **Multiple funders recorded**: Alice funds 0.1 + 0.05 ETH, Bob funds
  0.25 ETH; per-address totals, the distinct-funder count (2) and the
  contract balance (0.4 ETH) are all correct.
- **Below-minimum reverts**: funding 0.009 ETH reverts.
- **Plain transfers route to `fund()`**: a bare `call{value}` with empty
  calldata (hits `receive`) and one with junk calldata (hits `fallback`)
  both get recorded as funding.
- **Non-owner withdraw reverts**: a funder cannot withdraw.
- **Owner withdraw drains and resets**: the contract balance goes to zero,
  the owner receives the full 0.35 ETH, both funder records are zeroed and
  the funders list is cleared.

## Honest notes

- The minimum is a fixed ETH amount. A production version would price the
  minimum in USD via a Chainlink price feed; that needs an external oracle
  dependency, which this repo deliberately avoids so it builds offline.
- `withdraw()` loops over all funders, so its gas cost grows with the number
  of funders. Fine for a bootcamp contract; a real design would cap or
  paginate this.
- Funders have no refund path — only the owner can move funds out. That is
  the assignment spec, and worth noticing before trusting any similar
  contract with real money.

## Test screenshot

![Assignment 03 test results screenshot](docs/test-screenshot.svg)

## Remix IDE screenshot

Compiled and run in Remix IDE (Solidity 0.8.26, Remix VM) using the flattened single-file version at [`remix/03-fund-me/Assignment03Remix.sol`](../../remix/03-fund-me/Assignment03Remix.sol): deploy `Assignment03Demo`, call `run()`, then read `result()`.

![Assignment 03 Remix screenshot](docs/remix-screenshot.svg)
