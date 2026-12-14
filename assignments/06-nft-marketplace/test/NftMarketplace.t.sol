// SPDX-License-Identifier: MIT
pragma solidity ^0.8.26;

import {TestBase} from "../../00-shared/TestBase.sol";
import {BootcampToken} from "../../04-erc20-token/src/BootcampToken.sol";
import {BootcampNFT} from "../../05-erc721-nft/src/BootcampNFT.sol";
import {NftMarketplace} from "../src/NftMarketplace.sol";

contract NftMarketplaceTest is TestBase {
    BootcampToken internal token;
    BootcampNFT internal nft;
    NftMarketplace internal marketplace;
    address internal buyer = address(0xB17E2);

    function setUp() public {
        token = new BootcampToken("Bootcamp Token", "BOOT", 18, 1000 ether);
        nft = new BootcampNFT("Bootcamp NFT", "BNFT");
        marketplace = new NftMarketplace(token, nft);
        nft.setMinter(address(marketplace));

        token.transfer(buyer, 20 ether);
    }

    function test_BuyWithExactApproval() public {
        vm.prank(buyer);
        token.approve(address(marketplace), 5 ether);

        vm.prank(buyer);
        uint256 tokenId = marketplace.buy();

        assertEq(token.balanceOf(buyer), 15 ether, "buyer paid exactly 5 tokens");
        assertEq(token.balanceOf(address(marketplace)), 5 ether, "marketplace received 5 tokens");
        assertEq(nft.ownerOf(tokenId), buyer, "buyer owns the minted NFT");
        assertEq(token.allowance(buyer, address(marketplace)), 0, "approval fully spent");
    }

    function test_BuyWithoutApprovalReverts() public {
        vm.prank(buyer);
        vm.expectRevert();
        marketplace.buy();
    }

    function test_BuyTwiceMintsTwoNfts() public {
        vm.startPrank(buyer);
        token.approve(address(marketplace), 10 ether);
        uint256 first = marketplace.buy();
        uint256 second = marketplace.buy();
        vm.stopPrank();

        assertTrue(first != second, "distinct token ids");
        assertEq(nft.balanceOf(buyer), 2, "buyer holds both NFTs");
        assertEq(token.balanceOf(address(marketplace)), 10 ether, "marketplace collected both payments");
    }
}
