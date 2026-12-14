// SPDX-License-Identifier: MIT
pragma solidity ^0.8.26;

/// @title DelegateCall — running another contract's code in your own storage (Assignment 15).
/// @notice `delegatecall` executes the callee's code, but every storage read/write,
///         `address(this)` and the ETH balance belong to the CALLER. `msg.sender`
///         and `msg.value` are also preserved from the original call.
/// @dev Both contracts MUST declare an identical storage layout, because the
///      logic contract's code writes slots by position, not by variable name.

/// @notice The logic whose code will be borrowed via delegatecall.
contract Logic {
    uint256 public value; // slot 0
    address public lastSender; // slot 1

    function setValue(uint256 newValue) external returns (uint256) {
        value = newValue;
        lastSender = msg.sender;
        return newValue;
    }
}

/// @notice Borrows `Logic`'s code; the writes land in THIS contract's storage.
contract DelegateCaller {
    // Identical layout to Logic — this is the whole point of the exercise.
    uint256 public value; // slot 0
    address public lastSender; // slot 1

    error DelegateCallFailed();

    function delegateSetValue(address logic, uint256 newValue) external returns (bool success) {
        bytes memory payload = abi.encodeWithSignature("setValue(uint256)", newValue);
        bytes memory returnData;
        (success, returnData) = logic.delegatecall(payload);
        if (!success) revert DelegateCallFailed();
        // returnData holds the ABI-encoded uint256 that Logic.setValue returned;
        // it is available here if the caller wants it, but we only need success.
        returnData;
    }
}
