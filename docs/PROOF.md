# Proof

Every claim in the README links here. Everything below is on the public Onyx testnet (`onyx-1`) or can be reproduced from this repo with one command. All addresses are throwaway testnet keys. Tx hashes are base64, as `gnokey` prints them.

## 1. It's live: v3 on Onyx

Board: **https://onyx.testnets.gno.land/r/nym-backstop001/backstop/v3**

| Package | Height | Gas | Tx hash |
|---|---|---|---|
| [`r/nym-backstop001/backstop/v3`](https://onyx.testnets.gno.land/r/nym-backstop001/backstop/v3) | 1691737 | 74.3 M | `Ol2fX55QLoPpLpJWb/R+iNnPrc2Jl+TnpF+M8KDmsjs=` |
| [`r/nym-backstop001/demo/tavernsavings/v3`](https://onyx.testnets.gno.land/r/nym-backstop001/demo/tavernsavings/v3) | 1691739 | 8.5 M | `4EOF25CS/Ttavo7yX1N6Isf++1tfhaYf6aW2zo6ZxOY=` |
| [`r/nym-backstop001/demo/goldvault/v3`](https://onyx.testnets.gno.land/r/nym-backstop001/demo/goldvault/v3) | 1691740 | 9.9 M | `p/v4ce/m5+EzePtOrIqf2u4oi/42gnVHQP93QwRJlOo=` |
| [`r/nym-backstop001/demo/shadyvault/v3`](https://onyx.testnets.gno.land/r/nym-backstop001/demo/shadyvault/v3) | 1691742 | 8.9 M | `PPYVII1+SWY26ZHZrrfoacZiG9RXG7s8jEK/kGIRG2E=` |
| [`p/nym-backstop001/meter/v2`](https://onyx.testnets.gno.land/p/nym-backstop001/meter/v2) (reused) | 1689954 | 15.3 M | `si2adChN0hv30TpfpuiGICBknZgcP9TDsk3g2zeW628=` |
| [`p/nym-backstop001/solvency/v1`](https://onyx.testnets.gno.land/p/nym-backstop001/solvency/v1) (math, reused) | 1591715 | 12.8 M | `YsdyrJYewvAmIoNFXPmJEENrgmjxLs0gehqIzshVLxc=` |

The demo vaults listed themselves from their `init` about a minute after submission, once Onyx approved the packages.

## 2. A drained vault was caught and its depositor was paid (2026-12-07)

The Gold Vault demo has a realistic bug: its `Rescue` function checks the wrong address. The attacker drained it on chain. Here is the record, as shown on its [vault page](https://onyx.testnets.gno.land/r/nym-backstop001/backstop/v3:vault/r/nym-backstop001/demo/goldvault/v3):

| Block | What happened | Tx hash |
|---|---|---|
| 1691760–1691761 | Two depositors put in 6 GNOT and 3 GNOT. Backstop checks both against the coins that arrived | `kRstqraxg4pO0+wRFzd4dpTSBUTizD92tF/hlQsBLc8=` (first) |
| 1691762 | An underwriter supplies 8 GNOT to the cover pool | `vjNxID/l/efqg1BSoGDVgmMm7rbBk9HKXxQ8kW3yolk=` |
| 1691764 | The 6 GNOT depositor buys policy #2: 5 GNOT of cover for 30 days, premium 0.04 GNOT | `dGMsv1ciHqWsFgbJrgiBu7Xrsjv+9D4QM0WsUvHymHM=` |
| 1691784 | After the 60 s activation, the attacker calls `Rescue`. **Holds 9 → 0 GNOT. Owes stays at 9**: no depositor signed a withdrawal | `dgeXjswOBmRd1dKRKq0uDseEmGh2uwXecCfUid7Vz3s=` |
| **1691785** | A third party (the keeper key) calls `Trigger` and earns a 0.08 GNOT tip (1% of the pool). The pool latches at 0% backing | `JTBMn4qlQCX2GOCDL4dGkdDmXZopJkEfoTeA+F6iFeE=` |
| **1691786** | The keeper, not the owner, sends `Claim(2)`. Backstop pays the policy owner **5 GNOT**: cover × 100% loss × 100% pool ratio | `6uh55u2XEmT+gSvgG5YuReBnsIgNJVBrLV46t3TLDIE=` |
| **1692745** | After the 1 h claim window, the keeper calls `Settle`. The pool closes, outstanding cover drops to 0, and the remaining 2.96 GNOT belongs to the underwriter | `B9cGqZwKWWUuGvBeFTtZeFKzc4qDjBH02t/8/mg24+I=` |

No claim form, no vote, no admin: one stranger's key sent the `Trigger`, `Claim` and `Settle` calls. See the [incident receipt](https://onyx.testnets.gno.land/r/nym-backstop001/backstop/v3:latch/r/nym-backstop001/demo/goldvault/v3) and the [paid policy](https://onyx.testnets.gno.land/r/nym-backstop001/backstop/v3:policy/2).

### The run in the demo video: Silver Vault (2026-12-08)

The video uses a fresh copy of the same buggy vault, deployed with `scripts/fresh-vault.sh "Silver Vault" silver001`, because every latch is permanent. The hex hashes are the form [gnoscan](https://gnoscan.io/?chainId=onyx-1) shows.

| Block | What happened | Tx hash (base64 / hex prefix) |
|---|---|---|
| 1706739 | Silver Vault deployed (`demo/silver001/v3`) | `5gdNkZgIJUt3wR0xgjnaSEjEtXLUUtXvWiVs9BK+i3A=` |
| 1706748–1706750 | Deposits of 10 and 5 GNOT; an underwriter supplies 14 GNOT | `617579E0…` (the 10 GNOT deposit) |
| 1706751 | The 10 GNOT depositor buys policy #4: 10 GNOT for 30 days, premium 0.08 GNOT | `BD52103E…` |
| 1706774 | The attacker calls `Rescue`. **Holds 15 → 0 GNOT, Owes stays at 15** | `U/ZgGRuIiktFAArwTfnH/hDmkjJ8xjoHDPeK0ztQTHo=` / `53F66019…` |
| 1706793 | The keeper calls `Trigger` and earns a 0.14 GNOT tip. The pool latches at 0% | `ptkW0rZUOVR9P/tKAHjcjbOr4bXEmdtNMcNXXs6xgtE=` / `A6D916D2…` |
| 1706803 | The keeper sends `Claim(4)`. The policy owner receives **10 GNOT** | `t3eu/xRhUr6r5Fc1VXmoR1uvjJEn/DZscq7YP6p3V04=` / `B777AEFF…` |

Checked outside Backstop: the depositor's balance on [gnoscan](https://gnoscan.io/account/g19ce2y89zezmadn0a893l08mzzx757as09q7zr3?chainId=onyx-1) went from 1.021172 to 11.021172 GNOT, and its Native Transfers tab shows the 10 GNOT `Claim` at block 1706803. The keeper paid the gas. Pages: [vault](https://onyx.testnets.gno.land/r/nym-backstop001/backstop/v3:vault/r/nym-backstop001/demo/silver001/v3), [incident receipt](https://onyx.testnets.gno.land/r/nym-backstop001/backstop/v3:latch/r/nym-backstop001/demo/silver001/v3), [policy #4](https://onyx.testnets.gno.land/r/nym-backstop001/backstop/v3:policy/4).

## 3. A malicious vault tried to hide a theft (2026-12-07)

[Shady Vault](https://onyx.testnets.gno.land/r/nym-backstop001/demo/shadyvault/v3) is deliberately malicious. A depositor put in 3 GNOT at block 1691765 (`BMXXp13EdtrV9I/bIScVxmb6XdCizJFbN7X7F0Xy0Jk=`). At **block 1691787** its owner called `MigrateThenSweep`, which does two things in one transaction:

1. tells Backstop "3 GNOT was withdrawn" (`OnWithdraw(3 GNOT)`), hoping to clear what it owes;
2. sends all 3 GNOT to the owner.

Tx `nrEN34m/wwHpyQWhApVRFPGMm/F90jilYemSMWiBhtA=`. The owner had no deposit, so the report lowered nothing: Backstop debited 0 and emitted `WithdrawOverMirror`. The real depositor never signed, so their 3 GNOT is still owed. Holds is 0, Owes is 3 GNOT, and the vault's activity feed records it as it happened:

| Block | What | Amount in Backstop |
|---|---|---|
| 1691787 | **reported 3 GNOT withdrawn**; only the signer's own balance counts | 0 GNOT |
| 1691765 | deposited | 3 GNOT |

The [board](https://onyx.testnets.gno.land/r/nym-backstop001/backstop/v3) flags Shady Vault **TRIGGERABLE**. We left it untriggered so you can try it: with a wallet, the banner's link sends the `Trigger`. Its pool is empty, so the page says plainly that there is no tip.

**Earlier releases.** Deployed Gno code can't be edited, so each release is a new package path, and all three stay live: [`v1`](https://onyx.testnets.gno.land/r/nym-backstop001/backstop/v1) (tag [`onyx-v1`](https://github.com/Manuelshub/backstop/tree/onyx-v1)) and [`v2`](https://onyx.testnets.gno.land/r/nym-backstop001/backstop/v2) ran the same lifecycle on 2026-12-03 and 2026-12-07. v2 added listing-name validation (T15) and the red meter. v3 makes every page match the spec: the activity feed shows what was debited, the board states the claim precisely, cover counts drop on claim and settle, page addresses can't inject links, and every list on a page is bounded. The payout math is unchanged since v1.

## 4. Tests

```
make setup && make test     # all packages ok
make test-v                 # verbose, with gas per test
```

- **46 passing, 0 failing** on 2026-12-07 (log: [`evidence/2026-12-07-test-run-v3.txt`](evidence/2026-12-07-test-run-v3.txt); the count includes subtests).
- A clean clone of the public repo passed `make setup && make test` in 30 seconds.
- **Every attack in the [threat model](THREATS.md) has a test under its own name.**
- `TestDemoReplay` runs the whole demo and checks every page's content at every stage.

## 5. Costs

| Action | Gas | Fee on Onyx (1 ugnot per 1,000 gas) |
|---|---|---|
| Deploy `r/backstop` | 74.3 M | ~0.07 GNOT gas + ~7 GNOT storage (100 ugnot/byte) |
| Trigger | 10.1 M | ~0.01 GNOT |
| Claim | 11.7 M | ~0.01 GNOT |
| Settle | 7.3 M | ~0.01 GNOT |
| Render a **full** board page (20 contracts, 21 meters) | 161.3 M | free (a query); about 5% of the VM's 3,000 M query limit |

The board-page number comes from `TestBoardFullPageRender`. The query limit is `maxGasQuery` in the gno.land VM keeper.

## 6. Screenshots (Onyx, v3)

| Board | Drained vault |
|---|---|
| ![Solvency board](evidence/screens/onyx-v3-board.png) | ![Gold Vault page](evidence/screens/onyx-v3-vault-gold.png) |
| **Incident receipt** | **Paid policy** |
| ![Incident receipt](evidence/screens/onyx-v3-latch-gold.png) | ![Policy 2](evidence/screens/onyx-v3-policy-2.png) |
| **Malicious vault, flagged** | **A depositor's account** |
| ![Shady Vault page](evidence/screens/onyx-v3-vault-shady.png) | ![Account page](evidence/screens/onyx-v3-user-depositor.png) |
