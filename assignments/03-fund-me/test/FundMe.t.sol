// SPDX-License-Identifier: MIT
pragma solidity ^0.8.26;

import {TestBase} from "../../00-shared/TestBase.sol";
import {FundMe} from "../src/FundMe.sol";

contract FundMeTest is TestBase {
    FundMe internal fundMe;
    address internal alice = address(0xA11CE);
    address internal bob = address(0xB0B);

    // The test contract deploys FundMe, so it is the owner and must be able
    // to receive the withdrawn ETH.
    receive() external payable {}

    function setUp() public {
        fundMe = new FundMe();
        vm.deal(alice, 10 ether);
        vm.deal(bob, 10 ether);
    }

    function test_MultipleFundersRecorded() public {
        vm.prank(alice);
        fundMe.fund{value: 0.1 ether}();
        vm.prank(bob);
        fundMe.fund{value: 0.25 ether}();
        // Funding twice adds up and does not duplicate the funder entry.
        vm.prank(alice);
        fundMe.fund{value: 0.05 ether}();

        assertEq(fundMe.addressToAmountFunded(alice), 0.15 ether, "alice total recorded");
        assertEq(fundMe.addressToAmountFunded(bob), 0.25 ether, "bob total recorded");
        assertEq(fundMe.getFundersCount(), 2, "two distinct funders");
        assertEq(address(fundMe).balance, 0.4 ether, "contract holds all funding");
    }

    function test_BelowMinimumReverts() public {
        vm.prank(alice);
        vm.expectRevert();
        fundMe.fund{value: 0.009 ether}();
    }

    function test_PlainTransferRoutesToFund() public {
        vm.prank(alice);
        (bool success,) = address(fundMe).call{value: 0.1 ether}("");
        assertTrue(success, "receive() accepted the transfer");
        assertEq(fundMe.addressToAmountFunded(alice), 0.1 ether, "transfer recorded as funding");

        vm.prank(bob);
        (bool fallbackSuccess,) = address(fundMe).call{value: 0.1 ether}(hex"deadbeef");
        assertTrue(fallbackSuccess, "fallback() accepted the call");
        assertEq(fundMe.addressToAmountFunded(bob), 0.1 ether, "fallback call recorded as funding");
    }

    function test_NonOwnerWithdrawReverts() public {
        vm.prank(alice);
        fundMe.fund{value: 0.1 ether}();

        vm.prank(alice);
        vm.expectRevert();
        fundMe.withdraw();
    }

    function test_OwnerWithdrawDrainsAndResets() public {
        vm.prank(alice);
        fundMe.fund{value: 0.1 ether}();
        vm.prank(bob);
        fundMe.fund{value: 0.25 ether}();

        uint256 ownerBefore = address(this).balance;
        fundMe.withdraw(); // caller is the test contract, the owner

        assertEq(address(fundMe).balance, 0, "contract drained");
        assertEq(address(this).balance, ownerBefore + 0.35 ether, "owner received the full balance");
        assertEq(fundMe.addressToAmountFunded(alice), 0, "alice record reset");
        assertEq(fundMe.addressToAmountFunded(bob), 0, "bob record reset");
        assertEq(fundMe.getFundersCount(), 0, "funders list cleared");
    }
}
