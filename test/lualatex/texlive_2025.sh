#!/usr/bin/env bash
# Scenario from scenarios.json: a frozen TeX Live release, with extra packages.
set -e

source dev-container-features-test-lib

check "TeX Live 2025" bash -c 'lualatex --version | grep -q "TeX Live 2025"'
check "frozen repository" bash -c 'tlmgr option repository | grep -q "/2025/tlnet-final"'
check "extra packages" bash -c 'kpsewhich lipsum.sty > /dev/null && kpsewhich dashrule.sty > /dev/null'
check "tlmgr install from the frozen release" bash -c 'log="$(mktemp)"; for attempt in 1 2 3; do tlmgr install blindtext > "${log}" 2>&1 && break; echo "attempt ${attempt} failed:"; cat "${log}"; done; kpsewhich blindtext.sty > /dev/null'

work="$(mktemp -d)"
cp fonts.tex packages.tex refs.bib latexmkrc "${work}"
cd "${work}"
check "fonts.tex" bash -c "lualatex -interaction=nonstopmode -halt-on-error fonts.tex > /dev/null"
check "latexmk packages.tex" bash -c 'latexmk packages.tex > packages-latexmk.txt 2>&1 || { tail -40 packages-latexmk.txt; exit 1; }'

reportResults
