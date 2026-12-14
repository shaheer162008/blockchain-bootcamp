// SPDX-License-Identifier: MIT
pragma solidity ^0.8.26;

/// @title SimpleStorage — the smallest useful stateful contract (Assignment 2).
/// @notice `setValue` is a transaction: it is signed, costs gas, changes
///         on-chain state and emits an event. `getValue` is a read (call):
///         it runs locally on a node, costs no gas and changes nothing.
contract SimpleStorage {
    uint256 public value;

    event ValueChanged(uint256 oldValue, uint256 newValue);

    function setValue(uint256 newValue) external {
        uint256 oldValue = value;
        value = newValue;
        emit ValueChanged(oldValue, newValue);
    }

    function getValue() external view returns (uint256) {
        return value;
    }
}
