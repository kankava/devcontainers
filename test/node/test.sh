#!/usr/bin/env bash
# Run with: devcontainer features test --features node --base-image <image>
set -e

source dev-container-features-test-lib

# Sends a server the initialize request of its protocol, and checks for a reply
initializes() { # <request> <expected in the reply> <command...>
    local msg="$1" expected="$2"
    shift 2
    { printf 'Content-Length: %d\r\n\r\n%s' "${#msg}" "${msg}"; sleep 5; } | timeout 60 "$@" 2> /dev/null | grep -q "${expected}"
}
lsp='{"jsonrpc":"2.0","id":1,"method":"initialize","params":{"processId":null,"rootUri":"file:///tmp","capabilities":{}}}'

check "node is 26" bash -c 'node --version | grep -q "^v26\."'
for tool in npm npx pnpm; do
    check "${tool}" "${tool}" --version
done
check "tsc is 7" bash -c 'tsc --version | grep -q "^Version 7\."'
check "login shell" bash -lc 'node --version && npm --version && pnpm --version && tsc --version'
check "login shell with a clean environment" env -i HOME="${HOME}" bash -lc 'node --version && pnpm --version && tsc --version'
check "https" node -e 'fetch("https://registry.npmjs.org/typescript").then(r => process.exit(r.ok ? 0 : 1))'

cd "$(mktemp -d)"
cat > package.json <<'JSON'
{ "name": "demo", "private": true, "type": "module" }
JSON
cat > tsconfig.json <<'JSON'
{ "compilerOptions": { "module": "nodenext", "strict": true, "noEmit": true, "types": ["node"] } }
JSON
cat > sum.ts <<'TS'
import assert from "node:assert/strict";
import { test } from "node:test";

const sum = (...xs: number[]): number => xs.reduce((a, b) => a + b, 0);

test("sum", () => assert.equal(sum(1, 2, 3), 6));
TS
check "npm adds packages" npm install --save-dev typescript@6.0.3 @types/node
check "the project's TypeScript comes first in npx" bash -c 'npx tsc --version | grep -q "^Version 6\.0\.3"'
check "a project type-checks" npx tsc
check "the installed tsc checks it too" tsc
check "node runs TypeScript and its tests" node --test sum.ts
echo 'export const wrong: number = "text";' > wrong.ts
check "tsc finds a type error" bash -c 'tsc | grep -q "wrong.ts.*TS2322"'
check "TypeScript's language server answers" initializes "${lsp}" '"capabilities"' tsc --lsp --stdio

cd "$(mktemp -d)"
echo '{ "name": "demo", "private": true }' > package.json
check "pnpm adds packages" pnpm add is-odd
check "node finds them" node -e 'require("assert")(require("is-odd")(3))'
echo '{ "name": "demo", "private": true, "packageManager": "pnpm@11.1.2" }' > package.json
check "pnpm switches to the project's version" bash -c '[[ "$(pnpm --version)" == 11.1.2 ]]'

reportResults
