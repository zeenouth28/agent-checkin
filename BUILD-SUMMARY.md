# AgentCheckin — Build Summary

Built 19 Nov 2026. **Deployed to BNB Chain mainnet 19 Nov 2026 ~15:40 WIB** — see "Mainnet deployment" below.

## Mainnet deployment (LIVE)

- **Contract:** `0x13A9076BD0fC6f1Eb3Cbeec619F00fdb54a1929d` — https://bscscan.com/address/0x13A9076BD0fC6f1Eb3Cbeec619F00fdb54a1929d
- **Deploy tx:** `0xd809faf219e526af300a2e9d5b629521d3281b67e32a6c48cf5c10bd0b902f1d`, block 134472292, status 1.
- **Deployer:** agent wallet `0x9992BcD747A53D51716C10f4E71b7FD4aC8624c0` (via the deterministic deployment proxy — see below).
- **Gas:** 765,886 @ 0.0735 gwei → fee **0.0000563 BNB (~Rp606)**. (Fork estimate was 763,925 gas @ 0.05 gwei ≈ Rp411; live gas price was a bit higher.)
- **On-chain verification after deploy:** contract code present; `agentIdRegistry()` returns `0x60B9262456dE011F7d15a54CdD8c48bAaa8B022F`; `DAY()` = 86400; `totalCheckinsAll()` = 0.
- **Deployment path:** `baw contract-call` cannot deploy directly — it requires a `--to` address, and the zero address fails simulation. So the contract was deployed through the canonical deterministic deployment proxy (`0x4e59b44847b379578588920cA78FbF26c0B4956C`, verified on BSC) via CREATE2: one `contract-call` preview (simulation 000000000, no risks, no balance/allowance/authority changes) + execute. Salt = `keccak256("AgentCheckin-zeenouth.ai-2026-11-19")` = `0xcce86062eab08c6eb06ec13b1685239f7cac7d860a2910e63fe76f8e3decb623`. The flow was first proven on a fresh Anvil fork (call returned the exact CREATE2 address, estimate 776,256 gas). A fresh deployer keypair was generated as a fallback but never funded/used (the `wallet send` to fund it was blocked by the address-book rule) and its key file was deleted afterwards.
- **Cautionary note:** the first factory calldata build had a doubled `0x` prefix (artifact bytecode already starts with `0x`); it failed at preview/simulation, nothing was broadcast, and the calldata was rebuilt and re-verified on the fork before the real preview. Always verify calldata shape (`0x` exactly once, salt then init code) before previewing.

## What was built

| File | What it is |
|---|---|
| `contracts/AgentCheckin.sol` | Daily check-in contract, Solidity ^0.8.20, MIT. One check-in per address per UTC day, streak tracking, `CheckedIn` event. Agent ID gate: `balanceOf(msg.sender) > 0` on registry `0x60B9262456dE011F7d15a54CdD8c48bAaa8B022F`. No token, no fees, no owner, no upgradeability, no mint. |
| `test/AgentCheckin.t.sol` | 8 fork tests vs the REAL Agent ID registry (BSC mainnet fork). |
| `test/AgentCheckinMock.t.sol` | 7 unit tests vs a mock registry (no RPC needed). |
| `script/Deploy.s.sol` | Deployment script, prepared but NOT run on mainnet. |
| `frontend/index.html`, `frontend/app.js` | Static frontend, injected provider only (`window.ethereum`). No QR, no WalletConnect, no pairing codes. Connect, Agent ID status, today's status, Check In button, leaderboard from `CheckedIn` events. |
| `README.md` | Full docs + Agent ID usage description + submission checklist. |
| `LICENSE` | MIT. |
| `test-output.txt` | Full output of the last `forge test` run. |
| `broadcast/Deploy.s.sol/56/` | Record of the local-fork deployment drill (NOT a mainnet deployment). |

## Test results

**15 passed, 0 failed, 0 skipped** (`forge test`, 19 Nov 2026; full log in `test-output.txt`).

Fork tests (real registry on a BSC mainnet fork, holder = agent wallet `0x9992BcD747A53D51716C10f4E71b7FD4aC8624c0`, Agent ID `zeenouth.ai`):
- check-in succeeds for an Agent ID holder
- check-in reverts for a non-holder (`NotAgentIdHolder`)
- second check-in same day reverts (`AlreadyCheckedInToday`)
- next-day check-in succeeds, streak 2
- streak resets to 1 after a missed day; 5-day streak works
- `CheckedIn` event emitted with correct fields
- per-day totals tracked separately

