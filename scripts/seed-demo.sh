#!/usr/bin/env bash
# Issue 011: create the demo state (SPEC §18.4) on a chain where the W1–W3 packages are deployed.
#   - Tavern Savings: healthy, with a pool and an active policy
#   - Gold Vault:     drained via its Rescue bug and TRIGGERED (one latched pool for judges to click)
#   - Shady Vault:    a deposit, ready for the live "smart rugger" beat
# Amounts are in GNOT and sized for faucet-funded keys; override with env vars.
# Local:  CHAIN_ID=dev REMOTE=127.0.0.1:26657 scripts/seed-demo.sh   (against `make dev`)
# Onyx:   scripts/seed-demo.sh
# Set CLAIM=1 to also claim the Gold Vault policy (default: leave it "eligible to claim").
# Set SWEEP=1 to also run Shady Vault's lie-then-sweep (the deployer key owns it).
set -euo pipefail
cd "$(dirname "$0")/.."
. scripts/env.sh

G=1000000
BS=gno.land/r/$NS/backstop/$VER
TAVERN=gno.land/r/$NS/demo/tavernsavings/$VER
GOLD=gno.land/r/$NS/demo/goldvault/$VER
SHADY=gno.land/r/$NS/demo/shadyvault/$VER
DEP_A=${DEP_A:-30} DEP_B=${DEP_B:-10} SUPPLY=${SUPPLY:-40} COVER=${COVER:-20} DAYS=${DAYS:-30}

ATTACKER=$(addr_of "$K_ATTACKER")
step() { printf '\n== %s\n' "$*"; }
ok() { local o; if o=$("$@" 2>&1); then echo "   ok"; else echo "$o" | tail -5; return 1; fi; }
quote() { qeval "$BS.Quote(\"$1\", $2, $3)" | sed -n 's/^data: (\([0-9]*\) int64)$/\1/p'; }
phase() { qeval "$BS.IsTriggerable(\"$1\")" | sed -n 's/^data: (\(.*\) bool)$/\1/p'; }

seed_vault() { # <vault> : deposits, supply, cover
	local v=$1
	step "$v: deposits ($DEP_A + $DEP_B GNOT)"
	ok call "$K_DEPOSITOR" "$v" Deposit -send "$((DEP_A * G))ugnot"
	ok call "$K_UNDERWRITER" "$v" Deposit -send "$((DEP_B * G))ugnot"
	step "$v: underwriter supplies $SUPPLY GNOT"
	ok call "$K_UNDERWRITER" "$BS" Supply -args "$v" -send "$((SUPPLY * G))ugnot"
	local q; q=$(quote "$v" $((COVER * G)) "$DAYS")
	step "$v: depositor buys $COVER GNOT cover for $DAYS days (premium $q ugnot)"
	ok call "$K_DEPOSITOR" "$BS" BuyCover -args "$v" -args $((COVER * G)) -args "$DAYS" -send "${q}ugnot"
}

seed_vault "$TAVERN"
seed_vault "$GOLD"

SHADY_DEP=${SHADY_DEP:-5}
step "shady vault: depositor deposits $SHADY_DEP GNOT"
ok call "$K_DEPOSITOR" "$SHADY" Deposit -send "$((SHADY_DEP * G))ugnot"

WAIT=${WAIT:-65}
step "waiting ${WAIT}s for the demo activation delay"
sleep "$WAIT"

step "gold vault: attacker calls Rescue (no hook; Owes stays put)"
ok call "$K_ATTACKER" "$GOLD" Rescue -args "$ATTACKER"
echo "   triggerable: $(phase "$GOLD")"

step "gold vault: keeper triggers"
ok call "$K_KEEPER" "$BS" Trigger -args "$GOLD"

if [ "${CLAIM:-0}" = 1 ]; then
	step "gold vault: a third party (keeper) claims policy 2; the payout goes to its owner"
	ok call "$K_KEEPER" "$BS" Claim -args 2
fi

if [ "${SWEEP:-0}" = 1 ]; then
	step "shady vault: owner lies to Backstop, then sweeps (T1, live)"
	ok call "$K_DEPLOYER" "$SHADY" MigrateThenSweep
fi

step "done"
qrender "$BS:" | sed -n '/Covered contracts/,/Watched/p' | grep '^|' | sed 's/!\[[^]]*\]([^)]*)/[meter]/g'
