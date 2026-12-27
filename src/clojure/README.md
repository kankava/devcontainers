# Clojure and ClojureScript (clojure)

OpenJDK, the Clojure CLI, Leiningen, Babashka, clojure-lsp and clj-kondo, plus Node.js for ClojureScript.

## Example Usage

```json
"features": {
    "ghcr.io/kankava/devcontainer-features/clojure:1": {}
}
```

## Options

| Options Id        | Description                                                                  | Type    | Default Value       |
| ----------------- | ---------------------------------------------------------------------------- | ------- | ------------------- |
| jdkVersion        | OpenJDK major version, from the distribution's packages.                     | string  | 21                  |
| clojureVersion    | Clojure CLI (clojure, clj) version.                                          | string  | 1.12.8.1691         |
| leiningen         | Install Leiningen (lein), from the distribution's packages.                  | boolean | true                |
| nodejs            | Install Node.js and npm, for ClojureScript (shadow-cljs, cljs.main -t node). | boolean | true                |
| babashkaVersion   | Babashka (bb) version.                                                       | string  | 1.13.232            |
| clojureLspVersion | clojure-lsp version.                                                         | string  | 2026.10.15-11.42.38 |
| cljKondoVersion   | clj-kondo version.                                                           | string  | 2026.12.07          |

## Customizations

### VS Code Extensions

- `betterthantomorrow.calva`

## What's installed

- OpenJDK (headless) from Debian, set as the default `java`, with `JAVA_HOME=/usr/lib/jvm/jdk`
- the Clojure CLI (`clojure`, and `clj` with rlwrap line editing), from the official installer
- [Leiningen](https://leiningen.org/) 2.10 (`lein`), from Debian
- [Babashka](https://babashka.org/) (`bb`), [clojure-lsp](https://clojure-lsp.io/) and [clj-kondo](https://github.com/clj-kondo/clj-kondo): release binaries, checked against their published SHA-256 sums
- Node.js 20 and npm from Debian, for [ClojureScript](#clojurescript)
- [deps-new](https://github.com/seancorfield/deps-new) 0.17.0, installed for the container user as the `new` tool, with its dependencies, so it works offline

Login shells that start without the container's variables (`su -`, ssh) get `JAVA_HOME` from `/etc/profile.d/clojure.sh`.

## Versions

`jdkVersion` is one of the OpenJDK versions Debian has: 21 (the default) or 25, both long-term support releases. The other version options each take a release of that tool. Leiningen and Node.js are Debian's, so they only get its fixes and security updates; the `leiningen` and `nodejs` options leave them out. For other versions than the image's, see [Choosing versions](../../README.md#choosing-versions). With JDK 25, Leiningen still brings Debian's default Java, 21, along, but `java` and `JAVA_HOME` are 25.

An image is built once per version, so a project that pins an exact image version, such as `clojure:1.0.0`, keeps the same tools. The Clojure version itself is the project's: `:deps` in `deps.edn` or `:dependencies` in `project.clj` name it, and the CLI's version only sets the default for projects that don't.

## Starting a project

```sh
clojure -Tnew app :name me/my-app    # also: lib, template, scratch
lein new app my-app                  # Leiningen
```

## Dependencies

Maven and Clojars dependencies are downloaded to `~/.m2`, and git dependencies to `~/.gitlibs`, on first use, so the first build in a new container needs network access and takes longer. To get that out of the way when the container is created, add to the project's `devcontainer.json`:

```jsonc
"postCreateCommand": "clojure -P"   // with aliases: clojure -P -M:dev:test; Leiningen: lein deps
```

## ClojureScript

The ClojureScript compiler is a Clojure library, so it comes from the project's dependencies rather than the image:

```clojure
;; deps.edn
{:aliases {:cljs {:extra-deps {org.clojure/clojurescript {:mvn/version "1.12.145"}}}}}
```

```sh
clojure -M:cljs -m cljs.main -t node -o out/main.js -c my.app
node out/main.js
```

For shadow-cljs, add it to the project's `package.json` and run it with `npx shadow-cljs`.

## Editors

clojure-lsp is on `PATH`, so any editor's language server client finds it. It uses clj-kondo internally, so editors get its diagnostics through the language server, and it formats code with cljfmt. In the terminal or CI, `clj-kondo --lint src`, `clojure-lsp diagnostics` and `clojure-lsp format --dry` exit with an error when they find something.

Editors evaluate code through an nREPL server, which is a library too. `lein repl` starts one; with the Clojure CLI, run this in the project and connect the editor (CIDER, Conjure, Calva) to the port it prints, which it also saves in `.nrepl-port`:

```sh
clojure -Sdeps '{:deps {nrepl/nrepl {:mvn/version "1.8.0"}}}' -M -m nrepl.cmdline
```

In VS Code, the feature installs Calva, set to use the clojure-lsp in the image (`calva.clojureLspPath`) instead of downloading its own.

## Not included

- libraries, such as ClojureScript, nREPL and test runners: they're project dependencies
- shadow-cljs: add it to the project's `package.json`
- a newer Node.js than Debian's: the [Node.js feature](https://github.com/devcontainers/features/tree/main/src/node) installs one, with this feature's `nodejs` option off
- a browser, for ClojureScript tests that need one

## Requirements

A Debian 13 (trixie) image, amd64 or arm64; tested on `debian:trixie` and the `base` image. Other Debian-based images may work, but aren't tested.

---

_Note: This file was auto-generated from the [devcontainer-feature.json](https://github.com/kankava/devcontainers/blob/main/src/clojure/devcontainer-feature.json). Add additional notes to a `NOTES.md`._
