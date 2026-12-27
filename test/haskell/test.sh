#!/usr/bin/env bash
# Run with: devcontainer features test --features haskell --base-image <image>
set -e

source dev-container-features-test-lib

check "ghc" ghc --version
check "cabal" cabal --version
check "stack" stack --version
check "hls" haskell-language-server-wrapper --version
check "hls for this ghc" bash -c 'command -v "haskell-language-server-$(ghc --numeric-version)"'
check "hlint" hlint --version
check "ormolu" ormolu --version
check "hspec-discover" command -v hspec-discover
check "stack uses system ghc" grep -q "system-ghc: true" /etc/stack/config.yaml
check "ghcup dir writable" test -w /opt/.ghcup/bin
# With the container's environment (bash -l), and without it (su -, ssh)
check "login shell" bash -lc 'ghc --version'
check "login shell with a clean environment" env -i HOME="${HOME}" bash -lc 'ghc --version && test "${GHCUP_INSTALL_BASE_PREFIX}" = /opt'
check "compile and run" bash -c 'cd "$(mktemp -d)" && echo "main = putStrLn \"hello\"" > Main.hs && ghc -v0 Main.hs && ./Main | grep -qx hello'
check "hlint lints" bash -c 'cd "$(mktemp -d)" && echo "f = map (\\x -> x)" > T.hs && ! hlint T.hs'
check "ormolu formats" bash -c 'echo "f   =  1" | ormolu --stdin-input-file x.hs | grep -qx "f = 1"'

reportResults
