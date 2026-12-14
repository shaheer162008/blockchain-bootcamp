// SPDX-License-Identifier: MIT
// Assignment 14 - flattened single file for Remix IDE (no imports).
// Compile with Solidity 0.8.26, deploy Assignment14Demo, call run(),
// then read result(). Generated with `forge flatten`.
pragma solidity ^0.8.26;

// assignments/14-low-level-call/src/LowLevelCall.sol

/// @title LowLevelCall — calling another contract with `address.call` (Assignment 14).
/// @notice A normal interface call reverts the caller if the callee reverts.
///         A low-level `call` instead returns a `success` flag plus the raw
///         return data, so the caller decides how to handle failure.

/// @notice The contract being called. `value` sits in storage slot 0.
contract CallTarget {
    uint256 public value; // slot 0

    function setValue(uint256 newValue) external returns (uint256) {
        value = newValue;
        return newValue;
    }
}

/// @notice Calls `CallTarget` (or anything) through low-level `call`.
contract Caller {
    /// @notice Outcome of the most recent low-level call made by this contract.
    bool public lastSuccess;

    /// @notice Set `target`'s value via `target.call(...)` instead of an interface.
    /// @return success Whether the callee executed without reverting.
    /// @return returnData The raw bytes the callee returned (ABI-encoded).
    function callSetValue(address target, uint256 newValue) external returns (bool success, bytes memory returnData) {
        // The calldata is built by hand: 4-byte selector + ABI-encoded args.
        bytes memory payload = abi.encodeWithSignature("setValue(uint256)", newValue);
        (success, returnData) = target.call(payload);
        lastSuccess = success;
    }

    /// @notice Call any function on any target with pre-built calldata.
    /// @dev If the function does not exist (and the target has no fallback),
    ///      `success` is false and this contract does NOT revert.
    function callFunction(address target, bytes memory data) external returns (bool success, bytes memory returnData) {
        (success, returnData) = target.call(data);
        lastSuccess = success;
    }
}

// assignments/00-shared/remix-demos/Demo14.sol

contract Assignment14Demo {
    string public result; address public mainContract;
    function run() external {
        CallTarget t = new CallTarget();
        Caller c = new Caller();
        (bool ok, bytes memory ret) = c.callSetValue(address(t), 99);
        require(ok && abi.decode(ret, (uint256)) == 99 && t.value() == 99, "call");
        mainContract = address(c);
        result = "PASS: low-level call() success=true, target value=99";
    }
}

