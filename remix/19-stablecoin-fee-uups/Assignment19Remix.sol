// SPDX-License-Identifier: MIT
// Assignment 19 - flattened single file for Remix IDE (no imports).
// Compile with Solidity 0.8.26, deploy Assignment19Demo, call run(),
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

// assignments/18-collateral-stablecoin/src/Stablecoin.sol

/// @title MockPriceFeed — a local stand-in for a Chainlink AggregatorV3 feed.
/// @notice Answers use 8 decimals, exactly like Chainlink USD feeds
///         (e.g. $2,000 is reported as 2000e8). Anyone can move the price,
///         which is precisely why this is a test mock and nothing more.
contract MockPriceFeed {
    uint8 public constant decimals = 8;
    int256 private s_answer;
    uint256 private s_updatedAt;

    constructor(int256 initialAnswer) {
        s_answer = initialAnswer;
        s_updatedAt = block.timestamp;
    }

    function updateAnswer(int256 newAnswer) external {
        s_answer = newAnswer;
        s_updatedAt = block.timestamp;
    }

    /// @notice Same shape as AggregatorV3Interface.latestRoundData().
    function latestRoundData()
        external
        view
        returns (uint80 roundId, int256 answer, uint256 startedAt, uint256 updatedAt, uint80 answeredInRound)
    {
        return (1, s_answer, s_updatedAt, s_updatedAt, 1);
    }
}

/// @title DecentralizedStableCoin (DSC) — the stablecoin token itself.
/// @notice Extends the Assignment 4 ERC-20. `mint(address,uint256)` is
///         inherited and already owner-only; `burn(address,uint256)` is added
///         here, also owner-only. The StablecoinEngine must be made the owner
///         so that only the engine can create or destroy DSC.
contract DecentralizedStableCoin is BootcampToken {
    constructor() BootcampToken("Decentralized Stable Coin", "DSC", 18, 0) {}

    function burn(address from, uint256 amount) external onlyOwner {
        _burn(from, amount);
    }
}

