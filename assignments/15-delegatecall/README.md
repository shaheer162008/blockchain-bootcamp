# Assignment 15 — Delegatecall

## Objective

Understand `delegatecall`: executing another contract's **code** against your
own contract's **storage**, and why the storage layouts must match exactly.

## What was built

`src/DelegateCall.sol` contains two contracts with an **identical storage
layout**:

- **`Logic`** — `uint256 public value` (slot 0), `address public lastSender`
  (slot 1), and `setValue(uint256)` which writes both variables.
- **`DelegateCaller`** — declares the same two variables in the same order.
  `delegateSetValue(address logic, uint256 newValue)` runs
  `logic.delegatecall(abi.encodeWithSignature("setValue(uint256)", newValue))`
  and reverts if the delegatecall reports failure.

### Key ideas

- **Code vs context** — a normal `call` runs the callee's code against the
  *callee's* storage, with `msg.sender` set to your contract. A
  `delegatecall` runs the callee's code against the *caller's* storage:
  `address(this)`, the ETH balance and every `SSTORE` belong to the caller,
  while `msg.sender` and `msg.value` are preserved from the original call.
- **Layout must match** — the logic contract's code writes storage **by slot
  number**, not by variable name. If `DelegateCaller` declared its variables
  in a different order (or with different types), `setValue` would silently
  corrupt unrelated state. This is the single most important rule behind
  upgradeable proxies (Assignment 16).
- **Danger of untrusted logic** — delegatecalling code you don't control is
  handing it your contract: it can overwrite *any* of your storage slots
  (including an owner slot) and, historically, `selfdestruct` your contract.
  Only ever delegatecall implementations you deployed and trust — this is
  exactly how the Parity multisig was drained.

## Run the tests

```bash
forge test --match-path "assignments/15-*/test/*" -vv
```

## What the tests prove

- After Alice calls `delegateSetValue`, the **caller's** `value` is updated
  and `lastSender == alice` — proving `msg.sender` is preserved across
  `delegatecall` (a plain call would have recorded the caller contract).
- The **logic contract's own storage is unchanged** (`value == 0`,
  `lastSender == address(0)`), verified both through getters and by reading
  raw slot 0 of each contract with `vm.load`.
- Repeated delegatecalls from different users keep writing caller storage and
  tracking the latest original sender, while logic storage stays untouched.

## Test screenshot

![Assignment 15 test results screenshot](docs/test-screenshot.svg)

## Remix IDE screenshot

Compiled and run in Remix IDE (Solidity 0.8.26, Remix VM) using the flattened single-file version at [`remix/15-delegatecall/Assignment15Remix.sol`](../../remix/15-delegatecall/Assignment15Remix.sol): deploy `Assignment15Demo`, call `run()`, then read `result()`.

![Assignment 15 Remix screenshot](docs/remix-screenshot.svg)
