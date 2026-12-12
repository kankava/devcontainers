#!/usr/bin/env bash
# Format the Markdown files with Prettier, which also lines up table columns, then lint them with
# markdownlint. Settings: .prettierrc.yaml and .markdownlint-cli2.jsonc.
#
# Usage: scripts/markdown.sh [--check] [file...]
#   --check  change nothing: fail if Prettier would reformat a file (CI runs this)
#   Files are relative to the repository root. With none, every Markdown file in the repository
#   that git doesn't ignore, committed or not.
#
# Needs Node.js (npx).
set -euo pipefail

# Pinned, so every machine and CI format the same way
PRETTIER=prettier@3.10.2
MARKDOWNLINT=markdownlint-cli2@0.24.2

cd "$(dirname "$0")/.."

check=false
if [[ "${1:-}" == --check ]]; then
    check=true
    shift
fi

if (( $# > 0 )); then
    files=("$@")
else
    mapfile -t files < <(git ls-files --cached --others --exclude-standard -- '*.md')
fi
(( ${#files[@]} > 0 )) || exit 0

if ${check}; then
    npx --yes "${PRETTIER}" --check "${files[@]}"
else
    npx --yes "${PRETTIER}" --write --log-level warn "${files[@]}"
fi
npx --yes "${MARKDOWNLINT}" "${files[@]}"