/// @title StablecoinEngine — over-collateralised DSC minting (Patrick Collins style).
/// @notice Users deposit collateral (mock WETH, 18 decimals), mint DSC worth
///         at most 50% of the collateral's USD value, and can be liquidated
///         (with a 10% bonus to the liquidator) if their health factor drops
///         below 1e18.
///
///         Health factor = (collateralUsd * 50 / 100) * 1e18 / debt
///         A health factor of exactly 1e18 means the position is at the
///         liquidation boundary; zero debt means infinite health.
contract StablecoinEngine {
    uint256 public constant LIQUIDATION_THRESHOLD = 50; // percent
    uint256 public constant LIQUIDATION_PRECISION = 100;
    uint256 public constant LIQUIDATION_BONUS = 10; // percent
    uint256 public constant MIN_HEALTH_FACTOR = 1e18;

    BootcampToken public immutable collateralToken;
    MockPriceFeed public immutable priceFeed;
    DecentralizedStableCoin public immutable dsc;

    mapping(address => uint256) public collateralDeposited;
    mapping(address => uint256) public dscMinted; // debt per user

    event CollateralDeposited(address indexed user, uint256 amount);
    event CollateralRedeemed(address indexed user, uint256 amount);
    event DscMinted(address indexed user, uint256 amount);
    event DscBurned(address indexed user, uint256 amount);
    event Liquidated(address indexed user, address indexed liquidator, uint256 debtCovered, uint256 collateralSeized);

    error ZeroAmount();
    error InvalidPrice();
    error BreaksHealthFactor(uint256 healthFactor);
    error HealthFactorOk();
    error DebtToCoverTooLarge();
    error NotEnoughCollateral();

    constructor(address collateralToken_, address priceFeed_, address dsc_) {
        collateralToken = BootcampToken(collateralToken_);
        priceFeed = MockPriceFeed(priceFeed_);
        dsc = DecentralizedStableCoin(dsc_);
    }

    // ------------------------------------------------------------------ views

    /// @notice USD value (18 decimals) of `amount` collateral tokens (18 decimals).
    ///         Feed answer has 8 decimals, so: usd = price * amount / 1e8.
    function getUsdValue(uint256 amount) public view returns (uint256) {
        uint256 price = _price();
        return (price * amount) / 1e8;
    }

    /// @notice Collateral amount (18 decimals) worth `usdAmount` (18 decimals).
    function getTokenAmountFromUsd(uint256 usdAmount) public view returns (uint256) {
        uint256 price = _price();
        return (usdAmount * 1e8) / price;
    }

    function getHealthFactor(address user) public view returns (uint256) {
        uint256 debt = dscMinted[user];
        if (debt == 0) return type(uint256).max;
        uint256 collateralUsd = getUsdValue(collateralDeposited[user]);
        uint256 adjusted = (collateralUsd * LIQUIDATION_THRESHOLD) / LIQUIDATION_PRECISION;
        return (adjusted * 1e18) / debt;
    }

    function _price() internal view returns (uint256) {
        (, int256 answer,,,) = priceFeed.latestRoundData();
        if (answer <= 0) revert InvalidPrice();
        return uint256(answer);
    }

    function _revertIfHealthFactorBroken(address user) internal view {
        uint256 hf = getHealthFactor(user);
        if (hf < MIN_HEALTH_FACTOR) revert BreaksHealthFactor(hf);
    }

    // ------------------------------------------------------------- user flows

    function depositCollateral(uint256 amount) public {
        if (amount == 0) revert ZeroAmount();
        collateralDeposited[msg.sender] += amount;
        emit CollateralDeposited(msg.sender, amount);
        collateralToken.transferFrom(msg.sender, address(this), amount);
    }

    function mintDsc(uint256 amount) public {
        if (amount == 0) revert ZeroAmount();
        dscMinted[msg.sender] += amount;
        _revertIfHealthFactorBroken(msg.sender);
        emit DscMinted(msg.sender, amount);
        dsc.mint(msg.sender, amount);
    }

    function depositAndMint(uint256 collateralAmount, uint256 mintAmount) external {
        depositCollateral(collateralAmount);
        mintDsc(mintAmount);
    }

    /// @notice Repay debt. Caller must approve the engine to pull their DSC;
    ///         the engine then burns it (the engine owns the DSC token).
    function burnDsc(uint256 amount) public {
        if (amount == 0) revert ZeroAmount();
        if (amount > dscMinted[msg.sender]) revert DebtToCoverTooLarge();
        dscMinted[msg.sender] -= amount;
        emit DscBurned(msg.sender, amount);
        dsc.transferFrom(msg.sender, address(this), amount);
        dsc.burn(address(this), amount);
    }

    function redeemCollateral(uint256 amount) public {
        if (amount == 0) revert ZeroAmount();
        if (amount > collateralDeposited[msg.sender]) revert NotEnoughCollateral();
        collateralDeposited[msg.sender] -= amount;
        _revertIfHealthFactorBroken(msg.sender);
        emit CollateralRedeemed(msg.sender, amount);
        collateralToken.transfer(msg.sender, amount);
    }

    // ------------------------------------------------------------- liquidation

    /// @notice Liquidate an unhealthy position. The liquidator covers
    ///         `debtToCover` of the user's DSC debt (their own DSC is burned;
    ///         they must approve the engine first) and receives collateral
    ///         worth that amount plus a 10% bonus.
    function liquidate(address user, uint256 debtToCover) external {
        if (debtToCover == 0) revert ZeroAmount();
        uint256 startingHf = getHealthFactor(user);
        if (startingHf >= MIN_HEALTH_FACTOR) revert HealthFactorOk();
        if (debtToCover > dscMinted[user]) revert DebtToCoverTooLarge();

        uint256 tokenAmount = getTokenAmountFromUsd(debtToCover);
        uint256 bonus = (tokenAmount * LIQUIDATION_BONUS) / LIQUIDATION_PRECISION;
        uint256 totalSeized = tokenAmount + bonus;
        if (totalSeized > collateralDeposited[user]) revert NotEnoughCollateral();

        collateralDeposited[user] -= totalSeized;
        dscMinted[user] -= debtToCover;

        // The position must actually get healthier (full liquidation => max HF).
        if (getHealthFactor(user) <= startingHf) revert BreaksHealthFactor(getHealthFactor(user));

        emit Liquidated(user, msg.sender, debtToCover, totalSeized);
        dsc.transferFrom(msg.sender, address(this), debtToCover);
        dsc.burn(address(this), debtToCover);
        collateralToken.transfer(msg.sender, totalSeized);
    }
}

