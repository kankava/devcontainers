#!/usr/bin/env bash
# Run with: devcontainer features test --features python --base-image <image>
set -e

source dev-container-features-test-lib

# Sends a server the initialize request of its protocol, and checks for a reply
initializes() { # <request> <expected in the reply> <command...>
    local msg="$1" expected="$2"
    shift 2
    { printf 'Content-Length: %d\r\n\r\n%s' "${#msg}" "${msg}"; sleep 5; } | timeout 60 "$@" 2> /dev/null | grep -q "${expected}"
}
lsp='{"jsonrpc":"2.0","id":1,"method":"initialize","params":{"processId":null,"rootUri":"file:///tmp","capabilities":{}}}'

check "python is 3.14" bash -c 'python --version | grep -q "^Python 3\.14\."'
check "python3 is the same" bash -c '[[ "$(python3 --version)" == "$(python --version)" ]]'
check "standard library" python -c 'import ssl, sqlite3, lzma, bz2, ctypes, curses, readline, tkinter'
check "https" python -c 'import urllib.request as u; assert u.urlopen("https://pypi.org/simple/uv/").status == 200'
check "a font for tkinter" bash -c 'fc-list | grep -q DejaVu'
for tool in uv uvx ruff ty; do
    check "${tool}" "${tool}" --version
done
check "login shell" bash -lc 'python --version && uv --version'
check "login shell with a clean environment" env -i HOME="${HOME}" bash -lc 'python --version && uv --version'
check "pip is refused outside an environment" bash -c '! python -m pip install six 2> /dev/null'

cd "$(mktemp -d)"
check "uv creates a project" uv init --package demo
cd demo
check "uv adds packages" bash -c 'uv add numpy && uv add --dev pytest'
check "the project uses the installed Python" bash -c 'readlink -f .venv/bin/python | grep -q ^/opt/python/'
check "uv copies packages without a warning" bash -c 'rm -rf .venv && ! uv sync 2>&1 | grep -i warning'
mkdir tests
printf 'import numpy as np\n\n\ndef test_sum():\n    assert np.arange(4).sum() == 6\n' > tests/test_sum.py
check "pytest" uv run pytest -q
check "ruff and ty pass on good code" bash -c 'ruff check && ruff format --check && ty check'
printf 'import os\n\n\ndef f(x: int) -> str:\n    return x\n' > src/demo/bad.py
check "ruff finds an unused import" bash -c 'ruff check 2>&1 | grep -q F401'
check "ty finds a type error" bash -c 'ty check 2>&1 | grep -q "bad.py:5"'
check "ty's language server answers" initializes "${lsp}" '"capabilities"' ty server
check "ruff's language server answers" initializes "${lsp}" '"capabilities"' ruff server
check "debug adapter answers" initializes '{"seq":1,"type":"request","command":"initialize","arguments":{"adapterID":"debugpy","clientID":"test"}}' '"success": *true' uv run --with debugpy python -m debugpy.adapter
check "uv installs another Python" bash -c 'uv run --no-project --python 3.13 python --version | grep -q "^Python 3\.13\."'

reportResults
