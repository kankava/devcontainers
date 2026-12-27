#!/usr/bin/env bash
# Run with: devcontainer features test --features racket --base-image <image>
set -e

source dev-container-features-test-lib

# Sends an LSP initialize request and checks for a reply. Input stays open for a while,
# since racket-langserver exits on end of input before answering.
lsp_initializes() {
    local msg='{"jsonrpc":"2.0","id":1,"method":"initialize","params":{"processId":1,"rootUri":"file:///tmp","rootPath":"/tmp","capabilities":{"textDocument":{},"workspace":{}}}}'
    { printf 'Content-Length: %d\r\n\r\n%s' "${#msg}" "${msg}"; sleep 10; } | timeout 60 "$@" 2> /dev/null | grep -q '"capabilities"'
}
export -f lsp_initializes

# Packages installed for all users show up in installation scope
installed_for_all() {
    raco pkg show --installation "$1" | grep -q "^$1 "
}
export -f installed_for_all

check "racket" racket --version
# With the container's environment (bash -l), and without it (su -, ssh)
check "login shell" bash -lc 'racket --version'
check "login shell with a clean environment" env -i HOME="${HOME}" bash -lc 'racket --version'
check "racket-langserver installed" racket -l racket/base -e '(void (collection-file-path "main.rkt" "racket-langserver"))'
check "racket-langserver answers" bash -c 'lsp_initializes racket -l racket-langserver'
for pkg in review rackunit-lib sicp cover-lib rackcheck-lib r7rs-lib faster-minikanren debug; do
    check "${pkg} installed for all users" installed_for_all "${pkg}"
done

cd "$(mktemp -d)"
cat > hello.rkt << 'EOF'
#lang racket/base
(provide square)
(define (square x) (* x x))
(module+ main (displayln (square 7)))
(module+ test
  (require rackunit)
  (check-equal? (square 3) 9))
EOF
cat > typed.rkt << 'EOF'
#lang typed/racket
(: double (-> Integer Integer))
(define (double x) (* 2 x))
(displayln (double 21))
EOF
cat > sicp.rkt << 'EOF'
#lang sicp
(define (square x) (* x x))
(display (square (inc 4)))
(newline)
EOF
cat > prop.rkt << 'EOF'
#lang racket/base
(module+ test
  (require rackcheck rackunit)
  (check-property (property ([xs (gen:list gen:natural)]) (equal? (reverse (reverse xs)) xs))))
