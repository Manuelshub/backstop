# Proof

Every claim in the README links here. Everything below is on the public Onyx testnet (`onyx-1`) or can be reproduced from this repo with one command. All addresses are throwaway testnet keys.

## 1. It's live: v2 on Onyx (current)

Board: **https://onyx.testnets.gno.land/r/nym-backstop001/backstop/v2**

| Package | Height | Gas | Tx hash |
|---|---|---|---|
| [`p/nym-backstop001/meter/v2`](https://onyx.testnets.gno.land/p/nym-backstop001/meter/v2) | 1689954 | 15.3 M | `si2adChN0hv30TpfpuiGICBknZgcP9TDsk3g2zeW628=` |
| [`r/nym-backstop001/backstop/v2`](https://onyx.testnets.gno.land/r/nym-backstop001/backstop/v2) | 1689956 | 68.8 M | `1YOOAZBbsWU4P7aUJ4ng3DCA6CnlBGetTWVYbvsOjaM=` |
| [`r/nym-backstop001/demo/tavernsavings/v2`](https://onyx.testnets.gno.land/r/nym-backstop001/demo/tavernsavings/v2) | 1689958 | 8.5 M | `VCpGD+PwLm9wI0hemaDgtk+HuhbYZJKrk6n9+wl4osI=` |
| [`r/nym-backstop001/demo/goldvault/v2`](https://onyx.testnets.gno.land/r/nym-backstop001/demo/goldvault/v2) | 1689960 | 9.9 M | `x3oL80eMb8y3y0QSIhjJfYEVBdFqyNkzqzFI8U7lNt4=` |
| [`r/nym-backstop001/demo/shadyvault/v2`](https://onyx.testnets.gno.land/r/nym-backstop001/demo/shadyvault/v2) | 1689961 | 8.9 M | `on8bYV4WMsIPUR5Qs4eMgosgI52R0ZVAH4cvQ2IBTqs=` |
| [`p/nym-backstop001/solvency/v1`](https://onyx.testnets.gno.land/p/nym-backstop001/solvency/v1) (math, reused) | 1591715 | 12.8 M | `YsdyrJYewvAmIoNFXPmJEENrgmjxLs0gehqIzshVLxc=` |

The demo vaults listed themselves from their `init` 63 seconds after submission.

## 2. A drained vault was caught and its depositor was paid (v2, 2026-12-07)

The Gold Vault demo has a realistic bug: its `Rescue` function checks the wrong address. The attacker drained it on chain. Here is the record, as shown on its [vault page](https://onyx.testnets.gno.land/r/nym-backstop001/backstop/v2:vault/r/nym-backstop001/demo/goldvault/v2):

| Block | What happened |
|---|---|
| 1689996–1689997 | Two depositors put in 10 GNOT and 5 GNOT. Backstop checks both against the coins that arrived |
| 1689998 | An underwriter supplies 15 GNOT to the cover pool |
| 1689999 | The 10 GNOT depositor buys policy #2: 10 GNOT of cover for 30 days, premium 0.08 GNOT |
| after the 60 s activation | The attacker calls `Rescue`. **Holds 15 → 0 GNOT. Owes stays at 15**: no depositor signed a withdrawal |
| **1690019** | A third party (the keeper key) calls `Trigger` and earns a 0.15 GNOT tip. The pool latches at 0% backing |
| **1690020** | `Claim(2)` pays the policy owner **10 GNOT**: cover × 100% loss × 100% pool ratio |
| **1690990** | After the 1 h claim window, the keeper calls `Settle`. The pool closes, and its remaining 4.93 GNOT belongs to the underwriter. Tx `Pjp12dn3OW670AIk5ShTR9ijHSF77Q8NEvKpfxlsyso=` |

No claim form, no vote, no admin: anyone could have sent the `Trigger`, `Claim` and `Settle` calls. See the [incident receipt](https://onyx.testnets.gno.land/r/nym-backstop001/backstop/v2:latch/r/nym-backstop001/demo/goldvault/v2) and the [paid policy](https://onyx.testnets.gno.land/r/nym-backstop001/backstop/v2:policy/2).

## 3. A malicious vault tried to hide a theft (v2, 2026-12-07)

[Shady Vault](https://onyx.testnets.gno.land/r/nym-backstop001/demo/shadyvault/v2) is deliberately malicious. A depositor put in 5 GNOT at block 1690000. At **block 1690988** its owner called `MigrateThenSweep`, which does two things in one transaction:

1. tells Backstop "5 GNOT was withdrawn" (`OnWithdraw(5 GNOT)`), hoping to clear what it owes;
2. sends all 5 GNOT to the owner.

Tx `QHLy8enqvOozy5/kfAZPmtYc/gq2ld5Vlpnz9xG9Rms=`. Backstop's own events from that transaction:

| Event | Values |
|---|---|
| `Withdraw` | reported `5000000`, **debit `0`**, owes `5000000` |
| `WithdrawOverMirror` | reported `5000000`, debit `0`. The signer had no deposit, so the report lowered nothing |

The real depositor never signed, so their 5 GNOT is still owed. Holds is 0, Owes is 5 GNOT, and the [board](https://onyx.testnets.gno.land/r/nym-backstop001/backstop/v2) flags Shady Vault **TRIGGERABLE**. We left it untriggered so you can try it: with a wallet, the banner's link sends the `Trigger`.

**Before v2:** v1, the first release, ran the same lifecycle on 2026-12-03 and stays live at [`backstop/v1`](https://onyx.testnets.gno.land/r/nym-backstop001/backstop/v1) (tag [`onyx-v1`](https://github.com/Manuelshub/backstop/tree/onyx-v1)). Deployed Gno code can't be edited, so v2 is a new package path. It added listing-name validation (threat T15), a red meter below the payout line and a cleaner board. The payout logic is unchanged.

## 4. Tests

```
make setup && make test     # all packages ok
make test-v                 # verbose, with gas per test
```

- **44 passing, 0 failing** on 2026-12-07 (log: [`evidence/2026-12-07-test-run-v2.txt`](evidence/2026-12-07-test-run-v2.txt); the count includes subtests).
- A clean clone of the public repo passed `make setup && make test` in 30 seconds.
- **Every attack in the [threat model](THREATS.md) has a test under its own name.**
- `TestDemoReplay` runs the whole demo and checks every page's content at every stage.

## 5. Costs

| Action | Gas | Fee on Onyx (1 ugnot per 1,000 gas) |
|---|---|---|
| Deploy `r/backstop` | 68.8 M | ~0.07 GNOT gas + ~7 GNOT storage (100 ugnot/byte) |
| Claim | 11.5 M | ~0.01 GNOT |
| Settle | 7.3 M | ~0.01 GNOT |
| Render a **full** board page (20 contracts, 21 meters) | 166.6 M | free (a query); about 6% of the VM's 3,000 M query limit |

The board-page number comes from `TestBoardFullPageRender`. The query limit is `maxGasQuery` in the gno.land VM keeper.

## 6. Screenshots (Onyx, v2)

| Board | Drained vault |
|---|---|
| ![Solvency board](evidence/screens/onyx-v2-board.png) | ![Gold Vault page](evidence/screens/onyx-v2-vault-gold.png) |
| **Incident receipt** | **Paid policy** |
| ![Incident receipt](evidence/screens/onyx-v2-latch-gold.png) | ![Policy 2](evidence/screens/onyx-v2-policy-2.png) |
| **Malicious vault, flagged** | |
| ![Shady Vault page](evidence/screens/onyx-v2-vault-shady.png) | |
