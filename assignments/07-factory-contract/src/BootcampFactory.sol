// SPDX-License-Identifier: MIT
pragma solidity ^0.8.26;

import {BootcampToken} from "../../04-erc20-token/src/BootcampToken.sol";
import {BootcampNFT} from "../../05-erc721-nft/src/BootcampNFT.sol";
import {NftMarketplace} from "../../06-nft-marketplace/src/NftMarketplace.sol";

/// @title BootcampFactory — deploy a whole project in one transaction (Assignment 7).
/// @notice `createProject` deploys a BootcampToken, a BootcampNFT and an
///         NftMarketplace, wires the marketplace up as the NFT minter, then
///         hands the creator the NFT ownership, the token ownership and the
///         full initial token supply. Because the factory is the deployer,
///         the initial supply is minted to the factory first and forwarded
///         to the creator inside the same transaction.
contract BootcampFactory {
    struct Project {
        address token;
        address nft;
        address marketplace;
    }

    mapping(address => Project[]) private _projects;

    event ProjectCreated(address indexed creator, address indexed token, address indexed nft, address marketplace);

    /// @param name Token name; the NFT is named "<name> NFT".
    /// @param symbol Token symbol; the NFT symbol is "<symbol>-NFT".
    /// @param initialSupply Whole token supply (18 decimals), sent to the creator.
    function createProject(string memory name, string memory symbol, uint256 initialSupply)
        external
        returns (Project memory project)
    {
        BootcampToken token = new BootcampToken(name, symbol, 18, initialSupply);
        BootcampNFT nft = new BootcampNFT(string.concat(name, " NFT"), string.concat(symbol, "-NFT"));
        NftMarketplace marketplace = new NftMarketplace(token, nft);

        nft.setMinter(address(marketplace));
        nft.transferOwnership(msg.sender);
        if (initialSupply > 0) {
            token.transfer(msg.sender, initialSupply);
        }
        token.transferOwnership(msg.sender);

        project = Project({token: address(token), nft: address(nft), marketplace: address(marketplace)});
        _projects[msg.sender].push(project);
        emit ProjectCreated(msg.sender, address(token), address(nft), address(marketplace));
    }

    function getProjectCount(address creator) external view returns (uint256) {
        return _projects[creator].length;
    }

    function getProjects(address creator) external view returns (Project[] memory) {
        return _projects[creator];
    }

    function getProject(address creator, uint256 index) external view returns (Project memory) {
        return _projects[creator][index];
    }
}
