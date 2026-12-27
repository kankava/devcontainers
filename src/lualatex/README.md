# LuaLaTeX (lualatex)

TeX Live with LuaLaTeX, latexmk, biber, minted and tex-fmt, with fonts for Latin and Georgian text.

## Example Usage

```json
"features": {
    "ghcr.io/kankava/devcontainer-features/lualatex:1": {}
}
```

## Options

| Options Id     | Description                                                                                               | Type   | Default Value |
| -------------- | --------------------------------------------------------------------------------------------------------- | ------ | ------------- |
| texliveVersion | TeX Live release: latest (the current one) or a year from 2023 on, for that year's final, frozen release. | string | latest        |
| packages       | More TeX Live packages to install, separated by spaces or commas.                                         | string | -             |

## Customizations

### VS Code Extensions

- `James-Yu.latex-workshop`

## What's installed

- TeX Live from upstream (not Debian's packages) in `/opt/texlive`: the infrastructure plus the packages in [packages.txt](packages.txt), among them LuaLaTeX, latexmk, biber, upmendex, biblatex, minted, KOMA-Script, beamer with moloch, TikZ, pgfplots, tcolorbox, siunitx, and English, Swedish and Georgian hyphenation. No documentation or sources. Only the LuaTeX formats are built: pdfLaTeX and the DVI formats are turned off.
- Fonts in `/usr/local/share/fonts`, each with its license: Noto Serif and Noto Sans Georgian, FiraGO (also Light and Book), TeX Gyre Pagella and Pagella Math, JetBrains Mono and IBM Plex Mono. TeX Live adds Latin Modern, Libertinus, Fira Math, Inconsolata and Font Awesome 5, and Debian DejaVu.
- tex-fmt (formatter), texcount (word counts), poppler-utils (`pdftotext`, `pdffonts`, `pdftoppm`), make, perl, and python3 for minted.

`OSFONTDIR` points LuaLaTeX at the fonts, and luaotfload's font database is built when the feature installs, so the first document compiles without a font scan. Login shells (`bash -l`, `su -`, ssh) get it and `PATH` from `/etc/profile.d/lualatex.sh`.

## Versions

`texliveVersion` is `latest` (the current release, from a CTAN mirror when the feature installs) or a year, for that year's final release from TUG's historic archive (at Utah, or one of its mirrors when Utah fails): 2023 or later, as earlier years lack some of the packages (the tests use 2025).

An image is built once per version, so a project that pins an exact image version, such as `lualatex:1.0.0`, keeps the same TeX Live. With `latest`, every new image version, a patch release too, brings TeX Live's package updates as of its build, which can change how documents come out: pin the exact version for documents that must not change.

TeX Live releases a new year each spring. After that, tlmgr in an install of the year before refuses the current repository ("Local TeX Live (2026) is older than remote repository (2027)"). Point it at its own year's final release, e.g. `tlmgr option repository https://ftp.math.utah.edu/pub/tex/historic/systems/texlive/2026/tlnet-final`, or move to a newer image.

## More TeX Live packages

List them in the `packages` option, or try one in a running container with `tlmgr install <package>`. TeX Live belongs to a `texlive` group that the container user is in, so tlmgr works without sudo; what it installs is lost when the container is recreated. To find the package that provides a file: `tlmgr search --global --file <name>.sty`.

Run tlmgr without sudo: as root, it leaves files and folders that the container user can't change, and later tlmgr runs fail on them. On a Linux host whose user ID isn't 1000, devcontainer tools give the container user the host's ID, and tlmgr then warns `chmod(...texlive.tlpdb) failed: Operation not permitted` whenever it changes its package database. The warning is harmless: tlmgr installs all the same.

tlmgr goes through mirror.ctan.org, which picks a mirror for each run. In the day or two after a TeX Live update, the one it picks can lag behind the image, and tlmgr refuses it ("Remote database … seems to be older than the local installation"): run the command again for another mirror. Once CTAN has a newer tlmgr than the image's, tlmgr asks for that first ("tlmgr itself needs to be updated"): run `tlmgr update --self`, then the install. A mirror can also stop answering, which leaves tlmgr hanging for minutes: stop it with Ctrl+C and run it again.

## minted and shell escape

minted 3 works with TeX Live's restricted shell escape (its `latexminted` is on the list of allowed programs), so documents need no `-shell-escape`.

## A project's own fonts

Add the project's font folder to `OSFONTDIR`, e.g. in `remoteEnv` or with latexmk's `ensure_path('OSFONTDIR', ...)`. luaotfload adds the fonts to its database the first time a document asks for one it doesn't know.

## Editors

Build with `latexmk`, in a terminal or from any editor: a system-wide `/etc/latexmkrc` makes LuaLaTeX its default (`$pdf_mode = 4;`), since pdfLaTeX, latexmk's usual default, isn't installed. A project's or your own `latexmkrc` is read after it and can change that. tex-fmt formats `.tex` files (`tex-fmt file.tex`).

In VS Code, the feature installs LaTeX Workshop, with two recipes, `latexmk (lualatex)` and `latexmk (latexmkrc)` (latexmk with only the rc files' settings), and tex-fmt as its formatter. No default recipe is named, so LaTeX Workshop builds with the first one in the list. A project that defines its own `latex-workshop.latex.recipes` in `.vscode/settings.json` replaces the list, and its own first recipe is used.

## Not included

- pdfLaTeX and XeLaTeX
- TeX Live's documentation (`texdoc`)
- latexindent: tex-fmt formats instead
- a LaTeX language server, such as texlab
- spell checkers, which are for each project to choose

## Requirements

A Debian 13 (trixie) image, amd64 or arm64; tested on `debian:trixie` and the `base` image. Other Debian-based images may work, but aren't tested. The install downloads TeX Live from CTAN. A download that stalls for 30 seconds is retried, and when one still fails, the install starts over, up to three times, each time from another mirror.

---

_Note: This file was auto-generated from the [devcontainer-feature.json](https://github.com/kankava/devcontainers/blob/main/src/lualatex/devcontainer-feature.json). Add additional notes to a `NOTES.md`._
