#!/usr/bin/env bash
# Run with: devcontainer features test --features erlang --base-image <image>
set -e

source dev-container-features-test-lib

# Sends the initialize request of the Language Server or Debug Adapter Protocol, and checks for a reply
initializes() { # <request> <expected in the reply> <command...>
    local msg="$1" expected="$2"
    shift 2
    { printf 'Content-Length: %d\r\n\r\n%s' "${#msg}" "${msg}"; sleep 10; } | timeout 60 "$@" 2> /dev/null | grep -q "${expected}"
}

export LANG=C.UTF-8

check "OTP version" bash -c 'erl -noshell -eval "io:put_chars(erlang:system_info(otp_release)), halt()." | grep -qx 29'
check "JIT" bash -c 'erl -noshell -eval "io:write(erlang:system_info(emu_flavor)), halt()." | grep -qx jit'
check "crypto" bash -c 'erl -noshell -eval "io:put_chars(binary:encode_hex(crypto:hash(sha256, <<\"abc\">>))), halt()." | grep -qi "^ba7816bf"'
check "https" bash -c 'erl -noshell -eval "{ok, _} = application:ensure_all_started([ssl, inets]), {ok, {{_, S, _}, _, _}} = httpc:request(\"https://hex.pm/\"), io:write(S), halt()." | grep -qx 200'
check "shell documentation" bash -c 'erl -noshell -eval "shell_default:h(lists, reverse, 1), halt()." | grep -q "Returns a list containing"'
check "Unicode output" bash -c 'erl -noshell -eval "io:format(\"~ts~n\", [[16#10D2]]), halt()." | grep -qx "გ"'
for tool in erlc escript dialyzer; do
    check "${tool}" command -v "${tool}"
done
check "rebar3" rebar3 version
check "elp" elp version
check "erlfmt" erlfmt --version
check "login shell" bash -lc 'rebar3 version'
check "login shell with a clean environment" env -i HOME="${HOME}" bash -lc 'rebar3 version'

cd "$(mktemp -d)"
rebar3 new app name=demo > /dev/null
cd demo
cat > rebar.config << 'EOF'
{erl_opts, [debug_info]}.
{deps, [{jsx, "3.1.0"}]}.
{project_plugins, [{rebar3_lint, "6.0.1"}]}.
{elvis, [{config, [#{files => ["src/**/*.erl"], ruleset => erl_files}]}]}.
{profiles, [{test, [{erl_opts, [debug_info, beam_debug_info, beam_debug_stack]}]}]}.
EOF
cat > src/demo.erl << 'EOF'
-module(demo).

-export([double/1]).

-spec double(integer()) -> integer().
double(X) -> 2 * X.
EOF
mkdir -p test
cat > test/demo_tests.erl << 'EOF'
-module(demo_tests).

-include_lib("eunit/include/eunit.hrl").

double_test() -> ?assertEqual(42, demo:double(21)).

jsx_test() -> ?assertEqual(<<"[1]">>, jsx:encode([1])).
EOF
check "rebar3 compiles, with a Hex package" rebar3 compile
check "rebar3 eunit" bash -c 'rebar3 eunit | grep -q "2 tests, 0 failures"'
check "eqWAlizer, clean module" bash -c 'out="$(elp eqwalize demo)" && ! grep "eqWAlizer:" <<< "${out}"'
check "elp lint" elp lint --module demo
check "Elvis as a plugin, clean project" rebar3 lint
printf -- '-module(bad).\n\n-export([f/0]).\n\n-spec f() -> integer().\nf() -> atom.\n' > src/bad.erl
check "eqWAlizer finds a type error" bash -c 'elp eqwalize bad 2>&1 | grep -q incompatible_types'
printf -- '-module(bad).\n\n-export([f/1]).\n\nf(X) -> if X -> 1; true -> 2 end.\n' > src/bad.erl
check "Elvis finds a style error" bash -c 'rebar3 lint 2>&1 | grep -q no_if_expression'
rm src/bad.erl
check "erlfmt formats" bash -c 'printf -- "-module(f).\nf( X )->X+1.\n" | erlfmt - | grep -qxF "f(X) -> X + 1."'
check "Dialyzer finds an error" bash -c 'mkdir dialyzer && printf -- "-module(d).\n-export([f/0]).\nf() -> atom_to_list(1).\n" > dialyzer/d.erl && ! dialyzer --build_plt --output_plt dialyzer/plt --apps erts kernel stdlib | grep -q "^Error" && dialyzer --plt dialyzer/plt --src dialyzer/d.erl | grep -q atom_to_list'
cat > nif.c << 'EOF'
#include <erl_nif.h>
static ERL_NIF_TERM seven(ErlNifEnv *env, int argc, const ERL_NIF_TERM argv[]) { return enif_make_int(env, 7); }
static ErlNifFunc funcs[] = {{"seven", 0, seven}};
ERL_NIF_INIT(nif, funcs, NULL, NULL, NULL, NULL)
EOF
printf -- '-module(nif).\n-export([seven/0]).\n-on_load(load/0).\nload() -> erlang:load_nif("./nif", 0).\nseven() -> erlang:nif_error(not_loaded).\n' > nif.erl
check "NIF in C" bash -c 'gcc -shared -fPIC -I"$(erl -noshell -eval "io:put_chars(code:root_dir()), halt().")/usr/include" -o nif.so nif.c && erlc nif.erl && erl -noshell -eval "io:write(nif:seven()), halt()." | grep -qx 7'
check "language server answers" initializes '{"jsonrpc":"2.0","id":1,"method":"initialize","params":{"processId":null,"rootUri":"file:///tmp","capabilities":{}}}' '"capabilities"' elp server
check "debug adapter answers" initializes '{"seq":1,"type":"request","command":"initialize","arguments":{"adapterID":"edb","clientID":"test"}}' '"success":true' edb dap

reportResults
