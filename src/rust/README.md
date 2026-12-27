# Rust (rust)

Rust via rustup, with cargo, clippy, rustfmt, rust-analyzer, gdb and lldb.

## Example Usage

```json
"features": {
    "ghcr.io/kankava/devcontainer-features/rust:1": {}
}
```

## Options

| Options Id | Description                                                                                                                                                                          | Type   | Default Value |
| ---------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------ | ------ | ------------- |
| toolchain  | Default toolchain: a Rust version, or a channel (stable, beta, nightly) for its latest release when the feature installs. Projects can still pin their own with rust-toolchain.toml. | string | 1.101.0       |

## Customizations

### VS Code Extensions

- `rust-lang.rust-analyzer`
- `vadimcn.vscode-lldb`
- `tamasfe.even-better-toml`

## What's installed

- Rust via rustup (minimal profile) with clippy, rustfmt, rust-analyzer and rust-src (the standard library's source, for rust-analyzer and the debuggers)
- `build-essential`, `pkg-config` and `libssl-dev`, which crates with build scripts and native dependencies commonly need
- gdb 16 and lldb 19 from Debian, with Rust's pretty printers: `rust-gdb` and `rust-lldb` in a terminal, and set up for editors too (see [Editors](#editors))

`RUSTUP_HOME` is `/usr/local/rustup` and `CARGO_HOME` is `/usr/local/cargo`, as in the official Rust Docker image. Both belong to a `rustup` group that includes the container user, so `rustup toolchain install`, `rustup target add` and `cargo install` work without sudo. Login shells (`bash -l`, `su -`, ssh) get both variables and `PATH` from `/etc/profile.d/rust.sh`.

## Versions

`toolchain` sets the default toolchain: a Rust version, such as `1.101.0` (the default), or a channel (`stable`, `beta`, `nightly`), for its latest release when the feature installs. An image is built once per version, so a project that pins an exact image version, such as `rust:1.0.0`, keeps the same Rust. A newer Rust comes in a new minor version. `rustup update` moves only channels, such as `stable`, and leaves a version as it is: for a newer Rust than the image's, use a newer image, or name it in `rust-toolchain.toml` (below). rustup itself is pinned too (1.29.4), and moves with Rust.

A project can pin its own toolchain in `rust-toolchain.toml`, which rustup installs on the first `cargo` command. List the components the project uses there: rustup installs a toolchain with the minimal profile, so without them it has no rust-analyzer, clippy or rustfmt.

```toml
[toolchain]
channel = "1.100.1"
components = ["clippy", "rustfmt", "rust-analyzer", "rust-src"]
```

## Targets, tools and libraries

`rustup target add wasm32-unknown-unknown` adds a target's standard library, `rustup component add llvm-tools` a component, and `cargo install <crate>` a tool. C libraries that crates link against, other than OpenSSL, come from Debian, e.g. `sudo apt-get update && sudo apt-get install libsqlite3-dev`; pkg-config finds them. Many `-sys` crates can also build their C library themselves, often with a `bundled` feature.

What's added in a running container is lost when the container is recreated, so add what a project needs when the container is built:

- targets and components in `rust-toolchain.toml` (`targets = ["wasm32-unknown-unknown"]`), which rustup installs on the first `cargo` command. Without a `channel`, the file adds them to the image's toolchain.
- tools and libraries in `postCreateCommand`, e.g. `"postCreateCommand": "sudo apt-get update && sudo apt-get install -y libsqlite3-dev && cargo install cargo-nextest --locked"`, or in the project's own Dockerfile, `FROM` this image

## Debugging inside a container

The feature adds two container settings:

- `seccomp=unconfined`: lldb can't launch programs under Docker's default seccomp profile, and gdb can't turn off address randomization.
- `SYS_PTRACE`: needed to attach a debugger to an already running process (`gdb -p`). When the host restricts ptrace (`/proc/sys/kernel/yama/ptrace_scope` is 1, a common default), attaching also needs `sudo`.

Devcontainer tools apply these from the image metadata. With plain `docker run`, pass `--security-opt seccomp=unconfined --cap-add SYS_PTRACE` yourself.

## Editors

rust-analyzer, rustfmt and clippy are on `PATH`, as rustup's proxies, which run the project's toolchain, so any editor's language server client finds them.

Editors debug through the Debug Adapter Protocol: gdb has an adapter built in (`gdb -i dap`), and lldb's is `lldb-dap`, the name editors expect (Debian names it after its LLVM version, `lldb-dap-19`, and the feature adds the plain name). Started this way rather than as `rust-gdb` or `rust-lldb`, a debugger shows a `Vec` or a `String` as its raw fields until Rust's pretty printers are loaded:

- gdb loads them on its own, from a system-wide init script the feature adds (`/etc/gdb/gdbinit.d/rust.py`).
- lldb-dap loads them with `command script import /usr/local/share/rust/lldb_rust.py` in the debug configuration's `initCommands`.

Both take the printers from the toolchain `rustc` picks in the debugger's working directory: the project's, when the editor starts the debugger there.

In VS Code, the feature installs the rust-analyzer and CodeLLDB extensions, and Even Better TOML for `Cargo.toml` and `rust-toolchain.toml`, as VS Code has no TOML support of its own. The rust-analyzer extension is set to run the rust-analyzer on `PATH` (`rust-analyzer.server.path`), the same as in the terminal and other editors, rather than the newer one bundled with it; a project with its own toolchain lists `rust-analyzer` in its components (see [Versions](#versions)). `target/` is left out of VS Code's file watching. CodeLLDB brings its own lldb, with its own Rust support.

## Not included

- cargo tools such as cargo-nextest, cargo-watch or cargo-deny: `cargo install` builds them from source, which takes minutes each, so they're left to each project (see [Targets, tools and libraries](#targets-tools-and-libraries)) or your dotfiles
- Rust's offline documentation (`rustup doc`), 900 MB: `rustup component add rust-docs`
- C libraries other than OpenSSL's, which Debian has (see [Targets, tools and libraries](#targets-tools-and-libraries))
- linkers and C toolchains for other targets: `rustup target add` brings only the target's standard library

## Requirements

A Debian 13 (trixie) image, amd64 or arm64; tested on `debian:trixie` and the `base` image. Other Debian-based images may work, but aren't tested.

---

_Note: This file was auto-generated from the [devcontainer-feature.json](https://github.com/kankava/devcontainers/blob/main/src/rust/devcontainer-feature.json). Add additional notes to a `NOTES.md`._
