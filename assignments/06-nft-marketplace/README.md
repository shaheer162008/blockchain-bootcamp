# Assignment 6 — NFT Marketplace

## Objective

Combine Assignments 4 and 5: sell a freshly minted NFT for a fixed price
paid in ERC-20 tokens, using the approve → `transferFrom` pattern that every
real marketplace/checkout contract relies on.

## What was built

`src/NftMarketplace.sol`, importing `BootcampToken` (Assignment 4) and
`BootcampNFT` (Assignment 5) by relative path:

- `PRICE = 5 ether` — 5 tokens at 18 decimals. (The `ether` unit is just
  10^18; no ETH changes hands.)
- Constructor takes the token and NFT contract addresses (both `immutable`).
- `buy()`:
  1. pulls `PRICE` from the buyer with `token.transferFrom(buyer, this, PRICE)`,
  2. mints a new NFT directly to the buyer via `nft.mint(buyer)`,
  3. emits `Purchased(buyer, tokenId, price)` and returns the token ID.
- For step 2 to work, the marketplace must be authorised as the NFT's
  minter (`nft.setMinter(marketplace)` by the NFT owner) — the tests do
  this in `setUp`, and the factory in Assignment 7 does it automatically.

The buyer's side of the flow is two transactions: first
`token.approve(marketplace, 5 ether)`, then `marketplace.buy()`. The
approval is what lets the marketplace move the buyer's tokens; without it,
`transferFrom` reverts and the whole purchase reverts with it (no payment,
no mint — the transaction is atomic).

## Run the tests

From the repo root:

```bash
forge test --match-path "assignments/06-*/test/*" -vv
```

## What the tests prove

Setup: token + NFT + marketplace deployed, marketplace set as NFT minter,
buyer funded with 20 tokens.

- **Buy with exact approval**: buyer approves exactly 5, buys, and ends with
  15 tokens; the marketplace holds 5; `ownerOf(newId)` is the buyer; the
  allowance is fully spent (back to 0).
- **Buy without approval reverts**: no approval, no purchase.
- **Buying twice** (with a 10-token approval) mints two distinct NFTs and
  the marketplace collects 10 tokens.

## Honest notes

- Fixed price, mint-on-buy, no listings, no secondary sales, no royalties,
  and no way to withdraw the collected tokens — a deliberately minimal
  "primary sale" contract. A real marketplace would need all of those plus
  reentrancy care around external calls.
- Payment is taken before minting; because the transaction is atomic, a
  failed mint would revert the payment too, so the buyer cannot pay and
  receive nothing.

## Test screenshot

![Assignment 06 test results screenshot](docs/test-screenshot.svg)

## Remix IDE screenshot

Compiled and run in Remix IDE (Solidity 0.8.26, Remix VM) using the flattened single-file version at [`remix/06-nft-marketplace/Assignment06Remix.sol`](../../remix/06-nft-marketplace/Assignment06Remix.sol): deploy `Assignment06Demo`, call `run()`, then read `result()`.

![Assignment 06 Remix screenshot](docs/remix-screenshot.svg)
