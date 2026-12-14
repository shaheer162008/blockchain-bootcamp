// SPDX-License-Identifier: MIT
pragma solidity ^0.8.26;

import {TestBase} from "../../00-shared/TestBase.sol";
import {FoundryCounter} from "../src/FoundryCounter.sol";

contract FoundryCounterTest is TestBase {
    FoundryCounter internal counter;

    function setUp() public {
        counter = new FoundryCounter();
    }

    function test_Increment() public {
        counter.increment();
        counter.increment();
        assertEq(counter.value(), 2, "incremented twice");
    }

    function test_SetValue() public {
        counter.setValue(100);
        assertEq(counter.value(), 100, "boundary value is allowed");
        counter.setValue(0);
        assertEq(counter.value(), 0, "can be reset to zero");
    }

    function test_SetValueAbove100Reverts() public {
        vm.expectRevert();
        counter.setValue(101);
        assertEq(counter.value(), 0, "value unchanged after revert");
    }

    function test_IncrementAtCapReverts() public {
        counter.setValue(100);
        vm.expectRevert();
        counter.increment();
        assertEq(counter.value(), 100, "value stays at the cap");
    }
}
