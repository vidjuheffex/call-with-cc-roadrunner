(import (scheme base) (headlines))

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
