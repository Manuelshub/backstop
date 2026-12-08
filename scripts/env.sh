# Shared settings for Onyx scripts. Source this file; don't run it.
# Secrets live OUTSIDE the repo in $BS_SECRETS (mode 0700). Never commit them.
export CHAIN_ID="${CHAIN_ID:-onyx-1}"
export REMOTE="${REMOTE:-https://rpc.onyx.testnets.gno.land:443}"
export GNOKEY="${GNOKEY:-$HOME/.gno/bin/gnokey}"
export BS_SECRETS="${BS_SECRETS:-$HOME/.config/gno/backstop}"
export NS="nym-backstop001"
export VER="${VER:-v3}" # release of backstop and the demo vaults (meter stays v2, solvency v1); v1 and v2 stay live on Onyx
export WEB="${WEB:-https://onyx.testnets.gno.land}"
export GAS_FEE="${GAS_FEE:-200000ugnot}" # Onyx gas price is 1ugnot/1000 gas: covers gas-wanted up to 200M

# Key names (roles from SPEC §18).
export K_DEPLOYER=bs-deployer K_UNDERWRITER=bs-underwriter K_DEPOSITOR=bs-depositor K_ATTACKER=bs-attacker K_KEEPER=bs-keeper

addr_of() { "$GNOKEY" list | awk -v n="$1" '$2==n {print $6}'; }

# balance_ugnot <addr>: prints the ugnot balance (0 if none).
balance_ugnot() {
	local b
	b=$("$GNOKEY" query "bank/balances/$1" -remote "$REMOTE" 2>/dev/null | sed -n 's/^data: "\(.*\)"$/\1/p')
	b=$(echo "$b" | tr ',' '\n' | sed -n 's/^\([0-9]*\)ugnot$/\1/p')
	echo "${b:-0}"
}

# tx <key> <maketx subcommand and flags...>: signs and broadcasts with the stored password.
# Retries when the account sequence is stale (previous tx not yet committed).
tx() {
	local key="$1"; shift
	local out rc i
	for i in 1 2 3 4; do
		rc=0
		out=$("$GNOKEY" maketx "$@" -gas-fee "$GAS_FEE" -broadcast -chainid "$CHAIN_ID" -remote "$REMOTE" \
			-insecure-password-stdin "$key" < "$BS_SECRETS/password" 2>&1) || rc=$?
		if [ $rc -ne 0 ] && grep -q "signature verification failed" <<<"$out"; then
			sleep $((i * 3)); continue
		fi
		break
	done
	echo "$out" | grep -v "^Enter password"
	return $rc
}

# call <key> <pkgpath> <func> [-args ...] [-send Nugnot] [-gas-wanted N]
call() {
	local key="$1" pkg="$2" fn="$3"; shift 3
	tx "$key" call -pkgpath "$pkg" -func "$fn" -gas-wanted "${GAS_WANTED:-50000000}" "$@"
}

qeval() { "$GNOKEY" query vm/qeval -remote "$REMOTE" -data "$1"; }
qrender() { "$GNOKEY" query vm/qrender -remote "$REMOTE" -data "$1"; }
