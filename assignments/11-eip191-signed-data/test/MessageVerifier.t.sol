// SPDX-License-Identifier: MIT
pragma solidity ^0.8.26;

import {TestBase} from "../../00-shared/TestBase.sol";
import {MessageVerifier} from "../src/MessageVerifier.sol";

contract MessageVerifierTest is TestBase {
    MessageVerifier internal verifier;
    uint256 internal constant SIGNER_KEY = 0xA11CE5EED;
    address internal signer;

    function setUp() public {
        verifier = new MessageVerifier();
        signer = vm.addr(SIGNER_KEY);
    }

    function _sign(string memory message) internal returns (uint8 v, bytes32 r, bytes32 s) {
        bytes32 digest = verifier.getEthSignedMessageHash(verifier.hashMessage(message));
        return vm.sign(SIGNER_KEY, digest);
    }

    function testCorrectMessageVerifies() public {
        string memory message = "I agree to the bootcamp terms";
        (uint8 v, bytes32 r, bytes32 s) = _sign(message);

        assertEq(verifier.recoverSigner(message, v, r, s), signer, "recovered signer matches");
        assertTrue(verifier.verify(signer, message, v, r, s), "verify returns true");
    }

    function testChangingOneWordDoesNotMatch() public {
        (uint8 v, bytes32 r, bytes32 s) = _sign("Send 10 tokens to Alice");
        string memory tampered = "Send 10 tokens to Bob"; // one word changed

        address recovered = verifier.recoverSigner(tampered, v, r, s);
        assertTrue(recovered != signer, "tampered message recovers a different address");
        assertFalse(verifier.verify(signer, tampered, v, r, s), "verify returns false");
    }

    function testWrongExpectedSignerFails() public {
        string memory message = "hello bootcamp";
        (uint8 v, bytes32 r, bytes32 s) = _sign(message);
        assertFalse(verifier.verify(address(0xBAD), message, v, r, s), "wrong expected signer fails");
    }

    function testHashChangesWithMessage() public view {
        bytes32 a = verifier.hashMessage("hello");
        bytes32 b = verifier.hashMessage("hello!");
        assertTrue(a != b, "different messages hash differently");
        assertTrue(verifier.getEthSignedMessageHash(a) != a, "EIP-191 prefix changes the digest");
    }
}
