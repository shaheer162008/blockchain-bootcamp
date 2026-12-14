# Assignment 5 — ERC-721 NFT

## Objective

Implement the core of the ERC-721 NFT standard from scratch: unique token
IDs, per-token ownership, approvals, and transfers — again with no external
dependencies.

## What was built

`src/BootcampNFT.sol`:

- Constructor: `BootcampNFT(name, symbol)`; the deployer is `owner`.
- `mint(to)` returns the new token ID. IDs start at **1** and increase by
  one per mint, so every NFT is distinct. Only the owner or an authorised
  `minter` can mint — `setMinter(address)` (owner-only) is how the
  marketplace in Assignment 6 gets minting rights without owning the
  contract.
- `ownerOf(tokenId)` returns the current owner and reverts for a token that
  does not exist.
- `transferFrom(from, to, tokenId)` — callable by the token owner, an
  address approved for that token (`approve`), or an operator approved for
  all (`setApprovalForAll`); clears the per-token approval on transfer.
- `balanceOf`, `getApproved`, `isApprovedForAll` views, standard
  `Transfer` / `Approval` / `ApprovalForAll` events, and
  `supportsInterface` reporting ERC-721 (`0x80ac58cd`) and ERC-165
  (`0x01ffc9a7`).
- `transferOwnership(newOwner)` — owner-only, used by the factory in
  Assignment 7.

## Run the tests

From the repo root:

```bash
forge test --match-path "assignments/05-*/test/*" -vv
```

## What the tests prove

- **Mint two distinct IDs and transfer one**: minting twice to Alice yields
  IDs 1 and 2, both owned by her; after she transfers token 1 to Bob,
  `ownerOf(1)` is Bob, `ownerOf(2)` is still Alice, and balances are 1 / 1.
- **A stranger cannot transfer**: Bob cannot move Alice's token without
  approval — it reverts.
- **Nonexistent token reverts**: `ownerOf(999)` reverts rather than
  returning the zero address.

## Honest notes

- Minimal teaching ERC-721: no `safeTransferFrom` receiver checks, no
  `tokenURI`/metadata, no enumeration extension. The ownership/approval core
  that Assignments 6 and 7 rely on is complete.
- Minting is permissioned (owner or one minter). There is no supply cap and
  no public mint price — the marketplace in Assignment 6 adds the payment
  layer on top.

## Test screenshot

![Assignment 05 test results screenshot](docs/test-screenshot.svg)

## Remix IDE screenshot

Compiled and run in Remix IDE (Solidity 0.8.26, Remix VM) using the flattened single-file version at [`remix/05-erc721-nft/Assignment05Remix.sol`](../../remix/05-erc721-nft/Assignment05Remix.sol): deploy `Assignment05Demo`, call `run()`, then read `result()`.

![Assignment 05 Remix screenshot](docs/remix-screenshot.svg)
