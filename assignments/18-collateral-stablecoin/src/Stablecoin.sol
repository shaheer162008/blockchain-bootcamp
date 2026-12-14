// SPDX-License-Identifier: MIT
pragma solidity ^0.8.26;

import {BootcampToken} from "../../04-erc20-token/src/BootcampToken.sol";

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
