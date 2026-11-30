// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

/// @title AgentCheckin
/// @notice Minimal daily check-in for Agent ID holders.
/// @dev No token, no fees, no owner, no upgradeability, no mint.
///      The ONLY gate is holding a SPACE ID Agent ID (ERC-721) on BNB Chain.
///      One check-in per address per UTC day. Each check-in records the
///      total check-in count and the current consecutive-day streak.
interface IAgentIdRegistry {
    function balanceOf(address account) external view returns (uint256);
}

contract AgentCheckin {
    /// @notice SPACE ID Agent ID registry on BNB Chain mainnet.
    IAgentIdRegistry public immutable agentIdRegistry;

    /// @notice Length of one day in seconds. A "day" is block.timestamp / DAY (UTC day).
    uint256 public constant DAY = 86400;

    /// @notice Total check-ins per address.
    mapping(address => uint256) public totalCheckins;
    /// @notice Current consecutive-day streak per address.
    mapping(address => uint256) public currentStreak;
    /// @notice Last UTC day (block.timestamp / DAY) an address checked in.
    mapping(address => uint256) public lastCheckinDay;
    /// @notice Whether an address checked in on a given UTC day.
    /// @dev A separate mapping (instead of comparing lastCheckinDay) so that
    ///      day 0 is handled correctly: a fresh address has lastCheckinDay 0,
    ///      which would otherwise look like "already checked in" on day 0.
    mapping(address => mapping(uint256 => bool)) public checkedInOnDay;
    /// @notice Total check-ins on a given UTC day, across all addresses.
    mapping(uint256 => uint256) public checkinsPerDay;
    /// @notice Total check-ins across all addresses.
    uint256 public totalCheckinsAll;

    /// @notice Emitted on every successful check-in.
    /// @param user The address that checked in.
    /// @param day The UTC day of the check-in (block.timestamp / 86400).
    /// @param streak The user's current consecutive-day streak after this check-in.
    /// @param totalCheckins The user's total check-in count after this check-in.
    event CheckedIn(address indexed user, uint256 indexed day, uint256 streak, uint256 totalCheckins);

    /// @notice Thrown when the caller holds no Agent ID.
    error NotAgentIdHolder();
    /// @notice Thrown when the caller already checked in today.
    error AlreadyCheckedInToday();

    /// @param _agentIdRegistry Address of the Agent ID registry contract.
    ///        On BNB Chain mainnet: 0x60b9262456de011f7d15a54cdd8c48baaa8b022f
    constructor(address _agentIdRegistry) {
        agentIdRegistry = IAgentIdRegistry(_agentIdRegistry);
    }

    /// @notice Check in for today. One check-in per address per UTC day.
    /// @dev Streak increments only when yesterday was also checked in;
    ///      otherwise the streak restarts at 1.
    function checkIn() external {
        if (agentIdRegistry.balanceOf(msg.sender) == 0) revert NotAgentIdHolder();

        uint256 day = block.timestamp / DAY;
        if (checkedInOnDay[msg.sender][day]) revert AlreadyCheckedInToday();

        uint256 streak = (day > 0 && lastCheckinDay[msg.sender] == day - 1)
            ? currentStreak[msg.sender] + 1
            : 1;

        checkedInOnDay[msg.sender][day] = true;
        lastCheckinDay[msg.sender] = day;
        currentStreak[msg.sender] = streak;
        totalCheckins[msg.sender] += 1;
        checkinsPerDay[day] += 1;
        totalCheckinsAll += 1;

        emit CheckedIn(msg.sender, day, streak, totalCheckins[msg.sender]);
    }

    /// @notice Whether `user` has already checked in today.
    function hasCheckedInToday(address user) external view returns (bool) {
        return checkedInOnDay[user][block.timestamp / DAY];
    }

    /// @notice Full check-in stats for `user` in one call.
    /// @return total Total check-ins by the user.
    /// @return streak Current consecutive-day streak.
    /// @return lastDay Last UTC day the user checked in (0 if never).
    /// @return checkedInToday Whether the user has checked in today.
    function getStats(address user)
        external
        view
        returns (uint256 total, uint256 streak, uint256 lastDay, bool checkedInToday)
    {
        total = totalCheckins[user];
        streak = currentStreak[user];
        lastDay = lastCheckinDay[user];
        checkedInToday = checkedInOnDay[user][block.timestamp / DAY];
    }
}
