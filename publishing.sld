(define-library (publishing)
  (export absolute article-path summary atom-feed sitemap robots structured-data)
  (import (scheme base) (prismic) (headlines) (only (srfi 180) json-write)
          (only (sxml serializer) srl:sxml->xml-noindent)
          (only (ocotillo python) dot-syntax) (only builtins str)
          (only datetime datetime))
  (begin
    (define (absolute path) (string-append "https://www.call-with.cc" path))
    (define (article-path post) (string-append "/post/" (field post 'uid) "/"))
    (define (summary post)
      (or (excerpt (field post 'excerpt) (field post 'blocks)) (field post 'title)))

    ;; Prismic writes UTC offsets as +0000. Atom expects +00:00.
    (define (timestamp post key)
      (.isoformat (.fromisoformat datetime (str (field post key)))))

    (define (entry post)
      (define url (absolute (article-path post)))
      `(entry (id ,url) (title ,(field post 'title)) (link (@ (href ,url)))
              (published ,(timestamp post 'published))
              (updated ,(timestamp post 'modified))
              ,@(map (lambda (tag) `(category (@ (term ,tag)))) (field post 'tags))
              (summary ,(summary post))))

    (define (atom-feed posts)
      (define (latest rest best)
        (if (null? rest) best
            (let ((date (timestamp (car rest) 'modified)))
              (latest (cdr rest) (if (string>? date best) date best)))))
      (srl:sxml->xml-noindent
        `(feed (@ (xmlns "http://www.w3.org/2005/Atom"))
           (id ,(absolute "/")) (title "call-with.cc")
           (author (name "Julian Herrera"))
           (link (@ (rel "self") (href ,(absolute "/feed.xml"))))
           (link (@ (href ,(absolute "/"))))
           (updated ,(latest posts ""))
           ,@(map entry posts))))

    (define (sitemap posts)
      (srl:sxml->xml-noindent
        `(urlset (@ (xmlns "http://www.sitemaps.org/schemas/sitemap/0.9"))
           (url (loc ,(absolute "/")))
           (url (loc ,(absolute "/filmography/")))
           ,@(map (lambda (post)
                    `(url (loc ,(absolute (article-path post)))
                          (lastmod ,(timestamp post 'modified))))
                  posts))))

    (define robots
      (string-append "User-agent: *\nAllow: /\nSitemap: " (absolute "/sitemap.xml") "\n"))

    (define (structured-data path name description image post)
      (define out (open-output-string))
      (define author `((,(string->symbol "@type") . "Person") (name . "Julian Herrera")))
      (json-write
        `((,(string->symbol "@context") . "https://schema.org")
          (,(string->symbol "@type") . ,(cond (post "BlogPosting")
                                              ((string=? path "/") "Blog")
                                              (else "CollectionPage")))
          (url . ,(absolute path)) (name . ,name) (description . ,description)
          (image . ,(absolute image)) (author . ,author)
          ,@(if post
                `((headline . ,name) (datePublished . ,(timestamp post 'published))
                  (dateModified . ,(timestamp post 'modified))
                  (keywords . ,(list->vector (field post 'tags))))
                '()))
        out)
      ;; Keep CMS text from terminating the HTML script element.
      `(script (@ (type "application/ld+json"))
         ,(.replace (str (get-output-string out)) "<" "\\u003c")))))
