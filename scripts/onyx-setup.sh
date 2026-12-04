#!/usr/bin/env bash
# Issue 001: register nym-backstop001 for bs-deployer and share GNOT out to the other demo keys.
# Prerequisite: bs-deployer funded from https://faucet.gno.land (Onyx, hCaptcha; a human must do it).
# Idempotent: safe to re-run.
set -euo pipefail
cd "$(dirname "$0")/.."
. scripts/env.sh

DEP=$(addr_of "$K_DEPLOYER")
[ -n "$DEP" ] || { echo "missing key $K_DEPLOYER"; exit 1; }

echo "deployer $DEP balance: $(balance_ugnot "$DEP") ugnot"

# 1. Namespace (free on Onyx; must be a direct EOA call).
if qeval "gno.land/r/sys/users.ResolveName(\"$NS\")" | grep -q "$DEP"; then
	echo "namespace $NS already owned by deployer"
else
	call "$K_DEPLOYER" gno.land/r/sys/namereg/v0 Register -args "$NS"
	qeval "gno.land/r/sys/users.ResolveName(\"$NS\")"
fi

# 2. Fund the other keys up to a target (in GNOT) from the deployer, if it has spare.
declare -A TARGET=([$K_UNDERWRITER]=${UNDERWRITER_GNOT:-120} [$K_DEPOSITOR]=${DEPOSITOR_GNOT:-75} [$K_ATTACKER]=${ATTACKER_GNOT:-5} [$K_KEEPER]=${KEEPER_GNOT:-5})
RESERVE=${DEPLOYER_RESERVE_GNOT:-40} # kept for deploys (storage deposit + gas)
for k in "$K_UNDERWRITER" "$K_DEPOSITOR" "$K_ATTACKER" "$K_KEEPER"; do
	a=$(addr_of "$k"); have=$(balance_ugnot "$a"); want=$(( TARGET[$k] * 1000000 ))
	if (( have >= want )); then echo "$k ok ($have ugnot)"; continue; fi
	need=$(( want - have )); spare=$(( $(balance_ugnot "$DEP") - RESERVE * 1000000 ))
	if (( spare < need )); then echo "$k needs $need ugnot but deployer spare is $spare; drip more"; continue; fi
	tx "$K_DEPLOYER" send -to "$a" -send "${need}ugnot" -gas-wanted 3000000 >/dev/null
	echo "$k funded +$need ugnot"
done

echo "--- balances"
for k in "$K_DEPLOYER" "$K_UNDERWRITER" "$K_DEPOSITOR" "$K_ATTACKER" "$K_KEEPER"; do
	a=$(addr_of "$k"); echo "$k $a $(balance_ugnot "$a")"
done
