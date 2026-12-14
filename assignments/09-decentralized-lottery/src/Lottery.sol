// SPDX-License-Identifier: MIT
pragma solidity ^0.8.26;

/// @notice Minimal ERC-20 surface the lottery needs (test USDC in tests).
interface IERC20 {
    function transfer(address to, uint256 amount) external returns (bool);
    function transferFrom(address from, address to, uint256 amount) external returns (bool);
    function balanceOf(address account) external view returns (uint256);
}

/// @notice VRF-style coordinator: the lottery asks for randomness and the
///         coordinator later calls back with the random words. On a real
///         network this is Chainlink VRF; locally it is MockVRFCoordinator.
interface IVRFCoordinator {
    function requestRandomWords() external returns (uint256 requestId);
}

/// @title Lottery — decentralized lottery (Assignment 9).
/// @notice Players pay an entry fee in an ERC-20 token (test USDC, 6 decimals,
///         in the tests). Chainlink-Automation-compatible checkUpkeep /
///         performUpkeep decide when a round closes; a VRF-style coordinator
///         supplies the randomness that picks the winner, who receives the
///         entire token balance. The next round then opens automatically.
contract Lottery {
    enum State {
        OPEN,
        CALCULATING
    }

    IERC20 public immutable token;
    IVRFCoordinator public immutable coordinator;
    uint256 public immutable entranceFee;
    uint256 public immutable interval;

    State public state;
    address[] public players;
    address public recentWinner;
    uint256 public round;
    uint256 public lastTimestamp;
    uint256 public pendingRequestId;

    event Entered(address indexed player, uint256 indexed round);
    event RandomnessRequested(uint256 indexed requestId, uint256 indexed round);
    event WinnerPicked(address indexed winner, uint256 prize, uint256 indexed round);

    error LotteryNotOpen();
    error UpkeepNotNeeded();
    error OnlyCoordinator();
    error UnexpectedRequestId();
    error NoRandomWords();
    error TransferFailed();
    error ZeroAddress();

    constructor(address token_, uint256 entranceFee_, uint256 interval_, address coordinator_) {
        if (token_ == address(0) || coordinator_ == address(0)) revert ZeroAddress();
        token = IERC20(token_);
        entranceFee = entranceFee_;
        interval = interval_;
        coordinator = IVRFCoordinator(coordinator_);
        state = State.OPEN;
        round = 1;
        lastTimestamp = block.timestamp;
    }

    /// @notice Enter the current round. Caller must approve the entrance fee first.
    function enterLottery() external {
        if (state != State.OPEN) revert LotteryNotOpen();
        players.push(msg.sender);
        if (!token.transferFrom(msg.sender, address(this), entranceFee)) revert TransferFailed();
        emit Entered(msg.sender, round);
    }

    /// @notice Chainlink Automation interface: off-chain nodes poll this to
    ///         decide whether performUpkeep should be called.
    function checkUpkeep(bytes calldata) external view returns (bool upkeepNeeded, bytes memory performData) {
        upkeepNeeded = state == State.OPEN && players.length > 0 && token.balanceOf(address(this)) > 0
            && (block.timestamp - lastTimestamp) >= interval;
        performData = "";
    }

    /// @notice Chainlink Automation interface: closes entries and requests
    ///         randomness from the coordinator. Anyone may call it, but it
    ///         only succeeds when checkUpkeep conditions actually hold.
    function performUpkeep(bytes calldata) external {
        (bool upkeepNeeded,) = this.checkUpkeep("");
        if (!upkeepNeeded) revert UpkeepNotNeeded();
        state = State.CALCULATING;
        pendingRequestId = coordinator.requestRandomWords();
        emit RandomnessRequested(pendingRequestId, round);
    }

    /// @notice VRF callback. Only the coordinator may deliver randomness.
    function rawFulfillRandomWords(uint256 requestId, uint256[] calldata words) external {
        if (msg.sender != address(coordinator)) revert OnlyCoordinator();
        if (state != State.CALCULATING || requestId != pendingRequestId) revert UnexpectedRequestId();
        if (words.length == 0) revert NoRandomWords();

        address winner = players[words[0] % players.length];
        uint256 prize = token.balanceOf(address(this));

        // Effects before the payout transfer: open the next round first.
        recentWinner = winner;
        uint256 finishedRound = round;
        players = new address[](0);
        state = State.OPEN;
        lastTimestamp = block.timestamp;
        round = finishedRound + 1;
        pendingRequestId = 0;

        emit WinnerPicked(winner, prize, finishedRound);
        if (prize > 0 && !token.transfer(winner, prize)) revert TransferFailed();
    }

    function getPlayers() external view returns (address[] memory) {
        return players;
    }

    function getPlayerCount() external view returns (uint256) {
        return players.length;
    }
}
