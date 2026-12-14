// SPDX-License-Identifier: MIT
pragma solidity ^0.8.26;

import {TestBase} from "../../00-shared/TestBase.sol";
import {BootcampToken} from "../../04-erc20-token/src/BootcampToken.sol";
import {BootcampNFT} from "../../05-erc721-nft/src/BootcampNFT.sol";
import {NftMarketplace} from "../../06-nft-marketplace/src/NftMarketplace.sol";
import {BootcampFactory} from "../src/BootcampFactory.sol";

contract BootcampFactoryTest is TestBase {
    BootcampFactory internal factory;
    address internal alice = address(0xA11CE);
    address internal bob = address(0xB0B);

    function setUp() public {
        factory = new BootcampFactory();
    }

    function test_CreateProjectWiringWorksEndToEnd() public {
        vm.prank(alice);
        BootcampFactory.Project memory project = factory.createProject("Alice Coin", "ALC", 1000 ether);

        BootcampToken token = BootcampToken(project.token);
        BootcampNFT nft = BootcampNFT(project.nft);
        NftMarketplace marketplace = NftMarketplace(project.marketplace);

        assertEq(token.balanceOf(alice), 1000 ether, "creator received the full initial supply");
        assertEq(token.owner(), alice, "creator owns the token");
        assertEq(nft.owner(), alice, "creator owns the NFT contract");
        assertEq(nft.minter(), project.marketplace, "marketplace is the NFT minter");
        assertEq(address(marketplace.token()), project.token, "marketplace points at the token");
        assertEq(address(marketplace.nft()), project.nft, "marketplace points at the NFT");

        // The wiring works without any extra setup: approve and buy.
        vm.startPrank(alice);
        token.approve(project.marketplace, 5 ether);
        uint256 tokenId = marketplace.buy();
        vm.stopPrank();

        assertEq(nft.ownerOf(tokenId), alice, "creator bought and owns the NFT");
        assertEq(token.balanceOf(alice), 995 ether, "creator paid 5 tokens");
        assertEq(token.balanceOf(project.marketplace), 5 ether, "marketplace collected the price");
    }

    function test_ProjectsRecordedSeparatelyPerCreator() public {
        vm.prank(alice);
        factory.createProject("Alice Coin", "ALC", 100 ether);
        vm.prank(alice);
        factory.createProject("Alice Two", "AL2", 50 ether);
        vm.prank(bob);
        factory.createProject("Bob Coin", "BOB", 10 ether);

        assertEq(factory.getProjectCount(alice), 2, "alice has two projects");
        assertEq(factory.getProjectCount(bob), 1, "bob has one project");
        assertEq(factory.getProjectCount(address(0xDEAD)), 0, "stranger has none");

        BootcampFactory.Project[] memory aliceProjects = factory.getProjects(alice);
        BootcampFactory.Project[] memory bobProjects = factory.getProjects(bob);
        assertTrue(aliceProjects[0].token != aliceProjects[1].token, "each project gets fresh contracts");
        assertTrue(aliceProjects[0].token != bobProjects[0].token, "creators do not share contracts");
        assertEq(BootcampToken(bobProjects[0].token).balanceOf(bob), 10 ether, "bob received his initial supply");
    }
}
