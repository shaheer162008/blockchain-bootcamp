// SPDX-License-Identifier: MIT
pragma solidity ^0.8.26;

import {TestBase} from "../../00-shared/TestBase.sol";
import {BootcampToken} from "../../04-erc20-token/src/BootcampToken.sol";
import {MockPriceFeed, DecentralizedStableCoin} from "../../18-collateral-stablecoin/src/Stablecoin.sol";
import {ERC1967Proxy, FeeEngineV1, FeeEngineV2} from "../src/FeeStablecoin.sol";

contract FeeStablecoinTest is TestBase {
    BootcampToken internal weth;
    MockPriceFeed internal feed;
    DecentralizedStableCoin internal dsc;
    FeeEngineV1 internal engine; // always addressed through the proxy
    address internal proxy;

    address internal owner = address(0x0B055);
    address internal user = address(0xA11CE);
    address internal treasury = address(0x7EA5);

    function setUp() public {
        weth = new BootcampToken("Wrapped Ether", "WETH", 18, 0);
        feed = new MockPriceFeed(2000e8); // $2,000
        dsc = new DecentralizedStableCoin();

        FeeEngineV1 v1 = new FeeEngineV1();
        bytes memory initData = abi.encodeWithSignature(
            "initialize(address,address,address,address,address)",
            owner,
            address(weth),
            address(feed),
            address(dsc),
            treasury
        );
        ERC1967Proxy proxyContract = new ERC1967Proxy(address(v1), initData);
        proxy = address(proxyContract);
        engine = FeeEngineV1(proxy);

        // DSC mint/burn calls come from the proxy, so the proxy owns DSC.
        dsc.transferOwnership(proxy);

        weth.mint(user, 100 ether);
    }

    function _openV1Position() internal {
        vm.startPrank(user);
        weth.approve(proxy, 10 ether);
        engine.depositCollateral(10 ether);
        engine.mintDsc(5000 ether);
        vm.stopPrank();
    }

    function test_V1MintIsFeeFree() public {
        _openV1Position();
        assertEq(dsc.balanceOf(user), 5000 ether, "user minted 5000 DSC");
        assertEq(dsc.balanceOf(treasury), 0, "treasury gets nothing in V1");
        assertEq(engine.dscMinted(user), 5000 ether, "debt is exactly 5000");
        assertEq(engine.getHealthFactor(user), 2e18, "health factor 2e18");
    }

    function test_UpgradeToV2ChargesFlatOneDollarFee() public {
        _openV1Position();
        address proxyBefore = proxy;

        FeeEngineV2 v2 = new FeeEngineV2();
        vm.prank(owner);
        engine.upgradeToAndCall(address(v2), "");

        // Same proxy, same state.
        assertEq(proxy, proxyBefore, "proxy address unchanged");
        assertEq(ERC1967Proxy(payable(proxy)).implementation(), address(v2), "implementation upgraded");
        assertEq(engine.collateralDeposited(user), 10 ether, "collateral still 10 after upgrade");
        assertEq(engine.dscMinted(user), 5000 ether, "debt still 5000 after upgrade");

        // Mint 1,000 more through V2: flat $1 fee to treasury, debt +1001.
        vm.prank(user);
        FeeEngineV2(proxy).mintDsc(1000 ether);

        assertEq(dsc.balanceOf(user), 6000 ether, "user received the full 1000");
        assertEq(dsc.balanceOf(treasury), 1e18, "treasury received exactly 1 DSC fee");
        assertEq(engine.dscMinted(user), 6001 ether, "debt is 6000 + 1 fee");
    }

    function test_NonOwnerUpgradeReverts() public {
        FeeEngineV2 v2 = new FeeEngineV2();
        vm.prank(user);
        vm.expectRevert();
        engine.upgradeToAndCall(address(v2), "");
    }

    function test_InitializeTwiceReverts() public {
        vm.expectRevert();
        engine.initialize(owner, address(weth), address(feed), address(dsc), treasury);
    }
}
