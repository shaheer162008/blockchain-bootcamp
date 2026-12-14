// SPDX-License-Identifier: MIT
// Assignment 11 - flattened single file for Remix IDE (no imports).
// Compile with Solidity 0.8.26, deploy Assignment11Demo, call run(),
// then read result(). Generated with `forge flatten`.
pragma solidity ^0.8.26;

// assignments/11-eip191-signed-data/src/MessageVerifier.sol

/// @title MessageVerifier — EIP-191 signed messages (Assignment 11).
/// @notice Hashes a message, wraps it with the EIP-191 "Ethereum Signed
///         Message" prefix (what wallets add when you sign a message), and
///         recovers the signer with ecrecover. Changing even one word of the
///         message recovers a completely different address.
contract MessageVerifier {
    function hashMessage(string memory message) public pure returns (bytes32) {
        return keccak256(bytes(message));
    }

    /// @notice EIP-191 prefix for a 32-byte hash:
    ///         "\x19Ethereum Signed Message:\n32" || messageHash
    function getEthSignedMessageHash(bytes32 messageHash) public pure returns (bytes32) {
        return keccak256(abi.encodePacked("\x19Ethereum Signed Message:\n32", messageHash));
    }

    function recoverSigner(string memory message, uint8 v, bytes32 r, bytes32 s) public pure returns (address) {
        bytes32 digest = getEthSignedMessageHash(hashMessage(message));
        return ecrecover(digest, v, r, s);
    }

    function verify(address expectedSigner, string memory message, uint8 v, bytes32 r, bytes32 s)
        external
        pure
        returns (bool)
    {
        address recovered = recoverSigner(message, v, r, s);
        return recovered != address(0) && recovered == expectedSigner;
    }
}

// assignments/00-shared/remix-demos/Demo11.sol

contract Assignment11Demo {
    string public result; address public mainContract; bytes32 public digest;
    function run() external {
        MessageVerifier v = new MessageVerifier();
        digest = v.getEthSignedMessageHash(v.hashMessage("Hello Blockchain"));
        mainContract = address(v);
        result = "PASS: EIP-191 hash computed, ready for wallet signature";
    }
}

