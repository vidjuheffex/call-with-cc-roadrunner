;; Production credits and their stills ship together, in display order.
(define-library (credits)
  (export studio-credits vfx-credits)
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
    (define studio-credits
      (list
        (credit "Regular Show: The Lost Tapes" "/assets/wb/regular-show-the-lost-tapes.jpg")
        (credit "Adventure Time: Fionna and Cake" "/assets/wb/adventure-time-fionna-and-cake.jpg")
        (credit "My Adventures with Superman" "/assets/wb/my-adventures-with-superman.jpg")
        (credit "Batman: Caped Crusader" "/assets/wb/batman-caped-crusader.jpg")
        (credit "Batwheels" "/assets/wb/batwheels.jpg")
        (credit "Batman: Knightfall" "/assets/wb/batman-knightfall.jpg")
        (credit "Creature Commandos" "/assets/wb/creature-commandos.jpg")
        (credit "Harley Quinn" "/assets/wb/harley-quinn.jpg")
        (credit "Kite Man: Hell Yeah!" "/assets/wb/kite-man-hell-yeah.jpg")
        (credit "Teen Titans Go!" "/assets/wb/teen-titans-go.jpg")
        (credit "Tiny Toons Looniversity" "/assets/wb/tiny-toons-looniversity.jpg")
        (credit "Velma" "/assets/wb/velma.jpg")
        (credit "The Day the Earth Blew Up: A Looney Tunes Movie" "/assets/wb/the-day-the-earth-blew-up-a-looney-tunes-movie.jpg")
        (credit "The Lord of the Rings: The War of the Rohirrim" "/assets/wb/the-lord-of-the-rings-the-war-of-the-rohirrim.jpg")
        (credit "Merry Little Batman" "/assets/wb/merry-little-batman.jpg")
        (credit "Bat-Fam" "/assets/wb/bat-fam.jpg")
        (credit "The Amazing World of Gumball" "/assets/wb/the-amazing-world-of-gumball.jpg")))

    (define vfx-credits
      (list
        (credit "Sesame Street: 50th Anniversary Special" "/assets/vfx/sesame-50th.webp" "compositor")
        (credit "Sesame Street: Catch the Cookie Thief!" "/assets/vfx/catch-the-cookie-thief.webp" "visual effects supervisor" "matchmover" "compositor")
        (credit "Sesame Street: Once Upon a Sesame Street Christmas" "/assets/vfx/sesame-street-christmas.webp" "visual effects supervisor" "matchmover" "compositor")
        (credit "Sesame Street: Crumby Pictures" "/assets/vfx/crumby-pictures.webp" "visual effects supervisor" "compositor" "matchmover")
        (credit "Sesame Street: Elmo the Musical" "/assets/vfx/elmo-the-musical.jpg" "visual effects supervisor" "matchmover" "compositor")
        (credit "Kinect Sesame Street TV (Seasons 1 and 2)" "/assets/vfx/kinect-sesame-street.jpg" "visual effects supervisor" "compositor" "matchmover")
        (credit "After" "/assets/vfx/after.webp" "visual effects supervisor" "matchmover" "compositor")
        (credit "Tim McGraw - Highway Don't Care ft. Taylor Swift" "/assets/vfx/highway-dont-care.jpg" "visual effects supervisor" "matchmover" "compositor")
        (credit "Luke Bryan - Move" "/assets/vfx/move.jpg" "visual effects supervisor")
        (credit "Sesame Street: Birdwalk Empire" "/assets/vfx/birdwalk-empire.webp" "visual effects supervisor" "compositor" "matchmover")
        (credit "Sesame Street: Upside Downton Abbey" "/assets/vfx/upside-downton-abbey.webp" "visual effects supervisor" "compositor")
        (credit "Colbie Caillat - We Both Know ft. Gavin DeGraw" "/assets/vfx/we-both-know.jpg" "visual effects supervisor" "matchmover" "compositor")))))
