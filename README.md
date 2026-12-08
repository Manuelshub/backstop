# Backstop

**Deposit cover for gno.land contracts. When the chain proves a contract holds less than it owes, anyone can trigger the payout and anyone can claim it.**

A sweep, a bug or an exploit can't hide from Backstop. Backstop keeps its own record of what each depositor is owed, and that record falls only in a transaction the depositor signs. When a covered contract's real balance drops below half of what it owes, anyone can trigger its pool, and covered depositors are paid from underwriters' capital. There is no claim form, no committee and no admin.

**Live on the Onyx testnet:** [Solvency Board](https://onyx.testnets.gno.land/r/nym-backstop001/backstop/v3) · [a drained vault](https://onyx.testnets.gno.land/r/nym-backstop001/backstop/v3:vault/r/nym-backstop001/demo/goldvault/v3) · [its incident receipt](https://onyx.testnets.gno.land/r/nym-backstop001/backstop/v3:latch/r/nym-backstop001/demo/goldvault/v3) · [the policy it paid](https://onyx.testnets.gno.land/r/nym-backstop001/backstop/v3:policy/2)
**Demo video (2:42):** [youtu.be/Sy4lU_aW2lE](https://youtu.be/Sy4lU_aW2lE) · **Proof:** [docs/PROOF.md](docs/PROOF.md) · **Threat model:** [docs/THREATS.md](docs/THREATS.md)

[![Watch the 2:42 demo: a live vault is drained on Onyx, a stranger triggers the payout, and the depositor is paid 10 GNOT, confirmed on gnoscan](docs/evidence/demo-video-thumbnail.jpg)](https://youtu.be/Sy4lU_aW2lE)

![The Solvency Board on Onyx: Gold Vault drained and settled, Shady Vault at 0% and TRIGGERABLE, Tavern Savings 100% backed, wugnot 100% backed](docs/evidence/screens/onyx-v3-board.png)

## Try it in 60 seconds (no wallet needed)
1. Open the **[Solvency Board](https://onyx.testnets.gno.land/r/nym-backstop001/backstop/v3)**. Every listed contract has a live meter: what it **holds** against what it **owes**.
2. Click **Gold Vault**. It holds 0 GNOT and owes 9 GNOT. An attacker drained it through a buggy `Rescue` function, and the meter is red.
3. Click **settled** to open its incident receipt: who triggered it, at which block, the loss, and what was paid.
4. Open **[policy #2](https://onyx.testnets.gno.land/r/nym-backstop001/backstop/v3:policy/2)**: "claimed, paid 5 GNOT". The depositor got their covered 5 GNOT back from the pool, and a stranger sent the claim.
5. Back on the board, **Shady Vault** is flagged **TRIGGERABLE**. Its owner tried to cover the theft by telling Backstop everyone had withdrawn, then took the coins. Owes didn't move, and the banner went up. With a wallet, you can trigger it yourself.
6. The **wugnot** row shows the meter on a real system contract (backing = GNOT held ÷ wugnot supply).

With a wallet (Adena on Onyx), every page has one-click transaction links: buy cover on [Tavern Savings](https://onyx.testnets.gno.land/r/nym-backstop001/backstop/v3:vault/r/nym-backstop001/demo/tavernsavings/v3), supply to a pool, trigger, claim. Every page is rendered by the realm itself (gnoweb). There is no separate frontend.

## How it works

```mermaid
flowchart LR
  D([Depositor]) -- deposit --> V[Covered vault]
  V -- "OnDeposit / OnWithdraw hooks<br/>checked against the coins that moved" --> L[("Backstop ledger<br/>= Owes")]
  K[("Chain bank<br/>vault balance = Holds")] -. read .-> T{"Holds ÷ Owes<br/>below the payout line?"}
  L -.-> T
  U([Underwriter]) -- supply GNOT --> P[("Cover pool<br/>one per vault")]
  D -- buy cover --> P
  T -- "yes: anyone calls Trigger" --> X["Latch: loss fixed<br/>caller earns a tip"]
  X --> P
  P -- "anyone calls Claim:<br/>min(cover, deposit) × loss × pool ratio" --> D
```

| | |
|---|---|
| **Holds** | The contract's real `ugnot` balance, read straight from the bank. On Gno, any realm can read any other realm's balance |
| **Owes** | What depositors put in, recorded **by Backstop**, not reported by the vault. Each deposit is checked against the coins that actually arrived. A withdrawal can lower only the signer's own balance |
| **Backing** | Holds ÷ Owes. Honest withdrawals lower both, so they never trigger anything |
| **Trigger** | Below the payout line (50%), **anyone** can call `Trigger` and earn a small tip. The pool latches permanently and snapshots the loss |
| **Claim** | Each policy that was active before the latch gets `min(cover, deposit) × loss × pool ratio`. Anyone can send the claim; the money always goes to the policy owner |

**Underwriters** supply GNOT to a vault's pool and earn the premiums (10%/yr on the cover). **Depositors** buy cover up to their own verified deposit. If the pool holds less than the claims, every claim is scaled by the same *pool ratio*, so nobody is paid first at others' expense.

### The claim Backstop is built on
> **A depositor's balance in Backstop falls only in a transaction that depositor signs. So when a vault loses or takes the coins any other way (a sweep, a bug, an exploit), the drain shows, whatever its owner reports.**

The obvious attack is to lie first: tell Backstop "everyone withdrew", then sweep the coins. In Backstop, a withdrawal report can only lower the *signer's own* balance, so the lie moves nothing and the meter still drops to 0%.

[`demo/shadyvault`](gno/r/demo/shadyvault/shadyvault.gno) is a deliberately malicious vault, and its owner ran exactly this attack on Onyx at [block 1691787](docs/PROOF.md#3-a-malicious-vault-tried-to-hide-a-theft-2026-12-07). Backstop debited 0, Owes stayed at 3 GNOT, the vault's activity feed shows the lie for what it is, and the board flagged it TRIGGERABLE. The same attack runs in the tests as [`attack_lie_then_sweep`](gno/r/demo/shadyvault/shadyvault_test.gno#L86).

**What the claim does not cover.** A hostile vault can still lower a depositor's balance *inside a transaction that depositor signs into it*, for example a `Withdraw(1)` that reports the full balance. No hook design can prevent that, because Backstop can't know what a vault really paid without trusting the vault. So read a vault's code before you deposit or underwrite. [What Backstop can't stop](#what-backstop-cant-stop) lists every limit.

## Why it holds up
We list fifteen attacks we expect, each with the rule that stops it and a test under the same name. The full table is in [docs/THREATS.md](docs/THREATS.md). Highlights:

| Attack | Defence |
|---|---|
| Vault lies about what it owes, then drains | Backstop keeps its own ledger, and a withdrawal report lowers only the signer's own balance. [Tried live on Onyx](docs/PROOF.md#3-a-malicious-vault-tried-to-hide-a-theft-2026-12-07) |
| Someone impersonates a vault on the hooks | Hooks check the calling realm's package path (`cur.Previous().PkgPath()`), enforced by the language |
| Cover with no deposit behind it | Cover ≤ your verified deposit; sold only at ≥ 100% backing; activates after a delay |
| Donation to lift backing and dodge the trigger | The latch is permanent from the first observation |
| Malicious vault blocks payouts | `Trigger` and `Claim` never call vault code |
| A listing name injects fake links or rows into Backstop's pages | Names are plain text (2–40 chars) and unique |

## Proof
| Claim | Evidence |
|---|---|
| Deployed and working on Onyx | [PROOF §1](docs/PROOF.md#1-its-live-v3-on-onyx): package links and tx hashes |
| The full lifecycle works on chain: cover → drain → trigger → claim → settle | [PROOF §2](docs/PROOF.md#2-a-drained-vault-was-caught-and-its-depositor-was-paid-2026-12-07): block-by-block record |
| A vault that lies about withdrawals still shows as drained | [PROOF §3](docs/PROOF.md#3-a-malicious-vault-tried-to-hide-a-theft-2026-12-07): the live attack and its events |
| 46 tests pass; every threat has a named test | [PROOF §4](docs/PROOF.md#4-tests), [THREATS](docs/THREATS.md) |
| A full board page fits easily within query gas | [PROOF §5](docs/PROOF.md#5-costs): 161.3 M of 3,000 M |

## Cover your own vault (three calls)
```go
import (
	"chain/runtime"
	"chain/runtime/unsafe"

	"gno.land/r/nym-backstop001/backstop/v3"
)

func init(cur realm) {
	backstop.Register(cross(cur), "My Vault", "default") // list once, from init
}

func Deposit(cur realm) {
	runtime.AssertOriginCall()
	amt := unsafe.OriginSend().AmountOf("ugnot")
	balances[unsafe.OriginCaller()] += amt
	backstop.OnDeposit(cross(cur), amt) // checked against the coins that arrived
}

func Withdraw(cur realm, amt int64) {
	runtime.AssertOriginCall()
	// ... debit the caller, send the coins ...
	backstop.OnWithdraw(cross(cur), amt) // lowers only the signer's own Owes
}

func Render(_ string) string {
	return backstop.Badge("gno.land/r/you/myvault") // live meter + "Covered by Backstop"
}
```
[`demo/tavernsavings`](gno/r/demo/tavernsavings/tavernsavings.gno) is a complete honest vault in about 70 lines. Rules (payout line, activation delay, claim window) are fixed when you list. There is no admin, and nothing can be changed later.

## Built on Gno
- **Cross-realm balance reads** give Holds with no oracle.
- **Crossing calls with `PkgPath` identity** let only the vault itself report its deposits.
- **`Render` + gnoweb** is the entire UI: an SVG meter as a data image, and `txlink` buttons for every action.
- **Plain imports:** a vault adds cover with two hook calls, and the board reads the real `wugnot` realm without any integration.
- **Immutable by design:** each release is a new package path (v1, v2 and v3 are all live). The rules can't change under depositors, ours included.

## Repo
| Path | What |
|---|---|
| [`gno/p/solvency`](gno/p/solvency) | Pure math: overflow-safe `MulDiv`, backing, premiums, payouts, linear premium accrual |
| [`gno/p/meter`](gno/p/meter) | The solvency meter (SVG + text) and GNOT formatting |
| [`gno/r/backstop`](gno/r/backstop) | The realm: listing, ledger hooks, pools, policies, trigger/claim/settle, pages |
| [`gno/r/demo`](gno/r/demo) | `tavernsavings` (honest), `goldvault` (realistic bug), `shadyvault` (malicious) |
| [`gno/r/tests`](gno/r/tests) | Test-only realms (`testvault`, `intruder`); never deployed |
| [`scripts`](scripts) | Setup, deploy, demo seeding, local chain, fresh demo vault |

## Run it
```bash
make setup   # fetch the gno stdlibs Onyx runs (chain/mainnet) into .gnoroot/
make test    # all packages; `make test-v` for verbose output with gas
make dev     # local chain + gnoweb at http://127.0.0.1:8888 with demo keys premined
```
Requires the gno toolchain (`gno`, `gnokey`, `gnodev`) in `~/.gno/bin`. To recreate the demo on a local chain, run `CHAIN_ID=dev REMOTE=127.0.0.1:26657 GAS_FEE=10000000ugnot scripts/seed-demo.sh` after `make dev`.

## What Backstop can't stop
Stated here so you don't have to find them:
- **A hostile vault and your own signature.** A vault can lower *your* balance in Backstop from any function you sign into it. Read a vault's code before you deposit.
- **An owner who insures their own deposit, then drains.** Backstop can't tell an insider from a depositor, so this owner is paid like any victim, for the cost of the premium. Pools are per vault, so the risk stays with that vault's underwriters, who should read its code before supplying.
- **A drain that continues after the trigger.** The loss is fixed at the trigger, so no donation can undo it. Coins lost after that aren't covered.
- **One incident per listing.** A settled pool never reopens. A recovered vault lists again under a new path.
- **Direct deposits only.** A deposit is credited to the signer of the transaction. Deposits routed through another contract aren't credited.
- **Native GNOT only** (no GRC20 vaults). A vault that never calls `OnDeposit` gives its users nothing to cover.
- Backstop is immutable and **unaudited**: this is a testnet project. The full list is in [THREATS.md](docs/THREATS.md#known-limits-stated-not-hidden).

Built for the [Gnome Tavern hackathon](https://dorahacks.io/hackathon/gnome-tavern/detail) on [Gno.land](https://gno.land). Licensed under [Apache-2.0](LICENSE).
