// SPDX-License-Identifier: MIT
// Assignment 06 - flattened single file for Remix IDE (no imports).
// Compile with Solidity 0.8.26, deploy Assignment06Demo, call run(),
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

// assignments/04-erc20-token/src/BootcampToken.sol

/// @title BootcampToken — a minimal, dependency-free ERC-20 (Assignment 4).
/// @notice Implements transfer / approve / transferFrom / allowance exactly as
///         EIP-20 specifies. The deployer is the owner and the only minter,
///         which later assignments reuse for test tokens (e.g. mock USDC).
contract BootcampToken {
    string public name;
    string public symbol;
    uint8 public immutable decimals;
    uint256 public totalSupply;
    address public owner;

    mapping(address => uint256) public balanceOf;
    mapping(address => mapping(address => uint256)) public allowance;

    event Transfer(address indexed from, address indexed to, uint256 value);
    event Approval(address indexed owner, address indexed spender, uint256 value);
    event OwnershipTransferred(address indexed previousOwner, address indexed newOwner);

    error NotOwner();
    error ZeroAddress();
    error InsufficientBalance();
    error InsufficientAllowance();

    modifier onlyOwner() {
        if (msg.sender != owner) revert NotOwner();
        _;
    }

    constructor(string memory name_, string memory symbol_, uint8 decimals_, uint256 initialSupply) {
        name = name_;
        symbol = symbol_;
        decimals = decimals_;
        owner = msg.sender;
        if (initialSupply > 0) _mint(msg.sender, initialSupply);
    }

    function transferOwnership(address newOwner) external onlyOwner {
        if (newOwner == address(0)) revert ZeroAddress();
        emit OwnershipTransferred(owner, newOwner);
        owner = newOwner;
    }

    function mint(address to, uint256 amount) external onlyOwner {
        _mint(to, amount);
    }

    function transfer(address to, uint256 amount) external returns (bool) {
        _transfer(msg.sender, to, amount);
        return true;
    }

    function approve(address spender, uint256 amount) external returns (bool) {
        if (spender == address(0)) revert ZeroAddress();
        allowance[msg.sender][spender] = amount;
        emit Approval(msg.sender, spender, amount);
        return true;
    }

    function transferFrom(address from, address to, uint256 amount) external returns (bool) {
        uint256 allowed = allowance[from][msg.sender];
        if (allowed != type(uint256).max) {
            if (allowed < amount) revert InsufficientAllowance();
            allowance[from][msg.sender] = allowed - amount;
        }
        _transfer(from, to, amount);
        return true;
    }

    function _transfer(address from, address to, uint256 amount) internal {
        if (to == address(0)) revert ZeroAddress();
        if (balanceOf[from] < amount) revert InsufficientBalance();
        balanceOf[from] -= amount;
        balanceOf[to] += amount;
        emit Transfer(from, to, amount);
    }

    function _mint(address to, uint256 amount) internal {
        if (to == address(0)) revert ZeroAddress();
        totalSupply += amount;
        balanceOf[to] += amount;
        emit Transfer(address(0), to, amount);
    }

    function _burn(address from, uint256 amount) internal {
        if (balanceOf[from] < amount) revert InsufficientBalance();
        balanceOf[from] -= amount;
        totalSupply -= amount;
        emit Transfer(from, address(0), amount);
    }
}

// assignments/06-nft-marketplace/src/NftMarketplace.sol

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

// assignments/00-shared/remix-demos/Demo06.sol

contract Assignment06Demo {
    string public result; address public mainContract;
    function run() external {
        BootcampToken t = new BootcampToken("Bootcamp Token", "BOOT", 18, 1000 ether);
        BootcampNFT n = new BootcampNFT("Bootcamp NFT", "BNFT");
        NftMarketplace m = new NftMarketplace(t, n);
        n.setMinter(address(m));
        t.approve(address(m), 5 ether);
        uint256 id = m.buy();
        require(n.ownerOf(id) == address(this), "nft owner");
        require(t.balanceOf(address(m)) == 5 ether, "paid 5");
        mainContract = address(m);
        result = "PASS: approved 5 BOOT, paid marketplace, received NFT";
    }
}

