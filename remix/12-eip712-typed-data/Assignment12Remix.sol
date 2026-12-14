// SPDX-License-Identifier: MIT
// Assignment 12 - flattened single file for Remix IDE (no imports).
// Compile with Solidity 0.8.26, deploy Assignment12Demo, call run(),
// then read result(). Generated with `forge flatten`.
pragma solidity ^0.8.26;

// assignments/12-eip712-typed-data/src/PaymentVerifier.sol

/// @title PaymentVerifier — EIP-712 typed structured data (Assignment 12).
/// @notice Verifies signatures over a Payment(address recipient,uint256 amount)
///         struct inside the "BootcampPayment" v1 domain. The domain separator
///         is computed dynamically from block.chainid and address(this), so a
///         signature is bound to one chain and one contract: replaying it on
///         another chain (or against a tampered amount) fails verification.
contract PaymentVerifier {
    bytes32 public constant DOMAIN_TYPEHASH =
        keccak256("EIP712Domain(string name,string version,uint256 chainId,address verifyingContract)");
    bytes32 public constant PAYMENT_TYPEHASH = keccak256("Payment(address recipient,uint256 amount)");

    string public constant NAME = "BootcampPayment";
    string public constant VERSION = "1";

    function domainSeparator() public view returns (bytes32) {
        return keccak256(
            abi.encode(DOMAIN_TYPEHASH, keccak256(bytes(NAME)), keccak256(bytes(VERSION)), block.chainid, address(this))
        );
    }

    function getStructHash(address recipient, uint256 amount) public pure returns (bytes32) {
        return keccak256(abi.encode(PAYMENT_TYPEHASH, recipient, amount));
    }

    /// @notice The final EIP-712 digest a wallet signs: "\x19\x01" || domain || struct.
    function getDigest(address recipient, uint256 amount) public view returns (bytes32) {
        return keccak256(abi.encodePacked("\x19\x01", domainSeparator(), getStructHash(recipient, amount)));
    }

    function recoverSigner(address recipient, uint256 amount, uint8 v, bytes32 r, bytes32 s)
        public
        view
        returns (address)
    {
        return ecrecover(getDigest(recipient, amount), v, r, s);
    }

    function verify(address signer, address recipient, uint256 amount, uint8 v, bytes32 r, bytes32 s)
        external
        view
        returns (bool)
    {
        address recovered = recoverSigner(recipient, amount, v, r, s);
        return recovered != address(0) && recovered == signer;
    }
}

// assignments/00-shared/remix-demos/Demo12.sol

contract Assignment12Demo {
    string public result; address public mainContract; bytes32 public digest;
    function run() external {
        PaymentVerifier v = new PaymentVerifier();
        digest = v.getDigest(address(0xB0B), 100 ether);
        mainContract = address(v);
        result = "PASS: EIP-712 typed payment digest with domain computed";
    }
}

