# Assignment 1 — Blockchain Fundamentals

## Objective

Understand what actually happens between pressing "send" in a wallet and a
payment being confirmed in a block, using Bitcoin as the base model, and then
see how Ethereum extends that model with programmable smart contracts.

## Tracing a Bitcoin payment: wallet → confirmed block

Say Alice pays Bob 0.5 BTC.

### 1. The wallet builds and signs a transaction

- Alice's wallet does **not** hold coins; it holds **private keys**. The coins
  themselves are entries on the public ledger: unspent transaction outputs
  (UTXOs) locked to addresses Alice controls.
- The wallet picks UTXOs worth at least 0.5 BTC plus a fee, and builds a
  transaction with **inputs** (the UTXOs being spent) and **outputs** (0.5 BTC
  to Bob's address, and usually "change" back to a fresh address of Alice's).
- For each input, the wallet creates a **digital signature** with the private
  key for that UTXO's address. The signature proves Alice authorised this
  exact spend — it commits to the outputs, so nobody can redirect the money
  after signing — without revealing the private key. Anyone can verify the
  signature against her public key/address.

### 2. Broadcast and the mempool

- The signed transaction is broadcast to the peer-to-peer network. Every node
  that receives it checks it (below) and, if valid, keeps it in its
  **mempool**: a waiting room of unconfirmed transactions, and relays it to
  its peers.
- The transaction is **not** final yet. Bob can see it in the mempool, but it
  could still be dropped, or replaced by a conflicting transaction spending
  the same UTXOs (a double-spend attempt). The fee Alice attached (inputs
  minus outputs) is her bid for block space: miners generally pick the
  highest fee-per-byte transactions first.

### 3. Node validation checks

Every full node independently validates the transaction before relaying or
accepting it. The main checks:

- **Syntax and size**: well-formed, within size limits, outputs are
  non-negative and not dust.
- **Inputs exist and are unspent**: each referenced UTXO is in the node's
  UTXO set (not already spent, not invented).
- **Signatures verify**: each input's signature/script proves the spender is
  authorised for that UTXO.
- **No money created**: total output value ≤ total input value; the
  difference is the fee. (The only exception is the coinbase transaction,
  below.)
- **No double-spend within the mempool/block**: the same UTXO cannot be
  spent twice.

A transaction that fails any check is rejected and not relayed. There is no
central approver — validity is defined by rules every node enforces locally.

### 4. Mining: proof-of-work and the block reward

- A miner assembles a candidate block: a **coinbase transaction** first,
  then chosen mempool transactions (including Alice's, if her fee is
  competitive). The block header contains the **previous block's hash**, a
  Merkle root committing to all transactions in the block, a timestamp, the
  difficulty target, and a **nonce**.
- **Proof-of-work**: the miner repeatedly hashes the header, changing the
  nonce (and other fields), until the hash is numerically below the target.
  Finding such a hash is expensive (trillions of tries at modern difficulty,
  which retargets every 2,016 blocks to keep ~10-minute blocks), but
  verifying it is one hash. This asymmetry is what makes rewriting history
  costly.
- The coinbase pays the miner the **block reward** (newly issued BTC, halving
  roughly every four years — 3.125 BTC per block since April 2024) **plus**
  all fees from the block's transactions. This is the only way new BTC is
  created, and nodes reject a block whose coinbase claims more than allowed.
- The winning miner broadcasts the block; nodes validate everything again —
  proof-of-work meets the target, every transaction is valid against the
  UTXO set, the coinbase amount is legal — and if it passes, they append it
  to their chain and remove its transactions from their mempools. Alice's
  payment now has **1 confirmation**.

### 5. Confirmations and finality

- Each further block built on top adds a confirmation. To reverse Alice's
  payment, an attacker would have to redo the proof-of-work for her block
  **and every block after it**, then outpace the honest chain — exponentially
  harder with each confirmation. That is why "6 confirmations" (~1 hour) is
  the conventional point where a Bitcoin payment is treated as settled.
