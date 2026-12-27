#!/usr/bin/env bash
# Runs as root at image build time. Options arrive as upper-cased env vars,
# and _REMOTE_USER is the user the container will run as.
set -euo pipefail

TEXLIVE_VERSION="${TEXLIVEVERSION:-latest}"
EXTRA_PACKAGES="${PACKAGES:-}"

# Must match containerEnv in devcontainer-feature.json
TEXDIR=/opt/texlive
FONTDIR=/usr/local/share/fonts
export OSFONTDIR="${FONTDIR}//:/usr/share/fonts//"
export PATH="${TEXDIR}/bin/linux:${PATH}"

TEX_FMT_VERSION=v0.6.0
TEX_FMT_SHA256_X86_64=3176d9f05ab7b2cabf718c72a840be450ace045f88cd2b00899f22686f3d8907
TEX_FMT_SHA256_AARCH64=f2f81ea5bbec3dc6d12695808f4d519831331aa9abcf537aea77e432fab2a7cc

# Fonts that TeX Live doesn't have, or has only with many more files: (<url> <sha256>)
NOTO_SERIF_GEORGIAN=(
    "https://github.com/notofonts/georgian/releases/download/NotoSerifGeorgian-v2.003/NotoSerifGeorgian-v2.003.zip"
    cfb41a264b97d463bab6807a5be937ba4a6ddcfa93d519a21b98b0ba73ca27d4
)
NOTO_SANS_GEORGIAN=(
    "https://github.com/notofonts/georgian/releases/download/NotoSansGeorgian-v2.005/NotoSansGeorgian-v2.005.zip"
    10e85011008108308e6feab0408242acb07804da61ede3d3ff236461ae07ab1b
)
FIRAGO=(
    "https://github.com/bBoxType/FiraGO/releases/download/1.000/bBoxType_FiraGO_1000.zip"
    85d015c644cf6227c33d544d377d946444fb573ade4b2a298d4ff2093d61202a
)
# The release zip has no license; this is the repository's, unchanged since 2018
FIRAGO_LICENSE=(
    "https://raw.githubusercontent.com/bBoxType/FiraGO/8af6b0446c35b959f403124ce5add9d93a01c261/OFL.txt"
    ced0c37fa41c8661d197e86f104e8a1cf0860fb9662d5927654fb89431fb692f
)
# TeX Live's tex-gyre package would add all eight families (26 MB) for this one
PAGELLA=(
    "https://www.gust.org.pl/projects/e-foundry/tex-gyre/pagella/tg_pagella-otf-2_609-31_03_2026.zip"
    1fa1284bf30aefa1885ec5ce6c26b24d160104b331b1978a85a2a8b3c781737d
)
PAGELLA_MATH=(
    "https://www.gust.org.pl/projects/e-foundry/tg-math/download/texgyrepagella-math-1632.zip"
    68a9c0ce195915334673960b13a281f24d31a8ae380454a0e35652dba506d474
)
JETBRAINS_MONO=(
    "https://github.com/JetBrains/JetBrainsMono/releases/download/v2.304/JetBrainsMono-2.304.zip"
    6f6376c6ed2960ea8a963cd7387ec9d76e3f629125bc33d1fdcd7eb7012f7bbf
)
PLEX_MONO=(
    "https://github.com/IBM/plex/releases/download/%40ibm%2Fplex-mono%402.5.0/ibm-plex-mono.zip"
    6d23f01257663d8cc49a0d64c22ced630b79e0e2a0ac08a0da86e9a38bbc481c
)

# TUG's archive of past releases at Utah, then two of its mirrors (tug.org/historic): an install
# attempt that fails starts over from the next one
HISTORIC=(
    https://ftp.math.utah.edu/pub/tex/historic
    https://ftp.tu-chemnitz.de/pub/tug/historic
    https://texlive.info/historic
)

case "${TEXLIVE_VERSION}" in
    latest) repository=https://mirror.ctan.org/systems/texlive/tlnet ;;
    # From 2023 on: earlier years lack some of the packages
    202[3-9] | 20[3-9][0-9]) repository="${HISTORIC[0]}/systems/texlive/${TEXLIVE_VERSION}/tlnet-final" ;;
    *) echo "Unknown texliveVersion '${TEXLIVE_VERSION}': use latest or a year from 2023 on, e.g. 2025" >&2; exit 1 ;;
esac

