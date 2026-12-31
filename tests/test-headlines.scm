(import (scheme base) (components headlines))

(define (check expected actual)
  (unless (equal? expected actual) (error "Unexpected rendering" expected actual)))

(check '("A plain title") (headline '#(((text . "A plain title")))))
(check '("🌵 " (em "The ") (em (strong "desert")) " blooms")
       (headline '#(((text . "🌵 The desert blooms")
                     (spans . #(((type . "strong") (start . 7) (end . 13))
                                ((type . "em") (start . 3) (end . 13))))))))
(check "Custom" (excerpt "  Custom " '("Ignored")))
(check "Two blocks" (excerpt '#(((text . "Two")) ((text . "blocks"))) '()))
(check "A useful link and code."
       (excerpt " " '("## Heading\n\n![alt](image.png)\n\nA [useful link](/) and `code`.\n\nNext.")))
(check "After video" (excerpt '#() '("" "clip.mp4" "After video")))
(check #f (excerpt #f '("## Heading\n\n```\nno prose\n```")))

;; The archive can finish a sentence beyond the usual word budget.
(define opening (string-append (make-string 147 #\a) " ends here."))
(check opening (archive-excerpt (string-append opening " " (make-string 80 #\b)) '()))
(check "One. Two!" (archive-excerpt "One. Two!" '()))
(check "A complete sentence." (archive-excerpt #f (list (string-append "A complete sentence. " (make-string 220 #\b)))))
(check "An opening…" (archive-excerpt (string-append "An opening " (make-string 200 #\c)) '()))
(check #f (archive-excerpt #f '("## No prose")))
