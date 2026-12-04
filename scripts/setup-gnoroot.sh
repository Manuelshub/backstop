#!/usr/bin/env bash
# Fetch the gno stdlibs/examples matching the network we deploy to (Onyx runs mainnet's code line).
# The gno binary in ~/.gno/bin was built in CI and points GNOROOT at a path that doesn't exist locally,
# so every gno command in this repo runs with GNOROOT=.gnoroot (the Makefile does this for you).
set -euo pipefail
cd "$(dirname "$0")/.."
BRANCH="${GNO_BRANCH:-chain/mainnet}"
if [ -d .gnoroot/.git ]; then
  git -C .gnoroot fetch -q --depth 1 origin "$BRANCH" && git -C .gnoroot checkout -q FETCH_HEAD
else
  git clone -q --depth 1 -b "$BRANCH" https://github.com/gnolang/gno.git .gnoroot
fi
echo "GNOROOT ready at .gnoroot ($(git -C .gnoroot log -1 --format='%h %cd' --date=short))"