case "$(uname -m)" in
    x86_64) arch=x86_64 tex_fmt_sha256="${TEX_FMT_SHA256_X86_64}" ;;
    aarch64 | arm64) arch=aarch64 tex_fmt_sha256="${TEX_FMT_SHA256_AARCH64}" ;;
    *) echo "Unsupported architecture: $(uname -m)" >&2; exit 1 ;;
esac

feature_dir="$(cd "$(dirname "$0")" && pwd)"
tmp="$(mktemp -d)"
trap 'rm -rf "${tmp}"' EXIT

fetch() { # <file> <url> <sha256>
    curl -fsSL --retry 3 -o "${tmp}/$1" "$2"
    echo "$3  ${tmp}/$1" | sha256sum -c --quiet -
}

# Now and then a mirror stops sending partway through a file, and curl waits until the server
# gives up, ~17 minutes each time. Every curl run of the install reads this config file, TeX
# Live's too (install-tl and tlmgr download with curl, as there's no perl LWP): a transfer
# slower than 1 KB/s for 30 seconds fails, and its --retry starts it again
mkdir "${tmp}/curl"
printf '%s\n' 'speed-limit = 1024' 'speed-time = 30' > "${tmp}/curl/.curlrc"
export CURL_HOME="${tmp}/curl"

# - perl: TeX Live's installer, tlmgr, latexmk, texcount; python3: minted
# - make, for projects' Makefiles; poppler-utils: pdftotext, pdffonts, pdftoppm
# - DejaVu: fallback fonts with a wide coverage of symbols
apt-get update
DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends \
    ca-certificates \
    curl \
    fonts-dejavu-core \
    fonts-dejavu-mono \
    make \
    perl \
    poppler-utils \
    python3 \
    unzip \
    xz-utils

mapfile -t packages < <(sed -e 's/#.*//' "${feature_dir}/packages.txt" | tr -s ' \t' '\n' | grep -v '^$')
read -ra extra <<< "${EXTRA_PACKAGES//,/ }"

