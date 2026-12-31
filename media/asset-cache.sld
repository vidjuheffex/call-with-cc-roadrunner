;; Shared file naming and cleanup for generated assets.
(define-library (media asset-cache)
  (export prune digest-text digest-files)
  (import (scheme base) (scheme file) (only (srfi 170) directory-files)
          (only (srfi 1) fold)
          (only (srfi 115) regexp-matches?)
          (only (srfi 151) bitwise-and bitwise-xor)
          (only (srfi 152) string-pad))
  (begin
    ;; FNV-1a-128 (RFC 9923) for reproducible cache keys only.
    (define offset #x6c62272e07bb014262b821756295c58d)
    (define prime #x1000000000000000000013b)
    (define mask #xffffffffffffffffffffffffffffffff)

    (define (update state bytes)
      (define size (bytevector-length bytes))
      (let loop ((i 0) (h state))
        (if (= i size) h
            (loop (+ i 1)
                  (bitwise-and mask (* prime (bitwise-xor h (bytevector-u8-ref bytes i))))))))

    (define (hex state) (string-pad (number->string state 16) 32 #\0))

    (define (digest-text text)
      (hex (update offset (string->utf8 text))))

    ;; Carry the state across reads. Memory use stays bounded for large images.
    (define (digest-files files)
      (define (add-file path state)
        (call-with-port (open-binary-input-file path)
          (lambda (port)
            (let loop ((h state))
              (let ((chunk (read-bytevector 65536 port)))
                (if (eof-object? chunk) h (loop (update h chunk))))))))
      (hex (fold add-file offset files)))

    (define (prune directory pattern keep?)
      (for-each (lambda (name)
                  (unless (or (not (regexp-matches? pattern name)) (keep? name))
                    (delete-file (string-append directory "/" name))))
                (directory-files directory)))))
