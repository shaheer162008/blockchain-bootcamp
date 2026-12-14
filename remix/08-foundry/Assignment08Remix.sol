// SPDX-License-Identifier: MIT
// Assignment 08 - flattened single file for Remix IDE (no imports).
// Compile with Solidity 0.8.26, deploy Assignment08Demo, call run(),
// then read result(). Generated with `forge flatten`.
pragma solidity ^0.8.26;

// assignments/08-foundry/src/FoundryCounter.sol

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

// assignments/00-shared/remix-demos/Demo08.sol

contract Assignment08Demo {
    string public result; address public mainContract;
    function run() external {
        FoundryCounter c = new FoundryCounter();
        c.increment(); c.increment(); c.setValue(7);
        require(c.value() == 7, "counter");
        mainContract = address(c);
        result = "PASS: counter increment + setValue(7) in Remix VM";
    }
}

