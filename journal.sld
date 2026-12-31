;; Site-specific content and media rules. Prismic itself knows nothing about
;; the archive layout or Markdown conventions.
(define-library (journal)
  (export read-post prepare-assets!)
  (import (scheme base) (scheme file) (only (srfi 1) delete-duplicates) (prismic) (covers)
          (only (ocotillo fetch) response-bytevector response-headers headers-ref)
          (ocotillo python) (only pathlib Path) (only os listdir)
          (only builtins dict str)
          (only urllib.parse urlsplit parse_qsl urlencode)
          (only hashlib sha256) (only re split fullmatch))
  (begin
    (define (optional-string object key)
      (let ((pair (and (pair? object) (assq key object))))
        (if (and pair (string? (cdr pair))) (cdr pair) "")))

    (define (text blocks separator)
      (.join separator (list->python-list
        (map (lambda (block) (field block 'text)) (vector->list blocks)))))

    ;; Keep the query parameters from Prismic, including existing transforms.
    (define images '())
    (define (image url)
      (if (string=? url "") ""
          (let* ((parsed (urlsplit url))
                 (gif? (.endswith (.lower parsed.path) ".gif"))
                 (params (dict (parse_qsl parsed.query))))
            (unless (and (string=? parsed.scheme "https")
                         (string=? parsed.netloc "images.prismic.io"))
              (error "Unexpected image host" url))
            (.update params (if gif? (make-dict "fm" "gif")
                              (make-dict "w" 1440 "fit" "max" "fm" "webp" "q" 85)))
            (let* ((remote (string-append "https://images.prismic.io" parsed.path "?" (urlencode params)))
                   (digest (.hexdigest (sha256 (string->utf8 remote))))
                   (name (string-append (substring digest 0 20) (if gif? ".gif" ".webp"))))
              (unless (assoc name images) (set! images (cons (cons name remote) images)))
              (string-append "/assets/prismic/" name)))))

    ;; Captured image URLs alternate with literal Markdown fragments.
    (define (local-markdown source)
      (let loop ((parts (python-list->list
                          (split "!\\[([^\\]]*)\\]\\((https://images\\.prismic\\.io/[^)]+)\\)" source))))
        (if (null? (cdr parts)) (car parts)
            (string-append (car parts) "![" (cadr parts) "]("
              (image (car (cddr parts))) ")" (loop (cdr (cddr parts)))))))

    (define (read-post row)
      (let* ((data (field row 'data))
             (uid (field row 'uid))
             (hero (field data 'hero_image))
             (url (optional-string hero 'url))
             (markdown (local-markdown (text (field data 'content) "\n\n"))))
        (when (none? (fullmatch "[\\w-][\\w.-]*" uid)) (error "Invalid post UID" uid))
        (list (cons 'uid uid) (cons 'title (text (field data 'title) " "))
              (cons 'tags (delete-duplicates (vector->list (field row 'tags))))
              (cons 'headline (field data 'title))
              (cons 'excerpt (cond ((assq 'excerpt data) => cdr) (else #f)))
              (cons 'date (substring (field row 'first_publication_date) 0 10))
              (cons 'hero (image url)) (cons 'alt (optional-string hero 'alt))
              (cons 'original url)
              (cons 'blocks (python-list->list
                (split "<video src=\"(https://prismic-io\\.s3\\.amazonaws\\.com/call-with-cc/[\\w.-]+\\.mp4)\\s*\" controls loop muted></video>"
                       (str markdown)))))))

    (define (download entry)
      (let ((file (string-append "assets/prismic/" (car entry))))
        (unless (file-exists? file)
          (let ((response (get-response (cdr entry))))
            (unless (.startswith (or (headers-ref (response-headers response) "content-type") "") "image/")
              (error "Invalid image" (cdr entry)))
            (save-bytes file (response-bytevector response))))))

    (define (prune directory pattern keep?)
      (for-each (lambda (name)
                  (unless (or (none? (fullmatch pattern name)) (keep? name))
                    (delete-file (string-append directory "/" name))))
                (python-list->list (listdir directory))))

    (define (prepare-assets! posts)
      (when (null? posts) (error "Missing collection"))
      (for-each (lambda (dir) (unless (file-exists? dir) (.mkdir (Path dir))))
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
                  (unless (and (file-exists? file) (string=? svg (.read_text (Path (str file)))))
                    (save-bytes file (string->utf8 svg)))))))
          posts)
        (for-each download images)
        (prune "assets/prismic" "[a-f0-9]{20}\\.(gif|webp)" (lambda (name) (assoc name images)))
        (prune "assets/covers" "[\\w.-]+\\.svg" (lambda (name) (member name prints)))))))
