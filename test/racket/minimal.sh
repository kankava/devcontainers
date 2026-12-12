#!/usr/bin/env bash
# Scenario from scenarios.json: the latest release's minimal distribution, with threading-lib as the only package.
set -e

source dev-container-features-test-lib

# The current release, as install.sh reads it for version latest
current_release() {
    curl -fsSL https://download.racket-lang.org/version.txt | sed -nE 's/.*\(stable "([0-9.]+)"\).*/\1/p'
}
export -f current_release

check "racket" racket --version
check "version latest installs the current release" bash -c 'racket --version | grep -qF "Racket v$(current_release) "'
check "racket-langserver installed" racket -l racket/base -e '(void (collection-file-path "main.rkt" "racket-langserver"))'
check "raco fmt" bash -c 'printf "#lang racket/base\n(define (f x)   (+ x   1))\n" > /tmp/f.rkt && raco fmt /tmp/f.rkt | grep -q "(+ x 1)"'
check "raco test (rackunit)" bash -c 'printf "#lang racket/base\n(module+ test (require rackunit) (check-equal? (+ 1 2) 3))\n" > /tmp/t.rkt && raco test /tmp/t.rkt'
check "raco review" bash -c 'printf "#lang racket/base\n(provide f)\n(define (f x) x)\n" > /tmp/r.rkt && raco review /tmp/r.rkt'
check "threading from the packages option" bash -c 'racket -l racket/base -l threading -e "(displayln (~> 3 (* 2) add1))" | grep -qx 7'
check "no default packages" bash -c '! raco pkg show --installation sicp cover-lib rackcheck-lib | grep -qE "^(sicp|cover-lib|rackcheck-lib) "'
check "no teaching languages" bash -c '! racket -l racket/base -e "(void (collection-path \"2htdp\"))" 2> /dev/null'

reportResults
