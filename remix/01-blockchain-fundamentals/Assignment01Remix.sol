// SPDX-License-Identifier: MIT
// Assignment 01 - flattened single file for Remix IDE (no imports).
// Compile with Solidity 0.8.26, deploy Assignment01Demo, call run(),
// then read result(). Generated with `forge flatten`.
pragma solidity ^0.8.26;

// assignments/01-blockchain-fundamentals/src/HashChainDemo.sol

/// @title HashChainDemo — a tiny append-only hash chain (Assignment 1).
/// @notice Each block commits to the previous block's hash plus its own data
///         hash, so changing any earlier data would change every later hash.
///         This is a teaching model of block linking only: there is no mining,
///         no proof-of-work difficulty and no consensus here.
contract HashChainDemo {
    struct Block {
        bytes32 prevHash;
        bytes32 dataHash;
        uint256 nonce;
        bytes32 hash;
    }

    Block[] private _blocks;

    event BlockAppended(uint256 indexed index, bytes32 indexed hash, bytes32 dataHash);

    /// @notice Creates the genesis block (index 0), whose prevHash is zero.
    constructor() {
        _append(bytes32(0), keccak256("genesis"));
    }

    /// @notice Append a new block committing to `dataHash`.
    /// @return index The position of the new block in the chain.
    function appendBlock(bytes32 dataHash) external returns (uint256 index) {
        index = _blocks.length;
        _append(_blocks[index - 1].hash, dataHash);
    }

    function blockCount() external view returns (uint256) {
        return _blocks.length;
    }

    function getBlock(uint256 index) external view returns (Block memory) {
        return _blocks[index];
    }

    /// @notice Recompute every hash and check every link back to genesis.
    function verifyChain() external view returns (bool) {
        for (uint256 i = 0; i < _blocks.length; i++) {
            Block memory current = _blocks[i];
            if (current.hash != computeHash(current.prevHash, current.dataHash, current.nonce)) {
                return false;
            }
            if (i == 0) {
                if (current.prevHash != bytes32(0)) return false;
            } else if (current.prevHash != _blocks[i - 1].hash) {
                return false;
            }
        }
        return true;
    }

    /// @notice The hash function every block uses. Exposed so tests (and
    ///         readers) can show that altered data produces a different hash.
    function computeHash(bytes32 prevHash, bytes32 dataHash, uint256 nonce) public pure returns (bytes32) {
        return keccak256(abi.encodePacked(prevHash, dataHash, nonce));
    }

    function _append(bytes32 prevHash, bytes32 dataHash) internal {
        uint256 nonce = _blocks.length; // block height doubles as the nonce in this demo
        bytes32 hash = computeHash(prevHash, dataHash, nonce);
        _blocks.push(Block({prevHash: prevHash, dataHash: dataHash, nonce: nonce, hash: hash}));
        emit BlockAppended(nonce, hash, dataHash);
    }
}

// assignments/00-shared/remix-demos/Demo01.sol

contract Assignment01Demo {
    string public result; address public mainContract;
    function run() external {
        HashChainDemo c = new HashChainDemo();
        c.appendBlock(keccak256("alice pays bob 0.5 BTC"));
        c.appendBlock(keccak256("bob pays carol 0.2 BTC"));
        require(c.verifyChain(), "chain invalid");
        mainContract = address(c);
        result = "PASS: 3 blocks linked, verifyChain = true";
    }
}

