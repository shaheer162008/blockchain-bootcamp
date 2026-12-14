// SPDX-License-Identifier: MIT
pragma solidity ^0.8.26;

import {TestBase} from "../../00-shared/TestBase.sol";
import {CallTarget, Caller} from "../src/LowLevelCall.sol";

contract LowLevelCallTest is TestBase {
    CallTarget internal target;
    Caller internal caller;

    function setUp() public {
        target = new CallTarget();
        caller = new Caller();
    }

    function test_CallSetValueSucceedsAndReturnsData() public {
        (bool success, bytes memory returnData) = caller.callSetValue(address(target), 42);

        assertTrue(success, "low-level call reported success");
        assertTrue(caller.lastSuccess(), "caller stored lastSuccess = true");
        // Return data is raw ABI bytes: decode it back to the uint256 returned.
        uint256 returned = abi.decode(returnData, (uint256));
        assertEq(returned, 42, "decoded returnData equals the value that was set");
        assertEq(target.value(), 42, "target value updated through the low-level call");
    }

    function test_TargetStorageSlotZeroHoldsNewValue() public {
        caller.callSetValue(address(target), 12345);

        // `value` is the first state variable, so it lives in slot 0.
        bytes32 slot0 = vm.load(address(target), bytes32(uint256(0)));
        assertEq(uint256(slot0), 12345, "slot 0 of target holds the new value");
    }

    function test_CallingMissingFunctionFailsWithoutReverting() public {
        caller.callSetValue(address(target), 7);

        // CallTarget has no such function and no fallback: the low-level call
        // must report success == false instead of reverting this caller.
        bytes memory payload = abi.encodeWithSignature("doesNotExist(uint256)", 1);
        (bool success, bytes memory returnData) = caller.callFunction(address(target), payload);

        assertFalse(success, "calling a non-existent function returns success == false");
        assertFalse(caller.lastSuccess(), "caller stored lastSuccess = false");
        assertEq(returnData.length, 0, "no return data from a missing function");
        assertEq(target.value(), 7, "target storage untouched by the failed call");
    }

    function test_GenericCallFunctionWorks() public {
        bytes memory payload = abi.encodeWithSignature("setValue(uint256)", 99);
        (bool success, bytes memory returnData) = caller.callFunction(address(target), payload);

        assertTrue(success, "generic call succeeded");
        assertEq(abi.decode(returnData, (uint256)), 99, "generic call returned the set value");
        assertEq(target.value(), 99, "target value set via generic call");
    }
}
