#!/usr/bin/env bash
# Runs as root at image build time. Options arrive as upper-cased env vars.
set -euo pipefail

NODE_VERSION="${NODEVERSION:-26.15.1}"

PNPM_VERSION=12.31.0
TYPESCRIPT_VERSION=7.1.2

case "$(uname -m)" in
    x86_64)
        arch=x64
        pnpm_sha256=d944b01e5fd762fef32b70e8ffcfbf52ff59d3c4d68f3c0b0122a4d24ca07c6a
        ;;
    aarch64 | arm64)
        arch=arm64
        pnpm_sha256=5bc2b54b4840527a9490445953c73c15613042f90a17a046aa80d01ea7677327
        ;;
    *) echo "Unsupported architecture: $(uname -m)" >&2; exit 1 ;;
esac

# The folder on nodejs.org: v24.24.0 for a full version, latest-v24.x for a major one
if [[ "${NODE_VERSION}" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]]; then
    release="v${NODE_VERSION}"
elif [[ "${NODE_VERSION}" =~ ^[0-9]+$ ]]; then
    release="latest-v${NODE_VERSION}.x"
else
    echo "nodeVersion needs a full version (26.15.1) or a major one (26), not '${NODE_VERSION}'" >&2
    exit 1
fi

# Node.js's builds need libatomic1 since version 26; git is for npm's and pnpm's git dependencies
apt-get update
DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends \
    ca-certificates \
    curl \
    git \
    libatomic1 \
    xz-utils

tmp="$(mktemp -d)"
trap 'rm -rf "${tmp}"' EXIT

# Node.js and npm, checked against the release's own list of checksums
url="https://nodejs.org/dist/${release}"
curl -fsSL --retry 3 -o "${tmp}/SHASUMS256.txt" "${url}/SHASUMS256.txt" ||
    { echo "Can't get Node.js ${NODE_VERSION} from ${url}: is there such a version?" >&2; exit 1; }
archive="$(sed -nE "s/^[0-9a-f]{64}  (node-v[0-9.]+-linux-${arch}\.tar\.xz)$/\1/p" "${tmp}/SHASUMS256.txt")"
[[ -n "${archive}" ]] || { echo "Node.js ${NODE_VERSION} has no build for linux-${arch}" >&2; exit 1; }
curl -fsSL --retry 3 -o "${tmp}/${archive}" "${url}/${archive}"
(cd "${tmp}" && grep -F "  ${archive}" SHASUMS256.txt | sha256sum -c --quiet -)
mkdir -p /opt/node
tar -xJf "${tmp}/${archive}" --no-same-owner --strip-components=1 -C /opt/node

# The program needs the dist folder next to it, so they stay together
curl -fsSL --retry 3 -o "${tmp}/pnpm.tar.gz" \
    "https://github.com/pnpm/pnpm/releases/download/v${PNPM_VERSION}/pnpm-linux-${arch}.tar.gz"
echo "${pnpm_sha256}  ${tmp}/pnpm.tar.gz" | sha256sum -c --quiet -
mkdir -p /opt/pnpm
tar -xzf "${tmp}/pnpm.tar.gz" --no-same-owner -C /opt/pnpm

# Links in a folder that's on every PATH, also in login shells
ln -sf /opt/node/bin/{node,npm,npx} /opt/pnpm/pnpm /usr/local/bin/

# In a folder of its own, apart from what npm install -g adds
npm install --global --prefix /opt/typescript --cache "${tmp}/npm-cache" --no-audit --no-fund --no-update-notifier \
    "typescript@${TYPESCRIPT_VERSION}"
ln -sf /opt/typescript/bin/tsc /usr/local/bin/

apt-get clean
rm -rf /var/lib/apt/lists/*