EOF
cat > unused.rkt << 'EOF'
#lang racket/base
(provide f)
(define (f x y) x)
EOF
mkdir proj
cat > proj/info.rkt << 'EOF'
#lang info
(define collection "proj")
(define deps '("base" "sicp" "threading-lib"))
EOF
cat > proj/main.rkt << 'EOF'
#lang racket/base
(require threading)
(displayln (~> 3 (* 2) add1))
EOF
cat > bsl.rkt << 'EOF'
#lang htdp/bsl
(define (sq x) (* x x))
(check-expect (sq 3) 9)
(check-expect (sq 2) 5)
EOF
cat > r5rs.rkt << 'EOF'
#lang r5rs
(define (sq x) (* x x))
(display (sq 5))
(newline)
EOF
cat > r6rs.sps << 'EOF'
#!r6rs
(import (rnrs))
(display (fold-left + 0 (list 1 2 3)))
(newline)
EOF
cat > r7rs.rkt << 'EOF'
#lang r7rs
(import (scheme base) (scheme write))
(define-record-type point (make-point x y) point? (x point-x) (y point-y))
(display (point-y (make-point 6 7)))
(newline)
EOF
cat > lazy.rkt << 'EOF'
#lang lazy
(define nats (cons 0 (map add1 nats)))
(displayln (list-ref nats 10))
EOF
cat > plai.rkt << 'EOF'
#lang plai
(define-type AE [num (n number?)] [add (l AE?) (r AE?)])
(define (calc e) (type-case AE e [num (n) n] [add (l r) (+ (calc l) (calc r))]))
(test (calc (add (num 1) (num 2))) 3)
EOF
cat > datalog.rkt << 'EOF'
#lang datalog
parent(tom, bob).
parent(bob, ann).
ancestor(A, B) :- parent(A, B).
ancestor(A, C) :- parent(A, B), ancestor(B, C).
ancestor(tom, X)?
EOF
cat > racklog.rkt << 'EOF'
#lang racket/base
(require racklog)
(define %parent (%rel () [('tom 'bob)] [('bob 'ann)]))
(displayln (%which (x) (%parent 'tom x)))
EOF
cat > minikanren.rkt << 'EOF'
#lang racket/base
(require minikanren)
(displayln (run* (q) (conde [(== q 'tea)] [(== q 'coffee)])))
EOF
cat > debug.rkt << 'EOF'
#lang debug racket/base
(define x #R(+ 1 2))
(displayln x)
EOF
cat > at-exp.rkt << 'EOF'
#lang at-exp racket/base
(define name "racket")
(displayln @string-append{hello @name})
EOF
cat > doc.scrbl << 'EOF'
#lang scribble/manual
@title{Scribble test}
Hello from @racket[scribble].
EOF
cat > web.rkt << 'EOF'
#lang racket/base
(require web-server/servlet web-server/servlet-env)
(define (start request)
  (response/xexpr '(html (body "hello web"))))
(serve/servlet start #:launch-browser? #f #:port 8123 #:servlet-path "/")
EOF
# Starts web.rkt, waits up to 60 s for an answer, then stops it
web_answers() {
    racket web.rkt > /dev/null 2>&1 &
    local pid=$! status=1
    for _ in $(seq 60); do
        if curl -fsS http://127.0.0.1:8123/ 2> /dev/null | grep -q "hello web"; then
            status=0
            break
        fi
        sleep 1
    done
    kill "${pid}"
    return "${status}"
}
export -f web_answers

check "runs a module" bash -c 'racket hello.rkt | grep -qx 49'
check "raco test (rackunit)" raco test hello.rkt
check "Typed Racket" bash -c 'racket typed.rkt | grep -qx 42'
check "HtDP teaching language reports failures" bash -c 'raco test bsl.rkt 2>&1 | grep -q "differs from"'
check "R5RS" bash -c 'racket r5rs.rkt | grep -qx 25'
check "R6RS (plt-r6rs)" bash -c 'plt-r6rs r6rs.sps | grep -qx 6'
check "R7RS" bash -c 'racket r7rs.rkt | grep -qx 7'
check "Lazy Racket" bash -c 'racket lazy.rkt | grep -qx 10'
check "PLAI" bash -c 'racket plai.rkt | grep -q "^good "'
check "Datalog" bash -c 'racket datalog.rkt | grep -qx "ancestor(tom, ann)."'
check "Racklog" bash -c 'racket racklog.rkt | grep -qx "((x . bob))"'
check "miniKanren" bash -c 'racket minikanren.rkt | grep -qx "(tea coffee)"'
check "debug (#R)" bash -c 'racket debug.rkt 2>&1 > /dev/null | grep -qxF "(+ 1 2) = 3"'
check "at-exp" bash -c 'racket at-exp.rkt | grep -qx "hello racket"'
check "Scribble renders HTML" bash -c 'scribble --html doc.scrbl && grep -q "Scribble test" doc.html'
check "web server answers" web_answers
check "2htdp/image renders PNG" bash -c 'racket -l racket/base -l 2htdp/image -e "(void (save-image (circle 10 \"solid\" \"red\") \"c.png\"))" && test -s c.png'
check "raco fmt" bash -c 'printf "#lang racket/base\n(define (f x)   (+ x   1))\n" > f.rkt && raco fmt f.rkt | grep -q "^  (+ x 1))$"'
check "raco review reports an unused binding" bash -c 'raco review unused.rkt | grep -q "identifier .y. is never used"'
check "raco cover" bash -c 'raco cover hello.rkt && test -s coverage/index.html'
check "rackcheck property" bash -c 'raco test prop.rkt 2>&1 | grep -q "passed 100 tests"'
check "#lang sicp" bash -c 'racket sicp.rkt | grep -qx 25'
check "sicp picture language renders PNG" bash -c 'racket -l racket/base -l racket/class -l sicp-pict -e "(void (send (send (paint einstein) get-bitmap) save-file \"e.png\" (quote png)))" && test -s e.png'
check "project deps (info.rkt) install in user scope" bash -c 'cd proj && raco pkg install --auto --batch --no-docs && racket main.rkt | grep -qx 7'
check "--skip-installed passes over packages installed for all users" raco pkg install --skip-installed --auto --batch --no-docs sicp

reportResults
