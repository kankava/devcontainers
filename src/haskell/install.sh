#!/usr/bin/env bash
# Runs as root at image build time. Options arrive as upper-cased env vars,
# and _REMOTE_USER is the user the container will run as.
set -euo pipefail

# Programs built with GHC read and write text in the locale's encoding, which is ASCII on an
# image without a locale (debian:trixie): building hlint and ormolu from source (arm64) then
# fails on GHC's UTF-8 Parser.y. Debian's libc always has C.UTF-8
export LANG=C.UTF-8

GHC_VERSION="${GHCVERSION:-9.10.3}"
CABAL_VERSION="${CABALVERSION:-3.16.1.0}"
STACK_VERSION="${STACKVERSION:-3.11.1}"
HLS_VERSION="${HLSVERSION:-2.14.0.0}"
HLINT_VERSION="${HLINTVERSION:-3.10}"
ORMOLU_VERSION="${ORMOLUVERSION:-0.9.0.0}"
INSTALL_HSPEC_DISCOVER="${INSTALLHSPECDISCOVER:-true}"

# Must match containerEnv in devcontainer-feature.json
export GHCUP_INSTALL_BASE_PREFIX=/opt
GHCUP_DIR="${GHCUP_INSTALL_BASE_PREFIX}/.ghcup"
export PATH="${GHCUP_DIR}/bin:${PATH}"

case "$(uname -m)" in
    x86_64) ARCH=x86_64 ;;
    aarch64 | arm64) ARCH=aarch64 ;;
    *) echo "Unsupported architecture: $(uname -m)" >&2; exit 1 ;;
esac

# System libraries GHC and common Hackage packages link against
apt-get update
DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends \
    build-essential \
    ca-certificates \
    curl \
    git \
    libffi-dev \
    libgmp-dev \
    libncurses-dev \
    pkg-config \
    unzip \
    xz-utils \
    zlib1g-dev

# The toolchain is owned by a group, so the remote user can `ghcup install`
# other versions without sudo and keeps access if the container remaps its UID
getent group ghcup > /dev/null || groupadd --system ghcup
if [[ -n "${_REMOTE_USER:-}" && "${_REMOTE_USER}" != root ]]; then
    usermod -aG ghcup "${_REMOTE_USER}"
fi

mkdir -p "${GHCUP_DIR}/bin"
curl -fsSL "https://downloads.haskell.org/~ghcup/${ARCH}-linux-ghcup" -o "${GHCUP_DIR}/bin/ghcup"
chmod +x "${GHCUP_DIR}/bin/ghcup"

ghcup install ghc "${GHC_VERSION}" --set
ghcup install cabal "${CABAL_VERSION}" --set
ghcup install stack "${STACK_VERSION}" --set
ghcup install hls "${HLS_VERSION}" --set

# Stack uses GHCup's GHC instead of downloading its own, avoiding ABI mismatches with HLS
mkdir -p /etc/stack
cat > /etc/stack/config.yaml << 'EOF'
system-ghc: true
install-ghc: false
EOF

# hlint and ormolu publish prebuilt binaries for x86_64 only; elsewhere build them from source (slow)
cabal_tools=()
if [[ "${ARCH}" == x86_64 ]]; then
    tmp="$(mktemp -d)"
    curl -fsSL "https://github.com/ndmitchell/hlint/releases/download/v${HLINT_VERSION}/hlint-${HLINT_VERSION}-x86_64-linux.tar.gz" \
        | tar xz -C "${tmp}"
    install -m 0755 "${tmp}/hlint-${HLINT_VERSION}/hlint" /usr/local/bin/hlint
    curl -fsSL "https://github.com/tweag/ormolu/releases/download/${ORMOLU_VERSION}/ormolu-x86_64-linux.zip" -o "${tmp}/ormolu.zip"
    unzip -q "${tmp}/ormolu.zip" -d "${tmp}"
    install -m 0755 "${tmp}/ormolu" /usr/local/bin/ormolu
    rm -rf "${tmp}"
else
    cabal_tools+=("hlint-${HLINT_VERSION}" "ormolu-${ORMOLU_VERSION}")
fi
if [[ "${INSTALL_HSPEC_DISCOVER}" == true ]]; then
    cabal_tools+=(hspec-discover)
fi

if (( ${#cabal_tools[@]} > 0 )); then
    # Throwaway cabal dir: only the built executables end up in the image
    CABAL_DIR="$(mktemp -d)"
    export CABAL_DIR
    cabal update
    # One install per tool: hlint and ormolu can need different ghc-lib-parser versions, which
    # one build plan can't hold (hlint 3.10 needs 9.12, ormolu 0.9 needs 9.14)
    for tool in "${cabal_tools[@]}"; do
        cabal install --installdir=/usr/local/bin --install-method=copy "${tool}"
    done
    rm -rf "${CABAL_DIR}"
fi

# --hls-no-ghc drops HLS builds for GHC versions that aren't installed (~1.3 GB)
ghcup gc --cache --tmpdirs --hls-no-ghc
chgrp -R ghcup "${GHCUP_DIR}"
chmod -R g+rwX "${GHCUP_DIR}"
find "${GHCUP_DIR}" -type d -exec chmod g+s {} +

# Login shells (bash -l, su -, ssh) get a fixed PATH from /etc/profile, and su - and ssh start
# without containerEnv's variables: set them again, as in devcontainer-feature.json
cat > /etc/profile.d/haskell.sh << 'EOF'
export GHCUP_INSTALL_BASE_PREFIX="${GHCUP_INSTALL_BASE_PREFIX:-/opt}"
case ":${PATH}:" in
    *:/opt/.ghcup/bin:*) ;;
    *) export PATH="/opt/.ghcup/bin:${PATH}" ;;
esac
EOF

apt-get clean
rm -rf /var/lib/apt/lists/*
