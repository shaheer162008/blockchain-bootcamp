// SPDX-License-Identifier: MIT
pragma solidity ^0.8.26;

import {BridgeToken} from "../../20-chainlink-ccip-bridge/src/CcipBridge.sol";

/// @title SourceBridge — burns tokens and emits an event a backend watches.
/// @notice There is no on-chain messaging here: an authorised off-chain
///         relayer observes `TransferInitiated`, waits for confirmations,
///         then calls the destination bridge. Transfer IDs increment so the
///         destination can enforce exactly-once minting.
contract SourceBridge {
    BridgeToken public immutable token;
    uint256 public nextTransferId = 1;

    event TransferInitiated(
        uint256 indexed transferId, address indexed sender, address indexed recipient, uint256 amount
    );

    error ZeroAmount();
    error ZeroAddress();

    constructor(address token_) {
        token = BridgeToken(token_);
    }

    /// @notice Burn `amount` of the caller's tokens and announce the transfer
    ///         for `destinationRecipient` on the other chain.
    function lockAndBurn(uint256 amount, address destinationRecipient) external returns (uint256 transferId) {
        if (amount == 0) revert ZeroAmount();
        if (destinationRecipient == address(0)) revert ZeroAddress();
        transferId = nextTransferId;
        nextTransferId += 1;
        token.burn(msg.sender, amount);
        emit TransferInitiated(transferId, msg.sender, destinationRecipient, amount);
    }
}

/// @title DestinationBridge — mints when the authorised relayer says so.
/// @notice Trust model: whoever holds the relayer key can mint. That is the
///         whole security of this design — compare CCIP (Assignment 20),
///         where a decentralised oracle network attests to the source event.
contract DestinationBridge {
    BridgeToken public immutable token;
    address public owner;
    address public relayer;

    mapping(uint256 => bool) public processedTransferIds;

    event TransferCompleted(uint256 indexed transferId, address indexed recipient, uint256 amount);
    event RelayerUpdated(address indexed previousRelayer, address indexed newRelayer);

    error NotOwner();
    error NotRelayer();
    error ZeroAddress();
    error TransferAlreadyProcessed();

    constructor(address token_, address relayer_) {
        token = BridgeToken(token_);
        owner = msg.sender;
        relayer = relayer_;
    }

    function setRelayer(address newRelayer) external {
        if (msg.sender != owner) revert NotOwner();
        if (newRelayer == address(0)) revert ZeroAddress();
        emit RelayerUpdated(relayer, newRelayer);
        relayer = newRelayer;
    }

    /// @notice Mint the bridged amount. Only the relayer, and each transferId
    ///         exactly once — the idempotency guard that makes relayer
    ///         retries safe.
    function mintOnDestination(uint256 transferId, address recipient, uint256 amount) external {
        if (msg.sender != relayer) revert NotRelayer();
        if (processedTransferIds[transferId]) revert TransferAlreadyProcessed();
        processedTransferIds[transferId] = true;
        token.mint(recipient, amount);
        emit TransferCompleted(transferId, recipient, amount);
    }
}
