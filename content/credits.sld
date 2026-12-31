;; Production credits and their stills ship together, in display order.
(define-library (content credits)
  (export studio-credits vfx-credits film-stills)
  (import (scheme base))
  (begin
    (define (credit title image . roles)
      `(li
         (img (@ (src ,image) (alt "") (width "64") (height "36") (loading "lazy")))
         (div
           (h3 ,title)
           ,@(if (null? roles) '()
               `((ul ,@(map (lambda (role) `(li ,role)) roles)))))))

    ;; The studio pipeline role applies to every title in this list.
    (define studio
      (list
        (list "Regular Show: The Lost Tapes" "/assets/wb/regular-show-the-lost-tapes.jpg")
        (list "Adventure Time: Fionna and Cake" "/assets/wb/adventure-time-fionna-and-cake.jpg")
        (list "My Adventures with Superman" "/assets/wb/my-adventures-with-superman.jpg")
        (list "Batman: Caped Crusader" "/assets/wb/batman-caped-crusader.jpg")
        (list "Batwheels" "/assets/wb/batwheels.jpg")
        (list "Batman: Knightfall" "/assets/wb/batman-knightfall.jpg")
        (list "Creature Commandos" "/assets/wb/creature-commandos.jpg")
        (list "Harley Quinn" "/assets/wb/harley-quinn.jpg")
        (list "Kite Man: Hell Yeah!" "/assets/wb/kite-man-hell-yeah.jpg")
        (list "Teen Titans Go!" "/assets/wb/teen-titans-go.jpg")
        (list "Tiny Toons Looniversity" "/assets/wb/tiny-toons-looniversity.jpg")
        (list "Velma" "/assets/wb/velma.jpg")
        (list "The Day the Earth Blew Up: A Looney Tunes Movie" "/assets/wb/the-day-the-earth-blew-up-a-looney-tunes-movie.jpg")
        (list "The Lord of the Rings: The War of the Rohirrim" "/assets/wb/the-lord-of-the-rings-the-war-of-the-rohirrim.jpg")
        (list "Merry Little Batman" "/assets/wb/merry-little-batman.jpg")
        (list "Bat-Fam" "/assets/wb/bat-fam.jpg")
        (list "The Amazing World of Gumball" "/assets/wb/the-amazing-world-of-gumball.jpg")))

    (define vfx
      (list
        (list "Sesame Street: 50th Anniversary Special" "/assets/vfx/sesame-50th.webp" "compositor")
        (list "Sesame Street: Catch the Cookie Thief!" "/assets/vfx/catch-the-cookie-thief.webp" "visual effects supervisor" "matchmover" "compositor")
        (list "Sesame Street: Once Upon a Sesame Street Christmas" "/assets/vfx/sesame-street-christmas.webp" "visual effects supervisor" "matchmover" "compositor")
        (list "Sesame Street: Crumby Pictures" "/assets/vfx/crumby-pictures.webp" "visual effects supervisor" "compositor" "matchmover")
        (list "Sesame Street: Elmo the Musical" "/assets/vfx/elmo-the-musical.jpg" "visual effects supervisor" "matchmover" "compositor")
        (list "Kinect Sesame Street TV (Seasons 1 and 2)" "/assets/vfx/kinect-sesame-street.jpg" "visual effects supervisor" "compositor" "matchmover")
        (list "After" "/assets/vfx/after.webp" "visual effects supervisor" "matchmover" "compositor")
        (list "Tim McGraw - Highway Don't Care ft. Taylor Swift" "/assets/vfx/highway-dont-care.jpg" "visual effects supervisor" "matchmover" "compositor")
        (list "Luke Bryan - Move" "/assets/vfx/move.jpg" "visual effects supervisor")
        (list "Sesame Street: Birdwalk Empire" "/assets/vfx/birdwalk-empire.webp" "visual effects supervisor" "compositor" "matchmover")
        (list "Sesame Street: Upside Downton Abbey" "/assets/vfx/upside-downton-abbey.webp" "visual effects supervisor" "compositor")
        (list "Colbie Caillat - We Both Know ft. Gavin DeGraw" "/assets/vfx/we-both-know.jpg" "visual effects supervisor" "matchmover" "compositor")))

    (define (render-credit entry) (apply credit entry))
    (define studio-credits (map render-credit studio))
    (define vfx-credits (map render-credit vfx))
    ;; Use the lead still from each section in display order.
    (define film-stills (map (lambda (group) (cadr (car group))) (list studio vfx)))))
