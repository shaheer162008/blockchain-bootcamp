// SPDX-License-Identifier: MIT
// Assignment 21 - flattened single file for Remix IDE (no imports).
// Compile with Solidity 0.8.26, deploy Assignment21Demo, call run(),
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

// assignments/20-chainlink-ccip-bridge/src/CcipBridge.sol

/// @title BridgeToken — burn/mint token used on both "chains".
/// @notice `mint` is inherited from BootcampToken (owner-only); `burn` is
///         added here, also owner-only. The bridge contract must own the
///         token, so only the bridge can burn on send / mint on receive.
contract BridgeToken is BootcampToken {
    constructor(string memory name_, string memory symbol_) BootcampToken(name_, symbol_, 18, 0) {}

    function burn(address from, uint256 amount) external onlyOwner {
        _burn(from, amount);
    }
}

/// @title MockCCIPRouter — local simulation of the Chainlink CCIP router.
/// @notice On a real network the CCIP router (one per chain, at a published
///         address) accepts messages, the DON commits and executes them on
///         the destination chain, and fees are paid in LINK or native gas
///         token. Here a single mock records the message and `deliver`
///         plays the role of destination-chain execution.
contract MockCCIPRouter {
    struct Message {
        address sourceBridge;
        address destinationBridge;
        address recipient;
        uint256 amount;
        bool delivered;
        bool exists;
    }

    uint256 public nonce;
    mapping(bytes32 => Message) public messages;

    event MessageSent(
        bytes32 indexed messageId,
        address indexed sourceBridge,
        address indexed destinationBridge,
        address recipient,
        uint256 amount
    );
    event MessageDelivered(bytes32 indexed messageId);

    error UnknownMessage();
    error AlreadyDelivered();

    /// @notice Record a cross-chain message and return its traceable ID,
    ///         like the message ID CCIP returns (searchable on the CCIP explorer).
    function ccipSend(address sourceBridge, address destinationBridge, address recipient, uint256 amount)
        external
        returns (bytes32 messageId)
    {
        nonce += 1;
        messageId = keccak256(abi.encode(nonce, sourceBridge, destinationBridge, recipient, amount));
        messages[messageId] = Message({
            sourceBridge: sourceBridge,
            destinationBridge: destinationBridge,
            recipient: recipient,
            amount: amount,
            delivered: false,
            exists: true
        });
        emit MessageSent(messageId, sourceBridge, destinationBridge, recipient, amount);
    }

    /// @notice Simulate destination-chain execution of a recorded message.
    function deliver(bytes32 messageId) external {
        Message storage message = messages[messageId];
        if (!message.exists) revert UnknownMessage();
        if (message.delivered) revert AlreadyDelivered();
        message.delivered = true;
        emit MessageDelivered(messageId);
        CcipBridge(message.destinationBridge).receiveMessage(messageId, message.recipient, message.amount);
    }
}

/// @title CcipBridge — burn on the source side, mint on the destination side.
/// @notice One instance per "chain" (here: two instances in one local EVM).
///         Real CCIP token pools either lock/unlock or burn/mint depending on
///         the token; this models the burn-and-mint variant.
contract CcipBridge {
    BridgeToken public immutable token;
    MockCCIPRouter public immutable router;

    mapping(bytes32 => bool) public processedMessages;

    event TokensSent(bytes32 indexed messageId, address indexed sender, address indexed recipient, uint256 amount);
    event TokensReceived(bytes32 indexed messageId, address indexed recipient, uint256 amount);

    error ZeroAmount();
    error OnlyRouter();
    error MessageAlreadyProcessed();

    constructor(address token_, address router_) {
        token = BridgeToken(token_);
        router = MockCCIPRouter(router_);
    }

    /// @notice Burn the sender's tokens here and send a CCIP message asking
    ///         the destination bridge to mint the same amount to `recipient`.
    function sendTokens(address destinationBridge, address recipient, uint256 amount)
        external
        returns (bytes32 messageId)
    {
        if (amount == 0) revert ZeroAmount();
        token.burn(msg.sender, amount);
        messageId = router.ccipSend(address(this), destinationBridge, recipient, amount);
        emit TokensSent(messageId, msg.sender, recipient, amount);
    }

    /// @notice Called by the router on delivery. Only the router may call it,
    ///         and each message ID can be processed exactly once (replay guard).
    function receiveMessage(bytes32 messageId, address recipient, uint256 amount) external {
        if (msg.sender != address(router)) revert OnlyRouter();
        if (processedMessages[messageId]) revert MessageAlreadyProcessed();
        processedMessages[messageId] = true;
        token.mint(recipient, amount);
        emit TokensReceived(messageId, recipient, amount);
    }
}

