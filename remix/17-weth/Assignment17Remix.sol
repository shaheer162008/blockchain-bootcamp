// SPDX-License-Identifier: MIT
// Assignment 17 - flattened single file for Remix IDE (no imports).
// Compile with Solidity 0.8.26, deploy Assignment17Demo, call run(),
// then read result(). Generated with `forge flatten`.
pragma solidity ^0.8.26;

// assignments/17-weth/src/WETH.sol

/// @title WETH — Wrapped Ether (Assignment 17).
/// @notice ETH itself is not an ERC-20, so WETH wraps it 1:1: deposit ETH and
///         receive the same amount of WETH tokens; burn WETH to get ETH back.
///         The invariant is `totalSupply == address(this).balance` at all times.
contract WETH {
    string public name = "Wrapped Ether";
    string public symbol = "WETH";
    uint8 public decimals = 18;

    uint256 public totalSupply;
    mapping(address => uint256) public balanceOf;
    mapping(address => mapping(address => uint256)) public allowance;

    event Deposit(address indexed account, uint256 amount);
    event Withdrawal(address indexed account, uint256 amount);
    event Transfer(address indexed from, address indexed to, uint256 value);
    event Approval(address indexed owner, address indexed spender, uint256 value);

    error InsufficientBalance();
    error InsufficientAllowance();
    error ZeroAddress();
    error EthTransferFailed();

    /// @notice Wrap ETH: mint WETH 1:1 to the sender.
    function deposit() public payable {
        balanceOf[msg.sender] += msg.value;
        totalSupply += msg.value;
        emit Deposit(msg.sender, msg.value);
        emit Transfer(address(0), msg.sender, msg.value);
    }

    /// @notice Sending plain ETH to this contract wraps it automatically.
    receive() external payable {
        deposit();
    }

    /// @notice Unwrap: burn `amount` WETH and send the ETH back.
    function withdraw(uint256 amount) external {
        if (balanceOf[msg.sender] < amount) revert InsufficientBalance();
        // Burn first, then send ETH (checks-effects-interactions), so a
        // reentrant receiver cannot withdraw the same WETH twice.
        balanceOf[msg.sender] -= amount;
        totalSupply -= amount;
        emit Withdrawal(msg.sender, amount);
        emit Transfer(msg.sender, address(0), amount);

        (bool success,) = msg.sender.call{value: amount}("");
        if (!success) revert EthTransferFailed();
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
        if (allowed < amount) revert InsufficientAllowance();
        if (allowed != type(uint256).max) {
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
}

// assignments/00-shared/remix-demos/Demo17.sol

contract Assignment17Demo {
    string public result; address public mainContract;
    receive() external payable {}
    function run() external payable {
        require(msg.value >= 1 ether, "send 1 ETH");
        WETH w = new WETH();
        w.deposit{value: 1 ether}();
        require(w.balanceOf(address(this)) == 1 ether, "wrapped");
        w.withdraw(0.4 ether);
        require(w.balanceOf(address(this)) == 0.6 ether, "unwrapped part");
        mainContract = address(w);
        result = "PASS: wrapped 1 ETH to WETH, unwrapped 0.4 ETH";
    }
}

