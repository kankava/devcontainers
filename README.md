# devcontainers

Prebuilt development container images and reusable [Dev Container Features](https://containers.dev/implementors/features/), one per language. Nothing here depends on a particular editor: the images are plain OCI images that also work with `docker run`, and any tool that speaks the [Dev Container spec](https://containers.dev) can use them.

## What's available

| Image `ghcr.io/kankava/devcontainer-images/…` | Built from                                  | Contents                                                                                                                                                                                        |
| --------------------------------------------- | ------------------------------------------- | ----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| [`base`](images/base-debian)                  | [Dockerfile](images/base-debian/Dockerfile) | Debian trixie, git, curl, sudo, user `dev` (UID 1000)                                                                                                                                           |
| `clojure`                                     | base + [clojure](src/clojure)               | OpenJDK, Clojure CLI, Leiningen, Babashka, clojure-lsp, clj-kondo; Node.js for ClojureScript                                                                                                    |
| `cpp`                                         | base + [cpp](src/cpp)                       | GCC, Clang, clangd, CMake, Ninja, gdb, lldb, valgrind, TBB, OpenMP                                                                                                                              |
| `erlang`                                      | base + [erlang](src/erlang)                 | Erlang/OTP, rebar3, ELP (language server, linter and eqWAlizer), erlfmt, edb                                                                                                                    |
| `haskell`                                     | base + [haskell](src/haskell)               | GHC, Cabal, Stack, HLS, hlint, ormolu                                                                                                                                                           |
| `lualatex`                                    | base + [lualatex](src/lualatex)             | TeX Live with LuaLaTeX, latexmk, biber, minted, tex-fmt, fonts for Latin and Georgian                                                                                                           |
| `python`                                      | base + [python](src/python)                 | Python, uv, Ruff (linter and formatter), ty (type checker and language server)                                                                                                                  |
| `racket`                                      | base + [racket](src/racket)                 | Racket (full distribution, incl. HtDP teaching languages and Typed Racket), racket-langserver, raco fmt, review and cover, sicp, rackcheck, r7rs, miniKanren, debug, GTK and Xvfb for Slideshow |
| `rust`                                        | base + [rust](src/rust)                     | Rust via rustup, clippy, rustfmt, rust-analyzer, gdb, lldb                                                                                                                                      |

Every image is built for amd64 and arm64 (Apple Silicon Macs, ARM Linux). Docker pulls the right one for the machine.

Each feature is also published on its own as `ghcr.io/kankava/devcontainer-features/<name>:1`. Its README (linked above) lists its options and details. Features install for the machine they run on, amd64 or arm64.

Some features have no image, because only some projects need them or because they install in seconds:

| Feature `ghcr.io/kankava/devcontainer-features/…` | Contents                                                             |
| ------------------------------------------------- | -------------------------------------------------------------------- |
| [`node`](src/node)                                | Node.js with npm, pnpm and TypeScript, including its language server |

## Using an image

In a project, create `.devcontainer/devcontainer.json`:

```jsonc
{ "image": "ghcr.io/kankava/devcontainer-images/cpp:1" }
```

Then open it with any of these:

- **Terminal editors (Neovim, Helix, Emacs)** with the [devcontainer CLI](https://github.com/devcontainers/cli) (`npm install -g @devcontainers/cli`):

  ```sh
  devcontainer up --workspace-folder . [--dotfiles-repository https://github.com/<you>/dotfiles]
  devcontainer exec --workspace-folder . bash
  ```

  The images have vim, for quick edits and git's commit messages, but not your own editor: install it from your dotfiles' install script so your config comes with it.

- **Zed**: open the folder and accept the "Open in Dev Container" prompt.
- **VS Code**: "Dev Containers: Reopen in Container". Each language's extensions are installed automatically.
- **JetBrains IDEs**: "Remote Development → Dev Containers".
- **Plain Docker or Podman**, no devcontainer tooling needed:

  ```sh
  docker run --rm -it -v "$PWD":/workspaces/app -w /workspaces/app ghcr.io/kankava/devcontainer-images/cpp bash
  ```

  Container settings from the image's metadata, such as the debugger permissions for `cpp` and `rust`, aren't applied this way. Each feature's README lists the `docker run` flags it needs.

Language servers and formatters live in the image, not in editor extensions, so every editor gets the same tooling.

To pick up a newer image, `docker pull` it and recreate the container (`devcontainer up --workspace-folder . --remove-existing-container`).

Tags decide which updates a project gets:

| Tag                     | Gets                                                                         |
| ----------------------- | ---------------------------------------------------------------------------- |
| `latest`, `debian`      | every release                                                                |
| `1`, `1-trixie`         | new tools, fixes and security updates, but no breaking changes               |
| `1.0`, `1.0-trixie`     | fixes and security updates only                                              |
| `1.0.0`, `1.0.0-trixie` | one build, which never changes                                               |
| `trixie`, `debian13`    | every release on Debian 13 (moving to Debian 14 will be a new major version) |

Each exact version keeps the same image, including when a failed release is retried. Debian's security updates come as new patch versions (`1.0.1`, `1.0.2`, …). Tags the images have moved past stay as they were: an older version's (such as `1.0` once `1.1` is out), and `trixie` and `debian13` once the images move to Debian 14. The [releases](https://github.com/kankava/devcontainers/releases) list what changed in each version.

Published versions come with a signed build provenance attestation ([GitHub's artifact attestations](https://docs.github.com/en/actions/how-tos/secure-your-work/use-artifact-attestations/use-artifact-attestations)), which ties the image to the commit and workflow run that built it. The first few came before it and have none: base, cpp and racket 1.0.0, and lualatex up to 1.0.2. To check an image:

```sh
gh attestation verify oci://ghcr.io/kankava/devcontainer-images/<image>:<version> --repo kankava/devcontainers
```

## Using a feature

A feature adds a tool or language to an image. Every language image above is `base` with the feature of the same name already installed: `python:1` has the `python` feature, for example. Use a feature yourself for what has no image, such as [`node`](src/node), to add a language to another image, or to choose a version:

```jsonc
{
  "image": "ghcr.io/kankava/devcontainer-images/base:1",
  "features": {
    "ghcr.io/kankava/devcontainer-features/node:1": {}
  }
}
```

Open the project as above. The feature installs when the container is first created, so that takes longer than with an image alone. Plain `docker run` can't install features: it needs one of the devcontainer tools.

`:1` gets every update up to the next major version, and `:1.0.0` stays on one version. A feature's options go between its braces, see [Choosing versions](#choosing-versions). To combine several, see [Mixing languages](#mixing-languages).

Features work on a plain `debian:trixie` image too. Other Debian-based images may work, but aren't tested.

## Variants

`base` is built in variants, each on a different tag of Debian's image and named at the end of its tags. There's one so far, `trixie`, built on `debian:trixie`, with the tags above: as the default variant, it also gets `latest` and the bare version (`1`, `1.0`, `1.0.0`).

The other images are built on one variant of base, which they pick in their `devcontainer.json` (`base:1.0.0-trixie`) and name in their tags (`cpp:1.0.0-trixie`). They're all on the default variant, which the features are tested on. A new variant is another tag of Debian's image, added to `variants` in `images/base-debian/image.json` in a minor release of base. A `trixie-slim` variant, for example, would be published as `trixie-slim`, `debian13-slim`, `debian-slim` and `1-trixie-slim` to `1.0.0-trixie-slim`, but not as `latest` or the bare version.

## Mixing languages

A container runs a single image, so languages are combined with features instead. There are two ways to do it.

**Start from the heaviest image** and add the rest. Its toolchain is already installed, so only the added features install when the container is created:

```jsonc
{
  "image": "ghcr.io/kankava/devcontainer-images/haskell:1",
  "features": {
    "ghcr.io/kankava/devcontainer-features/rust:1": {}
  }
}
```

**Start from `base`** and enable a feature for each language the project needs. Every project then has the same starting point and its config lists exactly what it uses. The cost is that all the features install when the container is first created, and again whenever its image is rebuilt, and each project keeps its own copy of the toolchains:

```jsonc
{
  "image": "ghcr.io/kankava/devcontainer-images/base:1",
  "features": {
    "ghcr.io/kankava/devcontainer-features/cpp:1": {},
    "ghcr.io/kankava/devcontainer-features/rust:1": {}
  }
}
```

To update toolchains installed by features, `docker pull` the base image and rebuild the project's image with `devcontainer up --workspace-folder . --remove-existing-container --build-no-cache`.

## Choosing versions

Each image has one version of its toolchain, the default of its feature. For another, start from `base` and set the feature's options, which its README lists:

```jsonc
{
  "image": "ghcr.io/kankava/devcontainer-images/base:1",
  "features": {
    "ghcr.io/kankava/devcontainer-features/haskell:1": { "ghcVersion": "9.8.4" }
  }
}
```

Don't add a feature to the image that already includes it: it would install a second toolchain on top of the first.

Some tools also switch versions inside a container, without the option: rustup reads the project's `rust-toolchain.toml`, and GHCup installs other GHCs.

## Showing windows

A container has no display, so a program that opens a window fails there. On a Linux desktop, a project can use the host's, through its X server (Xwayland on a Wayland desktop). In the project's `devcontainer.json`:

```jsonc
// The cookie that lets programs connect. Some desktops give it a new file name at every login: copy it to a fixed place at every start
"initializeCommand": "cp \"$XAUTHORITY\" .devcontainer/.xauthority",
// The X server's socket
"mounts": ["type=bind,source=/tmp/.X11-unix,target=/tmp/.X11-unix"],
"containerEnv": {
  "DISPLAY": "${localEnv:DISPLAY}",
  "XAUTHORITY": "${containerWorkspaceFolder}/.devcontainer/.xauthority"
}
```

Add `.devcontainer/.xauthority` to `.gitignore`. Rebuild the container if `DISPLAY` has changed since it was created.

These settings aren't part of the images, as they depend on the host: where `XAUTHORITY` isn't set, such as over ssh or in CI, the container doesn't start with them. They also give everything in the container access to the desktop's other X11 windows, including what's typed in them, so use them only for code you trust.

Tested on KDE Plasma with Wayland, with Python's tkinter and Racket's GUI library. For tests, or on a machine without a display, `xvfb-run -a <command>` (Debian's `xvfb` and `xauth` packages) gives a program a virtual one.

## Development

[DEVELOPMENT.md](DEVELOPMENT.md) has the repository's layout, and how to build and test locally, add a language, and publish releases.

## License

MIT, see [LICENSE](LICENSE). The software installed in the images and by the features keeps its own licenses.
