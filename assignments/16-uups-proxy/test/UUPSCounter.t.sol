// SPDX-License-Identifier: MIT
pragma solidity ^0.8.26;

import {TestBase} from "../../00-shared/TestBase.sol";
import {ERC1967Proxy, CounterV1, CounterV2} from "../src/UUPSCounter.sol";

contract UUPSCounterTest is TestBase {
    // EIP-1967 implementation slot, recomputed exactly as the contracts do.
    bytes32 internal constant IMPLEMENTATION_SLOT = bytes32(uint256(keccak256("eip1967.proxy.implementation")) - 1);

    CounterV1 internal implementationV1;
    ERC1967Proxy internal proxy;
    CounterV1 internal counter; // the proxy, viewed through the V1 interface
    address internal owner = address(0x0B1E);
    address internal alice = address(0xA11CE);

    function setUp() public {
        implementationV1 = new CounterV1();
        bytes memory initData = abi.encodeWithSignature("initialize(address)", owner);
        proxy = new ERC1967Proxy(address(implementationV1), initData);
        counter = CounterV1(address(proxy));
    }

    function test_InitializeThroughProxySetsOwner() public {
        assertEq(counter.owner(), owner, "owner set in proxy storage at deploy");
        assertEq(counter.version(), 1, "V1 logic answers through the proxy");
        assertEq(counter.value(), 0, "value starts at zero");

        bytes32 stored = vm.load(address(proxy), IMPLEMENTATION_SLOT);
        assertEq(address(uint160(uint256(stored))), address(implementationV1), "EIP-1967 slot holds V1");
    }

    function test_StateLivesInProxyNotImplementation() public {
        counter.setValue(41);
        counter.increment();

        assertEq(counter.value(), 42, "value stored via proxy");
        assertEq(implementationV1.value(), 0, "implementation storage untouched");
        assertEq(implementationV1.owner(), address(0), "implementation has no owner");
    }

    function test_UpgradeToV2PreservesStateAndAddress() public {
        counter.setValue(21);
        address proxyAddress = address(proxy);

        CounterV2 implementationV2 = new CounterV2();
        vm.prank(owner);
        counter.upgradeToAndCall(address(implementationV2), "");

        // Same proxy address, now speaking V2.
        CounterV2 counterV2 = CounterV2(proxyAddress);
        assertEq(address(counterV2), proxyAddress, "proxy address unchanged by upgrade");
        assertEq(counterV2.value(), 21, "old value preserved across the upgrade");
        assertEq(counterV2.owner(), owner, "owner preserved across the upgrade");
        assertEq(counterV2.version(), 2, "version() now reports 2");

        bytes32 stored = vm.load(proxyAddress, IMPLEMENTATION_SLOT);
        assertEq(address(uint160(uint256(stored))), address(implementationV2), "EIP-1967 slot now holds V2");

        // The new V2-only function works against the preserved state.
        uint256 doubled = counterV2.doubleValue();
        assertEq(doubled, 42, "doubleValue returns the doubled value");
        assertEq(counterV2.value(), 42, "doubleValue updated the stored value");
    }

    function test_UpgradeWithSetupCall() public {
        counter.setValue(5);
        CounterV2 implementationV2 = new CounterV2();

        // upgradeToAndCall can run a setup call in the same transaction.
        bytes memory data = abi.encodeWithSignature("setValue(uint256)", 100);
        vm.prank(owner);
        counter.upgradeToAndCall(address(implementationV2), data);

        CounterV2 counterV2 = CounterV2(address(proxy));
        assertEq(counterV2.version(), 2, "upgraded to V2");
        assertEq(counterV2.value(), 100, "setup call ran against proxy storage");
    }

    function test_NonOwnerCannotUpgrade() public {
        CounterV2 implementationV2 = new CounterV2();

        vm.prank(alice);
        vm.expectRevert();
        counter.upgradeToAndCall(address(implementationV2), "");

        assertEq(counter.version(), 1, "still on V1 after rejected upgrade");
    }

    function test_CannotInitializeTwiceOrImplementation() public {
        // The proxy was already initialized in setUp.
        vm.expectRevert();
        counter.initialize(alice);

        // The bare implementation locked its initializers in its constructor.
        vm.expectRevert();
        implementationV1.initialize(alice);
    }

    function test_ProxiableUUIDIsEip1967Slot() public view {
        assertEq(
            uint256(implementationV1.proxiableUUID()),
            uint256(IMPLEMENTATION_SLOT),
            "proxiableUUID returns the EIP-1967 implementation slot"
        );
    }
}
