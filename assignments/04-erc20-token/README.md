# Assignment 4 — ERC-20 Token

## Objective

Implement the ERC-20 standard (EIP-20) from scratch — no OpenZeppelin, no
external dependencies — so the mechanics of balances and allowances are
understood rather than imported.

## What was built

`src/BootcampToken.sol`:

- Constructor: `BootcampToken(name, symbol, decimals, initialSupply)`. The
  initial supply is minted to the deployer, who becomes `owner`.
- `transfer(to, amount)` — move your own tokens; reverts on zero address or
  insufficient balance.
- `approve(spender, amount)` — set how much a spender may move on your
  behalf (`allowance`), emitting `Approval`.
- `transferFrom(from, to, amount)` — a spender moves tokens up to their
  allowance; the allowance is decremented (an allowance of
  `type(uint256).max` is treated as infinite and not decremented, per common
  ERC-20 practice).
- `mint(to, amount)` — owner-only; this is what later assignments reuse for
  test tokens.
- `transferOwnership(newOwner)` — owner-only, used by the factory in
  Assignment 7 to hand a fresh token to its creator.
- Standard `Transfer` / `Approval` events, plus custom errors
  (`NotOwner`, `ZeroAddress`, `InsufficientBalance`,
  `InsufficientAllowance`) instead of revert strings.

## Run the tests

From the repo root:

```bash
forge test --match-path "assignments/04-*/test/*" -vv
```

## What the tests prove

- **Transfer between wallets**: Alice receives 100 tokens, sends 40 to Bob;
  balances are 60 / 40 afterwards.
- **Approve + transferFrom limit**: Alice approves a spender for exactly
  25 tokens; the spender moves 25 to Bob, the allowance drops to 0, and
  trying to move even 1 more wei reverts — the allowance is a hard cap, not
  a suggestion.
- **Overspending reverts**: transferring more than your balance reverts.

## Honest notes

- This is a minimal teaching ERC-20: no `permit` (EIP-2612), no pausing, no
  burn function exposed externally, no transfer hooks. It implements the
  core EIP-20 surface that Assignments 6 and 7 depend on.
- The owner can mint unlimited new tokens. That is convenient for tests and
  a centralisation risk in production — check the mint policy before holding
  any real token.

## Test screenshot

![Assignment 04 test results screenshot](docs/test-screenshot.svg)

## Remix IDE screenshot

Compiled and run in Remix IDE (Solidity 0.8.26, Remix VM) using the flattened single-file version at [`remix/04-erc20-token/Assignment04Remix.sol`](../../remix/04-erc20-token/Assignment04Remix.sol): deploy `Assignment04Demo`, call `run()`, then read `result()`.

![Assignment 04 Remix screenshot](docs/remix-screenshot.svg)
