#!/usr/bin/env bash
# Scenario from scenarios.json: Python 3.15 instead of the default
set -e

source dev-container-features-test-lib

check "python is 3.15" bash -c 'python --version | grep -q "^Python 3\.15\."'
cd "$(mktemp -d)"
check "uv creates a project" uv init demo
cd demo
check "the project uses the installed Python" bash -c 'uv run demo && readlink -f .venv/bin/python | grep -q ^/opt/python/cpython-3.15'

reportResults
