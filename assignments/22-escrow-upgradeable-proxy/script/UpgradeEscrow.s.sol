// SPDX-License-Identifier: MIT
pragma solidity ^0.8.26;

import {EscrowV1} from "../src/EscrowV1.sol";
import {EscrowV2} from "../src/EscrowV2.sol";

/// @notice Minimal broadcast cheatcodes (no forge-std dependency).
interface BroadcastVm {
    function startBroadcast() external;
    function stopBroadcast() external;
    function envAddress(string calldata name) external returns (address);
    function envOr(string calldata name, uint256 defaultValue) external returns (uint256);
}

abstract contract ScriptBase {
    BroadcastVm internal constant vm = BroadcastVm(0x7109709ECfa91a80626fF3989D68f67F5b1DD12D);
}

/// @title UpgradeEscrow — upgrades the live proxy from EscrowV1 to EscrowV2.
/// @notice Must be broadcast by the proxy owner (onlyOwner authorises UUPS
///         upgrades). Existing escrows, states and locked funds are preserved;
///         initializeV2 runs atomically in the same transaction.
///
///         PROXY_ADDRESS=0x... TREASURY=0x... FEE_BPS=250 \
///         forge script assignments/22-escrow-upgradeable-proxy/script/UpgradeEscrow.s.sol:UpgradeEscrow \
///           --rpc-url $RPC_URL --private-key $PRIVATE_KEY --broadcast
contract UpgradeEscrow is ScriptBase {
    function run() external returns (address newImplementation) {
        address proxy = vm.envAddress("PROXY_ADDRESS");
        address treasury = vm.envAddress("TREASURY");
        uint256 feeBps = vm.envOr("FEE_BPS", 250);
        vm.startBroadcast();
        EscrowV2 implV2 = new EscrowV2();
        EscrowV1(proxy).upgradeToAndCall(address(implV2), abi.encodeCall(EscrowV2.initializeV2, (treasury, feeBps)));
        vm.stopBroadcast();
        return address(implV2);
    }
}
