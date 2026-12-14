// SPDX-License-Identifier: MIT
pragma solidity ^0.8.26;

import {BootcampToken} from "../../04-erc20-token/src/BootcampToken.sol";

/// @title BridgeToken — burn/mint token used on both "chains".
/// @notice `mint` is inherited from BootcampToken (owner-only); `burn` is
///         added here, also owner-only. The bridge contract must own the
///         token, so only the bridge can burn on send / mint on receive.
contract BridgeToken is BootcampToken {
    constructor(string memory name_, string memory symbol_) BootcampToken(name_, symbol_, 18, 0) {}

    function burn(address from, uint256 amount) external onlyOwner {
        _burn(from, amount);
    }
}

/// @title MockCCIPRouter — local simulation of the Chainlink CCIP router.
/// @notice On a real network the CCIP router (one per chain, at a published
///         address) accepts messages, the DON commits and executes them on
///         the destination chain, and fees are paid in LINK or native gas
///         token. Here a single mock records the message and `deliver`
///         plays the role of destination-chain execution.
contract MockCCIPRouter {
    struct Message {
        address sourceBridge;
        address destinationBridge;
        address recipient;
        uint256 amount;
        bool delivered;
        bool exists;
    }

    uint256 public nonce;
    mapping(bytes32 => Message) public messages;

    event MessageSent(
        bytes32 indexed messageId,
        address indexed sourceBridge,
        address indexed destinationBridge,
        address recipient,
        uint256 amount
    );
    event MessageDelivered(bytes32 indexed messageId);

    error UnknownMessage();
    error AlreadyDelivered();

    /// @notice Record a cross-chain message and return its traceable ID,
    ///         like the message ID CCIP returns (searchable on the CCIP explorer).
    function ccipSend(address sourceBridge, address destinationBridge, address recipient, uint256 amount)
        external
        returns (bytes32 messageId)
    {
        nonce += 1;
        messageId = keccak256(abi.encode(nonce, sourceBridge, destinationBridge, recipient, amount));
        messages[messageId] = Message({
            sourceBridge: sourceBridge,
            destinationBridge: destinationBridge,
            recipient: recipient,
            amount: amount,
            delivered: false,
            exists: true
        });
        emit MessageSent(messageId, sourceBridge, destinationBridge, recipient, amount);
    }

    /// @notice Simulate destination-chain execution of a recorded message.
    function deliver(bytes32 messageId) external {
        Message storage message = messages[messageId];
        if (!message.exists) revert UnknownMessage();
        if (message.delivered) revert AlreadyDelivered();
        message.delivered = true;
        emit MessageDelivered(messageId);
        CcipBridge(message.destinationBridge).receiveMessage(messageId, message.recipient, message.amount);
    }
}

/// @title CcipBridge — burn on the source side, mint on the destination side.
/// @notice One instance per "chain" (here: two instances in one local EVM).
///         Real CCIP token pools either lock/unlock or burn/mint depending on
///         the token; this models the burn-and-mint variant.
contract CcipBridge {
    BridgeToken public immutable token;
    MockCCIPRouter public immutable router;

    mapping(bytes32 => bool) public processedMessages;

    event TokensSent(bytes32 indexed messageId, address indexed sender, address indexed recipient, uint256 amount);
    event TokensReceived(bytes32 indexed messageId, address indexed recipient, uint256 amount);

    error ZeroAmount();
    error OnlyRouter();
    error MessageAlreadyProcessed();

    constructor(address token_, address router_) {
        token = BridgeToken(token_);
        router = MockCCIPRouter(router_);
    }

    /// @notice Burn the sender's tokens here and send a CCIP message asking
    ///         the destination bridge to mint the same amount to `recipient`.
    function sendTokens(address destinationBridge, address recipient, uint256 amount)
        external
        returns (bytes32 messageId)
    {
        if (amount == 0) revert ZeroAmount();
        token.burn(msg.sender, amount);
        messageId = router.ccipSend(address(this), destinationBridge, recipient, amount);
        emit TokensSent(messageId, msg.sender, recipient, amount);
    }

    /// @notice Called by the router on delivery. Only the router may call it,
    ///         and each message ID can be processed exactly once (replay guard).
    function receiveMessage(bytes32 messageId, address recipient, uint256 amount) external {
        if (msg.sender != address(router)) revert OnlyRouter();
        if (processedMessages[messageId]) revert MessageAlreadyProcessed();
        processedMessages[messageId] = true;
        token.mint(recipient, amount);
        emit TokensReceived(messageId, recipient, amount);
    }
}
