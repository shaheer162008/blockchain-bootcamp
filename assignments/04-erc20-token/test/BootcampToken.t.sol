// SPDX-License-Identifier: MIT
pragma solidity ^0.8.26;

import {TestBase} from "../../00-shared/TestBase.sol";
import {BootcampToken} from "../src/BootcampToken.sol";

contract BootcampTokenTest is TestBase {
    BootcampToken internal token;
    address internal alice = address(0xA11CE);
    address internal bob = address(0xB0B);
    address internal spender = address(0x59E9DE);

    function setUp() public {
        token = new BootcampToken("Bootcamp Token", "BOOT", 18, 1_000 ether);
    }

    function test_TransferBetweenWallets() public {
        token.transfer(alice, 100 ether);
        assertEq(token.balanceOf(alice), 100 ether, "alice received tokens");
        vm.prank(alice);
        token.transfer(bob, 40 ether);
        assertEq(token.balanceOf(alice), 60 ether, "alice balance after sending");
        assertEq(token.balanceOf(bob), 40 ether, "bob balance after receiving");
    }

    function test_ApproveAndTransferFromLimitedAmount() public {
        token.transfer(alice, 100 ether);
        vm.prank(alice);
        token.approve(spender, 25 ether);
        assertEq(token.allowance(alice, spender), 25 ether, "allowance recorded");

        vm.prank(spender);
        token.transferFrom(alice, bob, 25 ether);
        assertEq(token.balanceOf(bob), 25 ether, "spender moved the approved amount");
        assertEq(token.allowance(alice, spender), 0, "allowance fully spent");

        // One wei beyond the approved limit must revert.
        vm.prank(spender);
        vm.expectRevert();
        token.transferFrom(alice, bob, 1);
    }

    function test_TransferMoreThanBalanceReverts() public {
        vm.prank(alice);
        vm.expectRevert();
        token.transfer(bob, 1 ether);
    }
}
