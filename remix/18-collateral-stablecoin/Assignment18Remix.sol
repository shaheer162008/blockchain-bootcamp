// SPDX-License-Identifier: MIT
// Assignment 18 - flattened single file for Remix IDE (no imports).
// Compile with Solidity 0.8.26, deploy Assignment18Demo, call run(),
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

// assignments/00-shared/remix-demos/Demo18.sol

contract Assignment18Demo {
    string public result; address public mainContract;
    function run() external {
        BootcampToken collateral = new BootcampToken("Wrapped Ether", "WETH", 18, 100 ether);
        MockPriceFeed feed = new MockPriceFeed(2000e8);
        DecentralizedStableCoin dsc = new DecentralizedStableCoin();
        StablecoinEngine engine = new StablecoinEngine(address(collateral), address(feed), address(dsc));
        dsc.transferOwnership(address(engine));
        collateral.approve(address(engine), 10 ether);
        engine.depositAndMint(10 ether, 5000 ether);
        require(engine.getHealthFactor(address(this)) == 2e18, "health factor");
        require(dsc.balanceOf(address(this)) == 5000 ether, "minted");
        mainContract = address(engine);
        result = "PASS: 10 collateral @ $2000, minted 5000 DSC, health factor 2.0";
    }
}

