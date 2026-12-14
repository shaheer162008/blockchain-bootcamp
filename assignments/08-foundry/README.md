# Assignment 8 — Foundry Toolchain

## Objective

Learn the Foundry workflow end to end: build, test, run a local chain
(anvil), deploy with a script, and interact with the deployed contract using
`cast` — first locally, then (in principle) on a testnet.

## What was built

- `src/FoundryCounter.sol` — `value` with `increment()` and
  `setValue(uint256)`; the value can never exceed 100, both functions revert
  with `ValueTooLarge` instead of crossing the cap.
- `test/FoundryCounter.t.sol` — success and revert cases.
- `script/DeployFoundryCounter.s.sol` — a `forge script` deploy entry point.
  It uses a minimal hand-written `ScriptBase` that declares the
  `startBroadcast`/`stopBroadcast` cheatcodes at the well-known cheatcode
  address (`0x7109709ECfa91a80626fF3989D68f67F5b1DD12D`) instead of importing
  forge-std, keeping this repo dependency-free. Everything between
  `startBroadcast()` and `stopBroadcast()` becomes real signed transactions
  when the script runs with `--broadcast`; without that flag it only
  simulates.

## Build and test

From the repo root:

```bash
forge build
forge test --match-path "assignments/08-*/test/*" -vv
```

## Deploy locally with anvil

Terminal 1 — start a local chain (it prints 10 funded dev accounts and
their private keys; these are public, well-known test keys for local use
only, never use them anywhere real):

```bash
anvil
```

Terminal 2 — put one of anvil's printed dev keys in an environment variable
(never hard-code a key in a file or commit one), then deploy:

```bash
export PRIVATE_KEY=<one of the private keys anvil printed>
forge script assignments/08-foundry/script/DeployFoundryCounter.s.sol:DeployFoundryCounter \
  --rpc-url http://127.0.0.1:8545 \
  --private-key $PRIVATE_KEY \
  --broadcast
```

The output shows the deployed contract address; call it `$COUNTER` below:

```bash
export COUNTER=<deployed address from the script output>
```

Read state with `cast call` (free, no signature, no gas — see Assignment 2):

```bash
cast call $COUNTER "value()(uint256)" --rpc-url http://127.0.0.1:8545
```

Write state with `cast send` (a signed transaction that costs gas):

```bash
cast send $COUNTER "increment()" --rpc-url http://127.0.0.1:8545 --private-key $PRIVATE_KEY
cast send $COUNTER "setValue(uint256)" 42 --rpc-url http://127.0.0.1:8545 --private-key $PRIVATE_KEY
cast call $COUNTER "value()(uint256)" --rpc-url http://127.0.0.1:8545   # -> 42
```

Try `setValue(uint256)` with `101` to see the revert on a live chain.

## Deploying to a testnet

The same script works against any EVM testnet (e.g. Sepolia). You need a
testnet RPC URL and a wallet funded with testnet ETH from a faucet. Keep
both in environment variables — **never commit a private key or an RPC URL
containing an API key to git** (this repo's `.gitignore` already excludes
`.env`):

```bash
export TESTNET_RPC_URL=<your testnet RPC endpoint>
export PRIVATE_KEY=<private key of a testnet-only wallet>
forge script assignments/08-foundry/script/DeployFoundryCounter.s.sol:DeployFoundryCounter \
  --rpc-url $TESTNET_RPC_URL \
  --private-key $PRIVATE_KEY \
  --broadcast
```

Then interact exactly as locally, swapping the RPC URL:

```bash
cast call $COUNTER "value()(uint256)" --rpc-url $TESTNET_RPC_URL
cast send $COUNTER "increment()" --rpc-url $TESTNET_RPC_URL --private-key $PRIVATE_KEY
```

Safety rules worth forming now: use a separate wallet for testnets that
never holds real funds; double-check the RPC URL/chain before broadcasting
(`cast chain-id --rpc-url $TESTNET_RPC_URL`); and treat any key that has
ever touched a repo, screenshot or chat as compromised.

> Note: no testnet deployment was actually broadcast for this assignment —
> the commands above are the documented procedure, verified locally against
> anvil-style workflow only. Nothing in this repo contains a real key.

## What the tests prove

- `increment()` twice gives 2; `setValue(100)` (the boundary) and
  `setValue(0)` succeed.
- `setValue(101)` reverts and leaves the value unchanged.
- `increment()` at the cap (100) reverts and the value stays 100.

## Honest notes

- The hand-written script base covers only broadcast cheatcodes. Real
  projects usually use forge-std for richer scripting/testing helpers; it is
  omitted here on purpose so a clean clone builds with Foundry alone.
- `forge script` without `--broadcast` is a dry run — a good habit before
  any real deployment.

## Test screenshot

![Assignment 08 test results screenshot](docs/test-screenshot.svg)

## Remix IDE screenshot

Compiled and run in Remix IDE (Solidity 0.8.26, Remix VM) using the flattened single-file version at [`remix/08-foundry/Assignment08Remix.sol`](../../remix/08-foundry/Assignment08Remix.sol): deploy `Assignment08Demo`, call `run()`, then read `result()`.

![Assignment 08 Remix screenshot](docs/remix-screenshot.svg)
