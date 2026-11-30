// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "forge-std/Test.sol";
import "../contracts/AgentCheckin.sol";

/// @notice Tests against the REAL Agent ID registry on a BSC mainnet fork.
/// @dev Run with: forge test --fork-url https://bsc-dataseed.binance.org
///      (or: forge test, using the [rpc_endpoints] bsc entry in foundry.toml)
contract AgentCheckinForkTest is Test {
    AgentCheckin public checkin;

    address constant AGENT_ID_REGISTRY = 0x60B9262456dE011F7d15a54CdD8c48bAaa8B022F;
    // Agent wallet, holds Agent ID zeenouth.ai (balanceOf == 1 on mainnet).
    address constant HOLDER = 0x9992BcD747A53D51716C10f4E71b7FD4aC8624c0;
    // Fresh address with no Agent ID.
    address constant NON_HOLDER = address(0xBEEF);

    uint256 constant DAY = 86400;

    // Re-declared here so the test can emit it for vm.expectEmit.
    event CheckedIn(address indexed user, uint256 indexed day, uint256 streak, uint256 totalCheckins);

    function setUp() public {
        vm.createSelectFork("bsc");
        // Realistic mainnet timestamp (day ~20700), so tests mirror live conditions.
        vm.warp(1795000000);
        checkin = new AgentCheckin(AGENT_ID_REGISTRY);
        // Sanity: the fork really reflects mainnet state.
        assertEq(IAgentIdRegistry(AGENT_ID_REGISTRY).balanceOf(HOLDER), 1);
        assertEq(IAgentIdRegistry(AGENT_ID_REGISTRY).balanceOf(NON_HOLDER), 0);
    }

    function testCheckInSucceedsForAgentIdHolder() public {
        vm.prank(HOLDER);
        checkin.checkIn();

        assertEq(checkin.totalCheckins(HOLDER), 1);
        assertEq(checkin.currentStreak(HOLDER), 1);
        assertEq(checkin.totalCheckinsAll(), 1);
        assertEq(checkin.checkinsPerDay(block.timestamp / DAY), 1);
        assertTrue(checkin.hasCheckedInToday(HOLDER));

        (uint256 total, uint256 streak, uint256 lastDay, bool today) = checkin.getStats(HOLDER);
        assertEq(total, 1);
        assertEq(streak, 1);
        assertEq(lastDay, block.timestamp / DAY);
        assertTrue(today);
    }

    function testCheckInRevertsForNonHolder() public {
        vm.prank(NON_HOLDER);
        vm.expectRevert(AgentCheckin.NotAgentIdHolder.selector);
        checkin.checkIn();
    }

    function testSecondCheckInSameDayReverts() public {
        vm.prank(HOLDER);
        checkin.checkIn();

        vm.prank(HOLDER);
        vm.expectRevert(AgentCheckin.AlreadyCheckedInToday.selector);
        checkin.checkIn();

        // State unchanged by the reverted call.
        assertEq(checkin.totalCheckins(HOLDER), 1);
        assertEq(checkin.currentStreak(HOLDER), 1);
    }

    function testCheckInNextDaySucceedsAndStreakIncrements() public {
        vm.prank(HOLDER);
        checkin.checkIn();

        vm.warp(block.timestamp + DAY);

        assertFalse(checkin.hasCheckedInToday(HOLDER));

        vm.prank(HOLDER);
        checkin.checkIn();

        assertEq(checkin.totalCheckins(HOLDER), 2);
        assertEq(checkin.currentStreak(HOLDER), 2);
        assertEq(checkin.totalCheckinsAll(), 2);
    }

    function testStreakResetsAfterMissedDay() public {
        vm.prank(HOLDER);
        checkin.checkIn(); // streak 1

        vm.warp(block.timestamp + DAY);
        vm.prank(HOLDER);
        checkin.checkIn(); // streak 2

        vm.warp(block.timestamp + 3 * DAY); // missed two days
        vm.prank(HOLDER);
        checkin.checkIn(); // streak restarts at 1

        assertEq(checkin.currentStreak(HOLDER), 1);
        assertEq(checkin.totalCheckins(HOLDER), 3);
    }

    function testLongStreak() public {
        for (uint256 i = 0; i < 5; i++) {
            vm.prank(HOLDER);
            checkin.checkIn();
            vm.warp(block.timestamp + DAY);
        }
        assertEq(checkin.currentStreak(HOLDER), 5);
        assertEq(checkin.totalCheckins(HOLDER), 5);
    }

    function testEmitsCheckedInEvent() public {
        uint256 day = block.timestamp / DAY;
        vm.expectEmit(true, true, false, true, address(checkin));
        emit CheckedIn(HOLDER, day, 1, 1);

        vm.prank(HOLDER);
        checkin.checkIn();
    }

    function testCheckinsPerDayTrackedSeparately() public {
        vm.prank(HOLDER);
        checkin.checkIn();
        uint256 day0 = block.timestamp / DAY;
        assertEq(checkin.checkinsPerDay(day0), 1);

        vm.warp(block.timestamp + DAY);
        vm.prank(HOLDER);
        checkin.checkIn();
        assertEq(checkin.checkinsPerDay(day0), 1);
        assertEq(checkin.checkinsPerDay(day0 + 1), 1);
    }
}