// assignments/19-stablecoin-fee-uups/src/FeeStablecoin.sol

/// @notice Minimal ERC-1967 proxy + UUPS base, written inline so this
///         assignment is self-contained (same pattern as Assignment 16).
///         The implementation address lives in the standard ERC-1967 slot:
///         bytes32(uint256(keccak256("eip1967.proxy.implementation")) - 1).

interface IProxiable {
    function proxiableUUID() external view returns (bytes32);
}

contract ERC1967Proxy {
    bytes32 internal constant IMPLEMENTATION_SLOT = 0x360894a13ba1a3210667c828492db98dca3e2076cc3735a920a3ca505d382bbc;

    constructor(address implementation_, bytes memory data) {
        assembly {
            sstore(IMPLEMENTATION_SLOT, implementation_)
        }
        if (data.length > 0) {
            (bool ok, bytes memory result) = implementation_.delegatecall(data);
            if (!ok) {
                assembly {
                    revert(add(result, 32), mload(result))
                }
            }
        }
    }

    function implementation() external view returns (address impl) {
        assembly {
            impl := sload(IMPLEMENTATION_SLOT)
        }
    }

    fallback() external payable {
        assembly {
            let impl := sload(IMPLEMENTATION_SLOT)
            calldatacopy(0, 0, calldatasize())
            let ok := delegatecall(gas(), impl, 0, calldatasize(), 0, 0)
            returndatacopy(0, 0, returndatasize())
            switch ok
            case 0 { revert(0, returndatasize()) }
            default { return(0, returndatasize()) }
        }
    }

    receive() external payable {}
}

abstract contract UUPSUpgradeable {
    bytes32 internal constant IMPLEMENTATION_SLOT = 0x360894a13ba1a3210667c828492db98dca3e2076cc3735a920a3ca505d382bbc;

    address public owner;
    bool private _initialized;

    error NotOwner();
    error AlreadyInitialized();
    error NotProxiable();

    modifier onlyOwner() {
        if (msg.sender != owner) revert NotOwner();
        _;
    }

    modifier initializer() {
        if (_initialized) revert AlreadyInitialized();
        _initialized = true;
        _;
    }

    /// @dev Locks the implementation contract itself: its own storage is
    ///      marked initialized, while the proxy's storage stays fresh, so
    ///      `initialize` can still run once through the proxy.
    constructor() {
        _initialized = true;
    }

    function _initOwner(address owner_) internal {
        owner = owner_;
    }

    function proxiableUUID() external pure returns (bytes32) {
        return IMPLEMENTATION_SLOT;
    }

    /// @notice UUPS upgrade: only the owner, and the new implementation must
    ///         report the ERC-1967 slot via proxiableUUID(). Called through
    ///         the proxy, so the slot write lands in proxy storage.
    function upgradeToAndCall(address newImplementation, bytes memory data) external onlyOwner {
        if (IProxiable(newImplementation).proxiableUUID() != IMPLEMENTATION_SLOT) revert NotProxiable();
        assembly {
            sstore(IMPLEMENTATION_SLOT, newImplementation)
        }
        if (data.length > 0) {
            (bool ok, bytes memory result) = newImplementation.delegatecall(data);
            if (!ok) {
                assembly {
                    revert(add(result, 32), mload(result))
                }
            }
        }
    }
}

