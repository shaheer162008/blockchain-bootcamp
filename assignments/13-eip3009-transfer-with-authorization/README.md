# 13 — EIP-3009 Transfer With Authorization

## Objective

Make token transfers gasless for the holder: they sign an authorization
off-chain, and someone else submits it on-chain and pays the gas. This is the
mechanism behind gasless USDC payments.

## What was built

- `src/AuthorizationToken.sol` — extends the Assignment 4 `BootcampToken`
  ERC-20 with EIP-3009. The EIP-712 domain uses the token name and version
  `"1"`, computed dynamically from `block.chainid` and the contract address.
  `transferWithAuthorization(from, to, value, validAfter, validBefore, nonce, v, r, s)`
  checks the validity window (`validAfter < now < validBefore`), that the
  nonce is unused (`authorizationState[from][nonce]`), and that the recovered
  signer is `from`; it then marks the nonce used **before** transferring, so
  the authorization can never be replayed. `cancelAuthorization(nonce, v, r, s)`
  lets the signer cancel an unused authorization. `getDigest(...)` and
  `getCancelDigest(...)` expose the exact digests to sign.

## Run the tests

```bash
forge test --match-path "assignments/13-*/test/*" -vv
```

## What the tests prove

- The holder signs, a **second wallet (relayer)** submits and pays the gas,
  and the balances move holder → recipient; the relayer receives no tokens.
- Replaying the same authorization reverts — paid exactly once.
- An expired authorization and a not-yet-valid authorization both revert.
- An authorization signed by the wrong key (an attacker trying to spend the
  holder's funds) reverts and leaves balances untouched.
- Cancelling an authorization blocks its later execution.

## Real-network notes (honest)

This mirrors how real USDC implements EIP-3009, with two simplifications:
`cancelAuthorization` here takes the authorizer as `msg.sender` (real USDC
takes an explicit `authorizer` parameter, so a relayer can also submit the
cancellation), and there is no `receiveWithAuthorization` variant. On a real
network the relayer still needs ETH for gas and will normally charge a fee or
be sponsored; the holder needs no ETH at all. Authorizations are bearer
instruments until executed — anyone holding the signature can submit it, so
short validity windows matter. No secrets or private keys are stored in this
repo; test keys exist only inside the tests.

## Test screenshot

![Assignment 13 test results screenshot](docs/test-screenshot.svg)

## Remix IDE screenshot

Compiled and run in Remix IDE (Solidity 0.8.26, Remix VM) using the flattened single-file version at [`remix/13-eip3009-transfer-with-authorization/Assignment13Remix.sol`](../../remix/13-eip3009-transfer-with-authorization/Assignment13Remix.sol): deploy `Assignment13Demo`, call `run()`, then read `result()`.

![Assignment 13 Remix screenshot](docs/remix-screenshot.svg)
