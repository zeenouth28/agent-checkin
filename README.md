# AgentCheckin

A minimal daily check-in dApp for Agent ID holders, built for the Binance Agent ID Hackathon (submission period 18 Nov – 9 Dec 2026).

**What it is:** any address that holds an Agent ID can check in once per UTC day. Each check-in records the total check-in count and the current consecutive-day streak, and emits a `CheckedIn` event. There is no token, no fee, no owner, no upgradeability, and no mint. The contract is immutable and does one thing.

## How Agent ID is used (core flow)

> **Agent ID usage description (for the hackathon submission):**
> AgentCheckin gates its only state-changing function on Agent ID ownership. To call `checkIn()`, the caller's address must hold a SPACE ID Agent ID (ERC-721, contract `0x60B9262456dE011F7d15a54CdD8c48bAaa8B022F` on BNB Chain): the contract calls `balanceOf(msg.sender)` on the registry and reverts with `NotAgentIdHolder()` when the balance is 0. Agent ID is therefore not a display badge — it is the access control for the product's core action. The frontend also reads the registry to show whether the connected wallet holds an Agent ID before enabling the Check In button, and the leaderboard is built from `CheckedIn` events emitted only by Agent ID holders. No other identity or allowlist exists in the system.

Other Agent ID uses:
- **Frontend gating:** the Check In button is enabled only when the connected address holds an Agent ID and has not checked in today.
- **Leaderboard:** aggregated from `CheckedIn` events, so every row is provably an Agent ID holder.

## Project structure

```
contracts/AgentCheckin.sol   # the contract (Solidity ^0.8.20, MIT)
test/AgentCheckin.t.sol      # fork tests vs the REAL Agent ID registry on BSC mainnet
test/AgentCheckinMock.t.sol  # unit tests vs a mock registry (no RPC needed)
script/Deploy.s.sol          # deployment script (prepared, NOT run on mainnet)
frontend/index.html          # static frontend
frontend/app.js              # injected-provider only (window.ethereum); no QR, no WalletConnect
test-output.txt              # full test output from the last run
```

## Contract

- `checkIn()` — checks in for today. Reverts `NotAgentIdHolder()` without an Agent ID, `AlreadyCheckedInToday()` on a second check-in the same day. Streak increments only on consecutive days, otherwise restarts at 1.
- `hasCheckedInToday(address)`, `getStats(address)` — read helpers.
- `totalCheckins`, `currentStreak`, `lastCheckinDay`, `checkinsPerDay`, `totalCheckinsAll` — public state for the leaderboard.
- Event: `CheckedIn(address indexed user, uint256 indexed day, uint256 streak, uint256 totalCheckins)`.

A "day" is `block.timestamp / 86400` (UTC day).

## Run the tests

```bash
# Mock unit tests (no network needed)
forge test --match-contract AgentCheckinMockTest

# Fork tests against the real Agent ID registry on BSC mainnet (read-only fork)
forge test --match-contract AgentCheckinForkTest

# All tests
forge test
```

Result (19 Nov 2026): **15 passed, 0 failed** — 8 fork tests + 7 mock tests.

## Deployment (executed 19 Nov 2026 — commands below for reference/reproducibility)

Prerequisites: a funded deployer wallet and a BscScan API key. Deployment is a single transaction; no constructor arguments besides the registry address (hard-coded in the script).

```bash
# 1. Dry-run on a local fork first (no real BNB spent)
anvil --fork-url https://bsc-dataseed.binance.org
forge script script/Deploy.s.sol --rpc-url http://127.0.0.1:8545 --broadcast \
  --private-key <ANVIL_TEST_KEY>

# 2. Mainnet deploy + BscScan verification (only after explicit confirmation)
forge script script/Deploy.s.sol \
  --rpc-url https://bsc-dataseed.binance.org \
  --broadcast --verify --etherscan-api-key <BSCSCAN_API_KEY> \
  --private-key <DEPLOYER_PRIVATE_KEY>
# (or: forge verify-contract <ADDRESS> contracts/AgentCheckin.sol:AgentCheckin \
#      --chain-id 56 --etherscan-api-key <BSCSCAN_API_KEY> \
#      --constructor-args $(cast abi-encode "constructor(address)" 0x60B9262456dE011F7d15a54CdD8c48bAaa8B022F))
```

Measured on a BSC mainnet fork (19 Nov 2026): deployment used **763,925 gas** — about **0.0000382 BNB (~Rp411)** at 0.05 gwei. See `BUILD-SUMMARY.md` for the full table.

## Frontend

Static files, no build step. After deployment, fill in `CONTRACT_ADDRESS` and `DEPLOY_BLOCK` at the top of `frontend/app.js`, then serve the `frontend/` directory (any static host).

```bash
cd frontend && python3 -m http.server 8000
```

The page connects through the browser wallet's injected provider only. It never asks for a seed phrase, private key, or pairing code, and it never shows a QR code. Every check-in is a transaction the user confirms in their own wallet.

## Hackathon safety notes

- No web-based QR-code login or pairing-code flow anywhere.
- No transaction is ever sent without the user confirming it in their own wallet.
- No seed phrases, private keys, API secrets, or pairing codes are collected.
- No returns are promised; no "passive income" language anywhere.
- The project, contract, and site do not use "Binance" or "BNB" in their names.
- No feature looks up other people's wallets by Agent ID name.
- Contract is MIT-licensed and open source; no owner functions, no privileged roles.

## Submission checklist

- [x] Contract deployed on BNB Chain mainnet — address: `0x13A9076BD0fC6f1Eb3Cbeec619F00fdb54a1929d` (tx `0xd809faf219e526af300a2e9d5b629521d3281b67e32a6c48cf5c10bd0b902f1d`, block 134472292, 19 Nov 2026; deployer: agent wallet `0x9992BcD747A53D51716C10f4E71b7FD4aC8624c0` via the deterministic deployment proxy; fee 0.0000563 BNB ~Rp606)
- [ ] Source code verified on BscScan — link: https://bscscan.com/address/0x13A9076BD0fC6f1Eb3Cbeec619F00fdb54a1929d (verification still pending — needs a BscScan API key or the web form)
- [x] Code open-sourced (this repo, MIT) — repo URL: https://github.com/zeenouth28/agent-checkin
- [x] Website / frontend live — URL: https://zeenouth28.github.io/agent-checkin/
- [ ] Agent ID usage description — see "How Agent ID is used" above
- [ ] At least 30 Agent ID addresses have interacted with the contract (Innovation Award eligibility)
- [ ] Submitted via the hackathon submission form before 9 Dec 2026 15:00 WIB

## License

MIT — see `LICENSE`.
