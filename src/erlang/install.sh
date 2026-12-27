#!/usr/bin/env bash
# Runs as root at image build time. Options arrive as upper-cased env vars.
set -euo pipefail

OTP_VERSION="${OTPVERSION:-29.2.1}"
OTP_DIR=/opt/erlang

REBAR3_VERSION=3.28.1
REBAR3_SHA256=e4946e0906c5116dc2fabf80ea4831adab69137b43c8aa1aed719d2e91093122

ERLFMT_VERSION=1.9.0
ERLFMT_COMMIT=838e7211c9eada298a66f9e750f38f5ec0cdae67

EDB_VERSION=1.0.0
EDB_SHA256=0aaad6dcd8b3401df24d7a8f792741366f70c9aa8c01f936e5b42e9a53c4813e

# ELP has a build for each OTP release: <OTP it was built with> <SHA-256 for x86_64> <for aarch64>
ELP_VERSION=2026-12-14
otp_release="${OTP_VERSION%%.*}"
case "${otp_release}" in
    27) elp=(27.3 aa6c2116e7d12960ea41f6166f2a5fbcaab328914ab01c52be3f1826030d01aa fd6e6aa58421e0eb45a595826de18b45e156ccc6b3cd6645e7c1d683c4385365) ;;
    28) elp=(28.5 5203facac3680d1e6c7e65bb82b20e0d088e75140ce9d911a10fd8c2b8cd9428 865c9532a2d8705c3cbcfa00cabf7351b73ea202a25e3aedb9a05bf68e53dcd3) ;;
    29) elp=(29.1 d8e6d550afcc07b67ad284029412c1f42c36e2187de84457467a9cb74ea345b1 1521450ebb45011a28fb39596387eb64a8afb37af74eb04293ee4c4c079c03b3) ;;
    *) echo "Unsupported otpVersion '${OTP_VERSION}': use a release of OTP 27, 28 or 29, e.g. 29.2.1" >&2; exit 1 ;;
esac

case "$(uname -m)" in
    x86_64) otp_arch=amd64 elp_arch=x86_64 elp_sha256="${elp[1]}" ;;
    aarch64 | arm64) otp_arch=arm64 elp_arch=aarch64 elp_sha256="${elp[2]}" ;;
    *) echo "Unsupported architecture: $(uname -m)" >&2; exit 1 ;;
esac

# The libraries Erlang's shell, crypto and JIT load, and a C toolchain for dependencies with
# native code (NIFs); git is used by rebar3's git dependencies
apt-get update
DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends \
    build-essential \
    ca-certificates \
    curl \
    git \
    libncurses6 \
    libssl3t64 \
    libstdc++6

tmp="$(mktemp -d)"
trap 'rm -rf "${tmp}"' EXIT

fetch() { # <file> <url> <sha256>
    curl -fsSL --retry 3 -o "${tmp}/$1" "$2"
    echo "$3  ${tmp}/$1" | sha256sum -c --quiet -
}

# Erlang/OTP, prebuilt by the Hex team (https://github.com/hexpm/bob), the builds that GitHub's
# setup-beam action uses too. There are none for Debian: Ubuntu 24.04's need an older glibc than
# trixie has, and the same OpenSSL and ncurses. builds.txt lists each build's SHA-256:
# <name> <commit> <date> <sha256>
otp_url="https://builds.hex.pm/builds/otp/${otp_arch}/ubuntu-24.04"
curl -fsSL --retry 3 -o "${tmp}/builds.txt" "${otp_url}/builds.txt"
otp_sha256="$(awk -v name="OTP-${OTP_VERSION}" '$1 == name { print $4 }' "${tmp}/builds.txt")"
if [[ -z "${otp_sha256}" ]]; then
    echo "No build of Erlang/OTP ${OTP_VERSION} at ${otp_url}/builds.txt" >&2
    exit 1
fi
fetch otp.tar.gz "${otp_url}/OTP-${OTP_VERSION}.tar.gz" "${otp_sha256}"
mkdir -p "${OTP_DIR}"
tar -xzf "${tmp}/otp.tar.gz" --no-same-owner --strip-components=1 -C "${OTP_DIR}"
(cd "${OTP_DIR}" && ./Install -minimal "${OTP_DIR}")
# Links in a folder that's on every PATH, also in login shells
ln -sf "${OTP_DIR}"/bin/* /usr/local/bin/

fetch rebar3 "https://github.com/erlang/rebar3/releases/download/${REBAR3_VERSION}/rebar3" "${REBAR3_SHA256}"
install -m 0755 "${tmp}/rebar3" /usr/local/bin/rebar3

fetch elp.tar.gz "https://github.com/WhatsApp/erlang-language-platform/releases/download/${ELP_VERSION}/elp-linux-${elp_arch}-unknown-linux-gnu-otp-${elp[0]}.tar.gz" "${elp_sha256}"
tar -xzf "${tmp}/elp.tar.gz" -C "${tmp}" elp
install -m 0755 "${tmp}/elp" /usr/local/bin/elp

# erlfmt publishes no binaries: build its escript, with rebar3's caches in the temporary folder
git -c advice.detachedHead=false clone -q --depth 1 --branch "v${ERLFMT_VERSION}" \
    https://github.com/WhatsApp/erlfmt.git "${tmp}/erlfmt"
if [[ "$(git -C "${tmp}/erlfmt" rev-parse HEAD)" != "${ERLFMT_COMMIT}" ]]; then
    echo "erlfmt's tag v${ERLFMT_VERSION} isn't the expected commit ${ERLFMT_COMMIT}" >&2
    exit 1
fi
(cd "${tmp}/erlfmt" && HOME="${tmp}" REBAR_CACHE_DIR="${tmp}/rebar3-cache" LANG=C.UTF-8 rebar3 as release escriptize)
install -m 0755 "${tmp}/erlfmt/_build/release/bin/erlfmt" /usr/local/bin/erlfmt

# The debugger needs OTP 28 or later. The release has an escript for each
if (( otp_release >= 28 )); then
    fetch edb.tar.gz "https://github.com/WhatsApp/edb/releases/download/${EDB_VERSION}/edb-${EDB_VERSION}.tar.gz" "${EDB_SHA256}"
    tar -xzf "${tmp}/edb.tar.gz" -C "${tmp}"
    install -m 0755 "${tmp}/edb-${EDB_VERSION}/otp-${otp_release}/edb" /usr/local/bin/edb
fi

apt-get clean
rm -rf /var/lib/apt/lists/*
