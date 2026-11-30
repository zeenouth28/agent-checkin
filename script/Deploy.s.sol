// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "forge-std/Script.sol";
import "../contracts/AgentCheckin.sol";

/// @notice Deployment script for AgentCheckin.
/// @dev PREPARED ONLY — do not run against BSC mainnet until the deployer
///      confirms the deployment and the wallet is funded for gas.
///      Test it on a local Anvil fork first:
///        anvil --fork-url https://bsc-dataseed.binance.org
///        forge script script/Deploy.s.sol --rpc-url http://127.0.0.1:8545 --broadcast
///      Mainnet (only after explicit confirmation):
///        forge script script/Deploy.s.sol --rpc-url https://bsc-dataseed.binance.org \
///          --broadcast --verify --etherscan-api-key <BSCSCAN_API_KEY> \
///          --private-key <DEPLOYER_PRIVATE_KEY>
///      The deployer key is never committed; pass it via env var or the
///      Agentic Wallet flow, never in a file.
contract Deploy is Script {
    // SPACE ID Agent ID registry on BNB Chain mainnet (checksummed).
    address constant AGENT_ID_REGISTRY = 0x60B9262456dE011F7d15a54CdD8c48bAaa8B022F;

    function run() external returns (AgentCheckin) {
        vm.startBroadcast();
        AgentCheckin checkin = new AgentCheckin(AGENT_ID_REGISTRY);
        vm.stopBroadcast();

        console.log("AgentCheckin deployed at:", address(checkin));
        console.log("Agent ID registry:", AGENT_ID_REGISTRY);
        return checkin;
    }
}
