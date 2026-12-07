#!/usr/bin/env bash
# Deploy a fresh copy of the buggy Gold Vault for a live demo, seeded up to the moment before the drain.
# Every latch is permanent, so each live "drain → trigger → claim" run needs its own vault (D017).
#   scripts/fresh-vault.sh "Copper Vault" copper001
# Then, on camera (after the 60 s activation delay):
#   call bs-attacker  <path> Rescue -args <attacker addr>
#   call bs-keeper    gno.land/r/nym-backstop001/backstop/v2 Trigger -args <path>
#   call bs-depositor gno.land/r/nym-backstop001/backstop/v2 Claim -args <policy id>
# (or click the txlinks on the vault and policy pages in gnoweb)
set -euo pipefail
cd "$(dirname "$0")/.."
. scripts/env.sh

NAME=${1:?usage: $0 "<Display Name>" <slug>}
SLUG=${2:?usage: $0 "<Display Name>" <slug>}
[[ $SLUG =~ ^[a-z][a-z0-9]{2,30}$ ]] || { echo "slug must be lowercase letters/digits, starting with a letter"; exit 2; }
# Same rule as backstop.Register (SPEC §16 T15); names must also be unique on the board.
[[ $NAME =~ ^[A-Za-z0-9.\'\&-]([A-Za-z0-9\ .\'\&-]{0,38}[A-Za-z0-9.\'\&-])$ && $NAME != *"  "* ]] || { echo "name: 2-40 chars, letters, digits, spaces and . - ' & only"; exit 2; }
PATH_V=gno.land/r/$NS/demo/$SLUG/$VER
BS=gno.land/r/$NS/backstop/$VER
G=1000000
DEP_A=${DEP_A:-10} DEP_B=${DEP_B:-5} SUPPLY=${SUPPLY:-15} COVER=${COVER:-10} DAYS=${DAYS:-30}

tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
src=gno/r/demo/goldvault
printf 'module = "%s"\ngno = "0.9"\n' "$PATH_V" > "$tmp/gnomod.toml"
for f in "$src"/*.gno; do
	case "$f" in *_test.gno) continue ;; esac
	sed -e "s/^package goldvault$/package $SLUG/" -e "s/\"Gold Vault\"/\"$NAME\"/" -e "s/# Gold Vault/# $NAME/" "$f" > "$tmp/$(basename "$f")"
done
grep -q "\"$NAME\"" "$tmp"/*.gno || { echo "name substitution failed"; exit 1; }

echo "== deploy $PATH_V"
tx "$K_DEPLOYER" addpkg -pkgpath "$PATH_V" -pkgdir "$tmp" -gas-wanted "${DEPLOY_GAS:-150000000}" -max-deposit "${MAX_DEPOSIT:-50000000ugnot}" |
	grep -E "OK!|TX HASH|GAS USED|HEIGHT|Error" | sed 's/^/   /'

echo "== waiting for gpao / listing"
for i in $(seq 1 60); do
	qeval "$BS.IsListed(\"$PATH_V\")" 2>/dev/null | grep -q "true bool" && break
	sleep 10
done
qeval "$BS.IsListed(\"$PATH_V\")" | grep -q "true bool" || { echo "not listed yet; re-run the seed part later"; exit 1; }

echo "== seed: deposits $DEP_A + $DEP_B, supply $SUPPLY, cover $COVER for $DAYS d"
call "$K_DEPOSITOR" "$PATH_V" Deposit -send "$((DEP_A * G))ugnot" >/dev/null
call "$K_UNDERWRITER" "$PATH_V" Deposit -send "$((DEP_B * G))ugnot" >/dev/null
call "$K_UNDERWRITER" "$BS" Supply -args "$PATH_V" -send "$((SUPPLY * G))ugnot" >/dev/null
q=$(qeval "$BS.Quote(\"$PATH_V\", $((COVER * G)), $DAYS)" | sed -n 's/^data: (\([0-9]*\) int64)$/\1/p')
out=$(call "$K_DEPOSITOR" "$BS" BuyCover -args "$PATH_V" -args $((COVER * G)) -args "$DAYS" -send "${q}ugnot")
id=$(sed -n 's/^(\([0-9]*\) uint64)$/\1/p' <<<"$out" | head -1)

short=${PATH_V#gno.land/}
echo
echo "ready: $NAME, policy #${id:-?} (active in 60 s)"
echo "  vault page:  $WEB/r/$NS/backstop/$VER:vault/$short"
echo "  policy page: $WEB/r/$NS/backstop/$VER:policy/${id:-<id>}"
echo "  drain:       call bs-attacker $PATH_V Rescue -args $(addr_of "$K_ATTACKER")"
