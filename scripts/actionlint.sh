#!/usr/bin/env bash
# Check the GitHub Actions workflows with actionlint, and the shell scripts in them with
# ShellCheck, which its image includes. Settings: .github/actionlint.yaml.
#
# Usage: scripts/actionlint.sh
#
# Needs Docker. Exits with Docker's own status, 125 or more, when the check couldn't run.
set -euo pipefail

# Pinned, so every machine and CI check the same way
ACTIONLINT=rhysd/actionlint:1.7.12@sha256:b1934ee5f1c509618f2508e6eb47ee0d3520686341fec936f3b79331f9315667

cd "$(dirname "$0")/.."

docker run --rm -v "${PWD}:/repo:ro" -w /repo "${ACTIONLINT}" -color=false