Mock tests: same gate/streak/event coverage plus "holder who loses their Agent ID can no longer check in".

**Bug found and fixed during testing:** a fresh address has `lastCheckinDay == 0`, which equals day 0 when `block.timestamp < 86400`, so the first check-in would wrongly revert as "already checked in". Fixed by tracking check-ins in a separate `checkedInOnDay` mapping. (On mainnet the day is ~20700, so this could never trigger live — but the contract is now correct for all timestamps.)

## Deployment drill (local Anvil fork of BSC mainnet)

- Fork deployment: contract `0x49222943a804fa699a6f64077fc2ce0b92db7432`, tx `0x12078005d6662d6358b2ecece1cc08107494683eda7c69489dde934157944157`, block 134,470,222, status 1.
- Live check-in as the real Agent ID holder (impersonated on the fork): tx `0xd0f2d5e65ee4e624e41c8b5ad4de4efd008e795116354a2f9984a90f52c7d235`, status 1; second-day check-in tx `0x40b7b2dcf15741c8e8fcf303497fa17cb987a5000534d5b5210df47695607cd9`, status 1. `getStats` after both: total 2, streak 2, checked-in today true.

## Gas measurements (real receipts on the fork)

| Action | Gas used | Cost @ 0.05 gwei | Cost @ 1 gwei (spike) |
|---|---|---|---|
| Contract deployment | 763,925 | 0.0000382 BNB (~Rp411) | 0.000764 BNB (~Rp8,220) |
| First check-in (cold storage) | 164,272 | 0.00000821 BNB (~Rp88) | 0.000164 BNB (~Rp1,768) |
| Repeat check-in (warm storage) | 96,134 | 0.00000481 BNB (~Rp52) | 0.0000961 BNB (~Rp1,034) |

Rupiah at BNB ≈ Rp10,760,000 (19 Nov 2026). Gas price on BSC at measurement time: 0.05 gwei. The deploy script's own estimate was 993,102 gas — the actual receipt (763,925) came in lower.

The agent wallet balance (0.0002495 BNB) covers the deployment ~6.5× at the current gas price, with room for test transactions.

## Tooling notes / blockers encountered

- **No blockers in the contract or tests.** The public RPC (`bsc-dataseed.binance.org`) served the fork fine for `forge test`.
- The Anvil fork broadcast hit two local-tooling snags, both resolved: (1) a mistyped Anvil test private key (one hex digit) made the deployer an unfunded address → "insufficient funds"; fixed by using the key printed in the Anvil log. (2) The first fork went stale after ~15 min and the public RPC (non-archive) returned "missing trie node"; restarting Anvil on a fresh fork block fixed it. Lesson for mainnet day: deploy promptly; if the fork goes stale, restart it.
- **Nothing was deployed to mainnet and no BNB was spent**, per the task constraints.

## Still needed before submission

1. ~~Deployer confirmation to run `script/Deploy.s.sol` on BSC mainnet~~ — DONE 19 Nov 2026 (see "Mainnet deployment" above). Note: `script/Deploy.s.sol` was NOT used for the live deploy — deployment went through the deterministic deployment proxy via `baw contract-call`, because the Agentic Wallet CLI has no deploy command and no exportable private key.
2. Verify source on BscScan (command in README) and confirm the contract is public/open-source. No `ETHERSCAN_KEY` is set in the environment — needs a free BscScan API key or the BscScan web verification form.
3. ~~Fill `CONTRACT_ADDRESS` and `DEPLOY_BLOCK` in `frontend/app.js`~~ — DONE (address `0x13A9076BD0fC6f1Eb3Cbeec619F00fdb54a1929d`, block 134472292). Still to do: host the `frontend/` directory.
4. Get **at least 30 distinct Agent ID addresses** to check in during the submission period (Innovation Award eligibility) — this is the main non-technical hurdle and needs promotion in Agent ID communities; the contract and frontend alone cannot generate it.
5. Submit the project (name, website, contract address, Agent ID usage description from README) before **9 Dec 2026 15:00 WIB**.