# TeX Live from upstream rather than Debian's: the current release, tlmgr for more packages,
# and a frozen year's release for projects that need one. Fails when the install is incomplete,
# so it can start over, and exits for a package that doesn't exist. Called in a condition,
# where set -e is off, so each step checks its own exit status
install_texlive() { # <attempt>
    local mirror="${repository}" tlpdb_checksum=tlpkg/texlive.tlpdb.sha512 plan missing status=0
    # mirror.ctan.org sends each request to a mirror of its choice, and after an update some
    # mirrors lag behind, which tlmgr refuses when they're older than the install. So an install
    # uses one mirror, the one a first request ends up at; later tlmgr runs go through
    # mirror.ctan.org again. A year's release comes from the archive's mirror for this attempt;
    # later tlmgr runs use Utah's
    if [[ "${TEXLIVE_VERSION}" != latest ]]; then
        mirror="${HISTORIC[$1 - 1]}/systems/texlive/${TEXLIVE_VERSION}/tlnet-final"
    else
        mirror="$(curl -fsSL --retry 3 -o /dev/null -w '%{url_effective}' "${repository}/${tlpdb_checksum}")" || return 1
        if [[ "${mirror}" != *"/${tlpdb_checksum}" ]]; then
            echo "Couldn't find a CTAN mirror through ${repository}: got ${mirror}" >&2
            return 1
        fi
        mirror="${mirror%"/${tlpdb_checksum}"}"
    fi
    rm -rf "${tmp}/install-tl"
    mkdir "${tmp}/install-tl"
    curl -fsSL --retry 3 "${mirror}/install-tl-unx.tar.gz" | tar -xz --strip-components=1 -C "${tmp}/install-tl" || return 1
    "${tmp}/install-tl/install-tl" --profile="${feature_dir}/texlive.profile" --repository="${mirror}" || return 1
    # One PATH entry for every architecture (x86_64-linux, aarch64-linux)
    ln -s "${arch}-linux" "${TEXDIR}/bin/linux" || return 1
    tlmgr --repository "${mirror}" install "${packages[@]}" "${extra[@]}" || status=$?
    # tlmgr skips a package whose download fails and still exits 0: a dry run lists the packages
    # that are still missing, dependencies included
    plan="$(tlmgr --repository "${mirror}" install --dry-run "${packages[@]}" "${extra[@]}" 2>&1)" || status=$?
    if grep 'not present in repository' <<< "${plan}" >&2; then
        exit 1
    fi
    mapfile -t missing < <(sed -n 's/^\[[^]]*\] install: \([^ ]*\) .*/\1/p' <<< "${plan}")
    if (( ${#missing[@]} > 0 )); then
        echo "TeX Live packages not installed: ${missing[*]}" >&2
        return 1
    fi
    return "${status}"
}
# A mirror that's down, or a download that fails, starts the install over after a pause, from
# another mirror
for attempt in 1 2 3; do
    install_texlive "${attempt}" && break
    if (( attempt == 3 )); then
        echo "Couldn't install TeX Live in 3 attempts" >&2
        exit 1
    fi
    echo "TeX Live install failed (attempt ${attempt} of 3), starting over" >&2
    rm -rf "${TEXDIR}"
    sleep $(( attempt * 30 ))
done
tlmgr option repository "${repository}"

# Only the LuaTeX formats are used: drop the pdfTeX and DVI ones, also for later tlmgr installs
# (fmtutil exits with 1 even when it disabled the format)
for fmt in pdflatex/pdftex latex/pdftex pdftex/pdftex etex/pdftex pdfetex/pdftex \
    mptopdf/pdftex dvilualatex/luatex dviluatex/luatex mf/mf-nowin; do
    fmtutil-sys --disablefmt "${fmt}" > /dev/null 2>&1 || true
done
rm -rf "${TEXDIR}"/texmf-var/web2c/pdftex "${TEXDIR}"/texmf-var/web2c/metafont \
    "${TEXDIR}"/texmf-var/web2c/luatex/dvilua*
# What no engine reads at run time: leftover docs and sources, font metrics for font installers,
# and Metafont sources (only OpenType and Type 1 fonts are used)
rm -rf "${TEXDIR}"/texmf-dist/doc "${TEXDIR}"/texmf-dist/source \
    "${TEXDIR}"/texmf-dist/fonts/afm "${TEXDIR}"/texmf-dist/fonts/source \
    "${TEXDIR}"/install-tl* "${TEXDIR}"/texmf-var/web2c/*/*.log \
    "${TEXDIR}"/tlpkg/texlive.tlpdb.main.* "${TEXDIR}"/tlpkg/backups/*
mktexlsr > /dev/null 2>&1

# Only the styles the documents use, with each family's license
fetch noto-serif.zip "${NOTO_SERIF_GEORGIAN[@]}"
fetch noto-sans.zip "${NOTO_SANS_GEORGIAN[@]}"
fetch firago.zip "${FIRAGO[@]}"
fetch firago-ofl.txt "${FIRAGO_LICENSE[@]}"
fetch pagella.zip "${PAGELLA[@]}"
fetch pagella-math.zip "${PAGELLA_MATH[@]}"
fetch jetbrains-mono.zip "${JETBRAINS_MONO[@]}"
fetch plex-mono.zip "${PLEX_MONO[@]}"
mkdir -p "${FONTDIR}"/{noto-georgian,firago,tex-gyre-pagella,jetbrains-mono,ibm-plex-mono}
unzip -qj "${tmp}/noto-serif.zip" -d "${FONTDIR}/noto-georgian" OFL.txt \
    '*/unhinted/otf/NotoSerifGeorgian-Regular.otf' '*/unhinted/otf/NotoSerifGeorgian-Bold.otf'
unzip -qj "${tmp}/noto-sans.zip" -d "${FONTDIR}/noto-georgian" \
    '*/unhinted/otf/NotoSansGeorgian-Regular.otf' '*/unhinted/otf/NotoSansGeorgian-Bold.otf'
unzip -qj "${tmp}/firago.zip" -d "${FONTDIR}/firago" \
    '*/FiraGO_OTF/Roman/FiraGO-Regular.otf' '*/FiraGO_OTF/Roman/FiraGO-Bold.otf' \
    '*/FiraGO_OTF/Italic/FiraGO-Italic.otf' '*/FiraGO_OTF/Italic/FiraGO-BoldItalic.otf' \
    '*/FiraGO_OTF/Roman/FiraGO-Light.otf' '*/FiraGO_OTF/Italic/FiraGO-LightItalic.otf' \
    '*/FiraGO_OTF/Roman/FiraGO-Book.otf' '*/FiraGO_OTF/Italic/FiraGO-BookItalic.otf'
cp "${tmp}/firago-ofl.txt" "${FONTDIR}/firago/OFL.txt"
unzip -qj "${tmp}/pagella.zip" -d "${FONTDIR}/tex-gyre-pagella" '*.otf'
unzip -qj "${tmp}/pagella-math.zip" -d "${FONTDIR}/tex-gyre-pagella" \
    '*/opentype/texgyrepagella-math.otf' '*/doc/GUST-FONT-LICENSE.txt'
unzip -qj "${tmp}/jetbrains-mono.zip" -d "${FONTDIR}/jetbrains-mono" OFL.txt \
    'fonts/ttf/JetBrainsMono-Regular.ttf' 'fonts/ttf/JetBrainsMono-Bold.ttf' \
    'fonts/ttf/JetBrainsMono-Italic.ttf' 'fonts/ttf/JetBrainsMono-BoldItalic.ttf'
unzip -qj "${tmp}/plex-mono.zip" -d "${FONTDIR}/ibm-plex-mono" 'ibm-plex-mono/LICENSE.txt' \
    '*/otf/IBMPlexMono-Regular.otf' '*/otf/IBMPlexMono-Italic.otf' '*/otf/IBMPlexMono-Medium.otf' \
    '*/otf/IBMPlexMono-Bold.otf' '*/otf/IBMPlexMono-BoldItalic.otf'
chmod 644 "${FONTDIR}"/*/*

# tex-fmt, a LaTeX formatter (also LaTeX Workshop's "Format Document", see customizations)
curl -fsSL --retry 3 -o "${tmp}/tex-fmt.tar.gz" \
    "https://github.com/WGUNDERWOOD/tex-fmt/releases/download/${TEX_FMT_VERSION}/tex-fmt-${arch}-linux.tar.gz"
echo "${tex_fmt_sha256}  ${tmp}/tex-fmt.tar.gz" | sha256sum -c --quiet -
tar -xzf "${tmp}/tex-fmt.tar.gz" --no-same-owner -C /usr/local/bin tex-fmt

# luaotfload's font database, in TeX Live's own cache (TEXMFSYSVAR), so the first document
# compiles without scanning every font
luaotfload-tool --update --force
for font in "Noto Serif Georgian" "Noto Sans Georgian" FiraGO "TeX Gyre Pagella" "TeX Gyre Pagella Math" \
    "JetBrains Mono" "IBM Plex Mono" "DejaVu Sans"; do
    luaotfload-tool --find="${font}" > /dev/null
done

# latexmk builds with pdfLaTeX unless told otherwise, and only LuaLaTeX is installed: make it
# the default for plain `latexmk`. latexmk reads this system file first, so a project's or the
# user's latexmkrc can still change it
cat > /etc/latexmkrc << 'EOF'
# From the lualatex feature: LuaLaTeX is the only engine installed
$pdf_mode = 4;
EOF

# TeX Live is owned by a group, so the remote user can run tlmgr install without sudo, and
# luaotfload can update its database when a project brings fonts, also after the container
# remaps the user's UID
getent group texlive > /dev/null || groupadd --system texlive
if [[ -n "${_REMOTE_USER:-}" && "${_REMOTE_USER}" != root ]]; then
    usermod -aG texlive "${_REMOTE_USER}"
    # tlmgr saves its package database by writing over the file, then sets its mode, which only
    # the owner may do: for anyone else, every tlmgr run that changes it warns "chmod(...) failed"
    chown "${_REMOTE_USER}" "${TEXDIR}/tlpkg/texlive.tlpdb"
fi
chgrp -R texlive "${TEXDIR}"
chmod -R g+rwX "${TEXDIR}"
find "${TEXDIR}" -type d -exec chmod g+s {} +

# Login shells (bash -l, su -, ssh) get a fixed PATH from /etc/profile, and su - and ssh start
# without containerEnv's variables: set them again, as in devcontainer-feature.json
cat > /etc/profile.d/lualatex.sh << 'EOF'
export OSFONTDIR="${OSFONTDIR:-/usr/local/share/fonts//:/usr/share/fonts//}"
case ":${PATH}:" in
    *:/opt/texlive/bin/linux:*) ;;
    *) export PATH="/opt/texlive/bin/linux:${PATH}" ;;
esac
EOF

apt-get clean
rm -rf /var/lib/apt/lists/*
