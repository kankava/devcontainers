# Haskell (haskell)

GHC, Cabal, Stack and HLS via GHCup, plus hlint, ormolu and hspec-discover.

## Example Usage

```json
"features": {
    "ghcr.io/kankava/devcontainer-features/haskell:1": {}
}
```

## Options

| Options Id           | Description                                                           | Type    | Default Value |
| -------------------- | --------------------------------------------------------------------- | ------- | ------------- |
| ghcVersion           | GHC version to install and set as default.                            | string  | 9.10.3        |
| cabalVersion         | Cabal version.                                                        | string  | 3.16.1.0      |
| stackVersion         | Stack version.                                                        | string  | 3.11.1        |
| hlsVersion           | Haskell Language Server version. Must support the chosen GHC version. | string  | 2.14.0.0      |
| hlintVersion         | hlint version.                                                        | string  | 3.10          |
| ormoluVersion        | ormolu version.                                                       | string  | 0.9.0.0       |
| installHspecDiscover | Install hspec-discover, which HLS needs to load hspec test suites.    | boolean | true          |

## Customizations

### VS Code Extensions

- `haskell.haskell`

## What's installed

- GHC (with its profiling libraries and documentation), Cabal, Stack and the Haskell Language Server (HLS) via [GHCup](https://www.haskell.org/ghcup/), in `/opt/.ghcup`
- hlint and ormolu: prebuilt binaries on amd64, built from source on arm64 (slow: about 20 minutes on GitHub's runners)
- hspec-discover in `/usr/local/bin`, so HLS can load hspec test suites

The toolchain belongs to a `ghcup` group that includes the container user, so `ghcup install ghc <version>` works without sudo. Login shells (`bash -l`, `su -`, ssh) get `PATH` and `GHCUP_INSTALL_BASE_PREFIX` from `/etc/profile.d/haskell.sh`.

## Versions

The defaults are GHCup's Recommended versions. GHC 9.10.3 goes with Stackage LTS 24; LTS 25 has moved on to GHC 9.12. Each option takes a version, and `hlsVersion` has to support `ghcVersion`. An image is built once per version, so a project that pins an exact image version, such as `haskell:1.0.0`, keeps the same toolchain. For other versions than the image's, see [Choosing versions](../../README.md#choosing-versions).

To keep the image smaller, HLS only keeps the server for the GHC installed at build time. After installing another GHC, reinstall HLS to get the servers for all GHC versions it supports: `ghcup rm hls 2.14.0.0 && ghcup install hls 2.14.0.0 --set`.

Stack is configured (`/etc/stack/config.yaml`) to use GHCup's GHC instead of downloading its own, which keeps it in step with HLS. For a Stackage snapshot that needs a different GHC, install that GHC with GHCup first.

## Tips

- Create Stack projects with `stack new my-app --snapshot lts-24`. Without `--snapshot`, Stack picks the newest LTS, 25, and the build stops with `No compiler found, expected minor version match with ghc-9.12.5`.
- Run `cabal update` once in a new container: the Hackage package index isn't part of the image.
- With hspec-discover, list every spec module in the test suite's `other-modules`. Cabal builds without it, but HLS can't load the test files.
- On an image without a locale, such as plain `debian:trixie`, Haskell programs read and write text as ASCII and fail on anything else (`invalid argument (cannot encode character …)`): set `"containerEnv": { "LANG": "C.UTF-8" }` in the project's `devcontainer.json`. The `base` image already sets it.

## Editors

HLS is on `PATH`: any editor's language server client can start `haskell-language-server-wrapper --lsp`, which picks the server for the project's GHC.

- Formatting: VS Code formats with the `ormolu` on `PATH` (the `ormoluVersion` option), the same one as in the terminal, rather than the older ormolu built into HLS (`haskell.plugin.ormolu.config.external`). Other editors need the same HLS setting in their language server config.
- hlint: HLS has no hlint plugin for GHC 9.10 (the default GHC), so the editor shows no hlint hints: run `hlint .` in the terminal.
- VS Code's Haskell extension is set to use the HLS on `PATH` (`haskell.manageHLS`), the same one other editors use. It still asks once in each new container how to manage HLS: choose "Manually via PATH". "Automatically via GHCup" makes it install a toolchain of its own in `~/.ghcup`, apart from the one this feature installs.

## Not included

- a debugger for editors: Well-Typed's haskell-debugger needs GHC 9.14.2 or newer. GHCi's own debugger (`:break`, `:step`) works in `cabal repl` and `stack ghci`.
- the Hackage package index: `cabal update` downloads it

## Requirements

A Debian 13 (trixie) image, amd64 or arm64; tested on `debian:trixie` and the `base` image. Other Debian-based images may work, but aren't tested.

---

_Note: This file was auto-generated from the [devcontainer-feature.json](https://github.com/kankava/devcontainers/blob/main/src/haskell/devcontainer-feature.json). Add additional notes to a `NOTES.md`._
