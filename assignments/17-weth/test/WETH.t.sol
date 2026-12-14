// SPDX-License-Identifier: MIT
pragma solidity ^0.8.26;

import {TestBase} from "../../00-shared/TestBase.sol";
import {WETH} from "../src/WETH.sol";

contract WETHTest is TestBase {
    WETH internal weth;
    address internal alice = address(0xA11CE);
    address internal bob = address(0xB0B);

    function setUp() public {
        weth = new WETH();
        vm.deal(alice, 10 ether);
        vm.deal(bob, 10 ether);
    }

    function test_DepositMintsOneToOne() public {
        vm.prank(alice);
        weth.deposit{value: 2 ether}();

        assertEq(weth.balanceOf(alice), 2 ether, "deposit 2 ETH -> 2 WETH");
        assertEq(weth.totalSupply(), 2 ether, "supply equals wrapped amount");
        assertEq(address(weth).balance, 2 ether, "contract holds the ETH");
        assertEq(alice.balance, 8 ether, "alice ETH reduced by the deposit");
    }

    function test_TransferAndUnwrapPart() public {
        vm.prank(alice);
        weth.deposit{value: 2 ether}();

        vm.prank(alice);
        weth.transfer(bob, 0.5 ether);
        assertEq(weth.balanceOf(alice), 1.5 ether, "alice WETH after transfer");
        assertEq(weth.balanceOf(bob), 0.5 ether, "bob received WETH");

        // Unwrap 0.5 WETH: ETH comes back, supply and balance shrink.
        uint256 ethBefore = alice.balance;
        vm.prank(alice);
        weth.withdraw(0.5 ether);

        assertEq(alice.balance, ethBefore + 0.5 ether, "0.5 ETH returned on unwrap");
        assertEq(weth.balanceOf(alice), 1 ether, "alice WETH burned by unwrap");
        assertEq(weth.totalSupply(), 1.5 ether, "supply reduced by unwrap");
    }

    function test_WithdrawMoreThanBalanceReverts() public {
        vm.prank(alice);
        weth.deposit{value: 1 ether}();

        vm.prank(alice);
        vm.expectRevert();
        weth.withdraw(1 ether + 1);

        vm.prank(bob); // bob holds no WETH at all
        vm.expectRevert();
        weth.withdraw(1);
    }

    function test_TotalSupplyEqualsContractEthBalance() public {
        vm.prank(alice);
        weth.deposit{value: 3 ether}();
        vm.prank(bob);
        weth.deposit{value: 1.25 ether}();
        vm.prank(alice);
        weth.transfer(bob, 1 ether);
        vm.prank(bob);
        weth.withdraw(2 ether);

        assertEq(weth.totalSupply(), address(weth).balance, "invariant: supply == contract ETH balance");
        assertEq(weth.totalSupply(), 2.25 ether, "supply after deposits and one withdrawal");
    }

    function test_ReceiveWrapsPlainEth() public {
        vm.prank(alice);
        (bool success,) = address(weth).call{value: 1 ether}("");

        assertTrue(success, "plain ETH transfer accepted");
        assertEq(weth.balanceOf(alice), 1 ether, "receive() wrapped the ETH 1:1");
    }

    function test_ApproveAndTransferFrom() public {
        vm.prank(alice);
        weth.deposit{value: 2 ether}();
        vm.prank(alice);
        weth.approve(bob, 0.75 ether);

        vm.prank(bob);
        weth.transferFrom(alice, bob, 0.75 ether);

        assertEq(weth.balanceOf(bob), 0.75 ether, "spender moved approved WETH");
        assertEq(weth.allowance(alice, bob), 0, "allowance fully spent");

        vm.prank(bob);
        vm.expectRevert();
        weth.transferFrom(alice, bob, 1);
    }
}
