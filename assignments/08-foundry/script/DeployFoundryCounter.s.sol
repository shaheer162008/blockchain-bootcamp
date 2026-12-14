// SPDX-License-Identifier: MIT
pragma solidity ^0.8.26;

import {FoundryCounter} from "../src/FoundryCounter.sol";

/// @notice Minimal broadcast cheatcodes, declared by hand so this repo needs
///         no forge-std dependency. Forge exposes cheatcodes at this address.
interface BroadcastVm {
    function startBroadcast() external;
    function stopBroadcast() external;
}

abstract contract ScriptBase {
    BroadcastVm internal constant vm = BroadcastVm(0x7109709ECfa91a80626fF3989D68f67F5b1DD12D);
}

/// @title DeployFoundryCounter — `forge script` entry point (Assignment 8).
/// @notice Everything between startBroadcast/stopBroadcast is sent as real
///         signed transactions when run with --broadcast; without it, the
///         script only simulates. See this folder's README for commands.
contract DeployFoundryCounter is ScriptBase {
    function run() external returns (FoundryCounter counter) {
        vm.startBroadcast();
        counter = new FoundryCounter();
        vm.stopBroadcast();
    }
}
