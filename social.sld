(define-library (social)
  (export render-cards share-head)
  (import (scheme base) (srfi 180) (prismic) (covers)
          (only (sxml serializer) srl:sxml->html-noindent)
          (only (ocotillo python) call/kw dot-syntax list->python-list)
          (only subprocess run) (only sys executable) (only builtins str))
  (begin
    (define (card heading topics stamp images)
      (srl:sxml->html-noindent
        `(main
           (section
             (header "call-with" (span ".") "cc")
             (div (aside ,@(map (lambda (topic) `(b ,topic)) topics))
                  (h1 ,@heading))
             (footer "Julian Herrera" ,stamp))
           (figure ,@(map (lambda (src) `(img (@ (src ,src)))) images)))))

    ;; Batch the whole revision before Roadrunner mounts the static directory.
    (define (render-cards articles)
      (define out (open-output-string))
      (define cards
        (append
          (list (card '("Writing " (em "&") " photographs") '("Journal") ""
                      '("/.cache/journal.svg"))
                (card '("Filmography") '("Animation" "Visual effects") ""
                      '("/assets/wb/batman-caped-crusader.jpg" "/assets/vfx/sesame-50th.webp")))
          (map (lambda (args) (apply card args)) articles)))
      (save-bytes ".cache/journal.svg" (string->utf8 (cover-svg "call-with.cc")))
      (json-write (list->vector cards) out)
      (let ((result (call/kw run (list->python-list (list executable "render_cards.py"))
                      (input (str (get-output-string out)) text #t stdout -1 check #t))))
        (vector->list (json-read (open-input-string result.stdout)))))

    (define (share-head path image title description post)
      (define origin "https://www.call-with.cc")
      (define url (string-append origin path))
      (define png (string-append origin image))
      (define (og key value) `(meta (@ (property ,key) (content ,value))))
      (define (meta key value) `(meta (@ (name ,key) (content ,value))))
      `((link (@ (rel "canonical") (href ,url)))
        ,(meta "author" "Julian Herrera")
        ,(meta "description" description)
        ,(og "og:site_name" "call-with.cc")
        ,(og "og:type" (if post "article" "website"))
        ,(og "og:title" title)
        ,(og "og:url" url)
        ,(og "og:description" description)
        ,(og "og:image" png)
        ,(og "og:image:type" "image/png")
        ,(og "og:image:width" "1200")
        ,(og "og:image:height" "630")
        ,(og "og:image:alt" (string-append title " — Julian Herrera"))
        ,(meta "twitter:card" "summary_large_image")
        ,(meta "twitter:title" title)
        ,(meta "twitter:description" description)
        ,(meta "twitter:image" png)
        ,(meta "twitter:image:alt" (string-append title " — Julian Herrera"))
        ,@(if post
              (append (list (og "article:published_time" (field post 'published))
                            (og "article:modified_time" (field post 'modified)))
                      (map (lambda (tag) (og "article:tag" tag)) (field post 'tags)))
              '())))))
