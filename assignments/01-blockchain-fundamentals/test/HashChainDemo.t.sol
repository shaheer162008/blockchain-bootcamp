// SPDX-License-Identifier: MIT
pragma solidity ^0.8.26;

import {TestBase} from "../../00-shared/TestBase.sol";
import {HashChainDemo} from "../src/HashChainDemo.sol";

contract HashChainDemoTest is TestBase {
    HashChainDemo internal chain;

    function setUp() public {
        chain = new HashChainDemo();
    }

    function test_GenesisAndSecondBlockAreLinked() public {
        assertEq(chain.blockCount(), 1, "genesis exists after deploy");

        HashChainDemo.Block memory genesis = chain.getBlock(0);
        assertTrue(genesis.prevHash == bytes32(0), "genesis has no parent");
        assertTrue(genesis.hash != bytes32(0), "genesis hash is set");

        bytes32 dataHash = keccak256("alice pays bob");
        uint256 index = chain.appendBlock(dataHash);
        assertEq(index, 1, "second block index");
        assertEq(chain.blockCount(), 2, "chain grew by one");

        HashChainDemo.Block memory second = chain.getBlock(1);
        assertTrue(second.prevHash == genesis.hash, "second block points at genesis hash");
        assertTrue(second.dataHash == dataHash, "second block stores the data hash");
        assertTrue(
            second.hash == chain.computeHash(second.prevHash, second.dataHash, second.nonce),
            "stored hash matches recomputed hash"
        );
        assertTrue(chain.verifyChain(), "whole chain verifies");
    }

    function test_AlteredDataWouldNotMatchStoredHash() public {
        chain.appendBlock(keccak256("alice pays bob 1 BTC"));
        HashChainDemo.Block memory second = chain.getBlock(1);

        // If someone rewrote history ("10 BTC" instead of "1 BTC"), the
        // recomputed hash would differ from the hash the next block commits
        // to, so the tampering is detectable.
        bytes32 alteredHash = chain.computeHash(second.prevHash, keccak256("alice pays bob 10 BTC"), second.nonce);
        assertTrue(alteredHash != second.hash, "altered data gives a different hash");
        assertTrue(chain.verifyChain(), "untampered chain still verifies");
    }
}
