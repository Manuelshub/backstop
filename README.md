# Backstop

**Deposit cover for gno.land contracts that pays out automatically when the chain proves a contract holds less than it owes.**

> Status: **in development** for the [Gnome Tavern hackathon](https://dorahacks.io/hackathon/gnome-tavern/detail) (deadline 2026-12-18). Target network: Onyx testnet. Nothing is deployed yet; this README grows as features land and are verified (see `docs/STATE.md`).

## The idea in 20 seconds
Every listed contract gets a **solvency meter**:
- **Holds** is the contract's real GNOT balance. On Gno, any realm can read any other realm's balance.
- **Owes** is what it owes its depositors. Backstop records every deposit itself and checks it against the coins that actually arrived, so the vault can't lie about it.

If backing falls below 50%, **anyone** can trigger the pool. Covered depositors then claim their payout from underwriters' capital. No claim form, no committee, no admin.

## Why it holds up
| Attack | Defence |
|---|---|
| Vault lies about what it owes, then drains | Backstop keeps its own ledger. Only a depositor's own signature can lower their balance |
| Someone impersonates a vault | Hooks authenticate the calling realm by its package path (language-enforced) |
| Insider buys cover, then rugs | Cover can't exceed your verified deposit, can't be bought on a vault already under 100%, and only activates after a delay |
| Donation to the vault to block the trigger | Insolvency latches irreversibly on first observation |

The full threat model (14 attacks, one test each) is in [`docs/SPEC.md` §16](docs/SPEC.md).

## Integrate a vault (two hook calls)
```go
import backstop "gno.land/r/nym-backstop001/backstop/v1"

func Deposit(cur realm) {
    amt := unsafe.OriginSend().AmountOf("ugnot")
    balances[unsafe.OriginCaller()] += amt
    backstop.OnDeposit(cross(cur), amt)
}

func Withdraw(cur realm, amt int64) {
    // ... debit balances[caller], send coins ...
    backstop.OnWithdraw(cross(cur), amt)
}
```

## Develop
```bash
make setup   # fetch gno stdlibs (chain/mainnet) into .gnoroot/
make test    # run all Gno tests
make dev     # local chain + gnoweb
```
Requires the gno toolchain (`gno`, `gnokey`, `gnodev`, v1.8.0) in `~/.gno/bin`.

## Docs
- [Specification](docs/SPEC.md): mechanism, API, state, threat model, deployment
- [Current state](docs/STATE.md), [milestones](docs/MILESTONES.md), [decisions](docs/DECISIONS.md), [evidence](docs/EVIDENCE.md), [demo script](docs/DEMO.md)

Built on [Gno.land](https://gno.land). Licensed under [Apache-2.0](LICENSE).
