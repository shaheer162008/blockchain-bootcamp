// SPDX-License-Identifier: MIT
pragma solidity ^0.8.26;

// Remix IDE entry point for Assignment 22. Open this file in Remix
// (https://remix.ethereum.org), compile with Solidity 0.8.26, deploy
// EscrowDeployer to the Remix VM, then call deploy(owner) — it deploys the
// EscrowV1 implementation plus the ERC1967 UUPS proxy and stores both
// addresses. Load EscrowV1 "At Address" with the proxy address to interact
// with the escrow (createEscrow, depositFunds, acceptEscrow, ...).
import {EscrowV1} from "https://github.com/shaheer162008/blockchain-bootcamp/blob/main/assignments/22-escrow-upgradeable-proxy/src/EscrowV1.sol";
import {ERC1967Proxy} from "https://github.com/OpenZeppelin/openzeppelin-contracts/blob/v5.1.0/contracts/proxy/ERC1967/ERC1967Proxy.sol";

contract EscrowDeployer {
    address public implementation;
    address public proxy;

    function deploy(address owner) external returns (address, address) {
        EscrowV1 impl = new EscrowV1();
        ERC1967Proxy p = new ERC1967Proxy(address(impl), abi.encodeCall(EscrowV1.initialize, (owner)));
        implementation = address(impl);
        proxy = address(p);
        return (implementation, proxy);
    }
}
