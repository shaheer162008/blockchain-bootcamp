// SPDX-License-Identifier: MIT
// Assignment 16 - flattened single file for Remix IDE (no imports).
// Compile with Solidity 0.8.26, deploy Assignment16Demo, call run(),
// then read result(). Generated with `forge flatten`.
pragma solidity ^0.8.26;

// assignments/16-uups-proxy/src/UUPSCounter.sol

/// @title UUPSCounter — a minimal UUPS (EIP-1822) upgradeable counter (Assignment 16).
/// @notice In UUPS the upgrade logic lives in the IMPLEMENTATION contract, not the
///         proxy. The proxy is a tiny shell that delegatecalls everything to the
///         implementation address stored in the EIP-1967 slot. All state lives in
///         the proxy, so upgrading swaps the code but keeps the data and address.
/// @dev Dependency-free re-implementation of the OpenZeppelin UUPS pattern.

/// @notice Base contract giving an implementation UUPS upgrade capability.
abstract contract UUPSUpgradeable {
    /// @notice EIP-1967 implementation slot:
    ///         bytes32(uint256(keccak256("eip1967.proxy.implementation")) - 1)
    ///         = 0x360894a13ba1a3210667c828492db98dca3e2076cc3735a920a3ca505d382bbc
    ///         A pseudo-random slot, so it can never collide with the
    ///         implementation's own sequentially-assigned storage slots.
    bytes32 internal constant IMPLEMENTATION_SLOT = bytes32(uint256(keccak256("eip1967.proxy.implementation")) - 1);

    address public owner; // slot 0 (packed with _initialized)
    bool internal _initialized; // slot 0, packed after owner

    event Upgraded(address indexed implementation);

    error NotOwner();
    error AlreadyInitialized();
    error InvalidImplementation();
    error ZeroAddress();

    /// @notice Runs the function body only once per storage context. Through a
    ///         proxy this guards the proxy's storage; on the implementation
    ///         itself the constructor pre-sets the flag to lock it forever.
    modifier initializer() {
        if (_initialized) revert AlreadyInitialized();
        _initialized = true;
        _;
    }

    function _initOwner(address owner_) internal {
        if (owner_ == address(0)) revert ZeroAddress();
        owner = owner_;
    }

    /// @notice Permanently lock initializers in this storage context. Called by
    ///         the implementation's constructor so nobody can initialize (and
    ///         take ownership of) the bare implementation contract.
    function _disableInitializers() internal {
        _initialized = true;
    }

    /// @notice EIP-1822: a UUPS implementation must report the EIP-1967 slot.
    ///         `upgradeToAndCall` checks this so a proxy can never be pointed
    ///         at a contract that lacks upgrade logic (which would brick it).
    function proxiableUUID() external pure virtual returns (bytes32) {
        return IMPLEMENTATION_SLOT;
    }

    /// @notice Point the proxy at a new implementation, optionally running a
    ///         setup call against the proxy's storage in the same transaction.
    /// @dev Executed via delegatecall, so `msg.sender` is the real caller and
    ///      the slot write lands in the proxy. Only the owner may upgrade.
    function upgradeToAndCall(address newImplementation, bytes memory data) external virtual {
        if (msg.sender != owner) revert NotOwner();
        _authorizeUpgrade(newImplementation);

        if (newImplementation == address(0)) revert InvalidImplementation();
        // The new implementation must itself be UUPS-compatible.
        try UUPSUpgradeable(newImplementation).proxiableUUID() returns (bytes32 uuid) {
            if (uuid != IMPLEMENTATION_SLOT) revert InvalidImplementation();
        } catch {
            revert InvalidImplementation();
        }

        bytes32 slot = IMPLEMENTATION_SLOT;
        assembly {
            sstore(slot, newImplementation)
        }
        emit Upgraded(newImplementation);

        if (data.length > 0) {
            (bool success, bytes memory returnData) = newImplementation.delegatecall(data);
            if (!success) {
                // Bubble up the original revert reason.
                assembly {
                    revert(add(returnData, 0x20), mload(returnData))
                }
            }
        }
    }

    /// @notice Hook each implementation overrides to decide who may upgrade.
    function _authorizeUpgrade(address newImplementation) internal virtual;
}

