# Assignment 22 — Escrow Smart Contract Using Upgradeable Proxy

**Student name:** Muhammad Shaheer
**Student ID:** _TODO — add student ID here_

## What is an escrow, and what did sir ask for?

An escrow is a trusted middleman for a deal between people who don't fully
trust each other. The buyer does not pay the seller directly; the money sits
locked in the smart contract until the agreed conditions are fulfilled. That
protects both sides: the seller knows the money exists before delivering, and
the buyer knows the seller cannot run away with it before delivering.

Three roles take part in every deal:

- **Buyer** — creates the escrow, deposits the agreed amount, and releases the
  funds when the goods/service are received.
- **Seller** — accepts the escrow, delivers, and receives the funds on release.
- **Arbitrator** — a neutral third party who settles the deal if buyer and
  seller disagree (dispute): pay the seller, or refund the buyer.

On top of that, the assignment requires the **UUPS upgradeable proxy pattern
(OpenZeppelin)**, deployment with **Foundry**, a **V2 implementation** with a
demonstrated **V1 → V2 upgrade**, and **tests** for the main functionalities.

## How it works

```text
Created ──depositFunds──▶ Funded ──acceptEscrow──▶ Accepted ──releaseFunds──▶ Released
                            │                         │
                            ├────── raiseDispute ─────┴──▶ Disputed ──resolveDispute──▶ Resolved
                            └── refundBuyer ──▶ Refunded        (seller paid OR buyer refunded)
```

- `createEscrow(seller, arbitrator, amount, acceptWindow, description)` — buyer sets the terms.
- `depositFunds(id)` — buyer deposits exactly the agreed amount.
- `acceptEscrow(id)` — seller accepts before the deadline.
- `releaseFunds(id)` — buyer confirms delivery; seller is paid.
- `raiseDispute(id)` — buyer or seller freezes the deal.
- `resolveDispute(id, releaseToSeller)` — arbitrator decides who gets the money.
- `refundBuyer(id)` — seller refunds voluntarily any time, or the buyer
  reclaims alone if the seller never accepted before the deadline.

Safety: state is updated before any ETH transfer, payouts use
checks-effects-interactions plus OpenZeppelin `ReentrancyGuardUpgradeable`,
and every action is restricted to its role.

## Upgradeable proxy (UUPS + OpenZeppelin)

Users always talk to one **ERC1967 proxy** address. The proxy holds all state
and locked funds and delegate-calls the current implementation:

- `src/EscrowV1.sol` — the escrow system above, built on OpenZeppelin
  `Initializable`, `UUPSUpgradeable`, `OwnableUpgradeable` (only the owner can
  authorise upgrades) and `ReentrancyGuardUpgradeable`.
- `src/EscrowV2.sol` — adds a platform fee: when a seller is paid, a
  configurable fee (basis points, capped at 10%) goes to the treasury. Buyer
  refunds are never charged. `initializeV2(treasury, feeBps)` runs atomically
  inside `upgradeToAndCall`, and live escrows/funds survive the upgrade —
  proven by test and by the deployment transcript below.
- OpenZeppelin v5.1.0 is vendored under `lib/openzeppelin` (see its
  `NOTICE.md`), so the project builds from a clean clone with only Foundry.

## Run the tests

```bash
forge test --match-path "assignments/22-*/test/*" -vv
```

11 tests cover: create → deposit → accept → release, double-release revert,
seller voluntary refund, buyer refund after the accept deadline, dispute
resolved to seller, dispute resolved as buyer refund, role access control,
creation validation, V1 → V2 upgrade preserving a live escrow and charging the
fee, non-owner upgrade revert, and fee-free refunds on V2.

## Deploy and upgrade with Foundry

Local (Anvil):

```bash
anvil   # in another terminal; copy one printed private key
export RPC_URL=http://127.0.0.1:8545
export PRIVATE_KEY=<anvil private key>
export OWNER=<deployer address>

forge script assignments/22-escrow-upgradeable-proxy/script/DeployEscrow.s.sol:DeployEscrow \
  --rpc-url $RPC_URL --private-key $PRIVATE_KEY --broadcast
```

Then interact with the **proxy** address using Cast, e.g.
`cast send $PROXY "createEscrow(address,address,uint256,uint256,string)" $SELLER $ARBITRATOR 2000000000000000000 259200 "Laptop sale" --private-key $BUYER_KEY --rpc-url $RPC_URL`.

Upgrade the live proxy to V2 (owner only):

```bash
export PROXY_ADDRESS=<proxy address>
export TREASURY=<treasury address>
export FEE_BPS=250
forge script assignments/22-escrow-upgradeable-proxy/script/UpgradeEscrow.s.sol:UpgradeEscrow \
  --rpc-url $RPC_URL --private-key $PRIVATE_KEY --broadcast
```

The same commands deploy to a testnet by pointing `RPC_URL` at a testnet RPC
and using a funded testnet-only wallet. Never commit a private key.

## Deployment proof

![Escrow deployment and transactions screenshot](docs/deployment-screenshot.svg)

### Remix IDE screenshot

The same contract was also compiled and deployed in Remix IDE (Remix VM,
Solidity 0.8.26): `EscrowDeployer` deployed the V1 implementation
`0x5C9eb5D6a6C2c1B3EFc52255C0b356f116f6f66D` and UUPS proxy
`0xb8f43EC36718ecCb339B75B727736ba14F174d77`, and `version()` through the
proxy returned `1`. Use [`remix/22-escrow-upgradeable-proxy/EscrowRemixFlattened.sol`](../../remix/22-escrow-upgradeable-proxy/EscrowRemixFlattened.sol)
(single file, no imports) to reproduce this in Remix.

![Escrow deployed in Remix IDE](docs/remix-screenshot.svg)

[`docs/deployment-proof.md`](docs/deployment-proof.md) is the full transcript
of a real local deployment run: V1 implementation + proxy deployed, escrow
created/funded/accepted with 2 ETH locked, proxy upgraded to V2 at the same
address, funds released — seller received 1.95 ETH, treasury received the
0.05 ETH (2.5%) fee, proxy ended at 0.
