#!/usr/bin/env bash
# Run with: scripts/test.sh racket
# The feature's own tests (test/racket) run too; these cover the gui option, which this image turns on,
# and what needs it (FrTime loads racket/gui).
set -e

source dev-container-features-test-lib

cd "$(mktemp -d)"
cat > slides.rkt << 'EOF'
#lang slideshow
(slide #:title "Hello" (t "from the container"))
(slide (circle 40))
EOF
cat > world.rkt << 'EOF'
#lang racket/base
(require 2htdp/image 2htdp/universe)
(displayln
 (big-bang 0
   [on-tick add1]
   [to-draw (lambda (n) (circle (+ 10 n) "solid" "red"))]
   [stop-when (lambda (n) (> n 3))]
   [close-on-stop #t]))
EOF
cat > frtime.rkt << 'EOF'
#lang frtime
(define x (+ 1 2))
(printf "~a\n" x)
EOF

check "xvfb-run" command -v xvfb-run
check "racket/gui under xvfb-run" timeout 60 xvfb-run -a racket -l racket/base -l racket/class -l racket/gui/base -e '(void (new frame% [label "test"]))'
check "Slideshow exports PDF under xvfb-run" bash -c 'timeout 120 xvfb-run -a slideshow --pdf -o slides.pdf slides.rkt && test -s slides.pdf'
check "2htdp/universe big-bang under xvfb-run" bash -c 'timeout 60 xvfb-run -a racket world.rkt | grep -qx 4'
check "FrTime under xvfb-run" bash -c 'timeout 60 xvfb-run -a racket frtime.rkt | grep -qx 3'

reportResults
