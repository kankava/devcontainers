#!/usr/bin/env bash
# Runs as root at image build time. Uses the distribution's default GCC and LLVM versions.
set -euo pipefail

# - compilers: GCC (build-essential) and Clang, with lld as a faster linker
# - editor tooling: clangd (language server), clang-format, clang-tidy
# - build: make, cmake, ninja, pkg-config, ccache, bear (compile_commands.json for Make projects)
# - debugging: gdb, lldb, valgrind, and Clang's sanitizer runtimes (libclang-rt-dev)
# - parallel programming: TBB, which GCC's parallel algorithms run on, and OpenMP for Clang (GCC
#   has its own)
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
    libomp-dev \
    libtbb-dev \
    lld \
    lldb \
    man-db \
    manpages-dev \
    ninja-build \
    pkg-config \
    valgrind

# Editors start lldb's debug adapter as lldb-dap (Helix, nvim-dap), but Debian installs it only
# under its LLVM version, e.g. lldb-dap-19: link the one that goes with the default lldb (replacing
# the same link from another feature, such as rust)
lldb="$(readlink /usr/bin/lldb)"
ln -sf "/usr/bin/lldb-dap-${lldb#lldb-}" /usr/local/bin/lldb-dap
test -x /usr/local/bin/lldb-dap

apt-get clean
rm -rf /var/lib/apt/lists/*
