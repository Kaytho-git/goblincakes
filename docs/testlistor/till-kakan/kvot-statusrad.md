# Kvoten från Claude Code och Codex
- Hjälparen finns
  kör: ls -l /usr/libexec/goblincakes-claude-statusline
  väntat: filen finns och är körbar (x i rättigheterna)
- Koppla Claude
  fråga: Klicka på kvoten i toppfältet (eller KVOT i Goblin AI/Dashboard) och tryck på Koppla Claude. Försvann knappen, och står det att siffran kommer efter nästa svar? Ja = bra.
- Statusraden är inlagd
  kör: grep -A3 statusLine ~/.claude/settings.json
  väntat: en rad med goblincakes-claude-statusline
- Raden i Claude Code
  fråga: Starta Claude Code i en terminal, skriv "hej" och vänta på svaret. Står kvoten längst ner, t.ex. "5 h 34 % · Vecka 61 %", och är det samma siffror som /usage visar? Ja = bra.
- Siffran i kvotrutan
  kör: /usr/libexec/goblincakes-quota
  väntat: tjänsten claude har windows med "5 h" och "Vecka" i procent och tomt error
- Rutan ser bra ut
  fråga: Öppna kvotrutan igen. Visar den samma siffror, och ser alla texter bra ut? Ja = allt bra, annars skriv var.
- Tid före VS Code-provet
  kör: date +%T; stat -c '%y' ~/.cache/goblincakes/claude-rate.json
  väntat: två tider skrivs ut (den andra är när Claudes siffra sparades senast)
- VS Code
  fråga: Vänta en minut, skriv något till Claude Code-tillägget i VS Code och vänta på svaret. Använd inte Claude Code i terminalen under tiden. Svara ja när det är klart.
- Kom siffran från VS Code
  kör: date +%T; stat -c '%y' ~/.cache/goblincakes/claude-rate.json
  väntat: den andra tiden är nyare än i punkten "Tid före VS Code-provet". Är den oförändrad kör tillägget inte statusraden: skriv det som FEL så att Claude vet det.
- Codex-kvoten
  kör: /usr/libexec/goblincakes-quota
  väntat: tjänsten codex har source "live", minst ett fönster i windows och tomt error. Står det source "log" svarade inte Codex-programmet: skriv det som FEL. "inte inloggad i Codex" är OK bara om användaren inte använder Codex.
- Codex-siffran stämmer
  fråga: Starta Codex i en terminal och skriv /status. Är det samma siffror som kvotrutan visar för ChatGPT/Codex? Ja = bra. Skriv "hoppa" om du inte använder Codex.
