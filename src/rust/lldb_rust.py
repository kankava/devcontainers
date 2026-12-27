# Rust's formatters for lldb when it's started directly, as editors start lldb-dap, rather than
# through rust-lldb: `command script import /usr/local/share/rust/lldb_rust.py`, e.g. in a debug
# configuration's initCommands, loads them as rust-lldb does, from the toolchain rustc picks in
# lldb's working directory (the project's rust-toolchain.toml, else rustup's default). The rust
# feature installs this file.
import os
import subprocess


def __lldb_init_module(debugger, internal_dict):
    # Without installing a toolchain the project names but the container lacks: lldb would wait
    # for the download
    env = dict(os.environ, RUSTUP_AUTO_INSTALL="0")
    try:
        sysroot = subprocess.run(
            ["rustc", "--print=sysroot"], capture_output=True, check=True, env=env, text=True
        ).stdout.strip()
    except (OSError, subprocess.CalledProcessError) as error:
        print(f"Rust formatters not loaded: rustc --print=sysroot failed: {error}")
        return
    etc = f"{sysroot}/lib/rustlib/etc"
    debugger.HandleCommand(f'command script import "{etc}/lldb_lookup.py"')
    # Older toolchains, such as 1.88, also have lldb_commands, which their rust-lldb sources too
    if os.path.exists(f"{etc}/lldb_commands"):
        debugger.HandleCommand(f'command source -s 1 "{etc}/lldb_commands"')
