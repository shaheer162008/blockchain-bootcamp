// SPDX-License-Identifier: MIT
pragma solidity ^0.8.26;

import {TestBase} from "../../00-shared/TestBase.sol";
import {PaymentVerifier} from "../src/PaymentVerifier.sol";

contract PaymentVerifierTest is TestBase {
    PaymentVerifier internal verifier;
    uint256 internal constant SIGNER_KEY = 0xB00CAFE;
    address internal signer;
    address internal recipient = address(0xCAFE);

    function setUp() public {
        verifier = new PaymentVerifier();
        signer = vm.addr(SIGNER_KEY);
    }

    function testValidSignatureVerifies() public {
        uint256 amount = 100e6;
        (uint8 v, bytes32 r, bytes32 s) = vm.sign(SIGNER_KEY, verifier.getDigest(recipient, amount));

        assertEq(verifier.recoverSigner(recipient, amount, v, r, s), signer, "recovered signer matches");
        assertTrue(verifier.verify(signer, recipient, amount, v, r, s), "verify returns true");
    }

    function testTamperedAmountFails() public {
        (uint8 v, bytes32 r, bytes32 s) = vm.sign(SIGNER_KEY, verifier.getDigest(recipient, 100e6));

        assertFalse(verifier.verify(signer, recipient, 1000e6, v, r, s), "inflated amount fails");
        assertTrue(
            verifier.recoverSigner(recipient, 1000e6, v, r, s) != signer, "tampered amount recovers someone else"
        );
    }

    function testTamperedRecipientFails() public {
        (uint8 v, bytes32 r, bytes32 s) = vm.sign(SIGNER_KEY, verifier.getDigest(recipient, 100e6));
        assertFalse(verifier.verify(signer, address(0xBAD), 100e6, v, r, s), "swapped recipient fails");
    }

    function testSignatureFailsOnDifferentChainId() public {
        uint256 amount = 100e6;
        uint256 originalChainId = block.chainid;
        bytes32 separatorBefore = verifier.domainSeparator();
        (uint8 v, bytes32 r, bytes32 s) = vm.sign(SIGNER_KEY, verifier.getDigest(recipient, amount));
        assertTrue(verifier.verify(signer, recipient, amount, v, r, s), "valid on the signing chain");

        // Same signature, different chain: the domain separator changes, so
        // the signature must no longer verify (no cross-chain replay).
        vm.chainId(originalChainId + 1);
        assertTrue(verifier.domainSeparator() != separatorBefore, "domain separator is chain-bound");
        assertFalse(verifier.verify(signer, recipient, amount, v, r, s), "invalid on another chain");

        vm.chainId(originalChainId);
        assertTrue(verifier.verify(signer, recipient, amount, v, r, s), "valid again back home");
    }
}
