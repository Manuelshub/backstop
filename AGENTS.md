# Backstop: agent context

One-line pitch: Deposit cover for gno.land contracts that pays out automatically when the chain proves a contract holds less than it owes.
Provable claim: Backstop's Owes cannot be lowered by the vault it insures, so a drained vault is always detected, whatever its owner reports.
Deadline: **2026-12-18 01:00 UTC** (verified: https://dorahacks.io/hackathon/gnome-tavern/detail, 2026-11-26). Deploy target: Onyx testnet (`onyx-1`).

**The spec is the source of truth for behaviour: `docs/SPEC.md`.** Read §5 (principles) and §16 (threat model) before touching realm code.

## Run it
- Setup (once): `make setup`. It fetches gno stdlibs `chain/mainnet` into `.gnoroot/`. The CI-built `~/.gno/bin/gno` has a broken built-in GNOROOT, so always go through `make` or set `GNOROOT=$PWD/.gnoroot`.
- Test: `make test` (verbose with gas: `make test-v`).
- Local chain + gnoweb: `make dev` (UNVERIFIED flags; check `gnodev --help`).
- Deploy: `scripts/deploy.sh <wave>`, not written yet (issue 011). Wave order and gpao notes: SPEC §18.

## Layout
- `gno/p/solvency`: math. `gno/p/meter`: SVG/markdown rendering.
- `gno/r/backstop`: the core realm. `gno/r/demo/{tavernsavings,goldvault}`: demo vaults.
- `web/`: thin web app (optional, issue 012). `scripts/`: setup, deploy, seed.
- On-chain paths: `gno.land/{p,r}/nym-backstop001/...` with a `/v1` suffix (SPEC §6.1).

## Conventions
- **Gno 0.9 crossing syntax:** crossing functions take `cur realm` first. Call from realms with `fn(cross(cur), ...)`. Authenticate callers with `cur.Previous().PkgPath()` (exact match, never a prefix).
- **Money:** int64 ugnot only. Every `a*b/c` goes through `solvency.MulDiv`. Round in the pool's favour.
- **Balances:** read with `banker.NewReadonlyBanker().GetCoin(addr, "ugnot")`. **Never `GetCoins`.**
- **State:** persisted collections are `avl.Tree`, not maps. Delete policies on claim. Paginate Render.
- **Payout path:** Trigger and Claim must never call vault code. No admin functions, anywhere.
- **Tests:** every SPEC §16 threat row has a test with that exact name.

## Session protocol
1. Read `docs/STATE.md` and open `issues/`. Run `make test` to confirm STATE is true.
2. Work one issue at a time. Log real choices in `docs/DECISIONS.md` (append only).
3. Capture evidence as it is produced in `docs/EVIDENCE.md` (gas numbers, test runs, deploy links).
4. At the end, rewrite `docs/STATE.md`, update issue status, and leave `make test` green.

## Where things live
- Current truth: `docs/STATE.md`. Spec: `docs/SPEC.md`. Rubric: `docs/RUBRIC.md`. Milestones: `docs/MILESTONES.md`.
- Decisions: `docs/DECISIONS.md`. Evidence: `docs/EVIDENCE.md`. Demo: `docs/DEMO.md`.
- Research: `docs/research/` (DOSSIER, GNO_LANDSCAPE, JUDGE_BACKSTOP, ideas/). Work items: `issues/`.
