(define-library (covers)
  (export cover-svg)
  (import (scheme base) (only (ocotillo python) dot-syntax) (only random Random))
  (begin
    ;; Keep the original generator's seed, draw order and decimal rounding.
    ;; Adding or reordering posts must never change a published print.
    (define (cover-svg uid)
      (let* ((rng (Random uid))
             (pick (lambda (xs) (vector-ref xs (.randrange rng (vector-length xs)))))
             (paper (pick '#("#ede6d5" "#e8e5d9" "#f1e5d0")))
             (color (pick '#("#ef4925" "#136c68" "#3756b0" "#e19a14" "#b83f55" "#729145")))
             (x (.randint rng 295 675))
             (y (.randint rng 235 370))
             (radius (.randint rng 167 232))
             (turn (.randint rng -85 85))
             (flip (pick '#(-1 1)))
             (pivot (.randint rng 365 590))
             (waist (.randint rng 165 455))
             (spread (.randint rng 65 310))
             (rise (.randint rng -245 135))
             (bend (.randint rng 640 1040))
             (twist (.randint rng -360 360))
             (sweep (.randint rng 350 1080))
             (lift (.randint rng -220 200))
             (out (open-output-string)))
        ;; Reverse the control points' sweep to form folds in the fan.
        (define (curve t)
          (let ((edge (+ rise (* t 900))))
            (.format "<path d=\"M-320 {:.1f} C{:.1f} {:.1f} {:.1f} {:.1f} {:.1f} {:.1f} S900 {:.1f} 1320 {:.1f}\"/>"
                     edge (+ 200 (* twist t)) (- bend (* t sweep))
                     (- pivot (* twist t)) (+ rise (* t 950))
                     (+ 655 (* twist (- t 0.5))) (+ waist (* t spread))
                     (+ lift -270 (* t 1080)) edge)))
        (write-string
          (.format "<svg xmlns=\"http://www.w3.org/2000/svg\" viewBox=\"0 0 960 640\">
    <defs><filter id=\"noise\"><feTurbulence type=\"fractalNoise\" baseFrequency=\".63\" numOctaves=\"3\" stitchTiles=\"stitch\"/>
    <feColorMatrix type=\"saturate\" values=\"0\"/></filter></defs>
    <rect width=\"960\" height=\"640\" fill=\"{}\"/>
    <circle cx=\"{}\" cy=\"{}\" r=\"{}\" fill=\"{}\"/><g transform=\"translate(480 320) rotate({}) scale({} 1) translate(-480 -320)\" stroke=\"#1e211c\" stroke-width=\"2.1\" fill=\"none\">"
                   paper x y radius color turn flip) out)
        (do ((i 0 (+ i 1))) ((= i 79))
          (write-string (curve (/ i 78.0)) out))
        (write-string "</g>
    <rect width=\"960\" height=\"640\" opacity=\".30\" filter=\"url(#noise)\" style=\"mix-blend-mode:multiply\"/>
    </svg>" out)
        (get-output-string out)))))
