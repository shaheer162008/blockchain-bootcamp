// SPDX-License-Identifier: MIT
pragma solidity ^0.8.26;

import {TestBase} from "../../00-shared/TestBase.sol";
import {MultiSigWallet} from "../src/MultiSigWallet.sol";

/// @notice Arbitrary call target, to prove the wallet can execute calldata.
contract CounterTarget {
    uint256 public count;

    function increment() external {
        count += 1;
    }
}

contract MultiSigWalletTest is TestBase {
    MultiSigWallet internal wallet;

    address internal owner1 = address(0x1001);
    address internal owner2 = address(0x1002);
    address internal owner3 = address(0x1003);
    address internal outsider = address(0xBAD);
    address internal recipient = address(0xBEEF);

    function setUp() public {
        address[] memory owners = new address[](3);
        owners[0] = owner1;
        owners[1] = owner2;
        owners[2] = owner3;
        wallet = new MultiSigWallet(owners, 2);
        vm.deal(address(wallet), 10 ether);
    }

    function _submitPayment(uint256 amount) internal returns (uint256 txId) {
        vm.prank(owner1);
        txId = wallet.submitTransaction(recipient, amount, "");
    }

    function testWalletFundedAndReceivesEth() public {
        assertEq(address(wallet).balance, 10 ether, "wallet funded in setUp");
        vm.deal(address(this), 1 ether);
        (bool ok,) = address(wallet).call{value: 1 ether}("");
        assertTrue(ok, "receive() accepts ETH");
        assertEq(address(wallet).balance, 11 ether, "balance increased");
    }

    function testOneApprovalCannotExecute() public {
        uint256 txId = _submitPayment(1 ether);
        vm.prank(owner1);
        wallet.approveTransaction(txId);

        vm.prank(owner1);
        vm.expectRevert();
        wallet.executeTransaction(txId);
        assertEq(recipient.balance, 0, "nothing was paid");
    }

    function testSameOwnerApprovingTwiceReverts() public {
        uint256 txId = _submitPayment(1 ether);
        vm.prank(owner1);
        wallet.approveTransaction(txId);

        vm.prank(owner1);
        vm.expectRevert();
        wallet.approveTransaction(txId);
    }

    function testTwoDistinctApprovalsExecutePayment() public {
        uint256 txId = _submitPayment(3 ether);
        vm.prank(owner1);
        wallet.approveTransaction(txId);
        vm.prank(owner2);
        wallet.approveTransaction(txId);

        vm.prank(owner3);
        wallet.executeTransaction(txId);

        assertEq(recipient.balance, 3 ether, "recipient paid");
        assertEq(address(wallet).balance, 7 ether, "wallet debited");
        (,,, bool executed, uint256 numApprovals) = wallet.transactions(txId);
        assertTrue(executed, "marked executed");
        assertEq(numApprovals, 2, "two approvals recorded");
    }

    function testReExecuteReverts() public {
        uint256 txId = _submitPayment(1 ether);
        vm.prank(owner1);
        wallet.approveTransaction(txId);
        vm.prank(owner2);
        wallet.approveTransaction(txId);
        vm.prank(owner1);
        wallet.executeTransaction(txId);

        vm.prank(owner2);
        vm.expectRevert();
        wallet.executeTransaction(txId);
        assertEq(recipient.balance, 1 ether, "paid exactly once");
    }

    function testNonOwnerCannotSubmitOrApprove() public {
        vm.prank(outsider);
        vm.expectRevert();
        wallet.submitTransaction(recipient, 1 ether, "");

        uint256 txId = _submitPayment(1 ether);
        vm.prank(outsider);
        vm.expectRevert();
        wallet.approveTransaction(txId);
    }

    function testExecutesArbitraryCalldata() public {
        CounterTarget target = new CounterTarget();
        vm.prank(owner1);
        uint256 txId = wallet.submitTransaction(address(target), 0, abi.encodeWithSignature("increment()"));
        vm.prank(owner1);
        wallet.approveTransaction(txId);
        vm.prank(owner2);
        wallet.approveTransaction(txId);
        vm.prank(owner2);
        wallet.executeTransaction(txId);
        assertEq(target.count(), 1, "calldata executed on target");
    }

    function testConstructorValidation() public {
        address[] memory owners = new address[](3);
        owners[0] = owner1;
        owners[1] = owner2;
        owners[2] = owner3;

        vm.expectRevert();
        new MultiSigWallet(owners, 4); // threshold above owner count

        vm.expectRevert();
        new MultiSigWallet(owners, 0); // zero threshold

        address[] memory dupes = new address[](2);
        dupes[0] = owner1;
        dupes[1] = owner1;
        vm.expectRevert();
        new MultiSigWallet(dupes, 1); // duplicate owner
    }
}
