(define-library (components covers)
  (export cover-svg)
  (import (scheme base) (srfi 27) (only (srfi 48) format))
  (begin
    ;; Pack UTF-8 bytes into an exact integer. A leading 1 preserves leading
    ;; zero bytes and keeps the seed independent of process-specific hashes.
    (define (uid-seed uid)
      (define bytes (string->utf8 uid))
      (let loop ((i 0) (seed 1))
        (if (= i (bytevector-length bytes)) seed
            (loop (+ i 1) (+ (* 256 seed) (bytevector-u8-ref bytes i))))))

    ;; Every cover owns its stream, so archive order cannot change a print.
    (define (cover-svg uid)
      (define source (make-random-source))
      (random-source-pseudo-randomize! source (uid-seed uid) 0)
      (let* ((draw (random-source-make-integers source))
             (pick (lambda (xs) (vector-ref xs (draw (vector-length xs)))))
             (between (lambda (low high) (+ low (draw (+ 1 (- high low))))))
             (paper (pick '#("#ede6d5" "#e8e5d9" "#f1e5d0")))
             (color (pick '#("#ef4925" "#136c68" "#3756b0" "#e19a14" "#b83f55" "#729145")))
             (x (between 295 675))
             (y (between 235 370))
             (radius (between 167 232))
             (turn (between -85 85))
             (flip (pick '#(-1 1)))
             (pivot (between 365 590))
             (waist (between 165 455))
             (spread (between 65 310))
             (rise (between -245 135))
             (bend (between 640 1040))
             (twist (between -360 360))
             (sweep (between 350 1080))
             (lift (between -220 200))
             (out (open-output-string)))
        ;; Reverse the control points' sweep to form folds in the fan.
        (define (curve t)
          (let ((edge (+ rise (* t 900))))
            (format "<path d=\"M-320 ~0,1F C~0,1F ~0,1F ~0,1F ~0,1F ~0,1F ~0,1F S900 ~0,1F 1320 ~0,1F\"/>"
                     edge (+ 200 (* twist t)) (- bend (* t sweep))
                     (- pivot (* twist t)) (+ rise (* t 950))
                     (+ 655 (* twist (- t 0.5))) (+ waist (* t spread))
                     (+ lift -270 (* t 1080)) edge)))
        (write-string
          (format "<svg xmlns=\"http://www.w3.org/2000/svg\" viewBox=\"0 0 960 640\">
    <defs><filter id=\"noise\"><feTurbulence type=\"fractalNoise\" baseFrequency=\".63\" numOctaves=\"3\" stitchTiles=\"stitch\"/>
    <feColorMatrix type=\"saturate\" values=\"0\"/></filter></defs>
    <rect width=\"960\" height=\"640\" fill=\"~a\"/>
    <circle cx=\"~a\" cy=\"~a\" r=\"~a\" fill=\"~a\"/><g transform=\"translate(480 320) rotate(~a) scale(~a 1) translate(-480 -320)\" stroke=\"#1e211c\" stroke-width=\"2.1\" fill=\"none\">"
                   paper x y radius color turn flip) out)
        (do ((i 0 (+ i 1))) ((= i 79))
          (write-string (curve (/ i 78.0)) out))
        (write-string "</g>
    <rect width=\"960\" height=\"640\" opacity=\".30\" filter=\"url(#noise)\" style=\"mix-blend-mode:multiply\"/>
    </svg>" out)
        (get-output-string out)))))
