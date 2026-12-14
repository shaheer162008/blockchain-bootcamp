// SPDX-License-Identifier: MIT
pragma solidity ^0.8.26;

import {TestBase} from "../../00-shared/TestBase.sol";
import {Logic, DelegateCaller} from "../src/DelegateCall.sol";

contract DelegateCallTest is TestBase {
    Logic internal logic;
    DelegateCaller internal caller;
    address internal alice = address(0xA11CE);

    function setUp() public {
        logic = new Logic();
        caller = new DelegateCaller();
    }

    function test_DelegateCallWritesCallerStorage() public {
        vm.prank(alice);
        bool success = caller.delegateSetValue(address(logic), 42);

        assertTrue(success, "delegatecall reported success");
        assertEq(caller.value(), 42, "caller's value was updated by logic code");
        // msg.sender is preserved across delegatecall: it is alice, NOT the
        // DelegateCaller contract (a plain call would have made it the caller).
        assertEq(caller.lastSender(), alice, "lastSender is the original user, msg.sender preserved");
    }

    function test_LogicStorageUnchanged() public {
        vm.prank(alice);
        caller.delegateSetValue(address(logic), 42);

        assertEq(logic.value(), 0, "logic contract's own value untouched");
        assertEq(logic.lastSender(), address(0), "logic contract's own lastSender untouched");

        // Same proof at the raw slot level: slot 0 changed only on the caller.
        bytes32 callerSlot0 = vm.load(address(caller), bytes32(uint256(0)));
        bytes32 logicSlot0 = vm.load(address(logic), bytes32(uint256(0)));
        assertEq(uint256(callerSlot0), 42, "caller slot 0 holds the new value");
        assertEq(uint256(logicSlot0), 0, "logic slot 0 still zero");
    }

    function test_SecondUserOverwritesSender() public {
        address bob = address(0xB0B);
        vm.prank(alice);
        caller.delegateSetValue(address(logic), 1);
        vm.prank(bob);
        caller.delegateSetValue(address(logic), 2);

        assertEq(caller.value(), 2, "value overwritten by second delegatecall");
        assertEq(caller.lastSender(), bob, "lastSender tracks the latest original user");
        assertEq(logic.value(), 0, "logic storage still untouched after repeated calls");
    }
}
