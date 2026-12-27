# Erlang (erlang)

Erlang/OTP with rebar3, the ELP language server (with the eqWAlizer type checker), erlfmt and the edb debugger.

## Example Usage

```json
"features": {
    "ghcr.io/kankava/devcontainer-features/erlang:1": {}
}
```

## Options

| Options Id | Description                                        | Type   | Default Value |
| ---------- | -------------------------------------------------- | ------ | ------------- |
| otpVersion | Erlang/OTP version, a release of OTP 27, 28 or 29. | string | 29.2.1        |

## Customizations

### VS Code Extensions

- `erlang-language-platform.erlang-language-platform`

## What's installed

- [Erlang/OTP](https://www.erlang.org/) in `/opt/erlang`, with Dialyzer, the standard library's source and its documentation (`h(lists, reverse).` in the shell)
- [rebar3](https://rebar3.org/) 3.28.1, the build tool
- [ELP](https://whatsapp.github.io/erlang-language-platform/) 2026-12-14 (`elp`), the Erlang Language Platform: a language server and linter, with the eqWAlizer type checker
- [erlfmt](https://github.com/WhatsApp/erlfmt) 1.9.0, a formatter
- [edb](https://github.com/WhatsApp/edb) 1.0.0, a step debugger, on OTP 28 and later
- `build-essential`, for dependencies with native code (NIFs)

The commands are in `/usr/local/bin`.

## Versions

`otpVersion` is a release of OTP 29 (the default), 28 or 27. OTP gets a major release each spring, and each is supported for three years. The other tools' versions are fixed for each version of the feature; ELP comes in the build for the OTP installed.

An image is built once per version, so a project that pins an exact image version, such as `erlang:1.0.0`, keeps the same tools.

For another OTP than the image's, start from `base` and set the option, with the full version number (the [list of builds](https://builds.hex.pm/builds/otp/amd64/ubuntu-24.04/builds.txt) has them all). Not from the `erlang` image, which would keep its own OTP underneath:

```jsonc
{
  "image": "ghcr.io/kankava/devcontainer-images/base:1",
  "features": {
    "ghcr.io/kankava/devcontainer-features/erlang:1": { "otpVersion": "28.5.0.11" }
  }
}
```

OTP comes prebuilt, from the [builds of the Hex team](https://github.com/hexpm/bob), which GitHub's setup-beam action uses too. They're made on Ubuntu 24.04, as there are none for Debian, and checked against their published SHA-256 sums.

## Starting a project

```sh
rebar3 new app name=my_app      # also: lib, release, escript
cd my_app
rebar3 shell                    # compiles, and starts a shell with the project loaded
rebar3 eunit                    # tests; also: rebar3 ct
rebar3 dialyzer                 # the first run analyzes OTP itself, which takes a minute or more
```

Hex packages are cached in `~/.cache/rebar3`, which is lost when the container is recreated.

## Linting and type checking

- `elp lint` lints a project, and `elp eqwalize <module>` or `elp eqwalize-all` checks its types against the specs
- `erlfmt --check 'src/*.erl'` checks the formatting, and `erlfmt --write` fixes it
- [Elvis](https://github.com/inaka/elvis_core), a style checker, is a project's own choice of rules and version, as a rebar3 plugin, run with `rebar3 lint`:

  ```erlang
  %% rebar.config
  {project_plugins, [{rebar3_lint, "6.0.1"}]}.
  {elvis, [{config, [#{files => ["src/**/*.erl"], ruleset => erl_files}]}]}.
  ```

## Editors

ELP is on `PATH`: any editor's language server client can start `elp server`. It doesn't format code: run erlfmt in the terminal, or as an editor's external formatter (`erlfmt -` reads standard input).

edb speaks the Debug Adapter Protocol: `edb dap` starts its adapter. It needs the project compiled with debug information, best in a profile of its own:

```erlang
%% rebar.config
{profiles, [{test, [{erl_opts, [debug_info, beam_debug_info, beam_debug_stack]}]}]}.
```

In VS Code, the feature installs ELP's extension, set to use the `elp` in the image (`elpClient.serverPath`) rather than the one bundled with it, which is built for one OTP release. It debugs with a copy of edb of its own; [edb's README](https://github.com/WhatsApp/edb#getting-started) has a `launch.json` to start from.

On an image without a locale, such as plain `debian:trixie`, Erlang prints text outside Latin-1 as escapes (`\x{10D2}`): set `"containerEnv": { "LANG": "C.UTF-8" }` in the project's `devcontainer.json`. The `base` image already sets it.

## Not included

- Elixir, a language of its own
- Elvis: see [Linting and type checking](#linting-and-type-checking)
- OTP's graphical tools (`observer`, `debugger`), which the builds leave out: [observer_cli](https://github.com/zhongwencool/observer_cli) shows much of what `observer` does in a terminal, as a project dependency
- erlang_ls, the older language server: it's no longer maintained, and recommends ELP

## Requirements

A Debian 13 (trixie) image, amd64 or arm64; tested on `debian:trixie` and the `base` image. Other Debian-based images may work, but aren't tested.

---

_Note: This file was auto-generated from the [devcontainer-feature.json](https://github.com/kankava/devcontainers/blob/main/src/erlang/devcontainer-feature.json). Add additional notes to a `NOTES.md`._