// assignments/21-custom-bridge/src/CustomBridge.sol

/// @title SourceBridge — burns tokens and emits an event a backend watches.
/// @notice There is no on-chain messaging here: an authorised off-chain
///         relayer observes `TransferInitiated`, waits for confirmations,
///         then calls the destination bridge. Transfer IDs increment so the
///         destination can enforce exactly-once minting.
contract SourceBridge {
    BridgeToken public immutable token;
    uint256 public nextTransferId = 1;

    event TransferInitiated(
        uint256 indexed transferId, address indexed sender, address indexed recipient, uint256 amount
    );

    error ZeroAmount();
    error ZeroAddress();

    constructor(address token_) {
        token = BridgeToken(token_);
    }

    /// @notice Burn `amount` of the caller's tokens and announce the transfer
    ///         for `destinationRecipient` on the other chain.
    function lockAndBurn(uint256 amount, address destinationRecipient) external returns (uint256 transferId) {
        if (amount == 0) revert ZeroAmount();
        if (destinationRecipient == address(0)) revert ZeroAddress();
        transferId = nextTransferId;
        nextTransferId += 1;
        token.burn(msg.sender, amount);
        emit TransferInitiated(transferId, msg.sender, destinationRecipient, amount);
    }
}

/// @title DestinationBridge — mints when the authorised relayer says so.
/// @notice Trust model: whoever holds the relayer key can mint. That is the
///         whole security of this design — compare CCIP (Assignment 20),
///         where a decentralised oracle network attests to the source event.
contract DestinationBridge {
    BridgeToken public immutable token;
    address public owner;
    address public relayer;

    mapping(uint256 => bool) public processedTransferIds;

    event TransferCompleted(uint256 indexed transferId, address indexed recipient, uint256 amount);
    event RelayerUpdated(address indexed previousRelayer, address indexed newRelayer);

    error NotOwner();
    error NotRelayer();
    error ZeroAddress();
    error TransferAlreadyProcessed();

    constructor(address token_, address relayer_) {
        token = BridgeToken(token_);
        owner = msg.sender;
        relayer = relayer_;
    }

    function setRelayer(address newRelayer) external {
        if (msg.sender != owner) revert NotOwner();
        if (newRelayer == address(0)) revert ZeroAddress();
        emit RelayerUpdated(relayer, newRelayer);
        relayer = newRelayer;
    }

    /// @notice Mint the bridged amount. Only the relayer, and each transferId
    ///         exactly once — the idempotency guard that makes relayer
    ///         retries safe.
    function mintOnDestination(uint256 transferId, address recipient, uint256 amount) external {
        if (msg.sender != relayer) revert NotRelayer();
        if (processedTransferIds[transferId]) revert TransferAlreadyProcessed();
        processedTransferIds[transferId] = true;
        token.mint(recipient, amount);
        emit TransferCompleted(transferId, recipient, amount);
    }
}

// assignments/00-shared/remix-demos/Demo21.sol

contract Assignment21Demo {
    string public result; address public mainContract;
    function run() external {
        BridgeToken srcToken = new BridgeToken("Bridge Token", "BRG");
        BridgeToken dstToken = new BridgeToken("Bridge Token", "BRG");
        SourceBridge src = new SourceBridge(address(srcToken));
        DestinationBridge dst = new DestinationBridge(address(dstToken), address(this));
        srcToken.mint(address(this), 100 ether);
        srcToken.transferOwnership(address(src));
        dstToken.transferOwnership(address(dst));
        uint256 id = src.lockAndBurn(30 ether, address(0xB0B));
        dst.mintOnDestination(id, address(0xB0B), 30 ether);
        require(dstToken.balanceOf(address(0xB0B)) == 30 ether, "minted on destination");
        mainContract = address(src);
        result = "PASS: burned 30 on source, relayer minted 30 on destination";
    }
}

