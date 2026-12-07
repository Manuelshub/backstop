#!/usr/bin/env bash
# Local chain + gnoweb (http://127.0.0.1:8888) with the demo keys premined, for testing scripts.
# Then: CHAIN_ID=dev REMOTE=127.0.0.1:26657 GAS_FEE=10000000ugnot scripts/seed-demo.sh
set -euo pipefail
cd "$(dirname "$0")/.."
. scripts/env.sh
export GNOROOT="$PWD/.gnoroot"
ACC=()
for k in $K_DEPLOYER $K_UNDERWRITER $K_DEPOSITOR $K_ATTACKER $K_KEEPER; do
	a=$(addr_of "$k"); [ -n "$a" ] && ACC+=(-add-account "$a=10000000000000ugnot")
done
NSP=gno.land/r/$NS
exec "${GNODEV:-$HOME/.gno/bin/gnodev}" local -root "$GNOROOT" -C gno -no-watch "${ACC[@]}" \
	-paths "$NSP/backstop/$VER,$NSP/demo/goldvault/$VER,$NSP/demo/tavernsavings/$VER,$NSP/demo/shadyvault/$VER"
