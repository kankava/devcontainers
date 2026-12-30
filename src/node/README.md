# Node.js (node)

Node.js with npm, pnpm and TypeScript, whose compiler is also the language server for JavaScript and TypeScript.

## Example Usage

```json
"features": {
    "ghcr.io/kankava/devcontainer-features/node:1": {}
}
```

## Options

| Options Id  | Description                                                             | Type   | Default Value |
| ----------- | ----------------------------------------------------------------------- | ------ | ------------- |
| nodeVersion | Node.js version, a full one or a major one (24) for its latest release. | string | 26.15.1       |

## What's installed

- [Node.js](https://nodejs.org/) from its official builds, in `/opt/node`, with npm and npx
- [pnpm](https://pnpm.io/), a faster package manager that suits projects with several packages
- [TypeScript](https://www.typescriptlang.org/) 7: `tsc`, which is also the language server for JavaScript and TypeScript

Everything else belongs to a project, in its `package.json`: libraries, its own version of TypeScript, and tools such as ESLint, Prettier and Vitest.

## Versions

`nodeVersion` takes a full version, such as `26.15.1` (the default), or a major one, such as `24`, for its latest release. Even versions get long-term support: 26 until April 2029, 24 until April 2028.

pnpm (12.31.0) and TypeScript (7.1.2) are pinned, and get newer in new versions of the feature. A project can pin its own: pnpm switches to the version in `packageManager` in `package.json` by itself, and a TypeScript added to the project is the one that npm scripts and `npx tsc` use.

## Projects

```sh
mkdir my-app && cd my-app
npm init -y && npm pkg set type=module
npm install --save-dev typescript @types/node
npx tsc --init --types node # tsconfig.json, with Node.js's own types
npx tsc --noEmit            # check the types
node main.ts                # run TypeScript directly
node --test                 # run the tests
```

Or with pnpm: `pnpm init`, `pnpm add -D typescript @types/node` and `pnpm exec tsc`, with the same settings.

- Node.js runs TypeScript by leaving out the types, without checking them: that's what `tsc` is for. Syntax that needs compiling, such as `enum`, doesn't work this way.
- Tools without installing them: `npx <tool>` or `pnpm dlx <tool>`. `npm install -g` is refused for the normal user: add the tool to the project instead.
- Set `"postCreateCommand": "npm ci"` (or `pnpm install`) in `devcontainer.json`, so a new container has the packages ready.
- To open a development server in the host's browser, forward its port (`"forwardPorts": [5173]`, in editors that support it) or publish it (`"appPort": [5173]`), and let the server listen on all addresses, e.g. `vite --host`.

`node_modules` is in the project folder, so the host sees it too. Packages with compiled parts are for the container's system: on a Mac, or with another Node.js version on the host, install them again before using the project there.

Most packages with compiled parts come prebuilt. For one that has to be compiled, install a compiler: `sudo apt-get update && sudo apt-get install build-essential python3`.

## Editors

Any editor's language server client can start `tsc --lsp --stdio`. It also works in projects on TypeScript 6. The older `typescript-language-server` doesn't work with TypeScript 7.

Neovim 0.11 or newer:

```lua
vim.lsp.config("typescript", {
  cmd = { "tsc", "--lsp", "--stdio" },
  filetypes = { "javascript", "javascriptreact", "typescript", "typescriptreact" },
  root_markers = { "tsconfig.json", "package.json", ".git" },
})
vim.lsp.enable("typescript")
```

Helix, in `languages.toml`, and the same for `javascript`, `jsx` and `tsx`:

```toml
[language-server.typescript]
command = "tsc"
args = ["--lsp", "--stdio"]

[[language]]
name = "typescript"
language-servers = ["typescript"]
```

VS Code has its own support for JavaScript and TypeScript, so the feature installs no extensions.

For debugging, `node --inspect-brk main.ts` waits for a debugger, such as Chrome's (`chrome://inspect`) or the editor's.

## Not included

- Yarn, Bun and Deno
- nvm and other version managers: use the `nodeVersion` option
- ESLint, Prettier and test tools: they're for each project to add
- browsers, for tests with Playwright or Puppeteer
- a compiler (see [Projects](#projects))

## Requirements

A Debian 13 (trixie) image, amd64 or arm64; tested on `debian:trixie` and the `base` image. Other Debian-based images may work, but aren't tested.

---

_Note: This file was auto-generated from the [devcontainer-feature.json](https://github.com/kankava/devcontainers/blob/main/src/node/devcontainer-feature.json). Add additional notes to a `NOTES.md`._
