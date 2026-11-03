#!/usr/bin/env bash
# Runs as root at image build time. Uses the distribution's default GCC and LLVM versions.
set -euo pipefail

# - compilers: GCC (build-essential) and Clang, with lld as a faster linker
# - editor tooling: clangd (language server), clang-format, clang-tidy
# - build: make, cmake, ninja, pkg-config, ccache, bear (compile_commands.json for Make projects)
# - debugging: gdb, lldb, valgrind, and Clang's sanitizer runtimes (libclang-rt-dev)
# - man pages for the C library and system calls
apt-get update
DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends \
    bear \
    build-essential \
    ccache \
    clang \
    clang-format \
    clang-tidy \
    clangd \
    cmake \
    gdb \
    libclang-rt-dev \
    lld \
    lldb \
    man-db \
    manpages-dev \
    ninja-build \
    pkg-config \
    valgrind

apt-get clean
rm -rf /var/lib/apt/lists/*
