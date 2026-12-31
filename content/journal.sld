;; Site-specific content and media rules. Prismic itself knows nothing about
;; the archive layout or Markdown conventions.
(define-library (content journal)
  (export read-post prepare-assets! image-attributes)
  (import (scheme base) (scheme file) (only (srfi 1) delete-duplicates fold filter-map) (content prismic) (components covers) (media image-size)
          (only (ocotillo fetch) response-bytevector response-headers headers-ref)
          (only (srfi 13) string-suffix-ci?)
          (only (srfi 152) string-join string-split string-prefix? string-contains string-drop)
          (only (srfi 170) create-directory)
          (only (srfi 275 uri) string->uri uri-scheme uri-host uri-user uri-port uri-path uri-query)
          (only (srfi 275 path) path->string)
          (only (srfi 275 utils) decode-string)
          (srfi 115)
          (media asset-cache))
  (begin
    (define (optional-string object key)
      (let ((pair (and (pair? object) (assq key object))))
        (if (and pair (string? (cdr pair))) (cdr pair) "")))

    (define (text blocks separator)
      (string-join (map (lambda (block) (field block 'text)) (vector->list blocks))
                   separator))

    ;; Form queries encode a space as + and a literal plus as %2B.
    (define (decode-form s)
      (decode-string (string-join (string-split s "+") " ")))
    (define (encode-form s)
      (string-join (string-split (url-encode s) "%20") "+"))

    (define (image-query query gif? width)
      (define (parameter part)
        (let ((pair (string-split part "=" 'infix 1)))
          (and (pair? pair) (pair? (cdr pair)) (not (string=? (cadr pair) ""))
               (cons (decode-form (car pair)) (decode-form (cadr pair))))))
      ;; Last value wins without moving the key. Order affects cached filenames.
      (define (put pair params)
        (let ((old (assoc (car pair) params)))
          (if old (begin (set-cdr! old (cdr pair)) params)
              (append params (list pair)))))
      (define transforms
        (cond (width
               (append (list (cons "w" (number->string width)) '("fit" . "max")
                             '("fm" . "webp") (cons "q" (if (= width 320) "72" "80")))
                       (if gif? '(("frame" . "1")) '())))
              (gif? '(("fm" . "gif")))
              (else '(("w" . "1440") ("fit" . "max") ("fm" . "webp") ("q" . "85")))))
      (define params (filter-map parameter (string-split (or query "") "&")))
      (string-join (map (lambda (pair)
                          (string-append (encode-form (car pair)) "=" (encode-form (cdr pair))))
                        (fold put '() (append params transforms)))
                   "&"))

    (define prefix "/assets/prismic/")
    (define images '())
    (define (image url) (variant url #f))
    (define (variant url width)
      (if (string=? url "") ""
          (let ((uri (string->uri url)))
            (unless (and uri (equal? (uri-scheme uri) "https")
                         (equal? (uri-host uri) "images.prismic.io")
                         (not (uri-user uri)) (not (uri-port uri)))
              (error "Unexpected image host" url))
            (let* ((path (path->string (uri-path uri)))
                   (gif? (string-suffix-ci? ".gif" path))
                   (remote (string-append "https://images.prismic.io" path "?"
                                          (image-query (uri-query uri) gif? width)))
                   (digest (digest-text remote))
                   (name (string-append (substring digest 0 20) (if (and gif? (not width)) ".gif" ".webp"))))
              (unless (assoc name images) (set! images (cons (cons name remote) images)))
              (string-append prefix name)))))

    (define inline-image
      (regexp '(: "![" (submatch (* (~ "]"))) "]("
                  (submatch "https://images.prismic.io/" (+ (~ ")"))) ")")))
    (define (local-markdown source)
      (if (string-contains source "](https://images.prismic.io/")
          (regexp-replace-all inline-image source
            (lambda (m)
              (string-append "![" (regexp-match-submatch m 1) "]("
                             (image (regexp-match-submatch m 2)) ")")))
          source))

    (define video
      (regexp '(: "<video src=\"" (submatch "https://prismic-io.s3.amazonaws.com/call-with-cc/"
                                             (+ (or alphanum ("-_."))) ".mp4")
                  (* space) "\" controls loop muted></video>")))
    ;; Keep empty leading and trailing blocks when a video opens or ends a post.
    (define (article-parts source)
      (if (not (string-contains source "<video")) (list source)
          (regexp-fold video
            (lambda (start match text parts)
              (cons (regexp-match-submatch match 1)
                    (cons (substring text start (regexp-match-submatch-start match 0)) parts)))
            '() source
            (lambda (start match text parts)
              (reverse (cons (substring text start (string-length text)) parts))))))

    (define slug (regexp '(: (or alphanum ("-_")) (* (or alphanum ("-_."))))))
    (define (read-post row)
      (define uid (field row 'uid))
      (unless (regexp-matches? slug uid) (error "Invalid post UID" uid))
      (let* ((data (field row 'data))
             (hero (field data 'hero_image))
             (url (optional-string hero 'url))
             (local (image url))
             (markdown (local-markdown (text (field data 'content) "\n\n"))))
        (list (cons 'uid uid) (cons 'title (text (field data 'title) " "))
              (cons 'tags (delete-duplicates (vector->list (field row 'tags))))
              (cons 'headline (field data 'title))
              (cons 'excerpt (cond ((assq 'excerpt data) => cdr) (else #f)))
              (cons 'date (substring (field row 'first_publication_date) 0 10))
              (cons 'dimensions (if (and (pair? hero) (assq 'dimensions hero))
                                    (field hero 'dimensions)
                                    '((width . 960) (height . 640))))
              (cons 'animated? (string-suffix-ci? ".gif" local))
              (cons 'thumbnail (variant url 320))
              (cons 'hero local) (cons 'alt (optional-string hero 'alt))
              (cons 'published (field row 'first_publication_date))
              (cons 'modified (field row 'last_publication_date))
              (cons 'blocks (article-parts markdown)))))

    (define (download src)
      (let ((file (string-drop src 1)) (entry (assoc (string-drop src (string-length prefix)) images)))
        (unless (file-exists? file)
          (let ((response (get-response (cdr entry))))
            (unless (string-prefix? "image/" (or (headers-ref (response-headers response) "content-type") ""))
              (error "Invalid image" (cdr entry)))
            (save-bytes file (response-bytevector response))))))

    ;; Only look up paths registered by the importer. Markdown never
    ;; supplies a filesystem path to open during rendering.
    (define sizes '())
    (define alternatives '())
    (define (measure! src)
      (download src)
      (let ((size (image-size (string-drop src 1))))
        (set! sizes (cons (cons src size) sizes))
        size))

    ;; Keep animations on articles. Wide archive cards can use a larger
    ;; still on desktop, while phones only need the inset thumbnail.
    (define (prepare-image! entry)
      (let* ((src (string-append prefix (car entry)))
             (size (measure! src)))
        (when (and (> (car size) 800) (not (string-suffix-ci? ".gif" src)))
          (let ((small (variant (cdr entry) 800)))
            (measure! small)
            (set! alternatives (cons (cons src small) alternatives))))))

    (define (prepare-wide! post)
      (define src (field post 'hero))
      (define thumb (field post 'thumbnail))
      (define large
        (cond ((assoc src alternatives) => cdr)
              ((field post 'animated?)
               (let* ((original (assoc (string-drop src (string-length prefix)) images))
                      (still (variant (cdr original) 800)))
                 (measure! still)
                 still))
              (else src)))
      (set! alternatives (cons (cons thumb large) alternatives)))

    (define (image-attributes src slot)
      (define (candidate path)
        (string-append path " " (number->string (cadr (assoc path sizes))) "w"))
      (let ((size (assoc src sizes)) (other (assoc src alternatives)))
        (if (not size) '()
            `((width ,(number->string (cadr size)))
              (height ,(number->string (cddr size)))
              ,@(if other
                    `((srcset ,(string-append (candidate (cdr other)) ", " (candidate src)))
                      (sizes ,slot))
                    '())))))

    (define (same-print? file svg)
      (and (file-exists? file)
           (call-with-input-file file
             (lambda (port)
               (equal? svg (read-string (+ 1 (string-length svg)) port))))))

    (define (prepare-assets! posts wide?)
      (when (null? posts) (error "Missing collection"))
      (for-each (lambda (dir) (unless (file-exists? dir) (create-directory dir)))
                '("assets/prismic" "assets/covers"))
      (let ((seen '()) (prints '()))
        (for-each
          (lambda (post)
            (let ((uid (field post 'uid)))
              (when (member uid seen) (error "Duplicate post UID" uid))
              (set! seen (cons uid seen))
              (when (string=? (field post 'hero) "")
                (let* ((name (string-append uid ".svg"))
                       (file (string-append "assets/covers/" name))
                       (svg (cover-svg uid)))
                  (set! prints (cons name prints))
                  (unless (same-print? file svg)
                    (save-bytes file (string->utf8 svg)))))))
          posts)
        (for-each prepare-image! images)
        (for-each (lambda (post) (when (wide? post) (prepare-wide! post))) posts)
        (prune "assets/prismic" (regexp '(: (= 20 (/ "09" "af")) "." (or "gif" "webp")))
               (lambda (name) (assoc name images)))
        (prune "assets/covers" (regexp '(: (+ (or alphanum ("-_."))) ".svg"))
               (lambda (name) (member name prints)))))))
