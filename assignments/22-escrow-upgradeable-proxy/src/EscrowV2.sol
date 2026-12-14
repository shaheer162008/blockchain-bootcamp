// SPDX-License-Identifier: MIT
pragma solidity ^0.8.26;

import {EscrowV1} from "./EscrowV1.sol";

/// @title EscrowV2 — upgrade of EscrowV1 adding a platform fee.
/// @notice Everything from V1 keeps working and all existing escrows, states
///         and locked funds are preserved in the proxy's storage. The new
///         feature: when funds are paid out to a seller (release or dispute
///         resolved in the seller's favour), a configurable fee in basis
///         points goes to the treasury. Buyer refunds are never charged.
contract EscrowV2 is EscrowV1 {
    address public treasury;
    uint256 public feeBps; // 100 = 1%
    uint256 public constant MAX_FEE_BPS = 1_000; // 10% cap

    event FeeConfigured(address indexed treasury, uint256 feeBps);
    event FeeCollected(uint256 indexed amount, address indexed treasury);

    error FeeTooHigh();

    /// @notice One-time V2 setup, called through upgradeToAndCall.
    function initializeV2(address treasury_, uint256 feeBps_) public reinitializer(2) {
        _setFee(treasury_, feeBps_);
    }

    function setFee(address treasury_, uint256 feeBps_) external onlyOwner {
        _setFee(treasury_, feeBps_);
    }

    function version() public pure override returns (uint256) {
        return 2;
    }

    function _setFee(address treasury_, uint256 feeBps_) internal {
        if (treasury_ == address(0)) revert ZeroAddress();
        if (feeBps_ > MAX_FEE_BPS) revert FeeTooHigh();
        treasury = treasury_;
        feeBps = feeBps_;
        emit FeeConfigured(treasury_, feeBps_);
    }

    function _paySeller(Escrow storage escrow) internal override {
        uint256 fee = (escrow.amount * feeBps) / 10_000;
        if (fee > 0) {
            _pay(treasury, fee);
            emit FeeCollected(fee, treasury);
        }
        _pay(escrow.seller, escrow.amount - fee);
    }

    /// @dev Storage gap for future versions.
    uint256[48] private __gapV2;
}
