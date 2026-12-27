# Racket (racket)

Racket from the official installer, with racket-langserver, raco fmt, raco review and RackUnit, plus sicp, cover, rackcheck, r7rs, miniKanren and debug by default.

## Example Usage

```json
"features": {
    "ghcr.io/kankava/devcontainer-features/racket:1": {}
}
```

## Options

| Options Id   | Description                                                                                                                                         | Type    | Default Value                                                 |
| ------------ | --------------------------------------------------------------------------------------------------------------------------------------------------- | ------- | ------------------------------------------------------------- |
| version      | Racket version, e.g. 9.4, or latest for the current release.                                                                                        | string  | 9.4                                                           |
| distribution | full: the main distribution (teaching languages, Typed Racket, plot, math, …). minimal: the core only; add packages with raco pkg install.          | string  | full                                                          |
| packages     | Packages from the Racket catalog to install for all users, separated by spaces or commas. Replaces the default list; empty installs none.           | string  | sicp cover-lib rackcheck-lib r7rs-lib faster-minikanren debug |
| gui          | Install GTK 3 and Xvfb, so racket/gui, Slideshow and 2htdp/universe run under xvfb-run (e.g. xvfb-run -a slideshow --pdf -o slides.pdf slides.rkt). | boolean | false                                                         |

## Customizations

### VS Code Extensions

- `evzen-wybitul.magic-racket`

## What's installed

