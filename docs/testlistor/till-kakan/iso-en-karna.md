# ISO med bara imagens kärna (efter nästa ISO-bygge)
- ISO-bygget lyckades
  kör: python3 /usr/share/goblincakes/ai/buildstatus.py 2>&1 | head -20; curl -s https://github.com/Kaytho-git/goblincakes/releases/download/iso/goblincakes-iso.json | head -c 600
  väntat: listan nämner live-base (den vanliga ISO:n) med ett datum 2026-11-29 eller senare
- Live-USB:n startar
  fråga: Gör en USB med GOBLINCAKES USB (vanliga ISO:n) och starta en dator från den. Kommer du till GOBLINCAKES skrivbord med "Installera GOBLINCAKES"? Ja = allt bra, annars skriv var det stannade.
