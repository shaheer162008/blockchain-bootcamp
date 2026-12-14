# Assignment 14 — Low-Level Call

## Objective

Understand `address.call`: how to call another contract without an interface,
how to read its raw return data, and why a failed low-level call does **not**
revert your contract.

## What was built

`src/LowLevelCall.sol` contains two contracts:

- **`CallTarget`** — a minimal target with `uint256 public value` (storage
  slot 0) and `setValue(uint256)` which stores and returns the new value.
- **`Caller`** — calls the target the low-level way:
  - `callSetValue(address target, uint256 newValue)` builds the calldata by
    hand with `abi.encodeWithSignature("setValue(uint256)", newValue)`, then
    runs `target.call(payload)`. It returns `(bool success, bytes returnData)`
    and stores the outcome in `lastSuccess`.
  - `callFunction(address target, bytes data)` is the generic version: any
    target, any pre-built calldata.

### Key ideas

- **Interface call vs `call`** — with an interface
  (`CallTarget(target).setValue(1)`) Solidity checks the target has code,
  decodes the return value for you, and **reverts your transaction** if the
  callee reverts. With `target.call(payload)` none of that happens: you get a
  `success` flag and raw bytes, and execution continues either way.
- **Return data** — `returnData` is ABI-encoded bytes. For a `uint256` return
  you recover it with `abi.decode(returnData, (uint256))`. On failure it
  holds the callee's revert data (or is empty, e.g. for a missing function).
- **Gas forwarding** — `call` forwards *all* remaining gas by default
  (subject to the EIP-150 63/64 rule). You can cap it with
  `target.call{gas: 50_000}(payload)`, and attach ETH with
  `target.call{value: 1 ether}(payload)`. Because the callee gets almost all
  your gas, never `call` an untrusted contract while holding state it could
  reenter — checks-effects-interactions still applies.
- **Always check `success`** — ignoring the flag is a classic bug: the call
  may have failed silently while your contract carries on as if it worked
  (this is how ETH sends via `.send()`/unchecked `call` lose money). Here the
  result is both returned and recorded in `lastSuccess`.

## Run the tests

```bash
forge test --match-path "assignments/14-*/test/*" -vv
```

## What the tests prove

- `callSetValue` returns `success == true`, `lastSuccess` is stored, and
  `abi.decode(returnData, (uint256))` equals the value that was set.
- The target's raw storage slot 0 (read with `vm.load`) holds the new value,
  proving the write really landed in the target.
- Calling a non-existent function returns `success == false` with empty
  return data **without reverting the caller**, and the target's storage is
  untouched.
- The generic `callFunction` works for an arbitrary payload.

## Test screenshot

![Assignment 14 test results screenshot](docs/test-screenshot.svg)

## Remix IDE screenshot

Compiled and run in Remix IDE (Solidity 0.8.26, Remix VM) using the flattened single-file version at [`remix/14-low-level-call/Assignment14Remix.sol`](../../remix/14-low-level-call/Assignment14Remix.sol): deploy `Assignment14Demo`, call `run()`, then read `result()`.

![Assignment 14 Remix screenshot](docs/remix-screenshot.svg)
