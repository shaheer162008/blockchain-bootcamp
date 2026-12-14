# Blockchain Bootcamp

All 21 assignments from the Blockchain & Smart Contract Development list, in
**one repository, one folder per assignment, everything on `main`** — each with
its contract(s), Foundry tests that prove the required behaviour, and a README
explaining the concept and how to run its checks.

## Quick start

You only need [Foundry](https://book.getfoundry.sh/getting-started/installation).
There are **no external Solidity dependencies** (no OpenZeppelin, no forge-std,
no git submodules), so a clean clone builds as-is:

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

## Honest notes

- Assignments that normally need a live network (9 Chainlink VRF/Automation,
  20 CCIP, 21 relayer, 8 testnet deploy) are implemented against **local
  mocks/simulations with the same interfaces and flow**, and their READMEs
  explain exactly what to configure for a real testnet deployment. Nothing
  here claims a live testnet transaction that did not happen.
- No private keys or secrets are committed. Deployment commands read keys
  from environment variables.
- These are learning contracts, written dependency-free for clarity. They are
  not audited and should not hold real funds.
