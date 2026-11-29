# Bara en kärna i imagen (efter nästa image)
- En enda kärnmapp med kärna i
  kör: ls -d /usr/lib/modules/*/; ls /usr/lib/modules/*/vmlinuz; uname -r
  väntat: exakt en mapp under /usr/lib/modules, den har vmlinuz, och den är samma version som uname -r visar (på alla varianter)
- Uppdateringsrutan nämner ingen kärna som inte finns
  kör: cat ~/.cache/goblincakes/updates.json; ls /usr/lib/modules
  väntat: om updates.json har en rad "Ny Linux-kärna X" ska X vara en högre version än den som körs (uname -r) – aldrig 7.3.6 när kärnan i mappen är 7.3.4; ingen sådan rad är också rätt
