#!/usr/bin/env bash
# Scenario from scenarios.json: JDK 25, without Leiningen and Node.js.
set -e

source dev-container-features-test-lib

check "java is 25" bash -c 'java -version 2>&1 | grep -q "version \"25"'
check "JAVA_HOME is 25" bash -c 'readlink -f "${JAVA_HOME}" | grep -q "java-25-"'
check "clojure evaluates" bash -c 'clojure -M -e "(println (+ 1 2))" | grep -qx 3'
check "no lein" bash -c '! command -v lein'
check "no node" bash -c '! command -v node'

reportResults
