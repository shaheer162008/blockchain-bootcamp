// SPDX-License-Identifier: MIT
// Assignment 13 - flattened single file for Remix IDE (no imports).
// Compile with Solidity 0.8.26, deploy Assignment13Demo, call run(),
// then read result(). Generated with `forge flatten`.
pragma solidity ^0.8.26;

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

// assignments/13-eip3009-transfer-with-authorization/src/AuthorizationToken.sol

/// @title AuthorizationToken — EIP-3009 transferWithAuthorization (Assignment 13).
/// @notice Extends the Assignment 4 ERC-20 with gasless transfers: the holder
///         signs an EIP-712 authorization off-chain and ANY other wallet (a
///         relayer) can submit it on-chain and pay the gas. Each authorization
///         carries a validity window and a random nonce that can be used only
///         once, so it cannot be replayed. This is the mechanism behind
///         gasless USDC payments (x402 and friends).
contract AuthorizationToken is BootcampToken {
    bytes32 public constant DOMAIN_TYPEHASH =
        keccak256("EIP712Domain(string name,string version,uint256 chainId,address verifyingContract)");
    bytes32 public constant TRANSFER_WITH_AUTHORIZATION_TYPEHASH = keccak256(
        "TransferWithAuthorization(address from,address to,uint256 value,uint256 validAfter,uint256 validBefore,bytes32 nonce)"
    );
    bytes32 public constant CANCEL_AUTHORIZATION_TYPEHASH =
        keccak256("CancelAuthorization(address authorizer,bytes32 nonce)");

    /// @notice authorizer => nonce => used or cancelled.
    mapping(address => mapping(bytes32 => bool)) public authorizationState;

    event AuthorizationUsed(address indexed authorizer, bytes32 indexed nonce);
    event AuthorizationCanceled(address indexed authorizer, bytes32 indexed nonce);

    error AuthorizationNotYetValid();
    error AuthorizationExpired();
    error AuthorizationAlreadyUsed();
    error InvalidSignature();

    constructor(string memory name_, string memory symbol_, uint8 decimals_, uint256 initialSupply)
        BootcampToken(name_, symbol_, decimals_, initialSupply)
    {}

    /// @notice EIP-712 domain: name is the token name, version "1". Computed
    ///         dynamically so signatures stay bound to the current chain.
    function domainSeparator() public view returns (bytes32) {
        return keccak256(
            abi.encode(DOMAIN_TYPEHASH, keccak256(bytes(name)), keccak256(bytes("1")), block.chainid, address(this))
        );
    }

    /// @notice USDC-style accessor for the same value.
    function DOMAIN_SEPARATOR() external view returns (bytes32) {
        return domainSeparator();
    }

    /// @notice The digest the holder signs for transferWithAuthorization.
    function getDigest(address from, address to, uint256 value, uint256 validAfter, uint256 validBefore, bytes32 nonce)
        public
        view
        returns (bytes32)
    {
        bytes32 structHash = keccak256(
            abi.encode(TRANSFER_WITH_AUTHORIZATION_TYPEHASH, from, to, value, validAfter, validBefore, nonce)
        );
        return keccak256(abi.encodePacked("\x19\x01", domainSeparator(), structHash));
    }

    /// @notice The digest the authorizer signs to cancel an authorization.
    function getCancelDigest(address authorizer, bytes32 nonce) public view returns (bytes32) {
        bytes32 structHash = keccak256(abi.encode(CANCEL_AUTHORIZATION_TYPEHASH, authorizer, nonce));
        return keccak256(abi.encodePacked("\x19\x01", domainSeparator(), structHash));
    }

    /// @notice Execute a signed authorization. msg.sender is just the relayer
    ///         paying gas; the funds move from `from` to `to`.
    function transferWithAuthorization(
        address from,
        address to,
        uint256 value,
        uint256 validAfter,
        uint256 validBefore,
        bytes32 nonce,
        uint8 v,
        bytes32 r,
        bytes32 s
    ) external {
        if (block.timestamp <= validAfter) revert AuthorizationNotYetValid();
        if (block.timestamp >= validBefore) revert AuthorizationExpired();
        if (authorizationState[from][nonce]) revert AuthorizationAlreadyUsed();

        address recovered = ecrecover(getDigest(from, to, value, validAfter, validBefore, nonce), v, r, s);
        if (recovered == address(0) || recovered != from) revert InvalidSignature();

        // Mark the nonce used BEFORE moving funds: no replay, no re-entry reuse.
        authorizationState[from][nonce] = true;
        emit AuthorizationUsed(from, nonce);
        _transfer(from, to, value);
    }

    /// @notice Cancel an unused authorization so it can never be executed.
    /// @dev The authorizer is msg.sender here, so the signer submits their own
    ///      cancellation. (Real USDC takes an explicit `authorizer` parameter,
    ///      which also lets a relayer submit the cancellation.)
    function cancelAuthorization(bytes32 nonce, uint8 v, bytes32 r, bytes32 s) external {
        if (authorizationState[msg.sender][nonce]) revert AuthorizationAlreadyUsed();
        address recovered = ecrecover(getCancelDigest(msg.sender, nonce), v, r, s);
        if (recovered == address(0) || recovered != msg.sender) revert InvalidSignature();

        authorizationState[msg.sender][nonce] = true;
        emit AuthorizationCanceled(msg.sender, nonce);
    }
}

// assignments/00-shared/remix-demos/Demo13.sol

contract Assignment13Demo {
    string public result; address public mainContract; bytes32 public digest;
    function run() external {
        AuthorizationToken t = new AuthorizationToken("Auth Token", "AUTH", 6, 1000e6);
        digest = t.getDigest(address(this), address(0xB0B), 50e6, 0, block.timestamp + 3600, bytes32(uint256(1)));
        mainContract = address(t);
        result = "PASS: EIP-3009 transfer authorization digest computed";
    }
}

