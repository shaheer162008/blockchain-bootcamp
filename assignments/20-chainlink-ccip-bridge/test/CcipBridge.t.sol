// SPDX-License-Identifier: MIT
pragma solidity ^0.8.26;

import {TestBase} from "../../00-shared/TestBase.sol";
import {BridgeToken, MockCCIPRouter, CcipBridge} from "../src/CcipBridge.sol";

contract CcipBridgeTest is TestBase {
    MockCCIPRouter internal router;
    BridgeToken internal sourceToken; // "chain A" token
    BridgeToken internal destToken; // "chain B" token
    CcipBridge internal sourceBridge;
    CcipBridge internal destBridge;

    address internal user = address(0xA11CE);

    function setUp() public {
        router = new MockCCIPRouter();
        sourceToken = new BridgeToken("Bootcamp Token", "BCT");
        destToken = new BridgeToken("Bootcamp Token", "BCT");
        sourceBridge = new CcipBridge(address(sourceToken), address(router));
        destBridge = new CcipBridge(address(destToken), address(router));

        sourceToken.mint(user, 100 ether);
        // Each bridge owns its chain's token (burn on send, mint on receive).
        sourceToken.transferOwnership(address(sourceBridge));
        destToken.transferOwnership(address(destBridge));
    }

    function test_SendBurnsAndDeliveryMints() public {
        vm.prank(user);
        bytes32 messageId = sourceBridge.sendTokens(address(destBridge), user, 30 ether);

        assertTrue(messageId != bytes32(0), "messageId is non-zero and traceable");
        assertEq(sourceToken.balanceOf(user), 70 ether, "30 burned on source");
        assertEq(destToken.balanceOf(user), 0, "nothing on destination before delivery");

        router.deliver(messageId);

        assertEq(destToken.balanceOf(user), 30 ether, "30 minted on destination after delivery");
        assertEq(sourceToken.totalSupply(), 70 ether, "source supply reduced");
        assertEq(destToken.totalSupply(), 30 ether, "destination supply increased");
    }

    function test_DeliveringSameMessageTwiceReverts() public {
        vm.prank(user);
        bytes32 messageId = sourceBridge.sendTokens(address(destBridge), user, 30 ether);
        router.deliver(messageId);
        vm.expectRevert();
        router.deliver(messageId);
        assertEq(destToken.balanceOf(user), 30 ether, "no double mint from replay");
    }

    function test_NonRouterReceiveReverts() public {
        vm.prank(user);
        vm.expectRevert();
        destBridge.receiveMessage(bytes32(uint256(1)), user, 30 ether);
    }

    function test_SendMoreThanBalanceReverts() public {
        vm.prank(user);
        vm.expectRevert();
        sourceBridge.sendTokens(address(destBridge), user, 101 ether);
    }
}
