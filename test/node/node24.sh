#!/usr/bin/env bash
# Scenario from scenarios.json: a major version instead of the default
set -e

source dev-container-features-test-lib

check "node is 24" bash -c 'node --version | grep -q "^v24\."'
check "npm" npm --version
check "pnpm" pnpm --version
check "tsc" tsc --version

reportResults
