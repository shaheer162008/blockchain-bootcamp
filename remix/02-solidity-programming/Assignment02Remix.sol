// SPDX-License-Identifier: MIT
// Assignment 02 - flattened single file for Remix IDE (no imports).
// Compile with Solidity 0.8.26, deploy Assignment02Demo, call run(),
// then read result(). Generated with `forge flatten`.
pragma solidity ^0.8.26;

// assignments/02-solidity-programming/src/SimpleStorage.sol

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

// assignments/00-shared/remix-demos/Demo02.sol

contract Assignment02Demo {
    string public result; address public mainContract;
    function run() external {
        SimpleStorage c = new SimpleStorage();
        c.setValue(42);
        require(c.getValue() == 42, "value");
        mainContract = address(c);
        result = "PASS: setValue(42), getValue() = 42";
    }
}

