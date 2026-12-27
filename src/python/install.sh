#!/usr/bin/env bash
# Runs as root at image build time. Options arrive as upper-cased env vars.
set -euo pipefail

PYTHON_VERSION="${PYTHONVERSION:-3.14.11}"

UV_VERSION=0.14.0
RUFF_VERSION=0.17.8
TY_VERSION=1.5.0

case "$(uname -m)" in
    x86_64)
        target=x86_64-unknown-linux-gnu
        uv_sha256=5ef099434875a9c9178db4c6d058b829f9b0619aaf9258ee38dec848acc216b9
        ruff_sha256=eb8f0373b712c82e328f85665d1db98ca3442c7e3a7bf6ba64bc9cbaaf94d5d5
        ty_sha256=de0fbbcdecc1de7c6afc6f27719e342786113836ee1dc493c998b5a311e95e2e
        ;;
    aarch64 | arm64)
        target=aarch64-unknown-linux-gnu
        uv_sha256=8c02faed8eca1fba99194a9ee56c4795ff78d894bb28559cc2898257d7a88fef
        ruff_sha256=331d7d3e4a1c2f2faf54336f796c5b77f31befd57fab370b9eeec02b29c46e19
        ty_sha256=c36bc9968dcc9dd8788bd220eef0b3d988e9e160cb4326ef43fb2796466eddd2
        ;;
    *) echo "Unsupported architecture: $(uname -m)" >&2; exit 1 ;;
esac

# git is for uv's git dependencies; tkinter can't open a window without a font
apt-get update
DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends \
    ca-certificates \
    curl \
    fontconfig \
    fonts-dejavu-core \
    git

tmp="$(mktemp -d)"
trap 'rm -rf "${tmp}"' EXIT

install_tool() { # <GitHub project> <version> <sha256> <program>...
    local name="$1" version="$2" sha256="$3"
    shift 3
    curl -fsSL --retry 3 -o "${tmp}/${name}.tar.gz" \
        "https://github.com/astral-sh/${name}/releases/download/${version}/${name}-${target}.tar.gz"
    echo "${sha256}  ${tmp}/${name}.tar.gz" | sha256sum -c --quiet -
    tar -xzf "${tmp}/${name}.tar.gz" --no-same-owner -C "${tmp}"
    for program in "$@"; do
        install -m 0755 "${tmp}/${name}-${target}/${program}" "/usr/local/bin/${program}"
    done
}

install_tool uv "${UV_VERSION}" "${uv_sha256}" uv uvx
install_tool ruff "${RUFF_VERSION}" "${ruff_sha256}" ruff
install_tool ty "${TY_VERSION}" "${ty_sha256}" ty

# Python from uv's builds (python-build-standalone), which uv checks against its own checksums.
# Outside uv's per-user folder, with links in a folder that's on every PATH, also in login shells,
# uv finds it as it would a system Python, and no user needs any settings.
UV_PYTHON_INSTALL_DIR=/opt/python UV_PYTHON_BIN_DIR=/usr/local/bin UV_CACHE_DIR="${tmp}/uv-cache" \
    uv python install --preview-features python-install-default --default --compile-bytecode "${PYTHON_VERSION}"

# uv links packages from its cache in the home folder into a project's .venv, which can't work
# here: the project is mounted from the host, on another file system. Copy without trying first.
mkdir -p /etc/uv
if [[ ! -e /etc/uv/uv.toml ]]; then
    echo 'link-mode = "copy"' > /etc/uv/uv.toml
fi

apt-get clean
rm -rf /var/lib/apt/lists/*
