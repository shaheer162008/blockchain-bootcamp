// SPDX-License-Identifier: MIT
pragma solidity ^0.8.26;

import {BootcampToken} from "../../04-erc20-token/src/BootcampToken.sol";

/// @title AuthorizationToken — EIP-3009 transferWithAuthorization (Assignment 13).
/// @notice Extends the Assignment 4 ERC-20 with gasless transfers: the holder
///         signs an EIP-712 authorization off-chain and ANY other wallet (a
///         relayer) can submit it on-chain and pay the gas. Each authorization
///         carries a validity window and a random nonce that can be used only
///         once, so it cannot be replayed. This is the mechanism behind
///         gasless USDC payments (x402 and friends).
contract AuthorizationToken is BootcampToken {
    bytes32 public constant DOMAIN_TYPEHASH =
        keccak256("EIP712Domain(string name,string version,uint256 chainId,address verifyingContract)");
    bytes32 public constant TRANSFER_WITH_AUTHORIZATION_TYPEHASH = keccak256(
        "TransferWithAuthorization(address from,address to,uint256 value,uint256 validAfter,uint256 validBefore,bytes32 nonce)"
    );
    bytes32 public constant CANCEL_AUTHORIZATION_TYPEHASH =
        keccak256("CancelAuthorization(address authorizer,bytes32 nonce)");

    /// @notice authorizer => nonce => used or cancelled.
    mapping(address => mapping(bytes32 => bool)) public authorizationState;

    event AuthorizationUsed(address indexed authorizer, bytes32 indexed nonce);
    event AuthorizationCanceled(address indexed authorizer, bytes32 indexed nonce);

    error AuthorizationNotYetValid();
    error AuthorizationExpired();
    error AuthorizationAlreadyUsed();
    error InvalidSignature();

    constructor(string memory name_, string memory symbol_, uint8 decimals_, uint256 initialSupply)
        BootcampToken(name_, symbol_, decimals_, initialSupply)
    {}

    /// @notice EIP-712 domain: name is the token name, version "1". Computed
    ///         dynamically so signatures stay bound to the current chain.
    function domainSeparator() public view returns (bytes32) {
        return keccak256(
            abi.encode(DOMAIN_TYPEHASH, keccak256(bytes(name)), keccak256(bytes("1")), block.chainid, address(this))
        );
    }

    /// @notice USDC-style accessor for the same value.
    function DOMAIN_SEPARATOR() external view returns (bytes32) {
        return domainSeparator();
    }

    /// @notice The digest the holder signs for transferWithAuthorization.
    function getDigest(address from, address to, uint256 value, uint256 validAfter, uint256 validBefore, bytes32 nonce)
        public
        view
        returns (bytes32)
    {
        bytes32 structHash = keccak256(
            abi.encode(TRANSFER_WITH_AUTHORIZATION_TYPEHASH, from, to, value, validAfter, validBefore, nonce)
        );
        return keccak256(abi.encodePacked("\x19\x01", domainSeparator(), structHash));
    }

    /// @notice The digest the authorizer signs to cancel an authorization.
    function getCancelDigest(address authorizer, bytes32 nonce) public view returns (bytes32) {
        bytes32 structHash = keccak256(abi.encode(CANCEL_AUTHORIZATION_TYPEHASH, authorizer, nonce));
        return keccak256(abi.encodePacked("\x19\x01", domainSeparator(), structHash));
    }

    /// @notice Execute a signed authorization. msg.sender is just the relayer
    ///         paying gas; the funds move from `from` to `to`.
    function transferWithAuthorization(
        address from,
        address to,
        uint256 value,
        uint256 validAfter,
        uint256 validBefore,
        bytes32 nonce,
        uint8 v,
        bytes32 r,
        bytes32 s
    ) external {
        if (block.timestamp <= validAfter) revert AuthorizationNotYetValid();
        if (block.timestamp >= validBefore) revert AuthorizationExpired();
        if (authorizationState[from][nonce]) revert AuthorizationAlreadyUsed();

        address recovered = ecrecover(getDigest(from, to, value, validAfter, validBefore, nonce), v, r, s);
        if (recovered == address(0) || recovered != from) revert InvalidSignature();

        // Mark the nonce used BEFORE moving funds: no replay, no re-entry reuse.
        authorizationState[from][nonce] = true;
        emit AuthorizationUsed(from, nonce);
        _transfer(from, to, value);
    }

    /// @notice Cancel an unused authorization so it can never be executed.
    /// @dev The authorizer is msg.sender here, so the signer submits their own
    ///      cancellation. (Real USDC takes an explicit `authorizer` parameter,
    ///      which also lets a relayer submit the cancellation.)
    function cancelAuthorization(bytes32 nonce, uint8 v, bytes32 r, bytes32 s) external {
        if (authorizationState[msg.sender][nonce]) revert AuthorizationAlreadyUsed();
        address recovered = ecrecover(getCancelDigest(msg.sender, nonce), v, r, s);
        if (recovered == address(0) || recovered != msg.sender) revert InvalidSignature();

        authorizationState[msg.sender][nonce] = true;
        emit AuthorizationCanceled(msg.sender, nonce);
    }
}
