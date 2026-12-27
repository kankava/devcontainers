#!/usr/bin/env bash
# Run with: devcontainer features test --features clojure --base-image <image>
set -e

source dev-container-features-test-lib

# Sends an LSP initialize request and checks for a reply
lsp_initializes() {
    local msg='{"jsonrpc":"2.0","id":1,"method":"initialize","params":{"processId":1,"rootUri":"file:///tmp","rootPath":"/tmp","capabilities":{"textDocument":{},"workspace":{}}}}'
    { printf 'Content-Length: %d\r\n\r\n%s' "${#msg}" "${msg}"; sleep 10; } | timeout 60 "$@" 2> /dev/null | grep -q '"capabilities"'
}
export -f lsp_initializes

# Starts an nREPL server as the notes describe, and evaluates code on it with nREPL's client
nrepl_answers() {
    clojure -Sdeps '{:deps {nrepl/nrepl {:mvn/version "1.8.0"}}}' -M -m nrepl.cmdline --port 7888 > nrepl.txt 2>&1 &
    local pid=$! status=1
    for _ in $(seq 60); do
        if grep -q "nREPL server started" nrepl.txt; then
            clojure -Sdeps '{:deps {nrepl/nrepl {:mvn/version "1.8.0"}}}' -M -e \
                '(require (quote [nrepl.core :as n])) (with-open [c (n/connect :port 7888)] (println (n/response-values (n/message (n/client c 9000) {:op "eval" :code "(+ 1 2)"}))))' \
                | grep -qxF "[3]" && status=0
            break
        fi
        sleep 1
    done
    kill "${pid}"
    return "${status}"
}

check "java" java -version
check "javac" javac -version
check "JAVA_HOME" test -x "${JAVA_HOME}/bin/javac"
check "clojure" clojure --version
# With the container's environment (bash -l), and without it (su -, ssh)
check "login shell" bash -lc 'clojure --version'
check "login shell with a clean environment" env -i HOME="${HOME}" bash -lc 'clojure --version && test "${JAVA_HOME}" = /usr/lib/jvm/jdk'
check "clj" bash -c 'command -v clj && command -v rlwrap'
check "lein" lein version
check "bb" bb --version
check "clojure-lsp" clojure-lsp --version
check "clj-kondo" clj-kondo --version
check "node" node --version
check "npm" npm --version
check "clojure-lsp answers" bash -c 'lsp_initializes clojure-lsp'

cd "$(mktemp -d)"
mkdir -p src/hello
cat > deps.edn << 'EOF'
{:paths ["src"]
 :aliases {:cljs {:extra-deps {org.clojure/clojurescript {:mvn/version "1.12.145"}}}}}
EOF
cat > src/hello/core.clj << 'EOF'
(ns hello.core)

(defn -main [& _]
  (println "hello from clojure"))
EOF
cat > src/hello/web.cljs << 'EOF'
(ns hello.web)

(println "hello from clojurescript")
EOF
printf '(ns bad)\n(defn f [x] (inc))\n' > bad.clj

check "clojure evaluates" bash -c 'clojure -M -e "(println (+ 1 2))" | grep -qx 3'
check "deps.edn project runs" bash -c 'clojure -M -m hello.core | grep -qx "hello from clojure"'
check "clojure-lsp diagnostics, clean project" clojure-lsp diagnostics --project-root .
check "clj-kondo finds errors" bash -c 'clj-kondo --lint bad.clj | grep -q "called with 0 args"'
check "clojure-lsp formats" bash -c 'mkdir fmt && cd fmt && printf "(ns fmt)\n(defn f [x]\n(inc x))\n" > fmt.clj && clojure-lsp format --filenames fmt.clj > /dev/null && grep -qx "  (inc x))" fmt.clj'
check "nREPL answers" nrepl_answers
check "babashka evaluates" bash -c 'bb -e "(+ 1 2)" | grep -qx 3'
check "ClojureScript compiles and runs on Node" bash -c 'clojure -M:cljs -m cljs.main -t node -o out/main.js -c hello.web && node out/main.js | grep -qx "hello from clojurescript"'
check "deps-new creates a project that runs" bash -c 'clojure -Tnew app :name demo/demo-app > /dev/null && cd demo-app && clojure -M:run-m | grep -q "Hello"'
check "leiningen project runs" bash -c 'lein new app demo > /dev/null && cd demo && lein run | grep -q "Hello, World!"'

reportResults
