#!/usr/bin/env bash
# Runs as root at image build time. Options arrive as upper-cased env vars,
# and _REMOTE_USER is the user the container will run as.
set -euo pipefail

TOOLCHAIN="${TOOLCHAIN:-1.101.0}"

# rustup itself, the installer and toolchain manager
RUSTUP_VERSION=1.29.4
RUSTUP_SHA256_X86_64=dd881cd289f588cae10e098b675fe77e2dc66cba7246a2ef2381f33a0f363c13
RUSTUP_SHA256_AARCH64=62688ed6e38d7331725d3d7d6029811188350be85d74f07f6edf22929a8a9125

# Must match containerEnv in devcontainer-feature.json
export RUSTUP_HOME=/usr/local/rustup
export CARGO_HOME=/usr/local/cargo
export PATH="${CARGO_HOME}/bin:${PATH}"

case "$(uname -m)" in
    x86_64) TARGET=x86_64-unknown-linux-gnu rustup_sha256="${RUSTUP_SHA256_X86_64}" ;;
    aarch64 | arm64) TARGET=aarch64-unknown-linux-gnu rustup_sha256="${RUSTUP_SHA256_AARCH64}" ;;
    *) echo "Unsupported architecture: $(uname -m)" >&2; exit 1 ;;
esac

# A C toolchain for linking and build scripts, the libraries common crates link against, and gdb
# and lldb for rust-gdb and rust-lldb
apt-get update
DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends \
    build-essential \
    ca-certificates \
    curl \
    gdb \
    git \
    libssl-dev \
    lldb \
    pkg-config

# Editors start lldb's debug adapter as lldb-dap (Helix, nvim-dap), but Debian installs it only
# under its LLVM version, e.g. lldb-dap-19: link the one that goes with the default lldb (replacing
# the same link from another feature, such as cpp)
lldb="$(readlink /usr/bin/lldb)"
ln -sf "/usr/bin/lldb-dap-${lldb#lldb-}" /usr/local/bin/lldb-dap
test -x /usr/local/bin/lldb-dap

# The toolchain is owned by a group, so the remote user can run rustup and
# cargo install without sudo and keeps access if the container remaps its UID
getent group rustup > /dev/null || groupadd --system rustup
if [[ -n "${_REMOTE_USER:-}" && "${_REMOTE_USER}" != root ]]; then
    usermod -aG rustup "${_REMOTE_USER}"
fi

tmp="$(mktemp -d)"
curl -fsSL --retry 3 -o "${tmp}/rustup-init" \
    "https://static.rust-lang.org/rustup/archive/${RUSTUP_VERSION}/${TARGET}/rustup-init"
echo "${rustup_sha256}  ${tmp}/rustup-init" | sha256sum -c --quiet -
chmod +x "${tmp}/rustup-init"
"${tmp}/rustup-init" -y --no-modify-path --profile minimal --default-toolchain "${TOOLCHAIN}" \
    --component clippy,rustfmt,rust-analyzer,rust-src
rm -rf "${tmp}"

# Rust's pretty printers for gdb and lldb when editors start them directly (gdb -i dap, lldb-dap)
# rather than as rust-gdb and rust-lldb: gdb loads them on its own, lldb-dap by importing the script
feature_dir="$(cd "$(dirname "$0")" && pwd)"
install -D -m 0644 "${feature_dir}/gdb_rust.py" /etc/gdb/gdbinit.d/rust.py
install -D -m 0644 "${feature_dir}/lldb_rust.py" /usr/local/share/rust/lldb_rust.py

# Login shells (bash -l, su -, ssh) get a fixed PATH from /etc/profile, and su - and ssh start
# without containerEnv's variables: set them again, as in devcontainer-feature.json
cat > /etc/profile.d/rust.sh << 'EOF'
export RUSTUP_HOME="${RUSTUP_HOME:-/usr/local/rustup}"
export CARGO_HOME="${CARGO_HOME:-/usr/local/cargo}"
case ":${PATH}:" in
    *:/usr/local/cargo/bin:*) ;;
    *) export PATH="/usr/local/cargo/bin:${PATH}" ;;
esac
EOF

chgrp -R rustup "${RUSTUP_HOME}" "${CARGO_HOME}"
chmod -R g+rwX "${RUSTUP_HOME}" "${CARGO_HOME}"
find "${RUSTUP_HOME}" "${CARGO_HOME}" -type d -exec chmod g+s {} +

apt-get clean
rm -rf /var/lib/apt/lists/*