/// @title FeeEngineV1 — collateral stablecoin engine behind a UUPS proxy.
/// @notice Same 50% liquidation-threshold health-factor math as Assignment 18:
///         health factor = (collateralUsd * 50 / 100) * 1e18 / debt.
///         V1 minting is fee-free. The DSC token's owner must be the PROXY
///         address, because mint calls originate from the proxy.
contract FeeEngineV1 is UUPSUpgradeable {
    uint256 public constant LIQUIDATION_THRESHOLD = 50; // percent
    uint256 public constant LIQUIDATION_PRECISION = 100;
    uint256 public constant MIN_HEALTH_FACTOR = 1e18;

    BootcampToken public collateralToken;
    MockPriceFeed public priceFeed;
    DecentralizedStableCoin public dsc;
    address public treasury;

    mapping(address => uint256) public collateralDeposited;
    mapping(address => uint256) public dscMinted; // debt per user

    event CollateralDeposited(address indexed user, uint256 amount);
    event DscMinted(address indexed user, uint256 amount, uint256 fee);

    error ZeroAmount();
    error InvalidPrice();
    error BreaksHealthFactor(uint256 healthFactor);

    function initialize(address owner_, address collateralToken_, address priceFeed_, address dsc_, address treasury_)
        external
        initializer
    {
        _initOwner(owner_);
        collateralToken = BootcampToken(collateralToken_);
        priceFeed = MockPriceFeed(priceFeed_);
        dsc = DecentralizedStableCoin(dsc_);
        treasury = treasury_;
    }

    function getUsdValue(uint256 amount) public view returns (uint256) {
        (, int256 answer,,,) = priceFeed.latestRoundData();
        if (answer <= 0) revert InvalidPrice();
        return (uint256(answer) * amount) / 1e8; // 8-decimal feed, 18-decimal amounts
    }

    function getHealthFactor(address user) public view returns (uint256) {
        uint256 debt = dscMinted[user];
        if (debt == 0) return type(uint256).max;
        uint256 adjusted = (getUsdValue(collateralDeposited[user]) * LIQUIDATION_THRESHOLD) / LIQUIDATION_PRECISION;
        return (adjusted * 1e18) / debt;
    }

    function depositCollateral(uint256 amount) external {
        if (amount == 0) revert ZeroAmount();
        collateralDeposited[msg.sender] += amount;
        emit CollateralDeposited(msg.sender, amount);
        collateralToken.transferFrom(msg.sender, address(this), amount);
    }

    /// @notice V1: fee-free mint. Virtual so V2 can add the flat fee.
    function mintDsc(uint256 amount) public virtual {
        _mintWithFee(amount, 0);
    }

    function _mintWithFee(uint256 amount, uint256 fee) internal {
        if (amount == 0) revert ZeroAmount();
        // Debt grows by amount + fee; health factor is checked on the total.
        dscMinted[msg.sender] += amount + fee;
        uint256 hf = getHealthFactor(msg.sender);
        if (hf < MIN_HEALTH_FACTOR) revert BreaksHealthFactor(hf);
        emit DscMinted(msg.sender, amount, fee);
        dsc.mint(msg.sender, amount);
        if (fee > 0) dsc.mint(treasury, fee);
    }
}

/// @title FeeEngineV2 — adds a flat $1 mint fee, nothing else changes.
/// @notice Storage layout is identical to V1 (MINT_FEE is a constant), so
///         existing collateral/debt state in the proxy survives the upgrade.
contract FeeEngineV2 is FeeEngineV1 {
    uint256 public constant MINT_FEE = 1e18; // flat $1, in DSC (18 decimals)

    /// @notice Borrower receives `amount`, treasury receives 1 DSC, and the
    ///         borrower's debt increases by amount + 1 DSC.
    function mintDsc(uint256 amount) public override {
        _mintWithFee(amount, MINT_FEE);
    }
}

// assignments/00-shared/remix-demos/Demo19.sol

contract Assignment19Demo {
    string public result; address public mainContract;
    function run() external {
        BootcampToken collateral = new BootcampToken("Wrapped Ether", "WETH", 18, 100 ether);
        MockPriceFeed feed = new MockPriceFeed(2000e8);
        DecentralizedStableCoin dsc = new DecentralizedStableCoin();
        address treasury = address(0x72EA5);
        FeeEngineV1 v1 = new FeeEngineV1();
        ERC1967Proxy proxy = new ERC1967Proxy(address(v1),
            abi.encodeCall(FeeEngineV1.initialize, (address(this), address(collateral), address(feed), address(dsc), treasury)));
        dsc.transferOwnership(address(proxy));
        FeeEngineV1 engine = FeeEngineV1(address(proxy));
        collateral.approve(address(proxy), 10 ether);
        engine.depositCollateral(10 ether);
        engine.mintDsc(5000 ether);
        FeeEngineV2 v2 = new FeeEngineV2();
        engine.upgradeToAndCall(address(v2), "");
        FeeEngineV2(address(proxy)).mintDsc(1000 ether);
        require(dsc.balanceOf(treasury) == 1 ether, "$1 fee");
        mainContract = address(proxy);
        result = "PASS: UUPS V1->V2, position preserved, $1 mint fee to treasury";
    }
}

