// SPDX-License-Identifier: MIT
// Assignment 03 - flattened single file for Remix IDE (no imports).
// Compile with Solidity 0.8.26, deploy Assignment03Demo, call run(),
// then read result(). Generated with `forge flatten`.
pragma solidity ^0.8.26;

// assignments/03-fund-me/src/FundMe.sol

/// @title FundMe — crowdfunding with a minimum contribution (Assignment 3).
/// @notice Anyone can fund with at least 0.01 ether; only the owner (the
///         deployer) can withdraw, which resets every funder record and
///         sends the full balance to the owner.
contract FundMe {
    uint256 public constant MINIMUM_FUND = 0.01 ether;

    address public immutable owner;
    mapping(address => uint256) public addressToAmountFunded;
    address[] public funders;

    event Funded(address indexed funder, uint256 amount);
    event Withdrawn(address indexed owner, uint256 amount);

    error BelowMinimum();
    error NotOwner();
    error WithdrawFailed();

    modifier onlyOwner() {
        if (msg.sender != owner) revert NotOwner();
        _;
    }

    constructor() {
        owner = msg.sender;
    }

    function fund() public payable {
        if (msg.value < MINIMUM_FUND) revert BelowMinimum();
        if (addressToAmountFunded[msg.sender] == 0) {
            funders.push(msg.sender);
        }
        addressToAmountFunded[msg.sender] += msg.value;
        emit Funded(msg.sender, msg.value);
    }

    function withdraw() external onlyOwner {
        for (uint256 i = 0; i < funders.length; i++) {
            addressToAmountFunded[funders[i]] = 0;
        }
        delete funders;

        uint256 amount = address(this).balance;
        (bool success,) = owner.call{value: amount}("");
        if (!success) revert WithdrawFailed();
        emit Withdrawn(owner, amount);
    }

    function getFundersCount() external view returns (uint256) {
        return funders.length;
    }

    /// @notice Plain ETH transfers (no calldata) are treated as funding.
    receive() external payable {
        fund();
    }

    /// @notice Calls with unknown calldata are also treated as funding.
    fallback() external payable {
        fund();
    }
}

// assignments/00-shared/remix-demos/Demo03.sol

contract Assignment03Demo {
    string public result; address public mainContract;
    receive() external payable {}
    function run() external payable {
        require(msg.value >= 0.1 ether, "send 0.1 ETH");
        FundMe c = new FundMe();
        c.fund{value: 0.1 ether}();
        require(address(c).balance == 0.1 ether, "funded");
        c.withdraw();
        require(address(c).balance == 0, "withdrawn");
        mainContract = address(c);
        result = "PASS: funded 0.1 ETH, owner withdrew, balance 0";
    }
}

