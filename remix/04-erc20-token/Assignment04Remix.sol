// SPDX-License-Identifier: MIT
// Assignment 04 - flattened single file for Remix IDE (no imports).
// Compile with Solidity 0.8.26, deploy Assignment04Demo, call run(),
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

// assignments/00-shared/remix-demos/Demo04.sol

contract Assignment04Demo {
    string public result; address public mainContract;
    function run() external {
        BootcampToken t = new BootcampToken("Bootcamp Token", "BOOT", 18, 1000 ether);
        address alice = address(0xA11CE); address bob = address(0xB0B);
        t.transfer(alice, 100 ether);
        t.approve(address(this), 0);
        require(t.balanceOf(alice) == 100 ether, "transfer");
        mainContract = address(t);
        result = "PASS: ERC20 deployed, 100 BOOT transferred to Alice";
        bob;
    }
}

