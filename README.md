# devcontainers

Prebuilt development container images and reusable [Dev Container Features](https://containers.dev/implementors/features/), one per language. Nothing here depends on a particular editor: the images are plain OCI images that also work with `docker run`, and any tool that speaks the [Dev Container spec](https://containers.dev) can use them.

## What's available

| Image `ghcr.io/kankava/devcontainer-images/…` | Built from                                  | Contents                                                                                                                                                                                        |
| --------------------------------------------- | ------------------------------------------- | ----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| [`base`](images/base-debian)                  | [Dockerfile](images/base-debian/Dockerfile) | Debian trixie, git, curl, sudo, user `dev` (UID 1000)                                                                                                                                           |
| `clojure`                                     | base + [clojure](src/clojure)               | OpenJDK, Clojure CLI, Leiningen, Babashka, clojure-lsp, clj-kondo; Node.js for ClojureScript                                                                                                    |
| `cpp`                                         | base + [cpp](src/cpp)                       | GCC, Clang, clangd, CMake, Ninja, gdb, lldb, valgrind                                                                                                                                           |
| `erlang`                                      | base + [erlang](src/erlang)                 | Erlang/OTP, rebar3, ELP (language server, linter and eqWAlizer), erlfmt, edb                                                                                                                    |
| `haskell`                                     | base + [haskell](src/haskell)               | GHC, Cabal, Stack, HLS, hlint, ormolu                                                                                                                                                           |
| `lualatex`                                    | base + [lualatex](src/lualatex)             | TeX Live with LuaLaTeX, latexmk, biber, minted, tex-fmt, fonts for Latin and Georgian                                                                                                           |
| `racket`                                      | base + [racket](src/racket)                 | Racket (full distribution, incl. HtDP teaching languages and Typed Racket), racket-langserver, raco fmt, review and cover, sicp, rackcheck, r7rs, miniKanren, debug, GTK and Xvfb for Slideshow |
| `rust`                                        | base + [rust](src/rust)                     | Rust via rustup, clippy, rustfmt, rust-analyzer, gdb, lldb                                                                                                                                      |

Every image is built for amd64 and arm64 (Apple Silicon Macs, ARM Linux). Docker pulls the right one for the machine.

Each feature is also published on its own as `ghcr.io/kankava/devcontainer-features/<name>:1`. Its README (linked above) lists its options and details. Features install for the machine they run on, amd64 or arm64.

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

Each version is built and published once. Debian's security updates come as new patch versions (`1.0.1`, `1.0.2`, …). Tags the images have moved past stay as they were: an older version's (such as `1.0` once `1.1` is out), and `trixie` and `debian13` once the images move to Debian 14. The [releases](https://github.com/kankava/devcontainers/releases) list what changed in each version.

Published versions come with a signed build provenance attestation ([GitHub's artifact attestations](https://docs.github.com/en/actions/how-tos/secure-your-work/use-artifact-attestations/use-artifact-attestations)), which ties the image to the commit and workflow run that built it. The first few came before it and have none: base, cpp and racket 1.0.0, and lualatex up to 1.0.2. To check an image:

```sh
gh attestation verify oci://ghcr.io/kankava/devcontainer-images/<image>:<version> --repo kankava/devcontainers
```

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

Features work on a plain `debian:trixie` image too. Other Debian-based images may work, but aren't tested.

## Repository layout

```text
src/<feature>/         devcontainer-feature.json, install.sh, NOTES.md, and README.md (generated)
test/<feature>/        test.sh, plus optional scenarios.json for testing options
images/<image>/        devcontainer.json (+ Dockerfile for a base image) that an image is built from, image.json with its version, and an optional test.sh
                       a base image (images/base-debian/) is published as base, in the variants listed in its image.json, and its README.md lists what's in it
scripts/build.sh       builds images (and pushes with --push)
scripts/test.sh        tests built images
scripts/bump.sh        bumps versions for a release
scripts/inputs.sh      lists the files an image is built from, for the version checks
scripts/image-info.sh  where an image is published, its variants, and the image it builds on
scripts/docs.sh        regenerates the feature READMEs
scripts/markdown.sh    formats the Markdown (Prettier, which also lines up tables) and lints it (markdownlint)
.githooks/             pre-commit hook that keeps the feature READMEs in sync and checks the Markdown
```

## Building locally

```sh
scripts/build.sh                 # all images, base first
scripts/build.sh base-debian cpp # specific images
scripts/test.sh cpp              # test built images, with their features' tests
devcontainer features test --features cpp --base-image ghcr.io/kankava/devcontainer-images/base:latest
scripts/docs.sh                  # after changing a feature's options or NOTES.md
scripts/markdown.sh              # format and lint the Markdown; --check only reports
```

Local builds are for the machine's own architecture, in each of the image's variants, tagged with its version and the variant (`1.0.0-trixie`), and for the default variant also `latest` and the bare version. `VARIANT=<variant>` builds or tests one variant only.

CI uses devcontainer CLI 0.93.0; the same version locally (`npm install -g @devcontainers/cli@0.93.0`) gives the same feature READMEs. Without a global install, prefix with `DEVCONTAINER="npx -y @devcontainers/cli@0.93.0"`.

Run one `devcontainer features test` at a time on a machine: when a run finishes, it removes every feature-test container on the Docker host, including those of a run still in progress.

After cloning, enable the repository's git hooks once:

```sh
git config core.hooksPath .githooks
```

The pre-commit hook regenerates the feature READMEs when a commit changes a feature's `devcontainer-feature.json` or `NOTES.md`, and stops the commit if a README needs staging. It skips itself when the devcontainer CLI isn't installed; CI checks the READMEs either way. It also checks that the Markdown files a commit changes are formatted and lint-free (`scripts/markdown.sh --check`, which needs Node.js).

## Adding a language

1. `src/<lang>/devcontainer-feature.json` and `src/<lang>/install.sh`. The script runs as root; `$_REMOTE_USER` is the user the container will run as. Install language servers and formatters, not just the compiler.
2. `src/<lang>/NOTES.md` with anything beyond the options, then `scripts/docs.sh`.
3. `test/<lang>/test.sh`.
4. `images/<lang>/devcontainer.json` on the current version and a variant of base, or of another image it extends, like the other images, using `"./features/<lang>"`, and `images/<lang>/image.json` with `{ "version": "1.0.0" }`, if the toolchain is slow enough to be worth prebuilding, and a row in the table above.

## Publishing

GitHub Actions does the publishing, but the scripts run anywhere, so another CI system or registry works too.

- **Features** (`.github/workflows/features.yml`): on a push or pull request, tests the features whose files it changes (not for changes to Markdown only), every feature when it changes a file they share (base, or the workflow itself), and any feature whose version isn't published yet. Then, on a push to `main`, publishes to `ghcr.io/kankava/devcontainer-features/*` each feature whose `version` in `devcontainer-feature.json` isn't published yet. CI fails when a published feature's files change without a new version. A monthly scheduled run tests every feature, without publishing, to catch breakage upstream; running the workflow by hand tests every feature and publishes whatever a failed run left unpublished.
- **Markdown** (`.github/workflows/markdown.yml`): checks that the feature READMEs are up to date (`scripts/docs.sh`) and that every Markdown file is formatted and lint-free (`scripts/markdown.sh --check`).
- **Images** (`.github/workflows/images.yml`): on a push to `main`, publishes every image whose version in `image.json` isn't published yet, with the tags from [Using an image](#using-an-image). Each variant builds natively on each architecture's runner (`ubuntu-26.04`, `ubuntu-26.04-arm`), where the image's tests run before it's pushed as `build-<variant>-<arch>`. Then [build-image.yml](.github/workflows/build-image.yml) combines the architectures into the published tags, attests their build provenance (signed, and kept by GitHub rather than in the registry) and creates a GitHub release, tagged `image_<name>_<version>` in git, with the commits since the previous version. `<name>` is the image's folder, so base's releases are `base-debian <version>`. Images built on other images come after them: the base images first, then the images on base, then the images on those. The architectures per image are set in the workflow's `prepare` job. Running the workflow by hand publishes whatever a failed run left unpublished.

Features are tested on both architectures too. GitHub's ARM runners are free for public repositories; a private one needs paid larger runners.

The workflows pin what they run on, so a change upstream can't change a build unnoticed: the runners to one Ubuntu release, each action to a commit (Dependabot proposes updates weekly), and the devcontainer CLI to one version, which is updated by hand in the three workflows that install it.

Packages published from a public repository like this one are public too, so pulling them needs no login.

## Releasing

A release is a commit that bumps versions: CI then publishes every image with a new version. Nothing is released on its own, so Debian's security updates need a release every few weeks.

`scripts/bump.sh` bumps a version together with everything built from it. Run `git fetch` first, so it sees the latest releases.

```sh
scripts/bump.sh image base-debian patch   # Debian's security updates: every image gets a new patch version
scripts/bump.sh image base-debian minor   # a change to base, which every image builds on
scripts/bump.sh image <name> patch        # a change to one image's devcontainer.json, and the images built on it
scripts/bump.sh feature <name> minor      # a change to a feature: the feature, every image that includes it, and the images built on those
```

| Level | When                                                  | Examples                                                           |
| ----- | ----------------------------------------------------- | ------------------------------------------------------------------ |
| patch | nothing added or removed: fixes and updates           | Debian's security updates, a fix in an install script              |
| minor | something added, and projects keep working            | a new package or variant of base, a new feature option             |
| major | something removed or changed, so projects might break | moving to a new Debian release, removing a tool, renaming the user |

Each version moves one level up from its last published one, and only once however often the script runs. The other images build on an exact version and variant of base (`base:1.0.0-trixie` in their `devcontainer.json`), or of another image they extend, so bumping an image moves the images built on it to its new version and bumps them too, down the chain. Features have versions of their own, in `devcontainer-feature.json`, since they're also published on their own.

CI refuses to publish when an image's files (its folder, its features, and those of the image it builds on) changed since its published version without a bump, when an image builds on an older version of its parent than the current one, or when a version goes down.

## License

MIT, see [LICENSE](LICENSE). The software installed in the images and by the features keeps its own licenses.
