// SPDX-License-Identifier: MIT
pragma solidity ^0.8.26;

import {TestBase} from "../../00-shared/TestBase.sol";
import {ERC1967Proxy} from "@openzeppelin/contracts/proxy/ERC1967/ERC1967Proxy.sol";
import {EscrowV1} from "../src/EscrowV1.sol";
import {EscrowV2} from "../src/EscrowV2.sol";

contract EscrowTest is TestBase {
    EscrowV1 internal escrow; // proxy, viewed as V1
    address internal proxy;
    address internal owner = address(0x0A11E2);
    address internal buyer = address(0xB07E2);
    address internal seller = address(0x5E11E2);
    address internal arbitrator = address(0xA2B17);
    address internal treasury = address(0x72EA5);
    address internal stranger = address(0x57A9);
    uint256 internal constant AMOUNT = 2 ether;

    function setUp() public {
        EscrowV1 impl = new EscrowV1();
        ERC1967Proxy p = new ERC1967Proxy(address(impl), abi.encodeCall(EscrowV1.initialize, (owner)));
        proxy = address(p);
        escrow = EscrowV1(proxy);
        vm.deal(buyer, 10 ether);
        vm.deal(seller, 1 ether);
    }

    function _createAndFund() internal returns (uint256 id) {
        vm.prank(buyer);
        id = escrow.createEscrow(seller, arbitrator, AMOUNT, 3 days, "Laptop sale");
        vm.prank(buyer);
        escrow.depositFunds{value: AMOUNT}(id);
    }

    function _createFundAccept() internal returns (uint256 id) {
        id = _createAndFund();
        vm.prank(seller);
        escrow.acceptEscrow(id);
    }

    // ------------------------------------------------------------ happy path

    function test_CreateDepositAcceptRelease() public {
        uint256 sellerBefore = seller.balance;
        uint256 id = _createFundAccept();
        assertEq(uint256(escrow.getEscrow(id).state), uint256(EscrowV1.State.Accepted), "accepted state");
        assertEq(proxy.balance, AMOUNT, "funds locked in proxy");

        vm.prank(buyer);
        escrow.releaseFunds(id);

        assertEq(seller.balance, sellerBefore + AMOUNT, "seller paid in full");
        assertEq(proxy.balance, 0, "proxy drained");
        assertEq(uint256(escrow.getEscrow(id).state), uint256(EscrowV1.State.Released), "released state");
    }

    function test_DoubleReleaseReverts() public {
        uint256 id = _createFundAccept();
        vm.prank(buyer);
        escrow.releaseFunds(id);
        vm.prank(buyer);
        vm.expectRevert();
        escrow.releaseFunds(id);
    }

    // ---------------------------------------------------------------- refund

    function test_SellerVoluntaryRefund() public {
        uint256 buyerBefore = buyer.balance;
        uint256 id = _createAndFund();
        vm.prank(seller);
        escrow.refundBuyer(id);
        assertEq(buyer.balance, buyerBefore, "buyer made whole");
        assertEq(uint256(escrow.getEscrow(id).state), uint256(EscrowV1.State.Refunded), "refunded state");
    }

    function test_BuyerRefundAfterAcceptDeadline() public {
        uint256 id = _createAndFund();
        // Too early: seller still has time to accept.
        vm.prank(buyer);
        vm.expectRevert();
        escrow.refundBuyer(id);
        // After the deadline the buyer can reclaim alone, seller can no longer accept.
        vm.warp(block.timestamp + 3 days + 1);
        vm.prank(seller);
        vm.expectRevert();
        escrow.acceptEscrow(id);
        uint256 buyerBefore = buyer.balance;
        vm.prank(buyer);
        escrow.refundBuyer(id);
        assertEq(buyer.balance, buyerBefore + AMOUNT, "buyer refunded after timeout");
    }

    // --------------------------------------------------------------- dispute

    function test_DisputeResolvedToSeller() public {
        uint256 sellerBefore = seller.balance;
        uint256 id = _createFundAccept();
        vm.prank(buyer);
        escrow.raiseDispute(id);
        // Funds are frozen: buyer cannot release during dispute.
        vm.prank(buyer);
        vm.expectRevert();
        escrow.releaseFunds(id);
        vm.prank(arbitrator);
        escrow.resolveDispute(id, true);
        assertEq(seller.balance, sellerBefore + AMOUNT, "arbitrator paid seller");
        assertEq(uint256(escrow.getEscrow(id).state), uint256(EscrowV1.State.Resolved), "resolved state");
    }

    function test_DisputeResolvedRefundBuyer() public {
        uint256 id = _createFundAccept();
        uint256 buyerBefore = buyer.balance;
        vm.prank(seller);
        escrow.raiseDispute(id);
        vm.prank(arbitrator);
        escrow.resolveDispute(id, false);
        assertEq(buyer.balance, buyerBefore + AMOUNT, "arbitrator refunded buyer");
    }

    // ---------------------------------------------------------- access control

    function test_OnlyRightRolesCanAct() public {
        vm.prank(buyer);
        uint256 id = escrow.createEscrow(seller, arbitrator, AMOUNT, 3 days, "x");
        // Stranger cannot deposit for the buyer; wrong amount reverts too.
        vm.deal(stranger, 5 ether);
        vm.prank(stranger);
        vm.expectRevert();
        escrow.depositFunds{value: AMOUNT}(id);
        vm.prank(buyer);
        vm.expectRevert();
        escrow.depositFunds{value: 1 ether}(id);
        vm.prank(buyer);
        escrow.depositFunds{value: AMOUNT}(id);
        // Only seller accepts, only buyer releases, only arbitrator resolves.
        vm.prank(buyer);
        vm.expectRevert();
        escrow.acceptEscrow(id);
        vm.prank(seller);
        escrow.acceptEscrow(id);
        vm.prank(seller);
        vm.expectRevert();
        escrow.releaseFunds(id);
        vm.prank(stranger);
        vm.expectRevert();
        escrow.raiseDispute(id);
        vm.prank(buyer);
        escrow.raiseDispute(id);
        vm.prank(buyer);
        vm.expectRevert();
        escrow.resolveDispute(id, false);
    }

    function test_CreateValidation() public {
        vm.prank(buyer);
        vm.expectRevert();
        escrow.createEscrow(address(0), arbitrator, AMOUNT, 3 days, "x");
        vm.prank(buyer);
        vm.expectRevert();
        escrow.createEscrow(seller, seller, AMOUNT, 3 days, "x"); // arbitrator == seller
        vm.prank(buyer);
        vm.expectRevert();
        escrow.createEscrow(seller, arbitrator, 0, 3 days, "x");
    }

    // ---------------------------------------------------------------- upgrade

    function test_UpgradeV1ToV2PreservesLiveEscrowAndAddsFee() public {
        // A live, accepted escrow with locked funds exists before the upgrade.
        uint256 id = _createFundAccept();
        assertEq(escrow.version(), 1, "starts on V1");

        EscrowV2 implV2 = new EscrowV2();
        vm.prank(owner);
        escrow.upgradeToAndCall(address(implV2), abi.encodeCall(EscrowV2.initializeV2, (treasury, 250))); // 2.5% fee

        EscrowV2 escrowV2 = EscrowV2(proxy);
        assertEq(escrowV2.version(), 2, "now on V2, same proxy address");
        EscrowV1.Escrow memory e = escrowV2.getEscrow(id);
        assertEq(e.buyer, buyer, "buyer preserved");
        assertEq(e.amount, AMOUNT, "amount preserved");
        assertEq(uint256(e.state), uint256(EscrowV1.State.Accepted), "state preserved");
        assertEq(proxy.balance, AMOUNT, "locked funds preserved");

        uint256 sellerBefore = seller.balance;
        vm.prank(buyer);
        escrowV2.releaseFunds(id);
        uint256 fee = (AMOUNT * 250) / 10_000;
        assertEq(treasury.balance, fee, "treasury got 2.5% fee");
        assertEq(seller.balance, sellerBefore + AMOUNT - fee, "seller got amount minus fee");
    }

    function test_OnlyOwnerCanUpgrade() public {
        EscrowV2 implV2 = new EscrowV2();
        vm.prank(stranger);
        vm.expectRevert();
        escrow.upgradeToAndCall(address(implV2), abi.encodeCall(EscrowV2.initializeV2, (treasury, 100)));
    }

    function test_V2RefundChargesNoFee() public {
        EscrowV2 implV2 = new EscrowV2();
        vm.prank(owner);
        escrow.upgradeToAndCall(address(implV2), abi.encodeCall(EscrowV2.initializeV2, (treasury, 500)));
        uint256 id = _createAndFund();
        uint256 buyerBefore = buyer.balance;
        vm.prank(seller);
        EscrowV2(proxy).refundBuyer(id);
        assertEq(buyer.balance, buyerBefore + AMOUNT, "full refund, no fee");
        assertEq(treasury.balance, 0, "treasury got nothing");
    }
}
