# Rust's pretty printers for gdb when it's started directly, as editors start it (gdb -i dap),
# rather than through rust-gdb: what rust-gdb sets up, for the toolchain rustc picks in gdb's
# working directory (the project's rust-toolchain.toml, else rustup's default). The rust feature
# installs this as /etc/gdb/gdbinit.d/rust.py.
import os
import subprocess

import gdb


def _setup_rust():
    # Without installing a toolchain the project names but the container lacks: gdb would wait for
    # the download
    env = dict(os.environ, RUSTUP_AUTO_INSTALL="0")
    try:
        sysroot = subprocess.run(
            ["rustc", "--print=sysroot"], capture_output=True, check=True, env=env, text=True
        ).stdout.strip()
        version = subprocess.run(["rustc", "-vV"], capture_output=True, check=True, env=env, text=True).stdout
    except (OSError, subprocess.CalledProcessError):
        return
    etc = f"{sysroot}/lib/rustlib/etc"
    gdb.execute(f"directory {etc}")
    gdb.execute(f"add-auto-load-safe-path {etc}")
    # The standard library's sources, from rust-src, for stepping into it
    for line in version.splitlines():
        if line.startswith("commit-hash: "):
            gdb.execute(f"set substitute-path /rustc/{line.split()[1]} {sysroot}/lib/rustlib/src/rust")


_setup_rust()
del _setup_rust
