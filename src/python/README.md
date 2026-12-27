# Python (python)

Python with uv (packages, projects and Python versions), Ruff (linter and formatter) and ty (type checker and language server).

## Example Usage

```json
"features": {
    "ghcr.io/kankava/devcontainer-features/python:1": {}
}
```

## Options

| Options Id    | Description                                                                            | Type   | Default Value |
| ------------- | -------------------------------------------------------------------------------------- | ------ | ------------- |
| pythonVersion | Python version, a full one or a minor one (3.13) for its latest release that uv knows. | string | 3.14.11       |

## Customizations

### VS Code Extensions

- `charliermarsh.ruff`
- `astral-sh.ty`
- `ms-python.debugpy`

## What's installed

- Python, from [uv's builds](https://docs.astral.sh/uv/concepts/python-versions/#cpython-distributions), in `/opt/python`, as `python`, `python3` and e.g. `python3.14`. tkinter is included.
- [uv](https://docs.astral.sh/uv/): packages, virtual environments, projects, lockfiles and Python versions, in place of pip, venv, pipx, Poetry and pyenv
- [Ruff](https://docs.astral.sh/ruff/): linter and formatter, in place of Flake8, isort and Black
- [ty](https://docs.astral.sh/ty/): type checker and language server, in place of mypy and Pyright

Everything else belongs to a project, in its `pyproject.toml`: libraries, and tools such as pytest.

## Versions

`pythonVersion` takes a full version, such as `3.14.11` (the default), or a minor one, such as `3.13`, for its latest release that uv knows. The default is 3.14 rather than 3.15 while some widely used libraries, such as TensorFlow and h5py, have no builds for 3.15. For another version than the image's, see [Choosing versions](../../README.md#choosing-versions), or let uv install one next to it: a project that asks for another version in `.python-version` or `requires-python` gets it on the first `uv run` or `uv sync`.

uv (0.14.0), Ruff (0.17.8) and ty (1.5.0) are pinned, and get newer in new versions of the feature. An image is built once per version, so a project that pins an exact image version, such as `python:1.0.0`, keeps the same tools. To pin Ruff and ty per project, so that everyone and CI use the same ones, add them to it (`uv add --dev ruff ty`) and run them with `uv run`.

## Projects

```sh
uv init my-app && cd my-app
uv add requests            # a library: into pyproject.toml, uv.lock and .venv
uv add --dev pytest        # a development tool
uv run my-app              # run in the project's environment, no activating needed
uv run pytest
ruff check --fix && ruff format
ty check
```

- An existing project: `uv sync` creates `.venv` from `uv.lock`. With a `requirements.txt` instead: `uv venv && uv pip install -r requirements.txt`.
- Tools without installing them: `uvx <tool>`, or with the project's libraries at hand, `uv run --with ipython ipython`.
- Set `"postCreateCommand": "uv sync"` in `devcontainer.json`, so a new container has the environment ready.

`pip install` outside a virtual environment is refused (`externally-managed-environment`): use `uv add`, or `uv pip install` in a `.venv`.

`.venv` is in the project folder, so the host sees it too, but its Python is the container's. To use uv on the host as well, give the container an environment of its own, for uv and for ty: `"containerEnv": { "UV_PROJECT_ENVIRONMENT": "/home/dev/.venv", "VIRTUAL_ENV": "/home/dev/.venv" }`.

uv's downloads are in `~/.cache/uv`, which is lost when the container is recreated. uv is set to copy packages from it into `.venv` (`/etc/uv/uv.toml`), since links don't work between the container's file system and the project's.

Most libraries come prebuilt. For one that has to be compiled, install a compiler: `sudo apt-get update && sudo apt-get install build-essential`.

## Windows: tkinter, turtle and matplotlib

A container has no display. Without one, matplotlib still saves plots to files, and `xvfb-run -a` (`sudo apt-get install xvfb xauth`) runs GUI code in tests. To see windows on a Linux desktop, the project's `devcontainer.json` passes in the host's X11 socket and cookie, which on a Wayland desktop are Xwayland's:

```jsonc
// Some desktops give the cookie a new file name at every login: copy it to a fixed place at every start
"initializeCommand": "cp \"$XAUTHORITY\" .devcontainer/.xauthority",
"mounts": ["type=bind,source=/tmp/.X11-unix,target=/tmp/.X11-unix"],
"containerEnv": {
  "DISPLAY": "${localEnv:DISPLAY}",
  "XAUTHORITY": "${containerWorkspaceFolder}/.devcontainer/.xauthority"
}
```

Add `.devcontainer/.xauthority` to `.gitignore`: it gives access to your display. Tested on KDE Plasma with Wayland.

## Editors

Any editor's language server client can start `ty server` (types, completion, navigation) and `ruff server` (lint and formatting). Both find the project's `.venv` on their own.

For debugging, [debugpy](https://github.com/microsoft/debugpy) speaks the Debug Adapter Protocol. Without adding it to the project: `uv run --with debugpy python -m debugpy --listen 5678 --wait-for-client main.py`, then attach.

In VS Code, the feature installs the Ruff and ty extensions, with Ruff as the formatter, and Microsoft's Python Debugger, as there's no other debugger extension. That one brings Microsoft's Python extension, which finds `.venv` and runs tests, and Pylance, which is turned off (`python.languageServer`) in favour of ty.

## Not included

- libraries, pytest and Jupyter: they're for each project to add
- pip on its own: use `uv pip`, which takes the same commands
- Conda: PyPI has the scientific libraries prebuilt too
- a compiler (see [Projects](#projects))

## Requirements

A Debian 13 (trixie) image, amd64 or arm64; tested on `debian:trixie` and the `base` image. Other Debian-based images may work, but aren't tested.

---

_Note: This file was auto-generated from the [devcontainer-feature.json](https://github.com/kankava/devcontainers/blob/main/src/python/devcontainer-feature.json). Add additional notes to a `NOTES.md`._
