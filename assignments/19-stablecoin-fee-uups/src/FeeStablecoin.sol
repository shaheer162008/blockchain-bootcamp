// SPDX-License-Identifier: MIT
pragma solidity ^0.8.26;

import {BootcampToken} from "../../04-erc20-token/src/BootcampToken.sol";
import {MockPriceFeed, DecentralizedStableCoin} from "../../18-collateral-stablecoin/src/Stablecoin.sol";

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
