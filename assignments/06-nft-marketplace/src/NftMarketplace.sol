// SPDX-License-Identifier: MIT
pragma solidity ^0.8.26;

import {BootcampToken} from "../../04-erc20-token/src/BootcampToken.sol";
import {BootcampNFT} from "../../05-erc721-nft/src/BootcampNFT.sol";

/// @title NftMarketplace — buy a freshly minted NFT with ERC-20 (Assignment 6).
/// @notice Fixed price: 5 tokens (18 decimals). The buyer must first
///         `approve` this contract for at least PRICE on the token; `buy`
///         then pulls the payment with `transferFrom` and mints the NFT
///         directly to the buyer. This contract must be set as the NFT's
///         minter (see BootcampNFT.setMinter) for the mint to succeed.
contract NftMarketplace {
    uint256 public constant PRICE = 5 ether; // 5 tokens at 18 decimals

    BootcampToken public immutable token;
    BootcampNFT public immutable nft;

    event Purchased(address indexed buyer, uint256 indexed tokenId, uint256 price);

    error PaymentFailed();

    constructor(BootcampToken token_, BootcampNFT nft_) {
        token = token_;
        nft = nft_;
    }

    /// @notice Pay PRICE tokens and receive a newly minted NFT.
    /// @return tokenId The id of the NFT minted to the caller.
    function buy() external returns (uint256 tokenId) {
        bool paid = token.transferFrom(msg.sender, address(this), PRICE);
        if (!paid) revert PaymentFailed();
        tokenId = nft.mint(msg.sender);
        emit Purchased(msg.sender, tokenId, PRICE);
    }
}
