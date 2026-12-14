# Assignment 7 — Factory Contract

## Objective

Use the factory pattern: one contract that deploys and wires up a complete
project (token + NFT + marketplace from Assignments 4–6) in a single
transaction, so a creator needs no manual setup steps.

## What was built

`src/BootcampFactory.sol`:

- `createProject(name, symbol, initialSupply)` does all of this atomically:
  1. deploys `BootcampToken(name, symbol, 18, initialSupply)`,
  2. deploys `BootcampNFT("<name> NFT", "<symbol>-NFT")`,
  3. deploys `NftMarketplace(token, nft)`,
  4. sets the marketplace as the NFT's minter,
  5. transfers NFT ownership to the creator,
  6. transfers the full initial token supply to the creator (it is minted
     to the factory first, because the factory is the deployer, then
     forwarded in the same transaction),
  7. transfers token ownership to the creator, so they control future
     minting,
  8. records the project and emits `ProjectCreated`.
- Projects are stored per creator as `Project { token, nft, marketplace }`
  structs, readable via `getProjectCount(creator)`, `getProjects(creator)`
  and `getProject(creator, index)`.

Because everything happens in one transaction, there is no window where a
half-wired project exists: either the creator gets a working
token + NFT + marketplace, or the transaction reverts and nothing is
deployed.

## Run the tests

From the repo root:

```bash
forge test --match-path "assignments/07-*/test/*" -vv
```

## What the tests prove

- **Wiring works end-to-end**: Alice creates a project with a 1,000-token
  supply and immediately holds all 1,000 tokens, owns both the token and
  NFT contracts, and the marketplace is the NFT minter pointing at the right
  token/NFT. With no extra setup she approves the marketplace for 5 tokens,
  buys, and owns the minted NFT (balance 995, marketplace holds 5).
- **Projects are recorded per creator**: Alice creates two projects, Bob
  creates one; counts are 2 / 1 / 0 for Alice / Bob / a stranger, each
  project has fresh contract addresses, and Bob received his own initial
  supply.

## Honest notes

- The factory keeps no admin rights over created projects — after
  `createProject`, ownership belongs entirely to the creator. The factory is
  only a deployer and a registry.
- Deploying three contracts in one transaction costs noticeably more gas
  than a single deployment (see the gas figures in `-vv` output). That is
  the trade-off for one-click setup; clones/proxies would be cheaper but
  add complexity beyond this assignment.

## Test screenshot

![Assignment 07 test results screenshot](docs/test-screenshot.svg)

## Remix IDE screenshot

Compiled and run in Remix IDE (Solidity 0.8.26, Remix VM) using the flattened single-file version at [`remix/07-factory-contract/Assignment07Remix.sol`](../../remix/07-factory-contract/Assignment07Remix.sol): deploy `Assignment07Demo`, call `run()`, then read `result()`.

![Assignment 07 Remix screenshot](docs/remix-screenshot.svg)
