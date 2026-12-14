# Assignment 17 — WETH (Wrapped Ether)

## Objective

Wrap native ETH into an ERC-20 token 1:1, so ETH can be used anywhere an
ERC-20 is expected (DEXs, lending markets, …), and unwrap it back.

## What was built

`src/WETH.sol` is a dependency-free WETH:

- `deposit()` (payable) — mints WETH to the sender equal to `msg.value`.
- `receive()` — plain ETH transfers are wrapped automatically.
- `withdraw(uint256 amount)` — burns the caller's WETH and sends the same
  amount of ETH back. The burn happens **before** the ETH send
  (checks-effects-interactions), so a reentrant receiver cannot withdraw the
  same WETH twice.
- Full ERC-20 surface: `transfer`, `approve`, `transferFrom`, `balanceOf`,
  `allowance`, `totalSupply`, plus `name`/`symbol`/`decimals` (18, like ETH).

The core invariant is:

```
totalSupply == address(this).balance
```

Every WETH in existence is backed by exactly 1 wei held by the contract.
(One caveat in the real world: ETH force-sent via `selfdestruct` can make the
balance slightly exceed supply — that ETH is simply stuck, it can never make
the contract insolvent.)

## Run the tests

```bash
forge test --match-path "assignments/17-*/test/*" -vv
```

## What the tests prove

- Depositing 2 ETH mints exactly 2 WETH, the supply and the contract's ETH
  balance both become 2 ETH, and the depositor's ETH drops accordingly.
- WETH transfers like any ERC-20, and unwrapping 0.5 WETH returns 0.5 ETH
  while balance and supply shrink by the same amount.
- Withdrawing more than your WETH balance reverts (including withdrawing
  with a zero balance).
- After a mix of deposits, a transfer and a withdrawal, the invariant
  `totalSupply == contract ETH balance` still holds.
- Sending plain ETH to the contract wraps it via `receive()`.
- `approve` + `transferFrom` work, the allowance is spent, and spending
  beyond it reverts.

## Test screenshot

![Assignment 17 test results screenshot](docs/test-screenshot.svg)

## Remix IDE screenshot

Compiled and run in Remix IDE (Solidity 0.8.26, Remix VM) using the flattened single-file version at [`remix/17-weth/Assignment17Remix.sol`](../../remix/17-weth/Assignment17Remix.sol): deploy `Assignment17Demo`, call `run()`, then read `result()`.

![Assignment 17 Remix screenshot](docs/remix-screenshot.svg)
