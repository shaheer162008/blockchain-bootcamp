// SPDX-License-Identifier: MIT
// Assignment 09 - flattened single file for Remix IDE (no imports).
// Compile with Solidity 0.8.26, deploy Assignment09Demo, call run(),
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

// assignments/09-decentralized-lottery/src/Lottery.sol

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

// assignments/09-decentralized-lottery/src/MockVRFCoordinator.sol

interface ILotteryCallback {
    function rawFulfillRandomWords(uint256 requestId, uint256[] calldata words) external;
}

/// @title MockVRFCoordinator — local stand-in for Chainlink VRF (Assignment 9).
/// @notice Records randomness requests and lets a test deliver a chosen word
///         through fulfill(). This is NOT secure randomness: whoever calls
///         fulfill picks the word. It only proves the request/callback flow
///         locally. A real deployment uses the network's Chainlink VRF
///         coordinator, a keyHash (gas lane) and a funded subscription.
contract MockVRFCoordinator {
    uint256 public nextRequestId = 1;
    uint256 public lastRequestId;
    address public lastRequester;

    event RandomWordsRequested(uint256 indexed requestId, address indexed requester);

    function requestRandomWords() external returns (uint256 requestId) {
        requestId = nextRequestId++;
        lastRequestId = requestId;
        lastRequester = msg.sender;
        emit RandomWordsRequested(requestId, msg.sender);
    }

    /// @notice Deliver one random word to the lottery for its pending request.
    function fulfill(address lottery, uint256 word) external {
        uint256[] memory words = new uint256[](1);
        words[0] = word;
        ILotteryCallback(lottery).rawFulfillRandomWords(lastRequestId, words);
    }
}

// assignments/00-shared/remix-demos/Demo09.sol

contract Assignment09Demo {
    string public result; address public mainContract;
    function run() external {
        BootcampToken usdc = new BootcampToken("Mock USDC", "USDC", 6, 1000e6);
        MockVRFCoordinator coord = new MockVRFCoordinator();
        Lottery lot = new Lottery(address(usdc), 10e6, 60, address(coord));
        usdc.approve(address(lot), 10e6);
        lot.enterLottery();
        require(lot.getPlayerCount() == 1, "entered");
        mainContract = address(lot);
        result = "PASS: entered lottery with 10 test USDC, 1 player";
    }
}

