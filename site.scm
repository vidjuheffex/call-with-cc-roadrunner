;; Initialize one public revision before registering routes or static files.
(import (scheme base) (roadrunner) (roadrunner content) (editorial)
        (prismic) (journal) (headlines)
        (only (srfi 1) delete-duplicates) (only (srfi 132) list-sort))

(define cms (prismic "call-with-cc"))
(define posts (map read-post (documents cms "post")))
(define films (map read-film (documents cms "production")))
(prepare-assets! posts films)

;; Studio pipeline work spans productions. Keep the role at the studio level.
(define wb-productions
  '(("Regular Show: The Lost Tapes" . "/assets/wb/regular-show-the-lost-tapes.jpg")
    ("Adventure Time: Fionna and Cake" . "/assets/wb/adventure-time-fionna-and-cake.jpg")
    ("My Adventures with Superman" . "/assets/wb/my-adventures-with-superman.jpg")
    ("Batman: Caped Crusader" . "/assets/wb/batman-caped-crusader.jpg")
    ("Batwheels" . "/assets/wb/batwheels.jpg")
    ("Batman: Knightfall" . "/assets/wb/batman-knightfall.jpg")
    ("Creature Commandos" . "/assets/wb/creature-commandos.jpg")
    ("Harley Quinn" . "/assets/wb/harley-quinn.jpg")
    ("Kite Man: Hell Yeah!" . "/assets/wb/kite-man-hell-yeah.jpg")
    ("Teen Titans Go!" . "/assets/wb/teen-titans-go.jpg")
    ("Tiny Toons Looniversity" . "/assets/wb/tiny-toons-looniversity.jpg")
    ("Velma" . "/assets/wb/velma.jpg")
    ("The Day the Earth Blew Up: A Looney Tunes Movie" . "/assets/wb/the-day-the-earth-blew-up-a-looney-tunes-movie.jpg")
    ("The Lord of the Rings: The War of the Rohirrim" . "/assets/wb/the-lord-of-the-rings-the-war-of-the-rohirrim.jpg")
    ("Merry Little Batman" . "/assets/wb/merry-little-batman.jpg")
    ("Bat-Fam" . "/assets/wb/bat-fam.jpg")
    ("The Amazing World of Gumball" . "/assets/wb/the-amazing-world-of-gumball.jpg")))

