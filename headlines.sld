;; Author formatting stays separate from the plain text used by search,
;; metadata and the browser tab. Never place a link inside the feature link.
(define-library (headlines)
  (export headline excerpt archive-excerpt)
  (import (scheme base) (prismic) (only (roadrunner content) markdown->sxml)
          (only (ocotillo python) dot-syntax call/kw none?) (only builtins str)
          (only textwrap shorten) (only re match sub))
  (begin
    (define (inline-title block)
      (define source (field block 'text))
      (define spans (cond ((assq 'spans block) => (lambda (p) (vector->list (cdr p))))
                          (else '())))
      (define (active? kind offset)
        (let loop ((rest spans))
          (and (pair? rest)
               (let ((span (car rest)))
                 (or (and (equal? (field span 'type) kind)
                          (<= (field span 'start) offset)
                          (< offset (field span 'end)))
                     (loop (cdr rest)))))))
      (define (style offset)
        (cons (active? "em" offset) (active? "strong" offset)))
      (define (run start end marks)
        (let* ((s (substring source start end))
               (node (if (cdr marks) (list 'strong s) s)))
          (if (car marks) (list 'em node) node)))
      ;; Group adjacent characters with the same marks. Prismic positions
      ;; use UTF-16 units, while Scheme indexes Unicode characters.
      (let loop ((i 0) (offset 0) (start 0) (marks (style 0)) (nodes '()))
        (cond ((null? spans) (list source))
              ((= i (string-length source))
               (reverse (cons (run start i marks) nodes)))
              ((equal? (style offset) marks)
               (loop (+ i 1) (+ offset (if (> (char->integer (string-ref source i)) 65535) 2 1))
                     start marks nodes))
              (else (loop i offset i (style offset) (cons (run start i marks) nodes))))))

    (define (headline blocks)
      (let loop ((rest (vector->list blocks)))
        (if (null? rest) '()
            (append (inline-title (car rest))
                    (if (null? (cdr rest)) '() (cons " " (loop (cdr rest))))))))

    ;; Retain link labels and inline code, omitting URLs and image metadata.
    (define (prose node)
      (cond ((string? node) node)
            ((memq (car node) '(@ img)) "")
            ((eq? (car node) 'br) " ")
            (else (apply string-append (map prose (cdr node))))))

    ;; Prefer a complete thought. Allow a little extra room for a long
    ;; opening sentence before falling back to a word boundary.
    (define (preview source limit)
      (let ((s (sub "\\s+" " " (str source))))
        (if (<= (string-length s) limit) s
            (let* ((pattern (.format ".{{1,{}}}[.!?][’”'\"]?(?= |$)" (+ limit 28)))
                   (sentence (match pattern s)))
              (if (not (none? sentence))
                  (.group sentence)
                  (call/kw shorten s limit (placeholder "…")))))))

    (define (archive-excerpt value parts)
      (let ((s (excerpt value parts)))
        (and s (preview s 145))))

    (define (first-paragraph nodes)
      (and (pair? nodes)
           (let ((node (car nodes)))
             (or (and (pair? node) (eq? (car node) 'p)
                      (let ((s (.strip (str (prose node)))))
                        (and (not (string=? s "")) (preview s 210))))
                 (first-paragraph (cdr nodes))))))

    (define (excerpt value parts)
      (let ((summary
              (cond ((string? value) value)
                    ((vector? value)
                     (apply string-append
                       (map (lambda (block)
                              (if (assq 'text block) (string-append (field block 'text) " ") ""))
                            (vector->list value))))
                    (else ""))))
        (if (string=? (.strip (str summary)) "")
            ;; Markdown and video URLs alternate in the article body.
            (let loop ((rest parts))
              (and (pair? rest)
                   (or (first-paragraph (markdown->sxml (car rest)))
                       (and (pair? (cdr rest)) (loop (cddr rest))))))
            (.strip (str summary)))))))