/// @notice Minimal EIP-1967 proxy: stores the implementation address in the
///         EIP-1967 slot and delegatecalls every call to it.
contract ERC1967Proxy {
    bytes32 internal constant IMPLEMENTATION_SLOT = bytes32(uint256(keccak256("eip1967.proxy.implementation")) - 1);

    event Upgraded(address indexed implementation);

    error ZeroAddress();

    constructor(address implementation, bytes memory initData) {
        if (implementation == address(0)) revert ZeroAddress();
        bytes32 slot = IMPLEMENTATION_SLOT;
        assembly {
            sstore(slot, implementation)
        }
        emit Upgraded(implementation);

        if (initData.length > 0) {
            // Run initialize(...) against the proxy's storage, atomically with
            // deployment, so the proxy is never live in an uninitialized state.
            (bool success, bytes memory returnData) = implementation.delegatecall(initData);
            if (!success) {
                assembly {
                    revert(add(returnData, 0x20), mload(returnData))
                }
            }
        }
    }

    fallback() external payable {
        bytes32 slot = IMPLEMENTATION_SLOT;
        assembly {
            let implementation := sload(slot)
            // Copy calldata to memory and delegatecall the implementation.
            calldatacopy(0, 0, calldatasize())
            let success := delegatecall(gas(), implementation, 0, calldatasize(), 0, 0)
            // Copy whatever came back and return / revert with it verbatim.
            returndatacopy(0, 0, returndatasize())
            switch success
            case 0 { revert(0, returndatasize()) }
            default { return(0, returndatasize()) }
        }
    }

    receive() external payable {}
}

/// @notice Version 1 of the counter logic. Deployed once as the implementation;
///         users only ever talk to the proxy address.
contract CounterV1 is UUPSUpgradeable {
    uint256 public value; // slot 1 (slot 0 holds owner + _initialized)

    constructor() {
        // Lock the implementation itself: initialize() can never run here,
        // only through a proxy (whose storage starts uninitialized).
        _disableInitializers();
    }

    /// @notice Constructor replacement: runs once, through the proxy, at deploy.
    function initialize(address owner_) external initializer {
        _initOwner(owner_);
    }

    function setValue(uint256 newValue) external {
        value = newValue;
    }

    function increment() external {
        value += 1;
    }

    function version() external pure virtual returns (uint256) {
        return 1;
    }

    function _authorizeUpgrade(address) internal override {
        if (msg.sender != owner) revert NotOwner();
    }
}

/// @notice Version 2: same storage layout (inherited), new behaviour added.
/// @dev New state variables, if any, must only ever be APPENDED after `value`.
contract CounterV2 is CounterV1 {
    /// @notice New in V2: double the stored value and return the result.
    function doubleValue() external returns (uint256) {
        value *= 2;
        return value;
    }

    function version() external pure override returns (uint256) {
        return 2;
    }
}

// assignments/00-shared/remix-demos/Demo16.sol

contract Assignment16Demo {
    string public result; address public mainContract;
    function run() external {
        CounterV1 v1 = new CounterV1();
        ERC1967Proxy proxy = new ERC1967Proxy(address(v1), abi.encodeCall(CounterV1.initialize, (address(this))));
        CounterV1 c = CounterV1(address(proxy));
        c.setValue(21);
        CounterV2 v2 = new CounterV2();
        c.upgradeToAndCall(address(v2), "");
        require(CounterV2(address(proxy)).doubleValue() == 42, "upgraded");
        mainContract = address(proxy);
        result = "PASS: UUPS V1->V2 same proxy, value 21 doubled to 42";
    }
}