(define (uid post) (field post 'uid))
(define (title post) (field post 'title))
(define (date post) (field post 'date))
(define (hero post) (field post 'hero))
(define (alt post) (field post 'alt))
(define (blocks post) (field post 'blocks))
(define (blank? text) (string=? text ""))
(define (label text fallback) (if (blank? text) fallback text))
(define (by-uid slug)
  (let loop ((xs posts))
    (cond ((null? xs) #f)
          ((string=? slug (uid (car xs))) (car xs))
          (else (loop (cdr xs))))))

(define months '#("Jan" "Feb" "Mar" "Apr" "May" "Jun" "Jul" "Aug" "Sep" "Oct" "Nov" "Dec"))
(define (published post)
  (let ((s (date post)))
    `(time (@ (datetime ,s))
       ,(vector-ref months (- (string->number (substring s 5 7)) 1)) " "
       ,(number->string (string->number (substring s 8 10))) ", " ,(substring s 0 4))))

(define (tags post) (field post 'tags))
(define archive-tags
  (list-sort string<? (delete-duplicates (apply append (map tags posts)))))

(define (cover post)
  (label (hero post) (string-append "/assets/covers/" (uid post) ".svg")))

;; Only the two supported, public Prismic video embeds become actual elements.
;; Other markup stays escaped text inside the CommonMark reader.
(define (article-body parts)
  (append (markdown->sxml (car parts))
          (if (null? (cdr parts)) '()
              (cons `(video (@ (controls "") (loop "") (muted "") (playsinline "")
                               (preload "metadata") (src ,(cadr parts))) "")
                    (article-body (cddr parts))))))

(define-app site
  (static-route "/assets" "assets")
  (styles editorial)
  (define (link post) (url-for article (uid post)))
  (define (layout name active image content)
    `(html (@ (lang "en"))
       (head (meta (@ (charset "utf-8")))
             (meta (@ (name "viewport") (content "width=device-width, initial-scale=1")))
             (title ,name " | call-with.cc")
             (meta (@ (name "description") (content "Julian Herrera on programming, photography and visual effects.")))
             (meta (@ (property "og:title") (content ,name)))
             ,@(if image `((meta (@ (property "og:image") (content ,image)))) '())
             (link (@ (rel "icon") (href "/assets/syntax.svg") (type "image/svg+xml"))))
       (body
         (header (@ (class "wrap mast"))
           (a (@ (class "brand") (href ,(url-for index)))
              "call-with" (span ".") "cc")
           (span (@ (class "author")) "Julian Herrera")
           (nav (@ (aria-label "Main"))
             (a (@ (href ,(url-for index)) ,@(if (eq? active 'writing) '((aria-current "page")) '())) "Writing")
             (a (@ (href ,(url-for filmography)) ,@(if (eq? active 'films) '((aria-current "page")) '())) "Filmography")
             (a (@ (class "search-link") (aria-label "Search writing")
                   (href ,(string-append (url-for index) "#search"))) (span ""))))
         ,content
         (footer (@ (class "wrap"))
           (span "© Julian Herrera") (a (@ (href "#top")) "Back to top ↑")))))

  (define (meta-line post)
    `(div (@ (class "meta"))
       ,@(map (lambda (tag) `(span (@ (class "tag")) ,tag)) (tags post))
       ,(published post)))

  (define (card post)
    `(a (@ (class "card") (href ,(link post))
           ,@(if (eq? post (car posts)) '((data-featured "true")) '()))
       (div (@ (class "frame"))
         (img (@ (src ,(cover post)) (alt "") (loading "lazy"))))
       ,(meta-line post) (h3 ,(title post))))

  (define (feature post)
    `(a (@ (class "feature") (href ,(link post)))
       (div (@ (class "feature-copy"))
         ,(meta-line post)
         (h1 ,@(headline (field post 'headline)))
         ,@(let ((summary (excerpt (field post 'excerpt) (blocks post))))
             (if summary `((p ,summary)) '()))
         (span (@ (class "read")) "Read essay " (span "↗")))
       (div (@ (class "frame"))
         (img (@ (src ,(cover post)) (alt "") (fetchpriority "high"))))))

  (define-page (index)
    (layout "Writing" 'writing #f
      `(main (@ (class "wrap home"))
         ,(feature (car posts))
         (section (@ (id "archive"))
           (div (@ (class "tools"))
             (h2 "Archive")
             (div (@ (class "filters") (role "group") (aria-label "Filter by tag") (hidden ""))
               ,@(map (lambda (name) `(button (@ (type "button")) ,name))
                      (cons "All" archive-tags))))
           (div (@ (class "query") (hidden ""))
             (input (@ (id "search") (type "search") (placeholder "Search titles and tags…")
                       (aria-label "Search titles and tags")))
             (button (@ (type "button")) "Close ×"))
           (p (@ (class "empty") (role "status") (hidden "")) "No essays match that search.")
           (div (@ (class "cards")) ,@(map card posts)))
         (script (@ (src "/assets/archive.js") (defer "")) ""))))

  (define-page (article request) "/post/{uid}"
    (let ((post (by-uid (request-path-param request "uid"))))
      (if post
        (layout (title post) 'writing
          (and (not (blank? (hero post)))
               (field post 'original))
          `(main (@ (class "wrap story"))
             ,(meta-line post) (h1 ,@(headline (field post 'headline)))
             (div (@ (class "byline")) "By Julian Herrera")
             ,@(if (blank? (hero post)) '()
                 `((img (@ (class "hero") (src ,(hero post)) (alt ,(label (alt post) (title post)))))))
             (article ,@(article-body (blocks post)))
             (a (@ (class "read") (href ,(url-for index))) "← All writing")))
        (text-response "Not found" 404))))
  (static-paths (map link posts))

  ;; Stills identify the work. Each credit reads as a single list entry.
  (define (credit title image roles)
    `(li
       ,@(if (blank? image) '()
           `((img (@ (src ,image) (alt "") (width "64") (height "36") (loading "lazy")))))
       (div
         (h3 ,title)
         ,@(if (null? roles) '()
             `((ul ,@(map (lambda (role) `(li ,role)) roles)))))))

  (define (studio-credit entry)
    (credit (car entry) (cdr entry) '()))

  (define (production film)
    (credit (field film 'title) (field film 'image) (field film 'roles)))

  (define-page (filmography)
    (layout "Filmography" 'films #f
      `(main (@ (class "wrap films"))
         (h1 "Filmography")
         (div (@ (class "credits"))
           (section (@ (aria-labelledby "wb"))
             (div
               (h2 (@ (id "wb")) "Warner Bros. Animation")
               (p "Senior Pipeline Engineer"))
             (ul ,@(map studio-credit wb-productions)))
           (section (@ (aria-labelledby "vfx"))
             (div (h2 (@ (id "vfx")) "Visual effects"))
             (ul ,@(map production films))))))))
(serve site)
