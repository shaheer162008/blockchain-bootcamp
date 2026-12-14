// SPDX-License-Identifier: MIT
// Assignment 05 - flattened single file for Remix IDE (no imports).
// Compile with Solidity 0.8.26, deploy Assignment05Demo, call run(),
// then read result(). Generated with `forge flatten`.
pragma solidity ^0.8.26;

// assignments/05-erc721-nft/src/BootcampNFT.sol

/// @title BootcampNFT — a minimal, dependency-free ERC-721 (Assignment 5).
/// @notice Token IDs start at 1 and increase by one per mint. The owner, or an
///         authorised minter (used by the marketplace in Assignment 6), can mint.
contract BootcampNFT {
    string public name;
    string public symbol;
    address public owner;
    address public minter;
    uint256 public nextTokenId = 1;

    mapping(uint256 => address) private _owners;
    mapping(address => uint256) public balanceOf;
    mapping(uint256 => address) public getApproved;
    mapping(address => mapping(address => bool)) public isApprovedForAll;

    event Transfer(address indexed from, address indexed to, uint256 indexed tokenId);
    event Approval(address indexed owner, address indexed approved, uint256 indexed tokenId);
    event ApprovalForAll(address indexed owner, address indexed operator, bool approved);
    event OwnershipTransferred(address indexed previousOwner, address indexed newOwner);
    event MinterUpdated(address indexed minter);

    error NotOwner();
    error NotAuthorisedToMint();
    error ZeroAddress();
    error TokenDoesNotExist();
    error NotTokenOwner();
    error NotApproved();

    modifier onlyOwner() {
        if (msg.sender != owner) revert NotOwner();
        _;
    }

    constructor(string memory name_, string memory symbol_) {
        name = name_;
        symbol = symbol_;
        owner = msg.sender;
    }

    function transferOwnership(address newOwner) external onlyOwner {
        if (newOwner == address(0)) revert ZeroAddress();
        emit OwnershipTransferred(owner, newOwner);
        owner = newOwner;
    }

    function setMinter(address newMinter) external onlyOwner {
        minter = newMinter;
        emit MinterUpdated(newMinter);
    }

    function mint(address to) external returns (uint256 tokenId) {
        if (msg.sender != owner && msg.sender != minter) revert NotAuthorisedToMint();
        if (to == address(0)) revert ZeroAddress();
        tokenId = nextTokenId++;
        _owners[tokenId] = to;
        balanceOf[to] += 1;
        emit Transfer(address(0), to, tokenId);
    }

    function ownerOf(uint256 tokenId) public view returns (address) {
        address tokenOwner = _owners[tokenId];
        if (tokenOwner == address(0)) revert TokenDoesNotExist();
        return tokenOwner;
    }

    function approve(address to, uint256 tokenId) external {
        address tokenOwner = ownerOf(tokenId);
        if (msg.sender != tokenOwner && !isApprovedForAll[tokenOwner][msg.sender]) revert NotApproved();
        getApproved[tokenId] = to;
        emit Approval(tokenOwner, to, tokenId);
    }

    function setApprovalForAll(address operator, bool approved) external {
        isApprovedForAll[msg.sender][operator] = approved;
        emit ApprovalForAll(msg.sender, operator, approved);
    }

    function transferFrom(address from, address to, uint256 tokenId) external {
        if (to == address(0)) revert ZeroAddress();
        if (ownerOf(tokenId) != from) revert NotTokenOwner();
        if (msg.sender != from && msg.sender != getApproved[tokenId] && !isApprovedForAll[from][msg.sender]) {
            revert NotApproved();
        }
        getApproved[tokenId] = address(0);
        balanceOf[from] -= 1;
        balanceOf[to] += 1;
        _owners[tokenId] = to;
        emit Transfer(from, to, tokenId);
    }

    function supportsInterface(bytes4 interfaceId) external pure returns (bool) {
        return interfaceId == 0x80ac58cd || interfaceId == 0x01ffc9a7; // ERC-721, ERC-165
    }
}

// assignments/00-shared/remix-demos/Demo05.sol

contract Assignment05Demo {
    string public result; address public mainContract;
    function run() external {
        BootcampNFT n = new BootcampNFT("Bootcamp NFT", "BNFT");
        address alice = address(0xA11CE);
        uint256 id1 = n.mint(alice);
        uint256 id2 = n.mint(address(this));
        n.transferFrom(address(this), alice, id2);
        require(n.ownerOf(id1) == alice && n.ownerOf(id2) == alice, "owners");
        mainContract = address(n);
        result = "PASS: minted NFT #1 and #2, ownerOf verified";
    }
}

