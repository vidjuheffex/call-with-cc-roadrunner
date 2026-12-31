;; Roadrunner supplies escaped text and token spans. Decorate the block
;; around them so a selection inside code contains only the author's source.
(define-library (reading)
  (export reading-blocks)
  (import (scheme base) (scheme char) (only (srfi 152) string-prefix? string-drop))
  (begin
    (define (language code)
      (let* ((attrs (and (pair? (cdr code)) (pair? (cadr code))
                         (eq? '@ (car (cadr code))) (cdr (cadr code))))
             (class (and attrs (assq 'class attrs))))
        (and class (string-prefix? "language-" (cadr class))
             (string-downcase (string-drop (cadr class) 9)))))

    (define (listing code)
      (define lang (language code))
      (define label
        (cond ((or (not lang) (member lang '("text" "plaintext" "txt"))) #f)
              ((member lang '("js" "javascript")) "JavaScript")
              ((member lang '("sh" "bash" "shell")) "Shell")
              (else lang)))
      `(figure (@ (class ,(if label "listing" "transcript")))
         ,@(if label `((figcaption ,label)) '())
         (pre (@ (tabindex "0")) ,code)))

    ;; A Markdown document may start at level one. Reserve that level for
    ;; the page title and shift the whole document together in that case.
    (define (reading-blocks blocks)
      (define shift? (assq 'h1 blocks))
      (define levels '((h1 . h2) (h2 . h3) (h3 . h4) (h4 . h5) (h5 . h6)))
      (define (decorate node)
        (cond ((eq? (car node) 'pre) (listing (cadr node)))
              ((and (eq? (car node) 'p) (pair? (cdr node)) (null? (cddr node))
                    (pair? (cadr node)) (eq? (car (cadr node)) 'img))
               (cadr node))
              ((and shift? (assq (car node) levels))
               => (lambda (level) (cons (cdr level) (cdr node))))
              ((memq (car node) '(blockquote ul ol li))
               (cons (car node) (map (lambda (child) (if (pair? child) (decorate child) child))
                                     (cdr node))))
              (else node)))
      (map decorate blocks))))
