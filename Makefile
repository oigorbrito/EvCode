PYTHON ?= python
SHELL := /bin/bash
.DEFAULT_GOAL := help

VERSION ?=
require_version = $(if $(VERSION),,$(error VERSION is required, for example: make $@ VERSION=0.3.0))

.PHONY: help verify harness bootstrap hooks build test fmt clippy audit check size bench bench-all notes prepare tag release dist publish

help:  ## list targets
	@echo "Available commands:"
	@echo "  make verify     - Run evidence harness and harness tests"
	@echo "  make check      - fmt, source-size gate, and clippy (CI pre-test)"
	@echo "  make test       - cargo test --workspace + benchmark reporting tests + verify"
	@echo "  make build      - release build of orcacode (evcore + orcacode binaries)"
	@echo "  make bootstrap  - Interactive repository setup"
	@echo "  make hooks      - Install local git pre-push hook"
	@grep -E '^[a-zA-Z_-]+:.*?## ' $(MAKEFILE_LIST) | awk 'BEGIN {FS = ":.*?## "}; {printf "  %-10s %s\n", $$1, $$2}'

## Evidence Harness

verify:  ## run evidence harness and harness tests
	$(PYTHON) scripts/harness.py
	$(PYTHON) -m unittest discover -s tests -v

harness: verify

bootstrap:  ## interactive repository setup
	$(PYTHON) scripts/bootstrap.py

hooks:  ## install local git pre-push hook
	$(PYTHON) scripts/install-hooks.py

## Rust Workspace Development

build:  ## release build of orcacode
	cargo build --release -p orcacode

test:  ## workspace test suite, benchmark reporting tests, and evidence verify
	cargo test --workspace
	./benchmarks/run_reporting_tests.sh
	$(PYTHON) scripts/harness.py
	$(PYTHON) -m unittest discover -s tests -v

fmt:  ## rustfmt check, as CI runs it
	cargo fmt --all --check

clippy:  ## clippy with warnings denied, as CI runs it
	cargo clippy --workspace --all-targets -- -D warnings

audit:  ## source-size limit: the gate, then the largest files
	./ci/check-source-size.sh
	$(PYTHON) scripts/audit_crates.py --top 25

check: fmt audit clippy  ## what CI checks before the tests: fmt, source size, clippy

size: build  ## the release binary against ci/check-binary-size.sh
	./ci/check-binary-size.sh

bench:  ## benchmark smoke, as CI runs it
	cargo bench --workspace -- --test

bench-all: build  ## every suite bench.yml runs, budgets informational off Linux
	cargo build --release -p orca-harness-core --example fanout_probe
	cargo build --release -p orca-harness-tools --example tool_fanout_perf
	./benchmarks/kernel/run.sh --ci --criterion
	./benchmarks/startup/run.sh --ci
	./benchmarks/core-tools/run.sh
	$(PYTHON) -m unittest discover -s benchmarks/mcp -p '*_test.py'
	$(PYTHON) benchmarks/mcp/accuracy.py
	$(PYTHON) benchmarks/mcp/distribution.py
	$(PYTHON) benchmarks/mcp/pareto.py
	./benchmarks/subagent/run.sh --quick
	./benchmarks/subagent/sim.sh --quick

## Release (disabled)

notes prepare tag release dist publish:  ## disabled: no EvCore release channel
	@echo "release is disabled for EvCore: no EvCore release channel is configured (see PROVENANCE.md)" >&2
	@exit 1
