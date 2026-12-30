# Development

How this repository is laid out, built, tested and released. The [README](README.md) is about using the images and features.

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
scripts/publish-image.sh  prepares release candidates and promotes their attested digests in CI
scripts/docs.sh        regenerates the feature READMEs
scripts/markdown.sh    formats the Markdown (Prettier, which also lines up tables) and lints it (markdownlint)
scripts/actionlint.sh  checks the GitHub Actions workflows (actionlint)
.githooks/             pre-commit hook that keeps the feature READMEs in sync and checks the Markdown and the workflows
```

## Building locally

```sh
scripts/build.sh                 # all images, base first
scripts/build.sh base-debian cpp # specific images
scripts/test.sh cpp              # test built images, with their features' tests
devcontainer features test --features cpp --base-image ghcr.io/kankava/devcontainer-images/base:latest
scripts/docs.sh                  # after changing a feature's options or NOTES.md
scripts/markdown.sh              # format and lint the Markdown; --check only reports
scripts/actionlint.sh            # check the GitHub Actions workflows
```

Local builds are for the machine's own architecture, in each of the image's variants, tagged with its version and the variant (`1.0.0-trixie`), and for the default variant also `latest` and the bare version. `VARIANT=<variant>` builds or tests one variant only.

`REGISTRY=<registry>/<namespace>` changes the image prefix for both output tags and parent images. Parent versions and variants stay pinned; build or copy those parents into that registry first. Only the staged build configuration changes, not the repository's files.

CI uses devcontainer CLI 0.93.0; the same version locally (`npm install -g @devcontainers/cli@0.93.0`) gives the same feature READMEs. Without a global install, prefix with `DEVCONTAINER="npx -y @devcontainers/cli@0.93.0"`.

Run one `devcontainer features test` at a time on a machine: when a run finishes, it removes every feature-test container on the Docker host, including those of a run still in progress.

After cloning, enable the repository's git hooks once:

```sh
git config core.hooksPath .githooks
```

The pre-commit hook regenerates the feature READMEs when a commit changes a feature's `devcontainer-feature.json` or `NOTES.md`, and stops the commit if a README needs staging. It skips itself when the devcontainer CLI isn't installed; CI checks the READMEs either way. It also checks that the Markdown files a commit changes are formatted and lint-free (`scripts/markdown.sh --check`, which needs Node.js), and checks the workflows when a commit changes one (`scripts/actionlint.sh`, which needs Docker).

## Adding a language

1. `src/<lang>/devcontainer-feature.json` and `src/<lang>/install.sh`. The script runs as root; `$_REMOTE_USER` is the user the container will run as. Install language servers and formatters, not just the compiler.
2. `src/<lang>/NOTES.md`, then `scripts/docs.sh`, which puts it in the feature's README below the options. The features' notes share a layout: What's installed, Versions, the language's own topics, Editors, Not included, Requirements.
3. `test/<lang>/test.sh`.
4. `images/<lang>/devcontainer.json` on the current version and a variant of base, or of another image it extends, like the other images, using `"./features/<lang>"`, and `images/<lang>/image.json` with `{ "version": "1.0.0" }`, if the toolchain is slow enough to be worth prebuilding, and a row in the [README](README.md#whats-available)'s table.

## Publishing

GitHub Actions does the publishing, but the scripts run anywhere, so another CI system or registry works too.

- **Features** (`.github/workflows/features.yml`): on a push or pull request, tests the features whose files it changes (not for changes to Markdown only), every feature when it changes a file they share (base, or the workflow itself), and any feature whose version isn't published yet. Then, on a push to `main`, publishes to `ghcr.io/kankava/devcontainer-features/*` each feature whose `version` in `devcontainer-feature.json` isn't published yet. CI fails when a published feature's files change without a new version. A monthly scheduled run tests every feature, without publishing, to catch breakage upstream; running the workflow by hand tests every feature and publishes whatever a failed run left unpublished.
- **Markdown** (`.github/workflows/markdown.yml`): checks that the feature READMEs are up to date (`scripts/docs.sh`) and that every Markdown file is formatted and lint-free (`scripts/markdown.sh --check`).
- **Workflows** (`.github/workflows/workflows.yml`): checks the workflows themselves with actionlint (`scripts/actionlint.sh`) when one changes.
- **Images** (`.github/workflows/images.yml`): on a push to `main`, publishes every image whose version in `image.json` isn't published yet, with the tags from [Using an image](README.md#using-an-image). Each variant builds natively on each architecture's runner (`ubuntu-26.04`, `ubuntu-26.04-arm`), where the image's tests run before it's pushed as `build-<run-id>-<variant>-<arch>`. Then [build-image.yml](.github/workflows/build-image.yml) combines the architectures into a release candidate, attests its build provenance (signed, and kept by GitHub rather than in the registry), promotes its digest to the release tags and creates a GitHub release, tagged `image_<name>_<version>` in git, with the commits since the previous version. `<name>` is the image's folder, so base's releases are `base-debian <version>`. The base images are built first, then the images on base. An image on one of those isn't supported in CI: build it on base with the features it needs. The architectures per image are set in the workflow's `prepare` job. Running the workflow by hand publishes whatever a failed run left unpublished.

Release candidates use `release-<version>-<commit>-<variant>` tags. Keep these tags to let retries reuse the original digest even if rebuilding installs newer upstream packages. No release tags move until attestation succeeds. An existing exact version must match the candidate; otherwise publishing stops. After a partial publication, rerun the failed run or run the workflow by hand: a later commit finishes the release from the original candidates, as long as the image's files haven't changed since. If they have, or the partial release is an older one without candidate tags, bump the version. Rerunning a release after a higher version is published stops without moving any tags. Run `python3 -m unittest discover -s scripts/tests -v` to check the release retry and build-script regressions without Docker or registry writes.

Features are tested on both architectures too. GitHub's ARM runners are free for public repositories; a private one needs paid larger runners.

The workflows pin what they run on, so a change upstream can't change a build unnoticed: the runners to one Ubuntu release, each action to a commit (Dependabot proposes updates weekly), and the devcontainer CLI to one version, which is updated by hand in the three workflows that install it. actionlint, Prettier and markdownlint are pinned in the scripts that run them.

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
