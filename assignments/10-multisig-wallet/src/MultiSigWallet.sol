// SPDX-License-Identifier: MIT
pragma solidity ^0.8.26;

/// @title MultiSigWallet — 2-of-3 multisig wallet (Assignment 10).
/// @notice Any owner can submit a transaction; it executes only after at
///         least `threshold` distinct owners have approved it, and exactly
///         once. The constructor is generic (any owner set / threshold) and
///         the tests deploy the classic 3 owners, threshold 2.
contract MultiSigWallet {
    struct Transaction {
        address to;
        uint256 value;
        bytes data;
        bool executed;
        uint256 numApprovals;
    }

    address[] public owners;
    mapping(address => bool) public isOwner;
    uint256 public immutable threshold;

    Transaction[] public transactions;
    mapping(uint256 => mapping(address => bool)) public isApproved;

    event Deposit(address indexed sender, uint256 amount);
    event TransactionSubmitted(uint256 indexed txId, address indexed to, uint256 value, bytes data);
    event TransactionApproved(uint256 indexed txId, address indexed owner);
    event TransactionExecuted(uint256 indexed txId);

    error NotOwner();
    error InvalidOwners();
    error InvalidThreshold();
    error DuplicateOwner();
    error ZeroAddress();
    error TxDoesNotExist();
    error TxAlreadyExecuted();
    error AlreadyApproved();
    error NotEnoughApprovals();
    error ExecutionFailed();

    modifier onlyOwner() {
        if (!isOwner[msg.sender]) revert NotOwner();
        _;
    }

    modifier txExists(uint256 txId) {
        if (txId >= transactions.length) revert TxDoesNotExist();
        _;
    }

    constructor(address[] memory owners_, uint256 threshold_) {
        if (owners_.length == 0) revert InvalidOwners();
        if (threshold_ == 0 || threshold_ > owners_.length) revert InvalidThreshold();
        for (uint256 i = 0; i < owners_.length; i++) {
            address owner = owners_[i];
            if (owner == address(0)) revert ZeroAddress();
            if (isOwner[owner]) revert DuplicateOwner();
            isOwner[owner] = true;
            owners.push(owner);
        }
        threshold = threshold_;
    }

    receive() external payable {
        emit Deposit(msg.sender, msg.value);
    }

    function submitTransaction(address to, uint256 value, bytes calldata data)
        external
        onlyOwner
        returns (uint256 txId)
    {
        txId = transactions.length;
        transactions.push(Transaction({to: to, value: value, data: data, executed: false, numApprovals: 0}));
        emit TransactionSubmitted(txId, to, value, data);
    }

    function approveTransaction(uint256 txId) external onlyOwner txExists(txId) {
        Transaction storage txn = transactions[txId];
        if (txn.executed) revert TxAlreadyExecuted();
        if (isApproved[txId][msg.sender]) revert AlreadyApproved();
        isApproved[txId][msg.sender] = true;
        txn.numApprovals += 1;
        emit TransactionApproved(txId, msg.sender);
    }

    function executeTransaction(uint256 txId) external onlyOwner txExists(txId) {
        Transaction storage txn = transactions[txId];
        if (txn.executed) revert TxAlreadyExecuted();
        if (txn.numApprovals < threshold) revert NotEnoughApprovals();
        // Mark executed BEFORE the external call so it can never run twice,
        // even if the target re-enters this wallet.
        txn.executed = true;
        (bool success,) = txn.to.call{value: txn.value}(txn.data);
        if (!success) revert ExecutionFailed();
        emit TransactionExecuted(txId);
    }

    function getOwners() external view returns (address[] memory) {
        return owners;
    }

    function getTransactionCount() external view returns (uint256) {
        return transactions.length;
    }
}
