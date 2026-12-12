#!/usr/bin/env bash
# Regenerate src/<feature>/README.md from devcontainer-feature.json and NOTES.md, formatted by
# scripts/markdown.sh.
#
# Environment:
#   DEVCONTAINER  CLI command (default: devcontainer), e.g. "npx -y @devcontainers/cli"
set -euo pipefail

read -ra devcontainer <<< "${DEVCONTAINER:-devcontainer}"
cd "$(dirname "$0")/.."

# The CLI treats every subfolder of --project-folder as a feature, so point it at src/
"${devcontainer[@]}" features generate-docs \
    --project-folder src \
    --namespace kankava/devcontainer-features \
    --github-owner kankava \
    --github-repo devcontainers

# The CLI's tables come out unaligned, with doubled blank lines: Prettier tidies both, then
# markdownlint checks the result
scripts/markdown.sh src/*/README.md
