;; Exercise the same normalization as a real import without fetching any media.
(import (scheme base) (scheme file) (only (srfi 170) create-temp-file open-file binary-output open/truncate)
        (media asset-cache) (components covers) (content journal) (content prismic) (components headlines) (publishing metadata) (only (srfi 152) string-contains))

(define (check expected actual)
  (unless (equal? expected actual) (error "Unexpected post data" expected actual)))

(define (post url body)
  (read-post `((uid . "demo-1.") (tags . #("One" "One" "Two"))
               (first_publication_date . "2026-12-31T00:44:31+0000")
               (last_publication_date . "2026-12-31T02:30:00+0130")
               (data . ((hero_image . ((url . ,url)))
                        (title . #(((text . "Demo"))))
                        (content . #(((text . ,body)))))))))

(check "6c62272e07bb014262b821756295c58d" (digest-text ""))
(check "343e1662793c64bf6f0d3597ba446f18" (digest-text "foobar"))
(check "4b38eb0ac183d94f70814abce2e7f149" (digest-text "café"))

(define (check-stream)
  (define file (create-temp-file))
  (define text (string-append (make-string 65535 #\a) "é!"))
  (dynamic-wind
    (lambda () #f)
    (lambda ()
      (call-with-port (open-file file binary-output open/truncate)
        (lambda (port) (write-bytevector (string->utf8 text) port)))
      (check (digest-text text) (digest-files (list file)))
      (check (digest-text (string-append text text)) (digest-files (list file file))))
    (lambda () (delete-file file))))
(check-stream)

(define gif (post "https://images.prismic.io/demo.GIF?auto=compress,format" "Example"))
(check #t (field gif 'animated?))
(check "/assets/prismic/9592b092c9a7d096a48d.gif" (field gif 'hero))
(check '("One" "Two") (field gif 'tags))
(check "a%2Bb%20%2F%3F" (url-encode "a+b /?"))

;; Replacing a transform preserves the order of all other query parameters.
(define url "https://images.prismic.io/foo.jpg?x=one+two&y=a%2Bb&w=1&w=2")
(define image "/assets/prismic/acdd6bef8c28a865337e.webp")
(define article (post url (string-append "![one](" url ") and ![two](" url ")")))
(check image (field article 'hero))
(check (list (string-append "![one](" image ") and ![two](" image ")"))
       (field article 'blocks))
(for-each
  (lambda (bad)
    (check 'rejected (guard (err (else 'rejected)) (post bad "") 'accepted)))
  '("https://images.prismic.io.example.com/a.jpg"
    "https://user@images.prismic.io/a.jpg"
    "https://images.prismic.io:444/a.jpg"
    "http://images.prismic.io/a.jpg"))

(define movie "https://prismic-io.s3.amazonaws.com/call-with-cc/clip.mp4")
(define video (string-append "<video src=\"" movie "\" controls loop muted></video>"))
(check (list "" movie "middle" movie "")
       (field (post "" (string-append video "middle" video)) 'blocks))
(check "One two three." (archive-excerpt "  One\ttwo\nthree. " '()))
(check "One “sentence!”" (archive-excerpt (string-append "One “sentence!” " (make-string 180 #\x)) '()))
(check "…" (archive-excerpt (make-string 180 #\x) '()))

(define feed (atom-feed (list gif)))
(check #t (and (string-contains feed "<updated>2026-12-31T02:30:00+01:30</updated>") #t))

;; Rendering another post between draws must not affect a cover.
(define first-print (cover-svg "café-1"))
(define other-print (cover-svg "café-2"))
(check #f (string=? first-print other-print))
(check first-print (cover-svg "café-1"))
(check other-print (cover-svg "café-2"))
