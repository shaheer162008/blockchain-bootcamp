# Blockchain Bootcamp

All 21 assignments from the Blockchain & Smart Contract Development list, plus
the Escrow upgradeable-proxy assignment (22), in
**one repository, one folder per assignment, everything on `main`** — each with
its contract(s), Foundry tests that prove the required behaviour, and a README
explaining the concept and how to run its checks.

## Quick start

You only need [Foundry](https://book.getfoundry.sh/getting-started/installation).
There are **no git submodules or install steps**: assignments 1–21 are
dependency-free, and assignment 22's OpenZeppelin v5.1.0 is vendored under
`lib/openzeppelin`, so a clean clone builds as-is:

```bash
git clone https://github.com/shaheer162008/blockchain-bootcamp.git
cd blockchain-bootcamp
forge build
forge test -vv
```

Run a single assignment's checks, e.g. the NFT marketplace:

```bash
forge test --match-path "assignments/06-*/test/*" -vv
```

To also verify the checks in CI, add `.github/workflows/test.yml` with a
workflow that installs Foundry and runs `forge build` + `forge test -vv` on
pushes to `main`. (The automation that pushed this repo did not have GitHub's
workflows permission, so that one file has to be added by the repo owner.)

## Assignments

| # | Folder | What it proves |
|---|--------|----------------|
| 1 | [01-blockchain-fundamentals](assignments/01-blockchain-fundamentals) | Bitcoin payment traced wallet → confirmed block; nodes, miners, and how Ethereum adds smart contracts |
| 2 | [02-solidity-programming](assignments/02-solidity-programming) | Store/update a value, emit an event; reading state vs sending a transaction |
| 3 | [03-fund-me](assignments/03-fund-me) | Accept ETH, record contributors, owner-only withdraw |
| 4 | [04-erc20-token](assignments/04-erc20-token) | ERC-20 transfer, approve + transferFrom with a limited allowance |
| 5 | [05-erc721-nft](assignments/05-erc721-nft) | Mint two NFTs with distinct IDs, transfer one, check `ownerOf` |
| 6 | [06-nft-marketplace](assignments/06-nft-marketplace) | Approve 5 ERC-20, pay the marketplace, receive a newly minted NFT |
| 7 | [07-factory-contract](assignments/07-factory-contract) | Factory deploys token + NFT + marketplace in one transaction, records per creator |
| 8 | [08-foundry](assignments/08-foundry) | Forge build/test (success + revert), Anvil deploy, Cast reads, testnet script |
| 9 | [09-decentralized-lottery](assignments/09-decentralized-lottery) | Test-USDC entries, Chainlink Automation upkeep + VRF draw (mocked locally), payout, next round |
| 10 | [10-multisig-wallet](assignments/10-multisig-wallet) | 3 owners, 2 approvals required, payment executes only once |
| 11 | [11-eip191-signed-data](assignments/11-eip191-signed-data) | Sign a message, recover signer on-chain, tampered message fails |
| 12 | [12-eip712-typed-data](assignments/12-eip712-typed-data) | Typed payment struct signed with chain + contract domain, verified on-chain |
| 13 | [13-eip3009-transfer-with-authorization](assignments/13-eip3009-transfer-with-authorization) | Signed transfer authorization submitted (and gas paid) by a second wallet, usable once |
| 14 | [14-low-level-call](assignments/14-low-level-call) | `call()` success flag, return data, target storage slot |
| 15 | [15-delegatecall](assignments/15-delegatecall) | `delegatecall()` writes caller's storage, preserves `msg.sender` |
| 16 | [16-uups-proxy](assignments/16-uups-proxy) | UUPS counter, upgrade adds a function, same proxy + old value |
| 17 | [17-weth](assignments/17-weth) | Wrap ETH 1:1 into WETH, unwrap part back to ETH |
| 18 | [18-collateral-stablecoin](assignments/18-collateral-stablecoin) | Patrick Collins DSC: collateral, price feed, health factor, liquidation |
| 19 | [19-stablecoin-fee-uups](assignments/19-stablecoin-fee-uups) | Flat $1 mint fee to treasury, introduced via UUPS V1 → V2 upgrade with position preserved |
| 20 | [20-chainlink-ccip-bridge](assignments/20-chainlink-ccip-bridge) | CCIP-style cross-chain token transfer traced by message ID (local router mock) |
| 21 | [21-custom-bridge](assignments/21-custom-bridge) | Burn on source, authorised backend relay, mint on destination, replay-safe transfer IDs |
| 22 | [22-escrow-upgradeable-proxy](assignments/22-escrow-upgradeable-proxy) | Escrow (buyer/seller/arbitrator, dispute, refund) behind an OpenZeppelin UUPS proxy, V1 → V2 upgrade with platform fee |

## Assignment screenshots

### 01 — Blockchain Fundamentals

![Assignment 01 screenshot](assignments/01-blockchain-fundamentals/docs/test-screenshot.svg)

![Assignment 01 Remix screenshot](assignments/01-blockchain-fundamentals/docs/remix-screenshot.svg)

### 02 — Solidity Programming

![Assignment 02 screenshot](assignments/02-solidity-programming/docs/test-screenshot.svg)

![Assignment 02 Remix screenshot](assignments/02-solidity-programming/docs/remix-screenshot.svg)

### 03 — Fund Me

![Assignment 03 screenshot](assignments/03-fund-me/docs/test-screenshot.svg)

![Assignment 03 Remix screenshot](assignments/03-fund-me/docs/remix-screenshot.svg)

### 04 — Erc20 Token

![Assignment 04 screenshot](assignments/04-erc20-token/docs/test-screenshot.svg)

![Assignment 04 Remix screenshot](assignments/04-erc20-token/docs/remix-screenshot.svg)

### 05 — Erc721 Nft

![Assignment 05 screenshot](assignments/05-erc721-nft/docs/test-screenshot.svg)

![Assignment 05 Remix screenshot](assignments/05-erc721-nft/docs/remix-screenshot.svg)

### 06 — Nft Marketplace

![Assignment 06 screenshot](assignments/06-nft-marketplace/docs/test-screenshot.svg)

![Assignment 06 Remix screenshot](assignments/06-nft-marketplace/docs/remix-screenshot.svg)

### 07 — Factory Contract

![Assignment 07 screenshot](assignments/07-factory-contract/docs/test-screenshot.svg)

![Assignment 07 Remix screenshot](assignments/07-factory-contract/docs/remix-screenshot.svg)

### 08 — Foundry

![Assignment 08 screenshot](assignments/08-foundry/docs/test-screenshot.svg)

![Assignment 08 Remix screenshot](assignments/08-foundry/docs/remix-screenshot.svg)

### 09 — Decentralized Lottery

![Assignment 09 screenshot](assignments/09-decentralized-lottery/docs/test-screenshot.svg)

![Assignment 09 Remix screenshot](assignments/09-decentralized-lottery/docs/remix-screenshot.svg)

### 10 — Multisig Wallet

![Assignment 10 screenshot](assignments/10-multisig-wallet/docs/test-screenshot.svg)

![Assignment 10 Remix screenshot](assignments/10-multisig-wallet/docs/remix-screenshot.svg)

### 11 — Eip191 Signed Data

![Assignment 11 screenshot](assignments/11-eip191-signed-data/docs/test-screenshot.svg)

![Assignment 11 Remix screenshot](assignments/11-eip191-signed-data/docs/remix-screenshot.svg)

### 12 — Eip712 Typed Data

![Assignment 12 screenshot](assignments/12-eip712-typed-data/docs/test-screenshot.svg)

![Assignment 12 Remix screenshot](assignments/12-eip712-typed-data/docs/remix-screenshot.svg)

### 13 — Eip3009 Transfer With Authorization

![Assignment 13 screenshot](assignments/13-eip3009-transfer-with-authorization/docs/test-screenshot.svg)

![Assignment 13 Remix screenshot](assignments/13-eip3009-transfer-with-authorization/docs/remix-screenshot.svg)

### 14 — Low Level Call

![Assignment 14 screenshot](assignments/14-low-level-call/docs/test-screenshot.svg)

![Assignment 14 Remix screenshot](assignments/14-low-level-call/docs/remix-screenshot.svg)

### 15 — Delegatecall

![Assignment 15 screenshot](assignments/15-delegatecall/docs/test-screenshot.svg)

![Assignment 15 Remix screenshot](assignments/15-delegatecall/docs/remix-screenshot.svg)

### 16 — Uups Proxy

![Assignment 16 screenshot](assignments/16-uups-proxy/docs/test-screenshot.svg)

![Assignment 16 Remix screenshot](assignments/16-uups-proxy/docs/remix-screenshot.svg)

### 17 — Weth

![Assignment 17 screenshot](assignments/17-weth/docs/test-screenshot.svg)

![Assignment 17 Remix screenshot](assignments/17-weth/docs/remix-screenshot.svg)

### 18 — Collateral Stablecoin

![Assignment 18 screenshot](assignments/18-collateral-stablecoin/docs/test-screenshot.svg)

![Assignment 18 Remix screenshot](assignments/18-collateral-stablecoin/docs/remix-screenshot.svg)

### 19 — Stablecoin Fee Uups

![Assignment 19 screenshot](assignments/19-stablecoin-fee-uups/docs/test-screenshot.svg)

![Assignment 19 Remix screenshot](assignments/19-stablecoin-fee-uups/docs/remix-screenshot.svg)

### 20 — Chainlink Ccip Bridge

![Assignment 20 screenshot](assignments/20-chainlink-ccip-bridge/docs/test-screenshot.svg)

![Assignment 20 Remix screenshot](assignments/20-chainlink-ccip-bridge/docs/remix-screenshot.svg)

### 21 — Custom Bridge

![Assignment 21 screenshot](assignments/21-custom-bridge/docs/test-screenshot.svg)

![Assignment 21 Remix screenshot](assignments/21-custom-bridge/docs/remix-screenshot.svg)

### 22 — Escrow Upgradeable Proxy

![Assignment 22 screenshot](assignments/22-escrow-upgradeable-proxy/docs/deployment-screenshot.svg)

![Assignment 22 Remix IDE screenshot](assignments/22-escrow-upgradeable-proxy/docs/remix-screenshot.svg)

## Layout

```text
assignments/
  00-shared/            minimal test base (cheatcodes + assertions, no forge-std)
  NN-<assignment>/
    src/                contracts
    test/               Foundry tests proving the assignment's checks
    README.md           concept, what was built, how to run, what tests prove
foundry.toml            solc 0.8.26 pinned, src/test both under assignments/
```
