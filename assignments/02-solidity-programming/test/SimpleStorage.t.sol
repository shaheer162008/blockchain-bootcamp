// SPDX-License-Identifier: MIT
pragma solidity ^0.8.26;

import {TestBase} from "../../00-shared/TestBase.sol";
import {SimpleStorage} from "../src/SimpleStorage.sol";

contract SimpleStorageTest is TestBase {
    SimpleStorage internal store;

    function setUp() public {
        store = new SimpleStorage();
    }

    function test_UpdateAndReadValue() public {
        assertEq(store.getValue(), 0, "starts at zero");

        store.setValue(42);
        assertEq(store.getValue(), 42, "read returns the stored value");
        assertEq(store.value(), 42, "public getter agrees");

        store.setValue(7);
        assertEq(store.getValue(), 7, "second update overwrites the first");
    }

    function test_AnyoneCanUpdate() public {
        vm.prank(address(0xA11CE));
        store.setValue(123);
        assertEq(store.getValue(), 123, "no access control in this assignment");
    }
}