- Bitcoin finality is **probabilistic**, not absolute: the chain with the
  most cumulative work wins, and short reorganisations ("reorgs") of one or
  two blocks do occasionally happen when two miners find blocks at nearly
  the same time.

## How Ethereum extends this

Ethereum keeps the same skeleton — signed transactions, a mempool, blocks
linked by hashes, nodes validating everything — and generalises what a
transaction can do:

- **Accounts instead of UTXOs**: Ethereum tracks balances per account, plus a
  per-account **nonce** (transaction count) that prevents replay. An account
  is either an externally owned account (controlled by a private key, like a
  wallet) or a **contract account** (controlled by code).
- **The EVM (Ethereum Virtual Machine)**: a transaction can deploy bytecode or
  call a function on a deployed contract. Every node executes the same code
  and must arrive at the same result — that deterministic re-execution is
  what "the network runs your contract" means. Contracts have persistent
  **state** (storage slots) that transactions read and write; the block header
  commits to the whole state via a state root hash.
- **Gas**: computation and storage are metered in gas so loops and heavy
  operations cannot DoS the network. The sender sets a gas limit and a price
  per gas; they pay for gas actually used, and if execution runs out of gas
  the transaction reverts (state changes undone) but the fee is still paid.
  This replaces Bitcoin's fee-per-byte with fee-per-computation.
- **Events/logs**: contracts emit logs that are stored with the transaction
  receipt — cheap, append-only signals for off-chain apps, but not readable
  by other contracts.
- **Consensus**: Ethereum mainnet no longer uses proof-of-work; since "The
  Merge" (2022) validators stake ETH and propose/attest blocks under
  proof-of-stake, and finality is economic — after ~2 epochs (~13 minutes)
  a checkpoint is finalised, and reverting it would require destroying at
  least a third of all staked ETH. Block times are ~12 seconds instead of
  ~10 minutes.

So: Bitcoin's chain secures a ledger of who owns what; Ethereum's chain
secures a shared computer whose state includes balances **and** programs.
Every later assignment in this repo is a program running on that computer.

## What was built here

`src/HashChainDemo.sol` — a minimal, append-only hash chain on Ethereum that
models just the **linking** idea from step 4:

- A `Block` struct: `prevHash`, `dataHash`, `nonce`, `hash`.
- The constructor creates the genesis block (prevHash = zero).
- `appendBlock(bytes32 dataHash)` appends a block whose hash is
  `keccak256(prevHash, dataHash, nonce)`.
- `blockCount()` and `getBlock(index)` expose the chain.
- `verifyChain()` recomputes every hash and checks every link back to
  genesis; `computeHash(...)` is exposed so anyone can recompute a hash.

## Run the tests

From the repo root:

```bash
forge test --match-path "assignments/01-*/test/*" -vv
```

## What the tests prove

- **Genesis + second block link**: after deployment there is exactly one
  block with a zero `prevHash`; appending a block makes its `prevHash` equal
  the genesis hash, stores the data hash, and the stored hash equals the
  recomputed `keccak256(prevHash, dataHash, nonce)`. `verifyChain()` passes.
- **Tampering is detectable**: recomputing the second block's hash with
  altered data ("10 BTC" instead of "1 BTC") produces a different hash from
  the stored one — the same reason rewriting a Bitcoin block breaks every
  link after it.

## Honest notes

- This is a teaching model of hash linking only. There is no mining, no
  difficulty target, no Merkle tree, no signatures and no consensus; the
  "nonce" is just the block height. Anyone can append a block.
- In real chains the data itself (transactions) lives in the block; here only
  a hash of the data is stored, which is enough to demonstrate commitment.

## Test screenshot

![Assignment 01 test results screenshot](docs/test-screenshot.svg)

## Remix IDE screenshot

Compiled and run in Remix IDE (Solidity 0.8.26, Remix VM) using the flattened single-file version at [`remix/01-blockchain-fundamentals/Assignment01Remix.sol`](../../remix/01-blockchain-fundamentals/Assignment01Remix.sol): deploy `Assignment01Demo`, call `run()`, then read `result()`.

![Assignment 01 Remix screenshot](docs/remix-screenshot.svg)
