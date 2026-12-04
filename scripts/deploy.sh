#!/usr/bin/env bash
# Issue 011: deploy one wave (SPEC §6.2) with bs-deployer. Idempotent: skips packages already on chain.
#   scripts/deploy.sh 1   # p/solvency, p/meter
#   scripts/deploy.sh 2   # r/backstop
#   scripts/deploy.sh 3   # r/demo/{tavernsavings,goldvault,shadyvault}
#   scripts/deploy.sh all
# On Onyx, each package may then wait for gpao approval: https://gpas.onyx.testnets.gno.land/
set -euo pipefail
cd "$(dirname "$0")/.."
. scripts/env.sh

wave() {
	case "$1" in
	1) echo gno/p/solvency gno/p/meter ;;
	2) echo gno/r/backstop ;;
	3) echo gno/r/demo/tavernsavings gno/r/demo/goldvault gno/r/demo/shadyvault ;;
	*) echo "unknown wave $1" >&2; exit 2 ;;
	esac
}

pkgpath() { sed -n 's/^module = "\(.*\)"$/\1/p' "$1/gnomod.toml"; }

on_chain() { "$GNOKEY" query vm/qfile -remote "$REMOTE" -data "$1" 2>/dev/null | grep -q '\.gno'; }

deploy_dir() {
	local dir=$1 path; path=$(pkgpath "$dir")
	if on_chain "$path"; then
		echo "skip  $path (already on chain)"
		return
	fi
	echo "add   $path"
	# Ship only package sources: tests stay in the repo.
	local tmp; tmp=$(mktemp -d)
	cp "$dir"/gnomod.toml "$tmp"/
	find "$dir" -maxdepth 1 -name '*.gno' ! -name '*_test.gno' ! -name '*_filetest.gno' -exec cp {} "$tmp"/ \;
	tx "$K_DEPLOYER" addpkg -pkgpath "$path" -pkgdir "$tmp" -gas-wanted "${DEPLOY_GAS:-150000000}" -max-deposit "${MAX_DEPOSIT:-50000000ugnot}" \
		| grep -E "OK!|TX HASH|GAS USED|STORAGE|HEIGHT" | sed 's/^/      /'
	rm -rf "$tmp"
	echo "      web: ${WEB:-https://gno.land}${path#gno.land}"
}

waves=("$@")
[ "${waves[0]:-}" = all ] && waves=(1 2 3)
[ ${#waves[@]} -gt 0 ] || { echo "usage: $0 <1|2|3|all>..."; exit 2; }
for w in "${waves[@]}"; do
	echo "== wave $w"
	for d in $(wave "$w"); do deploy_dir "$d"; done
done
