#!/usr/bin/env bash
# Runs as root at image build time. Options arrive as upper-cased env vars.
set -euo pipefail

RACKET_VERSION="${VERSION:-9.3}"
DISTRIBUTION="${DISTRIBUTION:-full}"
# No colon: an empty option means no packages, not the default list
PACKAGES="${PACKAGES-sicp cover-lib rackcheck-lib r7rs-lib faster-minikanren debug}"
GUI="${GUI:-false}"

# Must match containerEnv in devcontainer-feature.json
RACKET_DIR=/opt/racket

case "$(uname -m)" in
    x86_64) arch=x86_64 ;;
    aarch64 | arm64) arch=aarch64 ;;
    *) echo "Unsupported architecture: $(uname -m)" >&2; exit 1 ;;
esac
case "${DISTRIBUTION}" in
    full) name=racket ;;
    minimal) name=racket-minimal ;;
    *) echo "Unknown distribution '${DISTRIBUTION}': use full or minimal" >&2; exit 1 ;;
esac
case "${GUI}" in
    true) gui_packages=(libgtk-3-0t64 xauth xvfb) ;;
    false) gui_packages=() ;;
    *) echo "Unknown gui '${GUI}': use true or false" >&2; exit 1 ;;
esac

# racket/draw, which 2htdp/image, plot and the teaching languages build on, loads cairo and pango at runtime.
# racket/gui (Slideshow, 2htdp/universe, DrRacket) loads GTK 3, which needs a display: xvfb-run gives it one
apt-get update
DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends \
    ca-certificates \
    curl \
    fonts-dejavu-core \
    libcairo2 \
    libfontconfig1 \
    libjpeg62-turbo \
    libpango-1.0-0 \
    libpangocairo-1.0-0 \
    libpng16-16t64 \
    "${gui_packages[@]}"

# latest: the current release, from the file Racket's own update check reads, e.g. ((recent "9.3") (stable "9.3"))
if [[ "${RACKET_VERSION}" == latest ]]; then
    RACKET_VERSION="$(curl -fsSL https://download.racket-lang.org/version.txt | sed -nE 's/.*\(stable "([0-9.]+)"\).*/\1/p')"
    if [[ -z "${RACKET_VERSION}" ]]; then
        echo "Couldn't read the current Racket version from https://download.racket-lang.org/version.txt" >&2
        exit 1
    fi
fi

# Installer names include the Debian release they were built on (e.g. -linux-buster-cs.sh), so look the name up.
# Not the natipkg build, which brings its own copies of cairo, pango and the like instead of Debian's
base_url="https://download.racket-lang.org/installers/${RACKET_VERSION}"
if ! table="$(curl -fsSL "${base_url}/table.json")"; then
    echo "No Racket ${RACKET_VERSION} at ${base_url}" >&2
    exit 1
fi
# No match is reported below, not by pipefail
installer="$(grep -oE "\"${name}-${RACKET_VERSION}-${arch}-linux-[a-z0-9]+-cs\.sh\"" <<< "${table}" \
    | grep -v -- '-natipkg-' | head -n 1 | tr -d '"' || true)"
if [[ -z "${installer}" ]]; then
    echo "No ${DISTRIBUTION} Racket ${RACKET_VERSION} installer for ${arch} Linux at ${base_url}" >&2
    exit 1
fi

tmp="$(mktemp -d)"
curl -fsSL "${base_url}/${installer}" -o "${tmp}/${installer}"
sh "${tmp}/${installer}" --in-place --dest "${RACKET_DIR}"
rm -rf "${tmp}"
export PATH="${RACKET_DIR}/bin:${PATH}"

# Language server, formatter, linter and RackUnit, then the packages option, installed for all users.
# Users install their own packages into user scope (the raco default), so the installation
# itself stays root-owned.
# review loads Typed Racket modules without depending on Typed Racket, which the minimal distribution lacks
raco pkg install --installation --auto --batch --no-docs --skip-installed racket-langserver fmt review rackunit-lib typed-racket-lib
read -ra packages <<< "${PACKAGES//,/ }"
if ((${#packages[@]} > 0)); then
    raco pkg install --installation --auto --batch --no-docs "${packages[@]}"
fi

# Login shells (bash -l, su -, ssh) get a fixed PATH from /etc/profile: add to it again, as in
# devcontainer-feature.json
cat > /etc/profile.d/racket.sh << 'EOF'
case ":${PATH}:" in
    *:/opt/racket/bin:*) ;;
    *) export PATH="/opt/racket/bin:${PATH}" ;;
esac
EOF

# raco's download cache lives in the installing user's home
rm -rf "${HOME:-/root}/.local/share/racket"
apt-get clean
rm -rf /var/lib/apt/lists/*
