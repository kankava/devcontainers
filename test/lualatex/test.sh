#!/usr/bin/env bash
# Run with: devcontainer features test --features lualatex --base-image <image>
set -e

source dev-container-features-test-lib

for tool in lualatex latexmk biber upmendex tlmgr luaotfload-tool texcount tex-fmt pdftotext pdffonts make python3; do
    check "${tool}" command -v "${tool}"
done
check "TeX Live runs" bash -c 'lualatex --version | grep -q "TeX Live"'
# With the container's environment (bash -l), and without it (su -, ssh)
check "login shell" bash -lc 'lualatex --version'
check "login shell with a clean environment" env -i HOME="${HOME}" bash -lc 'lualatex --version && test "${OSFONTDIR}" = /usr/local/share/fonts//:/usr/share/fonts//'
check "only the LuaTeX formats" bash -c '! kpsewhich -engine=pdftex pdflatex.fmt > /dev/null'

# Fonts by the names documents use: the feature's own, TeX Live's and Debian's. The database is
# built at install time, so finding them doesn't rebuild it in the user's home
for font in "Noto Serif Georgian" "Noto Sans Georgian" FiraGO "FiraGO Light" "FiraGO Book" "TeX Gyre Pagella" \
    "TeX Gyre Pagella Math" "JetBrains Mono" "IBM Plex Mono" IBMPlexMono-Medium "Latin Modern Roman" \
    "Latin Modern Math" "Libertinus Serif" "Fira Math" Inconsolatazi4 "Font Awesome 5 Free" "DejaVu Sans"; do
    check "font ${font}" bash -c "luaotfload-tool --find='${font}' 2>&1 | grep -q 'Resolved file name'"
done
check "font database prebuilt" bash -c 'test ! -e "${HOME}/.texlive/texmf-var/luatex-cache/generic/names/luaotfload-names.luc.gz"'
check "font licenses" bash -c 'for dir in /usr/local/share/fonts/*/; do ls "${dir}" | grep -qiE "ofl|license" || exit 1; done'

work="$(mktemp -d)"
cp fonts.tex packages.tex slides.tex refs.bib latexmkrc "${work}"
cd "${work}"

# Plain lualatex, so a missing package, font or glyph fails here rather than in a template
compile() { # <file.tex>
    lualatex -interaction=nonstopmode -halt-on-error "$1" > /dev/null || { tail -30 "${1%.tex}.log"; return 1; }
    ! grep -E '^(Missing character|! )' "${1%.tex}.log"
}
check "fonts.tex" compile fonts.tex
check "fonts embedded" bash -c 'fonts="$(pdffonts fonts.pdf)" && for name in TeXGyrePagella-Regular TeXGyrePagellaMath FiraGO-Regular FiraGO-Light JetBrainsMono-Regular NotoSerifGeorgian NotoSansGeorgian IBMPlexMono; do grep -q "${name}" <<< "${fonts}" || { echo "missing ${name}"; exit 1; }; done'
check "Georgian text" bash -c 'pdftotext fonts.pdf - | grep -q "გამარჯობა"'

check "latexmk with biber, upmendex and minted" bash -c 'latexmk packages.tex > packages-latexmk.txt 2>&1 || { tail -40 packages-latexmk.txt; exit 1; }'
check "no missing characters" bash -c '! grep -E "^Missing character" packages.log'
pdftotext packages.pdf - 2> /dev/null | tr '\n' ' ' > packages.txt || true
check "minted (restricted shell escape)" grep -qF 'print("hello from minted")' packages.txt
check "bibliography" grep -q "Knuth.*Addison-Wesley" packages.txt
check "index" bash -c 'grep -q typesetting packages.ind && grep -q "Index.*typesetting" packages.txt'
check "cleveref" grep -q "See section 1" packages.txt

check "beamer with moloch" bash -c 'latexmk slides.tex > slides-latexmk.txt 2>&1 && pdftotext slides.pdf - | grep -q "Hello from beamer"'
# Without a latexmkrc of its own (the system one in /etc/latexmkrc, from the feature)
check "plain latexmk uses LuaLaTeX" bash -c 'mkdir plain && cd plain && printf "\\\\documentclass{article}\\\\begin{document}Hello\\\\end{document}\\n" > plain.tex && latexmk -interaction=nonstopmode plain.tex > latexmk.txt 2>&1 && pdfinfo plain.pdf | grep -q "^Producer:.*LuaTeX"'
for class in article report book scrartcl scrreprt scrbook exam; do
    check "class ${class}" bash -c "printf '\\\\documentclass{${class}}\\\\begin{document}Hello\\\\end{document}\\n' > class-${class}.tex && lualatex -interaction=nonstopmode -halt-on-error class-${class}.tex > /dev/null"
done

check "tex-fmt" bash -c 'printf "\\\\begin{itemize}\\n\\\\item one\\n\\\\end{itemize}\\n" > fmt.tex && tex-fmt --stdin < fmt.tex | grep -qx "  \\\\item one"'
check "texcount" bash -c 'texcount -1 -sum fonts.tex | grep -qE "^[0-9]+"'

# tlmgr as the container user: TeX Live belongs to a group it's in (root on a bare image)
check "TeX Live writable" test -w /opt/texlive/texmf-dist
# tlmgr sets its package database's mode, which only the owner may do: the container user owns it,
# so tlmgr runs without warnings. Unless the devcontainer CLI changed the user's UID to the host's
# (as on CI runners): then the old UID owns it, with no user name any more, and tlmgr warns
check "package database owned by the container user" bash -c 'owner="$(stat -c %U /opt/texlive/tlpkg/texlive.tlpdb)"; [[ "${owner}" == "$(id -un)" || "${owner}" == UNKNOWN ]]'
# Later installs pick a mirror each time; right after an update, one can lag behind the install
# (tlmgr refuses it), so try a few, and show each failed attempt's output (its first line names the mirror).
check "default repository" bash -c 'tlmgr option repository | grep -q "https://mirror.ctan.org/systems/texlive/tlnet"'
check "tlmgr install" bash -c 'log="$(mktemp)"; for attempt in 1 2 3; do tlmgr install lipsum > "${log}" 2>&1 && break; echo "attempt ${attempt} failed:"; cat "${log}"; done; kpsewhich lipsum.sty > /dev/null && { [[ "$(stat -c %U /opt/texlive/tlpkg/texlive.tlpdb)" == UNKNOWN ]] || ! grep "Operation not permitted" "${log}"; }'
# As when a project brings its own fonts (OSFONTDIR) and luaotfload rescans
check "luaotfload database update" bash -c 'luaotfload-tool --update --force > /dev/null 2>&1 && test -n "$(find /opt/texlive/texmf-var/luatex-cache/generic/names -name luaotfload-names.luc.gz -newer fonts.tex)"'

reportResults
