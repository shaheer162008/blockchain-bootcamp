# 09 — Decentralized Lottery

## Objective

Build a lottery that runs itself: players pay an entry fee, an automation
service closes each round on schedule, and verifiable randomness picks the
winner — no trusted operator in the middle.

## What was built

- `src/Lottery.sol` — players enter by paying an ERC-20 entrance fee (test
  USDC with 6 decimals in the tests, via the Assignment 4 `BootcampToken`).
  It exposes the Chainlink Automation interface
  `checkUpkeep(bytes) -> (bool, bytes)` / `performUpkeep(bytes)`: upkeep is
  due only when the round is `OPEN`, the entry interval has passed, and at
  least one player has entered. `performUpkeep` moves the lottery to
  `CALCULATING` (entries blocked) and requests randomness from a VRF-style
  coordinator interface (`requestRandomWords() -> requestId`). The
  coordinator calls back `rawFulfillRandomWords(requestId, words)` — callable
  only by the coordinator — which pays the winner the entire token balance,
  clears the players, resets the timer, increments the round counter, and
  opens the next round.
- `src/MockVRFCoordinator.sol` — a local stand-in for Chainlink VRF. Its
  `fulfill(lottery, word)` delivers a chosen word so tests can drive the full
  request/callback flow deterministically.

## Run the tests

```bash
forge test --match-path "assignments/09-*/test/*" -vv
```

## What the tests prove

- Entering pays the fee into the lottery and records the player.
- `checkUpkeep` is false before the interval, false with no players, and true
  after the interval with players entered.
- `performUpkeep` requests randomness, switches to `CALCULATING`, and blocks
  further entries; calling it when upkeep is not due reverts.
- Fulfilling randomness pays the winner the whole pot, clears the players,
  and opens the next round; only the coordinator can fulfil.
- A second round is fully playable end to end, with its own timer.

## Real-network notes (honest)

The local mock proves the flow only — whoever calls `fulfill` picks the word,
so it is **not** secure randomness, and nothing here has been deployed to a
testnet. A real deployment needs the network-specific Chainlink VRF
coordinator address and keyHash (gas lane), a funded VRF subscription with
this contract registered as a consumer, and a Chainlink Automation upkeep
registered (and funded) to call `checkUpkeep`/`performUpkeep`. Entry fees
would use the real USDC contract address for that network instead of the
mock token. No secrets or private keys are stored in this repo.

## Test screenshot

![Assignment 09 test results screenshot](docs/test-screenshot.svg)

## Remix IDE screenshot

Compiled and run in Remix IDE (Solidity 0.8.26, Remix VM) using the flattened single-file version at [`remix/09-decentralized-lottery/Assignment09Remix.sol`](../../remix/09-decentralized-lottery/Assignment09Remix.sol): deploy `Assignment09Demo`, call `run()`, then read `result()`.

![Assignment 09 Remix screenshot](docs/remix-screenshot.svg)
