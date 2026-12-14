// SPDX-License-Identifier: MIT
pragma solidity ^0.8.26;

import {TestBase} from "../../00-shared/TestBase.sol";
import {AuthorizationToken} from "../src/AuthorizationToken.sol";

contract AuthorizationTokenTest is TestBase {
    AuthorizationToken internal token;

    uint256 internal constant HOLDER_KEY = 0x401DE12;
    uint256 internal constant ATTACKER_KEY = 0xBAD5EED;
    address internal holder;
    address internal recipient = address(0xCAFE);
    address internal relayer = address(0x12E1A9E12);

    uint256 internal constant VALUE = 50e6; // 50 tokens, 6 decimals

    function setUp() public {
        token = new AuthorizationToken("USD Coin", "USDC", 6, 1_000_000e6);
        holder = vm.addr(HOLDER_KEY);
        token.transfer(holder, 1000e6);
    }

    function _signAuth(
        uint256 key,
        address from,
        address to,
        uint256 value,
        uint256 validAfter,
        uint256 validBefore,
        bytes32 nonce
    ) internal returns (uint8 v, bytes32 r, bytes32 s) {
        return vm.sign(key, token.getDigest(from, to, value, validAfter, validBefore, nonce));
    }

    function testRelayerSubmitsAndBalancesMove() public {
        bytes32 nonce = bytes32(uint256(1));
        uint256 validAfter = 0;
        uint256 validBefore = block.timestamp + 1 days;
        (uint8 v, bytes32 r, bytes32 s) =
            _signAuth(HOLDER_KEY, holder, recipient, VALUE, validAfter, validBefore, nonce);

        // The holder never sends a transaction: a second wallet (the relayer)
        // submits the authorization and pays the gas.
        vm.prank(relayer);
        token.transferWithAuthorization(holder, recipient, VALUE, validAfter, validBefore, nonce, v, r, s);

        assertEq(token.balanceOf(holder), 1000e6 - VALUE, "holder debited");
        assertEq(token.balanceOf(recipient), VALUE, "recipient credited");
        assertEq(token.balanceOf(relayer), 0, "relayer only paid gas, got no tokens");
        assertTrue(token.authorizationState(holder, nonce), "nonce marked used");
    }

    function testReplaySameAuthorizationReverts() public {
        bytes32 nonce = bytes32(uint256(2));
        uint256 validAfter = 0;
        uint256 validBefore = block.timestamp + 1 days;
        (uint8 v, bytes32 r, bytes32 s) =
            _signAuth(HOLDER_KEY, holder, recipient, VALUE, validAfter, validBefore, nonce);

        vm.prank(relayer);
        token.transferWithAuthorization(holder, recipient, VALUE, validAfter, validBefore, nonce, v, r, s);

        vm.prank(relayer);
        vm.expectRevert();
        token.transferWithAuthorization(holder, recipient, VALUE, validAfter, validBefore, nonce, v, r, s);
        assertEq(token.balanceOf(recipient), VALUE, "paid exactly once");
    }

    function testExpiredAuthorizationReverts() public {
        bytes32 nonce = bytes32(uint256(3));
        uint256 validAfter = 0;
        uint256 validBefore = block.timestamp + 100;
        (uint8 v, bytes32 r, bytes32 s) =
            _signAuth(HOLDER_KEY, holder, recipient, VALUE, validAfter, validBefore, nonce);

        vm.warp(validBefore + 1); // past the validity window
        vm.prank(relayer);
        vm.expectRevert();
        token.transferWithAuthorization(holder, recipient, VALUE, validAfter, validBefore, nonce, v, r, s);
    }

    function testNotYetValidAuthorizationReverts() public {
        bytes32 nonce = bytes32(uint256(4));
        uint256 validAfter = block.timestamp + 1000;
        uint256 validBefore = block.timestamp + 2000;
        (uint8 v, bytes32 r, bytes32 s) =
            _signAuth(HOLDER_KEY, holder, recipient, VALUE, validAfter, validBefore, nonce);

        vm.prank(relayer);
        vm.expectRevert();
        token.transferWithAuthorization(holder, recipient, VALUE, validAfter, validBefore, nonce, v, r, s);
    }

    function testWrongSignerReverts() public {
        bytes32 nonce = bytes32(uint256(5));
        uint256 validAfter = 0;
        uint256 validBefore = block.timestamp + 1 days;
        // Attacker signs an authorization spending the holder's funds.
        (uint8 v, bytes32 r, bytes32 s) =
            _signAuth(ATTACKER_KEY, holder, recipient, VALUE, validAfter, validBefore, nonce);

        vm.prank(relayer);
        vm.expectRevert();
        token.transferWithAuthorization(holder, recipient, VALUE, validAfter, validBefore, nonce, v, r, s);
        assertEq(token.balanceOf(holder), 1000e6, "holder funds untouched");
    }

    function testCancelAuthorizationBlocksExecution() public {
        bytes32 nonce = bytes32(uint256(6));
        uint256 validAfter = 0;
        uint256 validBefore = block.timestamp + 1 days;
        (uint8 v, bytes32 r, bytes32 s) =
            _signAuth(HOLDER_KEY, holder, recipient, VALUE, validAfter, validBefore, nonce);

        // Holder cancels the authorization before anyone executes it.
        (uint8 cv, bytes32 cr, bytes32 cs) = vm.sign(HOLDER_KEY, token.getCancelDigest(holder, nonce));
        vm.prank(holder);
        token.cancelAuthorization(nonce, cv, cr, cs);
        assertTrue(token.authorizationState(holder, nonce), "nonce marked cancelled");

        vm.prank(relayer);
        vm.expectRevert();
        token.transferWithAuthorization(holder, recipient, VALUE, validAfter, validBefore, nonce, v, r, s);
    }
}
