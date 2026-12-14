// SPDX-License-Identifier: MIT
pragma solidity ^0.8.26;

import {TestBase} from "../../00-shared/TestBase.sol";
import {BootcampToken} from "../../04-erc20-token/src/BootcampToken.sol";
import {Lottery} from "../src/Lottery.sol";
import {MockVRFCoordinator} from "../src/MockVRFCoordinator.sol";

contract LotteryTest is TestBase {
    uint256 internal constant FEE = 10e6; // 10 test USDC (6 decimals)
    uint256 internal constant INTERVAL = 1 hours;

    BootcampToken internal usdc;
    MockVRFCoordinator internal coordinator;
    Lottery internal lottery;

    address internal alice = address(0xA11CE);
    address internal bob = address(0xB0B);
    address internal carol = address(0xCA401);

    function setUp() public {
        usdc = new BootcampToken("USD Coin", "USDC", 6, 1_000_000e6);
        coordinator = new MockVRFCoordinator();
        lottery = new Lottery(address(usdc), FEE, INTERVAL, address(coordinator));
        usdc.transfer(alice, 100e6);
        usdc.transfer(bob, 100e6);
        usdc.transfer(carol, 100e6);
    }

    function _enter(address player) internal {
        vm.startPrank(player);
        usdc.approve(address(lottery), FEE);
        lottery.enterLottery();
        vm.stopPrank();
    }

    function _enterThreeAndClose() internal {
        _enter(alice);
        _enter(bob);
        _enter(carol);
        vm.warp(block.timestamp + INTERVAL + 1);
        lottery.performUpkeep("");
    }

    function testEnterPaysFee() public {
        _enter(alice);
        assertEq(usdc.balanceOf(address(lottery)), FEE, "lottery holds the fee");
        assertEq(usdc.balanceOf(alice), 100e6 - FEE, "player paid the fee");
        assertEq(lottery.getPlayerCount(), 1, "one player recorded");
        assertEq(lottery.players(0), alice, "player is alice");
        assertEq(lottery.round(), 1, "still round 1");
    }

    function testUpkeepFalseBeforeInterval() public {
        _enter(alice);
        (bool neededBefore,) = lottery.checkUpkeep("");
        assertFalse(neededBefore, "no upkeep right after entry");
        vm.warp(block.timestamp + INTERVAL - 1);
        (bool neededAlmost,) = lottery.checkUpkeep("");
        assertFalse(neededAlmost, "no upkeep one second early");
    }

    function testUpkeepFalseWithNoPlayers() public {
        vm.warp(block.timestamp + INTERVAL + 1);
        (bool needed,) = lottery.checkUpkeep("");
        assertFalse(needed, "no players, no upkeep");
    }

    function testUpkeepTrueAfterIntervalWithPlayers() public {
        _enter(alice);
        vm.warp(block.timestamp + INTERVAL + 1);
        (bool needed,) = lottery.checkUpkeep("");
        assertTrue(needed, "upkeep due after interval with players");
    }

    function testPerformUpkeepRequestsRandomnessAndBlocksEntries() public {
        _enter(alice);
        vm.warp(block.timestamp + INTERVAL + 1);
        lottery.performUpkeep("");

        assertEq(uint256(lottery.state()), uint256(Lottery.State.CALCULATING), "state is CALCULATING");
        assertGt(coordinator.lastRequestId(), 0, "randomness was requested");
        assertEq(lottery.pendingRequestId(), coordinator.lastRequestId(), "pending request recorded");

        vm.startPrank(bob);
        usdc.approve(address(lottery), FEE);
        vm.expectRevert();
        lottery.enterLottery();
        vm.stopPrank();
    }

    function testPerformUpkeepRevertsWhenNotNeeded() public {
        _enter(alice);
        vm.expectRevert();
        lottery.performUpkeep("");
    }

    function testFulfillPaysWinnerAndOpensNextRound() public {
        _enterThreeAndClose();
        // Word 1 -> players[1] = bob wins the whole 30 USDC pot.
        coordinator.fulfill(address(lottery), 1);

        assertEq(lottery.recentWinner(), bob, "bob is the winner");
        assertEq(usdc.balanceOf(bob), 100e6 - FEE + 3 * FEE, "winner got the entire pot");
        assertEq(usdc.balanceOf(address(lottery)), 0, "pot emptied");
        assertEq(lottery.getPlayerCount(), 0, "players cleared");
        assertEq(uint256(lottery.state()), uint256(Lottery.State.OPEN), "next round open");
        assertEq(lottery.round(), 2, "round counter advanced");
    }

    function testOnlyCoordinatorCanFulfill() public {
        _enterThreeAndClose();
        uint256[] memory words = new uint256[](1);
        words[0] = 0;
        uint256 requestId = coordinator.lastRequestId();
        vm.expectRevert();
        lottery.rawFulfillRandomWords(requestId, words);
    }

    function testSecondRoundPlayable() public {
        _enterThreeAndClose();
        coordinator.fulfill(address(lottery), 1); // bob wins round 1

        // Round 2: alice and carol enter again and play to completion.
        _enter(alice);
        _enter(carol);
        (bool neededEarly,) = lottery.checkUpkeep("");
        assertFalse(neededEarly, "round 2 timer restarted");

        vm.warp(block.timestamp + INTERVAL + 1);
        (bool needed,) = lottery.checkUpkeep("");
        assertTrue(needed, "round 2 upkeep due");
        lottery.performUpkeep("");
        coordinator.fulfill(address(lottery), 0); // players[0] = alice

        assertEq(lottery.recentWinner(), alice, "alice wins round 2");
        assertEq(usdc.balanceOf(alice), 100e6 - 2 * FEE + 2 * FEE, "alice recovered both fees as prize");
        assertEq(lottery.round(), 3, "now on round 3");
        assertEq(uint256(lottery.state()), uint256(Lottery.State.OPEN), "round 3 open");
    }
}
