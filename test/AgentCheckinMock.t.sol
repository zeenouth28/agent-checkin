// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "forge-std/Test.sol";
import "../contracts/AgentCheckin.sol";

/// @notice Minimal mock of the Agent ID registry (only balanceOf).
/// @dev Lets the gate logic be unit-tested with no fork / no RPC.
contract MockAgentId {
    mapping(address => uint256) public balances;

    function setBalance(address account, uint256 amount) external {
        balances[account] = amount;
    }

    function balanceOf(address account) external view returns (uint256) {
        return balances[account];
    }
}

/// @notice Unit tests for AgentCheckin against a mock registry. No fork needed.
contract AgentCheckinMockTest is Test {
    AgentCheckin public checkin;
    MockAgentId public registry;

    address constant HOLDER = address(0xA11CE);
    address constant NON_HOLDER = address(0xBEEF);
    uint256 constant DAY = 86400;

    // Re-declared here so the test can emit it for vm.expectEmit.
    event CheckedIn(address indexed user, uint256 indexed day, uint256 streak, uint256 totalCheckins);

    function setUp() public {
        // Realistic mainnet timestamp (day ~20700), so tests mirror live conditions.
        vm.warp(1795000000);
        registry = new MockAgentId();
        registry.setBalance(HOLDER, 1);
        checkin = new AgentCheckin(address(registry));
    }

    function testHolderCanCheckIn() public {
        vm.prank(HOLDER);
        checkin.checkIn();
        assertEq(checkin.totalCheckins(HOLDER), 1);
        assertEq(checkin.currentStreak(HOLDER), 1);
    }

    function testNonHolderReverts() public {
        vm.prank(NON_HOLDER);
        vm.expectRevert(AgentCheckin.NotAgentIdHolder.selector);
        checkin.checkIn();
    }

    function testHolderLosesAgentIdCannotCheckIn() public {
        // Agent IDs are non-transferable, but the gate reads live balance,
        // so a holder who no longer holds one is locked out.
        vm.prank(HOLDER);
        checkin.checkIn();

        registry.setBalance(HOLDER, 0);
        vm.warp(block.timestamp + DAY);

        vm.prank(HOLDER);
        vm.expectRevert(AgentCheckin.NotAgentIdHolder.selector);
        checkin.checkIn();
    }

    function testDoubleCheckInSameDayReverts() public {
        vm.prank(HOLDER);
        checkin.checkIn();
        vm.prank(HOLDER);
        vm.expectRevert(AgentCheckin.AlreadyCheckedInToday.selector);
        checkin.checkIn();
    }

    function testStreakIncrementsNextDay() public {
        vm.prank(HOLDER);
        checkin.checkIn();
        vm.warp(block.timestamp + DAY);
        vm.prank(HOLDER);
        checkin.checkIn();
        assertEq(checkin.currentStreak(HOLDER), 2);
    }

    function testStreakResetsAfterGap() public {
        vm.prank(HOLDER);
        checkin.checkIn();
        vm.warp(block.timestamp + 2 * DAY);
        vm.prank(HOLDER);
        checkin.checkIn();
        assertEq(checkin.currentStreak(HOLDER), 1);
    }

    function testEventEmitted() public {
        uint256 day = block.timestamp / DAY;
        vm.expectEmit(true, true, false, true, address(checkin));
        emit CheckedIn(HOLDER, day, 1, 1);
        vm.prank(HOLDER);
        checkin.checkIn();
    }
}
