// SPDX-License-Identifier: MIT
pragma solidity ^0.8.26;

/// @title FoundryCounter — the contract used to learn the Foundry toolchain (Assignment 8).
/// @notice `value` can never exceed 100: both `setValue` and `increment`
///         revert instead of crossing the cap.
contract FoundryCounter {
    uint256 public constant MAX_VALUE = 100;

    uint256 public value;

    event ValueChanged(uint256 oldValue, uint256 newValue);

    error ValueTooLarge(uint256 attempted, uint256 maximum);

    function increment() external {
        if (value + 1 > MAX_VALUE) revert ValueTooLarge(value + 1, MAX_VALUE);
        uint256 oldValue = value;
        value = oldValue + 1;
        emit ValueChanged(oldValue, value);
    }

    function setValue(uint256 newValue) external {
        if (newValue > MAX_VALUE) revert ValueTooLarge(newValue, MAX_VALUE);
        uint256 oldValue = value;
        value = newValue;
        emit ValueChanged(oldValue, newValue);
    }
}
