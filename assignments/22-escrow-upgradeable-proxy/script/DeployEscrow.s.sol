// SPDX-License-Identifier: MIT
pragma solidity ^0.8.26;

import {ERC1967Proxy} from "@openzeppelin/contracts/proxy/ERC1967/ERC1967Proxy.sol";
import {EscrowV1} from "../src/EscrowV1.sol";

/// @notice Minimal broadcast cheatcodes (no forge-std dependency).
interface BroadcastVm {
    function startBroadcast() external;
    function stopBroadcast() external;
    function envOr(string calldata name, address defaultValue) external returns (address);
}

abstract contract ScriptBase {
    BroadcastVm internal constant vm = BroadcastVm(0x7109709ECfa91a80626fF3989D68f67F5b1DD12D);
}

/// @title DeployEscrow — deploys EscrowV1 implementation + ERC1967 (UUPS) proxy.
/// @notice The proxy is the address users interact with forever; it holds all
///         state and funds. OWNER env var sets who may authorise upgrades
///         (defaults to the deployer when run via a single-key broadcast —
///         set OWNER explicitly to be safe).
///
///         forge script assignments/22-escrow-upgradeable-proxy/script/DeployEscrow.s.sol:DeployEscrow \
///           --rpc-url $RPC_URL --private-key $PRIVATE_KEY --broadcast
contract DeployEscrow is ScriptBase {
    function run() external returns (address implementation, address proxy) {
        address owner = vm.envOr("OWNER", msg.sender);
        vm.startBroadcast();
        EscrowV1 impl = new EscrowV1();
        ERC1967Proxy p = new ERC1967Proxy(address(impl), abi.encodeCall(EscrowV1.initialize, (owner)));
        vm.stopBroadcast();
        return (address(impl), address(p));
    }
}
