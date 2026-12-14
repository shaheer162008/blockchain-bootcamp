// SPDX-License-Identifier: MIT
pragma solidity ^0.8.26;

import {TestBase} from "../../00-shared/TestBase.sol";
import {BridgeToken} from "../../20-chainlink-ccip-bridge/src/CcipBridge.sol";
import {SourceBridge, DestinationBridge} from "../src/CustomBridge.sol";

contract CustomBridgeTest is TestBase {
    BridgeToken internal sourceToken;
    BridgeToken internal destToken;
    SourceBridge internal sourceBridge;
    DestinationBridge internal destBridge;

    address internal user = address(0xA11CE);
    address internal relayer = address(0xBE1A9E2);
    address internal stranger = address(0x57A9);

    function setUp() public {
        sourceToken = new BridgeToken("Bootcamp Token", "BCT");
        destToken = new BridgeToken("Bootcamp Token", "BCT");
        sourceBridge = new SourceBridge(address(sourceToken));
        destBridge = new DestinationBridge(address(destToken), relayer);

        sourceToken.mint(user, 100 ether);
        sourceToken.transferOwnership(address(sourceBridge)); // bridge burns
        destToken.transferOwnership(address(destBridge)); // bridge mints
    }

    function test_BurnOnSourceRelayerMintsOnDestination() public {
        vm.prank(user);
        uint256 transferId = sourceBridge.lockAndBurn(40 ether, user);
        assertEq(sourceToken.balanceOf(user), 60 ether, "40 burned on source");
        assertEq(destToken.balanceOf(user), 0, "nothing minted yet");

        vm.prank(relayer);
        destBridge.mintOnDestination(transferId, user, 40 ether);
        assertEq(destToken.balanceOf(user), 40 ether, "matching amount minted on destination");
    }

    function test_SameTransferIdTwiceReverts() public {
        vm.prank(user);
        uint256 transferId = sourceBridge.lockAndBurn(40 ether, user);

        vm.startPrank(relayer);
        destBridge.mintOnDestination(transferId, user, 40 ether);
        vm.expectRevert();
        destBridge.mintOnDestination(transferId, user, 40 ether);
        vm.stopPrank();
        assertEq(destToken.balanceOf(user), 40 ether, "replay did not double-mint");
    }

    function test_NonRelayerMintReverts() public {
        vm.prank(stranger);
        vm.expectRevert();
        destBridge.mintOnDestination(1, user, 40 ether);
    }

    function test_TransferIdsIncrement() public {
        vm.startPrank(user);
        uint256 first = sourceBridge.lockAndBurn(10 ether, user);
        uint256 second = sourceBridge.lockAndBurn(10 ether, user);
        uint256 third = sourceBridge.lockAndBurn(10 ether, user);
        vm.stopPrank();
        assertEq(first, 1, "first id");
        assertEq(second, 2, "second id increments");
        assertEq(third, 3, "third id increments");
        assertEq(sourceBridge.nextTransferId(), 4, "next id ready");
    }

    function test_SetRelayerOnlyOwner() public {
        vm.prank(stranger);
        vm.expectRevert();
        destBridge.setRelayer(stranger);

        address newRelayer = address(0xBEEF);
        destBridge.setRelayer(newRelayer); // test contract is the owner
        assertEq(destBridge.relayer(), newRelayer, "relayer rotated by owner");

        vm.prank(relayer); // old relayer no longer authorised
        vm.expectRevert();
        destBridge.mintOnDestination(99, user, 1 ether);
    }
}
