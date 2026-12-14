// SPDX-License-Identifier: MIT
pragma solidity ^0.8.26;

import {TestBase} from "../../00-shared/TestBase.sol";
import {BootcampNFT} from "../src/BootcampNFT.sol";

contract BootcampNFTTest is TestBase {
    BootcampNFT internal nft;
    address internal alice = address(0xA11CE);
    address internal bob = address(0xB0B);

    function setUp() public {
        nft = new BootcampNFT("Bootcamp NFT", "BNFT");
    }

    function test_MintTwoDistinctIdsAndTransferOne() public {
        uint256 first = nft.mint(alice);
        uint256 second = nft.mint(alice);
        assertEq(first, 1, "first token id");
        assertEq(second, 2, "second token id is distinct");
        assertEq(nft.ownerOf(first), alice, "alice owns token 1");
        assertEq(nft.ownerOf(second), alice, "alice owns token 2");

        vm.prank(alice);
        nft.transferFrom(alice, bob, first);

        assertEq(nft.ownerOf(first), bob, "bob now owns token 1");
        assertEq(nft.ownerOf(second), alice, "alice still owns token 2");
        assertEq(nft.balanceOf(alice), 1, "alice balance");
        assertEq(nft.balanceOf(bob), 1, "bob balance");
    }

    function test_StrangerCannotTransfer() public {
        uint256 id = nft.mint(alice);
        vm.prank(bob);
        vm.expectRevert();
        nft.transferFrom(alice, bob, id);
    }

    function test_OwnerOfNonexistentReverts() public {
        vm.expectRevert();
        nft.ownerOf(999);
    }
}
