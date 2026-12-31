;; Initialize one public revision before registering routes or static files.
(import (scheme base) (roadrunner) (roadrunner content)
        (content prismic) (content journal) (content credits)
        (components covers) (components headlines) (components reading)
        (styles editorial) (publishing metadata) (publishing social)
        (only (srfi 1) delete-duplicates) (only (srfi 132) list-sort))

(define posts (map read-post (prismic "call-with-cc" "post")))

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

;; Landscape photos and animated demonstrations benefit from the whole
;; column. Keep generated prints, small logos and portraits beside the text.
(define (wide-cover? post)
  (let* ((size (field post 'dimensions))
         (width (field size 'width))
         (height (field size 'height)))
    (and (not (blank? (hero post)))
         (>= width 560)
         (or (>= (* 2 width) (* 3 height))
             (and (>= width 800) (> width height) (field post 'animated?))))))

(prepare-assets! posts wide-cover?)

;; Only the two supported, public Prismic video embeds become actual elements.
;; Other markup stays escaped text inside the CommonMark reader.
(define (article-body parts)
  (append (markdown->sxml (car parts))
          (if (null? (cdr parts)) '()
              (cons `(video (@ (controls "") (loop "") (muted "") (playsinline "")
                               (preload "metadata") (src ,(cadr parts))) "")
                    (article-body (cddr parts))))))

(define (xml-response mime body)
  (make-response 200 (list (cons "Content-Type" (string-append mime "; charset=utf-8"))) body))

(define (article-preview post)
  (cons (string->symbol (article-path post))
        (social-card (headline (field post 'headline)) (tags post)
                     (published post) (list (cover post)))))

(save-bytes ".cache/journal.svg" (string->utf8 (cover-svg "call-with.cc")))
(save-bytes "assets/covers/ocotillo-scheme.svg" (string->utf8 (cover-svg "ocotillo-scheme")))
(define previews
  (render-cards
    (append
      (list
        (cons (string->symbol "/")
              (social-card '("Writing " (em "&") " photographs") '("Journal") ""
                           '("/.cache/journal.svg")))
        (cons (string->symbol "/scheme/")
              (social-card '("Ocotillo " (em "Scheme")) '("Open source") ""
                           '("/assets/covers/ocotillo-scheme.svg")))
        (cons (string->symbol "/filmography/")
              (social-card '("Filmography") '("Animation" "Visual effects") "" film-stills)))
      (map article-preview posts))))

(define-app site
  (static-route "/assets" "assets")
  (styles editorial)
  (get "/feed.xml" (lambda (request) (xml-response "application/atom+xml" (atom-feed posts))))
  (get "/sitemap.xml" (lambda (request) (xml-response "application/xml" (sitemap posts))))
  (get "/robots.txt" (lambda (request) (text-response robots)))
  (define (link post) (url-for article (uid post)))
  (define (layout name active post content)
    (define films? (eq? active 'films))
    (define path (cond (post (article-path post))
                       ((eq? active 'scheme) "/scheme/")
                       (films? "/filmography/") (else "/")))
    (define image (cdr (assq (string->symbol path) previews)))
    (define description
      (cond (post (summary post))
            ((eq? active 'scheme) "Ocotillo Scheme, its browser playground, and libraries for web development, reactive interfaces, 3D graphics and production tracking.")
            (films? "Julian Herrera’s pipeline engineering and visual effects credits across animation, television and film.")
            (else "Julian Herrera on programming, photography and visual effects.")))
    `(html (@ (lang "en"))
       (head (meta (@ (charset "utf-8")))
             (meta (@ (name "viewport") (content "width=device-width, initial-scale=1")))
             (link (@ (rel "preload") (as "font") (type "font/woff2") (crossorigin "anonymous")
                      (href "/assets/fonts/newsreader-latin-wght-normal.woff2")))
             (title ,name " | call-with.cc")
             (link (@ (rel "alternate") (type "application/atom+xml")
                      (title "call-with.cc") (href "/feed.xml")))
             ,@(if (eq? active 'missing)
                   '((meta (@ (name "robots") (content "noindex"))))
                   (cons (structured-data path name description image post)
                         (share-head path image (if post name (string-append name " by Julian Herrera"))
                                     description post)))
             (link (@ (rel "icon") (href "/assets/syntax.svg") (type "image/svg+xml"))))
       (body
         (header (@ (class "wrap mast"))
           (a (@ (class "brand") (href ,(url-for index)))
              "call-with" (span ".") "cc")
           (span (@ (class "author")) "Julian Herrera")
           (nav (@ (aria-label "Main"))
             (a (@ (href ,(url-for index)) ,@(if (eq? active 'writing) '((aria-current "page")) '())) "Writing")
             (a (@ (href ,(url-for ecosystem)) ,@(if (eq? active 'scheme) '((aria-current "page")) '())) "Scheme")
             (a (@ (href ,(url-for filmography)) ,@(if (eq? active 'films) '((aria-current "page")) '())) "Filmography")
             (a (@ (class "search-link") (aria-label "Search writing")
                   (href ,(string-append (url-for index) "#search"))) (span ""))))
         ,content
         (footer (@ (class "wrap"))
           (span "© Julian Herrera") (a (@ (href "/feed.xml")) "Feed") (a (@ (href "#top")) "Back to top ↑")))))

  (define (meta-line post)
    `(div (@ (class "meta"))
       ,@(map (lambda (tag) `(span (@ (class "tag")) ,tag)) (tags post))
       ,(published post)))

  ;; Each preview is plain text, so links in the opening paragraph
  ;; never become nested links inside an archive entry.
  (define (summary-line post extract)
    (let ((summary (extract (field post 'excerpt) (blocks post))))
      (if summary `((p ,summary)) '())))

  (define (card post)
    `(a (@ (class ,(if (wide-cover? post) "card wide" "card")) (href ,(link post))
           ,@(if (eq? post (car posts)) '((data-featured "true")) '()))
       ,(meta-line post)
       (h3 ,(title post))
       (div (@ (class "frame"))
         ,(let ((src (field post 'thumbnail)))
            (if (blank? src)
                `(img (@ (src ,(cover post)) (width "960") (height "640") (alt "") (loading "lazy")))
                `(img (@ (src ,src) (alt "") (loading "lazy")
                         ,@(image-attributes src "(max-width: 640px) 26vw, (max-width: 990px) 44vw, min(28vw, 400px)"))))))
       ,@(summary-line post archive-excerpt)))

  (define (feature post)
    `(a (@ (class "feature") (href ,(link post)))
       (div (@ (class "feature-copy"))
         ,(meta-line post)
         (h1 ,@(headline (field post 'headline)))
         ,@(summary-line post excerpt)
         (span (@ (class "read")) "Read essay " (span "↗")))
       (div (@ (class "frame"))
         (img (@ (src ,(cover post)) (alt "") (fetchpriority "high")
                 ,@(image-attributes (cover post) "(max-width: 760px) 91vw, min(47vw, 689px)"))))))

  (define (missing-page)
    (layout "Page not found" 'missing #f
      `(main (@ (class "wrap story"))
         (div (@ (class "meta")) "404")
         (h1 "Page not found")
         (p "The link may be out of date. Try the archive or search by title or tag.")
         (a (@ (class "read") (href ,(string-append (url-for index) "#archive"))) "← Browse the archive"))))

  ;; The static host supplies the 404 status when serving this file.
  (define-page (missing) "/404.html" (missing-page))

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
          post
          `(main (@ (class "wrap story"))
             ,(meta-line post) (h1 ,@(headline (field post 'headline)))
             (div (@ (class "byline")) "By Julian Herrera")
             ,@(if (blank? (hero post)) '()
                 `((img (@ (class "hero") (src ,(hero post)) (alt ,(label (alt post) (title post)))
                           (fetchpriority "high") ,@(image-attributes (hero post) "min(91vw, 900px)")))))
             (article ,@(reading-blocks (article-body (blocks post))))
             (a (@ (class "read") (href ,(url-for index))) "← All writing")))
        (sxml-response (missing-page) 404))))
  (static-paths (map link posts))

  ;; Each project publishes its own Pages site outside this export.
  (define (project-links name repo)
    (let ((root (absolute (string-append "/" repo "/"))))
      `(div (@ (class "project-links"))
         ,@(if (string=? repo "ocotillo")
               `((a (@ (href ,root)) "Try in browser ↗")) '())
         (a (@ (href ,(if (string=? repo "ocotillo") (string-append root "docs/") root))
               (aria-label ,(string-append name " documentation"))) "Docs")
         (a (@ (href ,(string-append "https://github.com/vidjuheffex/" repo))
               (aria-label ,(string-append name " on GitHub"))) "GitHub"))))

  (define (library name slug description)
    `(li (h3 ,name) (p ,description)
         ,(project-links name (string-append "ocotillo-" slug))))

  (define-page (ecosystem) "/scheme"
    (layout "Ocotillo Scheme" 'scheme #f
      `(main (@ (class "wrap ecosystem"))
         (div (@ (class "language"))
           (div
             (h1 "Ocotillo " (em "Scheme"))
             (p "Ocotillo is my implementation of R7RS Scheme. It compiles to Python and JavaScript. I use it to build this site, right down to the stylesheets and the artwork you see here.")
             ,(project-links "Ocotillo" "ocotillo"))
           (img (@ (src "/assets/covers/ocotillo-scheme.svg") (alt ""))))
         (h2 (@ (id "libraries")) "Libraries")
         (ul (@ (aria-labelledby "libraries"))
           ,(library "Roadrunner" "roadrunner" "Write server routes and browser interactions in Scheme, or export a static site like this one.")
           ,(library "CSS" "css" "Build stylesheets with Scheme procedures and reuse the same rules across components.")
           ,(library "Reactive" "reactive" "Connect changing values to browser controls or Qt widgets, with undo and redo.")
           ,(library "Bamboo" "bamboo" "Build 3D scenes with Panda3D, from vertex data to materials and shaders.")
           ,(library "Shotgun" "shotgun" "Query ShotGrid for shots, assets and tasks through its Python API."))
         (h2 (@ (id "editor-tools")) "Editor tools")
         (ul (@ (aria-labelledby "editor-tools"))
           (li (h3 "Quiver")
               (p "Move the cursor over a name in Emacs to see arrows connecting its definition to its uses. Works with Ocotillo’s language server through Eglot or lsp-mode.")
               (div (@ (class "project-links"))
                 (a (@ (href "https://github.com/vidjuheffex/quiver/blob/main/docs/quiver-demo.gif")
                       (aria-label "Quiver demo in Emacs")) "Demo")
                 (a (@ (href "https://github.com/vidjuheffex/quiver")
                       (aria-label "Quiver on GitHub")) "GitHub"))))
         (h2 (@ (id "community")) "Community")
         (ul (@ (aria-labelledby "community"))
           (li (h3 "Scheme Discord")
               (p "Whatever flavor of Scheme you use, join the conversation and ask questions. For Ocotillo, head to its dedicated channel.")
               (div (@ (class "project-links"))
                 (a (@ (href "https://discord.gg/ZcTYrdx")
                       (aria-label "Join the Scheme Discord")) "Join ↗")))))))

  (define-page (filmography)
    (layout "Filmography" 'films #f
      `(main (@ (class "wrap films"))
         (h1 "Filmography")
         (div (@ (class "credits"))
           (section (@ (aria-labelledby "wb"))
             (div
               (h2 (@ (id "wb")) "Warner Bros. Animation")
               (p "Senior Pipeline Engineer"))
             (ul ,@studio-credits))
           (section (@ (aria-labelledby "vfx"))
             (div (h2 (@ (id "vfx")) "Visual effects"))
             (ul ,@vfx-credits)))))))
(serve site)
