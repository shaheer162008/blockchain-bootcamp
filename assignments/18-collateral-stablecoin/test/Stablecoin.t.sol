// SPDX-License-Identifier: MIT
pragma solidity ^0.8.26;

import {TestBase} from "../../00-shared/TestBase.sol";
import {BootcampToken} from "../../04-erc20-token/src/BootcampToken.sol";
import {MockPriceFeed, DecentralizedStableCoin, StablecoinEngine} from "../src/Stablecoin.sol";

contract StablecoinTest is TestBase {
    BootcampToken internal weth; // mock collateral, 18 decimals
    MockPriceFeed internal feed;
    DecentralizedStableCoin internal dsc;
    StablecoinEngine internal engine;

    address internal user = address(0xA11CE);
    address internal liquidator = address(0x1199);

    function setUp() public {
        weth = new BootcampToken("Wrapped Ether", "WETH", 18, 0);
        feed = new MockPriceFeed(2000e8); // $2,000, 8-decimal Chainlink style
        dsc = new DecentralizedStableCoin();
        engine = new StablecoinEngine(address(weth), address(feed), address(dsc));
        dsc.transferOwnership(address(engine)); // only the engine mints/burns DSC

        weth.mint(user, 100 ether);
        weth.mint(liquidator, 100 ether);
    }

    function _openPosition(address who, uint256 collateral, uint256 mintAmount) internal {
        vm.startPrank(who);
        weth.approve(address(engine), collateral);
        engine.depositAndMint(collateral, mintAmount);
        vm.stopPrank();
    }

    function test_UsdValueMath() public {
        // 10 collateral @ $2,000 = $20,000 (18-decimal USD).
        assertEq(engine.getUsdValue(10 ether), 20_000 ether, "usd value of 10 collateral");
        // $5,000 buys 2.5 collateral at $2,000.
        assertEq(engine.getTokenAmountFromUsd(5000 ether), 2.5 ether, "token amount from usd");
    }

    function test_DepositAndMintHealthFactorIsTwo() public {
        _openPosition(user, 10 ether, 5000 ether);
        assertEq(dsc.balanceOf(user), 5000 ether, "user received DSC");
        assertEq(engine.dscMinted(user), 5000 ether, "debt recorded");
        assertEq(engine.collateralDeposited(user), 10 ether, "collateral recorded");
        // (20000 * 50%) / 5000 = 2.0
        assertEq(engine.getHealthFactor(user), 2e18, "health factor is 2e18");
    }

    function test_MintingBeyondLimitReverts() public {
        // 10 collateral @ $2,000 supports at most 10,000 DSC (50% threshold).
        vm.startPrank(user);
        weth.approve(address(engine), 10 ether);
        engine.depositCollateral(10 ether);
        vm.expectRevert();
        engine.mintDsc(10_001 ether);
        vm.stopPrank();
    }

    function test_RedeemThatBreaksHealthFactorReverts() public {
        _openPosition(user, 10 ether, 5000 ether);
        vm.prank(user);
        vm.expectRevert();
        engine.redeemCollateral(9 ether); // would leave HF well below 1
    }

    function test_BurnAndRedeemHappyPath() public {
        _openPosition(user, 10 ether, 5000 ether);
        vm.startPrank(user);
        dsc.approve(address(engine), 5000 ether);
        engine.burnDsc(5000 ether);
        engine.redeemCollateral(10 ether);
        vm.stopPrank();
        assertEq(engine.dscMinted(user), 0, "debt cleared");
        assertEq(weth.balanceOf(user), 100 ether, "collateral returned");
        assertEq(engine.getHealthFactor(user), type(uint256).max, "zero debt means max health factor");
    }

    function test_LiquidatingHealthyUserReverts() public {
        _openPosition(user, 10 ether, 5000 ether);
        _openPosition(liquidator, 10 ether, 5000 ether);
        vm.startPrank(liquidator);
        dsc.approve(address(engine), 1000 ether);
        vm.expectRevert();
        engine.liquidate(user, 1000 ether);
        vm.stopPrank();
    }

    function test_PriceDropAndLiquidationWithBonus() public {
        _openPosition(user, 10 ether, 5000 ether);
        // Liquidator opens their own healthy position to obtain DSC.
        _openPosition(liquidator, 20 ether, 5000 ether);

        feed.updateAnswer(900e8); // collateral crashes to $900
        // User: (10 * 900 * 50%) / 5000 = 0.9
        assertEq(engine.getHealthFactor(user), 0.9e18, "health factor after price drop");

        uint256 liquidatorWethBefore = weth.balanceOf(liquidator);
        vm.startPrank(liquidator);
        dsc.approve(address(engine), 1000 ether);
        engine.liquidate(user, 1000 ether); // cover 1,000 of the 5,000 debt
        vm.stopPrank();

        assertEq(engine.dscMinted(user), 4000 ether, "user debt reduced to 4000");
        assertEq(dsc.balanceOf(liquidator), 4000 ether, "liquidator DSC was burned");
        uint256 seized = weth.balanceOf(liquidator) - liquidatorWethBefore;
        // 1000/900 = 1.111... collateral, plus 10% bonus = 1.222...
        assertGt(seized, 0.5 ether, "liquidator received collateral incl. bonus");
        assertGt(seized, engine.getTokenAmountFromUsd(1000 ether), "bonus paid on top of debt value");
        assertEq(engine.collateralDeposited(user), 10 ether - seized, "user collateral reduced by seized amount");
    }
}