- Racket from the official installers, in `/opt/racket`. The `full` distribution (the default) includes Typed Racket, the [other languages](#languages) below, Scribble, Slideshow, the web server, plot, math and the rest of the main distribution; `minimal` is the core only.
- [racket-langserver](https://github.com/jeapostrophe/racket-langserver), [fmt](https://github.com/sorawee/fmt) (`raco fmt`) and [review](https://github.com/Bogdanp/racket-review) (`raco review`, a linter) and RackUnit (`raco test`), installed for all users. On `minimal`, also Typed Racket's core (`typed-racket-lib`), which review needs.
- the packages in the `packages` option, also for all users. By default:
  - [sicp](https://docs.racket-lang.org/sicp-manual/): `#lang sicp` and the picture language (`sicp-pict`), for working through SICP
  - [cover](https://docs.racket-lang.org/cover/) (`raco cover`): test coverage, as an HTML report in `coverage/`
  - [rackcheck](https://docs.racket-lang.org/rackcheck/): property-based testing with rackunit
  - [r7rs](https://pkgs.racket-lang.org/package/r7rs): `#lang r7rs`, R7RS small
  - [faster-minikanren](https://github.com/michaelballantyne/faster-miniKanren): miniKanren, with disequality and `absento` (`(require minikanren)`)
  - [debug](https://docs.racket-lang.org/debug/): `#lang debug racket` and `#R` to print an expression's value as it's evaluated, and `debug-repl` for a REPL at a chosen point
- with the `gui` option (on in the racket image): GTK 3 and Xvfb, for [GUI programs and Slideshow](#gui-programs-and-slideshow)
- cairo, pango and fonts, which `racket/draw` loads at runtime, so 2htdp/image, plot and the SICP picture language work without a display (e.g. `save-image` to PNG)

The installation is root-owned. `raco pkg install` installs your own packages into user scope (`~/.local/share/racket`), its default, so no sudo is needed. Login shells (`bash -l`, `su -`, ssh) get `PATH` from `/etc/profile.d/racket.sh`.

## Versions

`version` is a release number, such as `9.4` (the default), or `latest`, for the current release when the feature installs. An image is built once per version, so a project that pins an exact image version, such as `racket:1.0.0`, keeps the same Racket. For another version than the image's, see [Choosing versions](../../README.md#choosing-versions).

## Adding packages

List what a project needs in its `info.rkt`, the usual Racket way, and install it from the project folder:

```racket
#lang info
(define collection "myproject")
(define deps '("base" "threading-lib" "qi-lib"))
```

```sh
raco pkg install --auto --batch
```

This links the folder as a package and installs its missing dependencies in user scope. Packages already installed for all users, such as `sicp`, count as installed, so listing them keeps the project working outside this container at no cost here. Run it in `postCreateCommand` so each new container gets them:

```json
"postCreateCommand": "raco pkg install --auto --batch"
```

For packages without an `info.rkt`, name them, with `--skip-installed`: naming a package that's already installed for all users is an error otherwise.

```json
"postCreateCommand": "raco pkg install --auto --batch --skip-installed threading-lib qi-lib"
```

User-scope packages live in the container, so a rebuild loses them, and `postCreateCommand` installs them again.

To install packages for all users when the container is built, use the feature on `base` (not on top of this image, where it would run the whole install again) and set `packages`. It replaces the default list, so keep the defaults you want:

```json
"features": {
  "ghcr.io/kankava/devcontainer-features/racket:1": {
    "packages": "sicp cover-lib rackcheck-lib r7rs-lib faster-minikanren debug threading-lib"
  }
}
```

Prefer the `-lib` packages (`threading-lib`, `qi-lib`, `rackcheck-lib`): the packages without the suffix also install their documentation, which pulls in the whole documentation tree on the `minimal` distribution. With `minimal`, set `packages` too: `sicp` pulls in the drawing and documentation packages.

## Languages

Besides Racket and Typed Racket (`#lang typed/racket`, and `typed/racket/shallow`), the `full` distribution has languages for other paradigms and dialects; the default packages add a few:

- Scheme: R5RS (`#lang r5rs`, or `plt-r5rs file.scm`) and R6RS (`#lang r6rs`, or `plt-r6rs file.sps`); R7RS (`#lang r7rs`) and SICP's language (`#lang sicp`) from the default packages
- logic programming: Racklog, Prolog in Racket (`(require racklog)`), and Datalog (`#lang datalog`); miniKanren (`(require minikanren)`) from the default packages
- lazy evaluation: Lazy Racket (`#lang lazy`)
- functional reactive programming: FrTime (`#lang frtime`), which loads `racket/gui`: see [GUI programs](#gui-programs-and-slideshow)
- programming languages courses: PLAI (`#lang plai`, with `test` for checks), and its garbage collector languages (`#lang plai/gc2/collector`, `#lang plai/gc2/mutator`)
- teaching: the HtDP languages (`#lang htdp/bsl` to `htdp/asl`) and DeinProgramm's (`#lang deinprogramm/sdp/beginner`, …)

## Teaching languages

Run HtDP programs (`#lang htdp/bsl`, `isl`, …) with `raco test file.rkt` to see `check-expect` results: failures are printed with expected and actual values. `racket file.rkt` runs the program without reporting tests. In both cases the exit code stays 0 when a `check-expect` fails, so look at the output, not the exit code, when checking work automatically.

## GUI programs and Slideshow

`racket/gui`, Slideshow, 2htdp/universe (`big-bang`), FrTime and DrRacket load GTK, which the `gui` option installs (on in the racket image, off by default for the feature). They also need a display, which the container doesn't have: `xvfb-run -a` runs a command with a virtual one, which is enough to export slides or to run GUI code in tests.

```sh
xvfb-run -a slideshow --pdf -o slides.pdf slides.rkt
```

To see the windows, such as slides, `big-bang` programs and DrRacket (`drracket`), pass the host's display in: see [Showing windows](../../README.md#showing-windows). Or run them on the host.

## Scribble

`scribble` renders HTML (the default), Markdown (`--markdown`) and text (`--text`), and writes LaTeX source with `--latex`. PDF output (`--pdf`, `--xelatex`, `--lualatex`) runs a TeX engine, which isn't included.

## Web server

`serve/servlet` listens on 127.0.0.1 unless told otherwise. That's enough when the editor forwards the port (VS Code does), but a port published with `appPort` or `docker run -p` needs `#:listen-ip #f`.

## Editors

Any editor's language server client can start racket-langserver with `racket -l racket-langserver`. `raco fmt` formats files and `raco review` lints them, in the terminal or from an editor's commands.

In VS Code, the Magic Racket extension starts the language server.

## Not included

- a TeX engine, for Scribble's PDF output (see [Scribble](#scribble))
- a display: GUI programs run under `xvfb-run`, or on the host's display (see [GUI programs](#gui-programs-and-slideshow))
- a debugger for editors: the `debug` package's `#R` and `debug-repl` help instead, and DrRacket has one of its own

## Requirements

A Debian 13 (trixie) image, amd64 or arm64; tested on `debian:trixie` and the `base` image. Other Debian-based images may work, but aren't tested.

---

_Note: This file was auto-generated from the [devcontainer-feature.json](https://github.com/kankava/devcontainers/blob/main/src/racket/devcontainer-feature.json). Add additional notes to a `NOTES.md`._
