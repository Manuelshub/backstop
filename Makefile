GNO      ?= $(HOME)/.gno/bin/gno
GNODEV   ?= $(HOME)/.gno/bin/gnodev
GNOROOT  := $(CURDIR)/.gnoroot
export GNOROOT

.PHONY: setup test test-v dev fmt

setup:            ## fetch gno stdlibs (chain/mainnet) into .gnoroot
	./scripts/setup-gnoroot.sh

test:             ## run all Gno tests
	cd gno && $(GNO) test ./...

test-v:           ## verbose tests with gas/runtime metrics
	cd gno && $(GNO) test -v -print-runtime-metrics ./...

dev:              ## local chain + gnoweb (http://127.0.0.1:8888) with our workspace loaded
	./scripts/dev-local.sh

fmt:
	cd gno && $(GNO) fmt -w ./...
