// AgentCheckin frontend — injected EVM provider only (window.ethereum).
// NO WalletConnect, NO QR codes, NO pairing-code flow. Every transaction is
// sent through the user's own wallet and confirmed there by the user.
//
// Fill these in after the contract is deployed on BNB Chain mainnet:
const CONTRACT_ADDRESS = "0x13A9076BD0fC6f1Eb3Cbeec619F00fdb54a1929d"; // AgentCheckin, deployed 19 Nov 2026
const DEPLOY_BLOCK = 134472292; // block number of the deployment transaction
const REGISTRY_ADDRESS = "0x60B9262456dE011F7d15a54CdD8c48bAaa8B022F"; // SPACE ID Agent ID
const BSC_CHAIN_ID_HEX = "0x38"; // 56

// Function selectors (verified with `cast sig` against contracts/AgentCheckin.sol).
const SEL = {
  balanceOf: "0x70a08231",          // balanceOf(address)
  checkIn: "0x183ff085",            // checkIn()
  hasCheckedInToday: "0x3504f52b",  // hasCheckedInToday(address)
  getStats: "0xc23f85d6",           // getStats(address)
  totalCheckinsAll: "0x2a53c34f",   // totalCheckinsAll()
};
const CHECKED_IN_TOPIC = "0x7e4c1be4a7f9736334ae1a21a54b75fe0b8ac49d1c72b89a21ec4802d4f6fabb"; // CheckedIn(address,uint256,uint256,uint256)

let account = null;

const $ = (id) => document.getElementById(id);

function padAddress(addr) {
  return "0x" + "000000000000000000000000" + addr.slice(2).toLowerCase();
}

async function ethCall(to, data) {
  return window.ethereum.request({
    method: "eth_call",
    params: [{ to, data }, "latest"],
  });
}

function hexToInt(hex) {
  return parseInt(hex, 16);
}

function decodeUint(hex, offset) {
  // One uint256 word at byte offset `offset` in a 0x-prefixed hex string.
  return BigInt("0x" + hex.slice(2 + offset * 64, 2 + (offset + 1) * 64));
}

async function loadStats() {
  if (!account || CONTRACT_ADDRESS === "0x0000000000000000000000000000000000000000") return;

  // 1. Does the connected address hold an Agent ID?
  const bal = await ethCall(REGISTRY_ADDRESS, SEL.balanceOf + padAddress(account).slice(2));
  const holdsAgentId = BigInt(bal) > 0n;
  $("agentId").innerHTML = holdsAgentId
    ? '<span class="ok">Yes — you hold an Agent ID</span>'
    : '<span class="no">No Agent ID found for this address</span>';

  // 2. Check-in stats: getStats(address) -> (total, streak, lastDay, checkedInToday)
  const stats = await ethCall(CONTRACT_ADDRESS, SEL.getStats + padAddress(account).slice(2));
  const total = decodeUint(stats, 0);
  const streak = decodeUint(stats, 1);
  const checkedInToday = decodeUint(stats, 3) !== 0n;
  $("total").textContent = total.toString();
  $("streak").textContent = streak.toString();
  $("today").innerHTML = checkedInToday
    ? '<span class="ok">Yes</span>'
    : '<span class="no">Not yet</span>';

  // 3. Check-in button: only a holder who has not checked in today can check in.
  $("checkinBtn").disabled = !(holdsAgentId && !checkedInToday);
  $("checkinBtn").textContent = checkedInToday
    ? "Already checked in today"
    : holdsAgentId ? "Check in today" : "Check in (requires Agent ID)";

  // 4. Global total.
  const totalAll = await ethCall(CONTRACT_ADDRESS, SEL.totalCheckinsAll);
  $("totalAll").textContent = BigInt(totalAll).toString();
}

async function loadLeaderboard() {
  if (CONTRACT_ADDRESS === "0x0000000000000000000000000000000000000000") return;
  const latest = await window.ethereum.request({ method: "eth_blockNumber", params: [] });
  const latestNum = parseInt(latest, 16);
  // Scan from the deployment block; if unset, only the last ~50,000 blocks.
  const fromBlock = DEPLOY_BLOCK > 0 ? DEPLOY_BLOCK : Math.max(0, latestNum - 50000);

  const counts = {};
  const CHUNK = 4000; // keep each eth_getLogs request small for public RPCs
  for (let start = fromBlock; start <= latestNum; start += CHUNK) {
    const end = Math.min(start + CHUNK - 1, latestNum);
    const logs = await window.ethereum.request({
      method: "eth_getLogs",
      params: [{
        fromBlock: "0x" + start.toString(16),
        toBlock: "0x" + end.toString(16),
        address: CONTRACT_ADDRESS,
        topics: [CHECKED_IN_TOPIC],
      }],
    });
    for (const log of logs) {
      const user = "0x" + log.topics[1].slice(-40);
      counts[user] = (counts[user] || 0) + 1;
    }
  }
  const rows = Object.entries(counts).sort((a, b) => b[1] - a[1]).slice(0, 10);
  $("leaderboard").innerHTML = rows.length === 0
    ? '<tr><td colspan="3" class="muted">No check-ins yet.</td></tr>'
    : rows.map(([addr, n], i) =>
        `<tr><td>${i + 1}</td><td class="mono">${addr}</td><td>${n}</td></tr>`).join("");
}

async function connect() {
  if (!window.ethereum) {
    $("status").textContent = "No injected wallet found. Open this page in a browser with an EVM wallet (e.g. your browser wallet extension) and try again.";
    return;
  }
  const accounts = await window.ethereum.request({ method: "eth_requestAccounts" });
  account = accounts[0];
  $("account").textContent = account;
  const chainId = await window.ethereum.request({ method: "eth_chainId" });
  $("network").textContent = chainId === BSC_CHAIN_ID_HEX
    ? "BNB Chain (56)"
    : `Chain ${parseInt(chainId, 16)} — please switch to BNB Chain (56)`;
  $("status").textContent = "";
  await loadStats();
  await loadLeaderboard();
}

async function checkIn() {
  if (!account) return;
  $("status").textContent = "Sending check-in — please confirm the transaction in your wallet.";
  $("checkinBtn").disabled = true;
  try {
    // The user confirms this transaction in their own wallet. No gas is
    // sponsored and nothing is signed on the user's behalf.
    const txHash = await window.ethereum.request({
      method: "eth_sendTransaction",
      params: [{ from: account, to: CONTRACT_ADDRESS, data: SEL.checkIn }],
    });
    $("status").textContent = "Check-in sent: " + txHash + " — refreshing…";
    // Wait a few seconds, then refresh stats + leaderboard.
    setTimeout(async () => { await loadStats(); await loadLeaderboard(); }, 5000);
  } catch (err) {
    $("status").textContent = "Check-in cancelled or failed: " + (err && err.message ? err.message : err);
    await loadStats();
  }
}

$("connectBtn").addEventListener("click", connect);
$("checkinBtn").addEventListener("click", checkIn);

if (window.ethereum) {
  window.ethereum.on("accountsChanged", (accounts) => {
    account = accounts[0] || null;
    $("account").textContent = account || "";
    if (account) { loadStats(); loadLeaderboard(); }
  });
  window.ethereum.on("chainChanged", () => window.location.reload());
}

$("contractAddr").textContent = CONTRACT_ADDRESS === "0x0000000000000000000000000000000000000000"
  ? "not deployed yet — see README.md"
  : CONTRACT_ADDRESS;
