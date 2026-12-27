#!/usr/bin/env bash
# Scenario from scenarios.json: OTP 27, with ELP's build for it, and without edb, which needs OTP 28.
set -e

source dev-container-features-test-lib

check "OTP is 27" bash -c 'erl -noshell -eval "io:put_chars(erlang:system_info(otp_release)), halt()." | grep -qx 27'
check "rebar3" rebar3 version
check "erlfmt" erlfmt --version
check "no edb" bash -c '! command -v edb'
cd "$(mktemp -d)"
rebar3 new lib name=demo > /dev/null
cd demo
printf -- '-module(bad).\n\n-export([f/0]).\n\n-spec f() -> integer().\nf() -> atom.\n' > src/bad.erl
check "eqWAlizer finds a type error" bash -c 'elp eqwalize bad 2>&1 | grep -q incompatible_types'

reportResults
