# Karta över GOBLINCAKES – för Goblin AI

Hur GOBLINCAKES delar hänger ihop: vad varje del gör, vilka filer, hjälpprogram, tjänster och loggar den har,
hur man kollar den och vanliga fel. Läses av verktyget `goblincakes`. En del per `##`, `Ord:` = vad man kan
kalla delen. `Kontroll:` = ett kommando som bara läser – verktyget kör det och skickar med svaret (och säger
till om en GOBLINCAKES-sökväg i svaret inte finns). Håll varje del kort – detaljer står i koden.

## Allmänt: så felsöker du GOBLINCAKES
Ord: felsöka, fungerar inte, syns inte, trasig, slutat, system, atomiskt, rollback, logg, journal
- Systemet är atomiskt: allt under /usr är skrivskyddat och byts ut vid varje uppdatering. Det går inte att ändra där.
- Användarens egna kopior går före systemets: en widget i ~/.local/share/plasma/plasmoids/<id>/ används i stället
  för /usr/share/plasma/plasmoids/<id>/, ett KWin-skript i ~/.local/share/kwin/scripts/ före /usr/share/kwin/scripts/,
  en tjänst i ~/.config/systemd/user/ före /usr/lib/systemd/user/. Finns en egen kopia är det den som gäller – och
  den som kan vara fel. Jämför den med systemets: `diff /usr/share/... ~/.local/share/...`.
- GOBLINCAKES egna fönster (Config, Goblin AI, GoblinRecorder, Dashboard, GoblinAmp, GoblinShare, goblin graph,
  Avinstallera, lagmätaren, röstrutan) laddar sin QML från en kopia i ~/.cache/goblincakes/qml-src/<nyckel>/ (görs
  om av sig själv när imagen ändrats – /usr/share/goblincakes/qmlcache.py). Ett fönster som ser gammalt/trasigt ut
  efter en uppdatering: ta bort ~/.cache/goblincakes/qml-src och öppna fönstret igen (det är bara en kopia).
- Fönstren delar sin startkod: /usr/share/goblincakes/goblinapp.py (QML-kopian, färgvalet, säsongsloggan). Startar
  inget av fönstren (Config, Goblin AI, GoblinShare …) och felet nämner goblinapp: kör t.ex. `goblincakes-config` i en
  terminal och läs felet – det gäller alla fönster samtidigt. Storleken sköts av qml/Goblin/Zoom.qml (inget
  QT_SCALE_FACTOR): 94 % i startstorlek, lite större maximerat, ca 17 % större på en 1440p-skärm.
- Inställningar: ~/.config/goblincakes/ (en fil per program). Tillstånd och flaggor: ~/.local/state/goblincakes/.
  Data: ~/.local/share/goblincakes/.
- Hjälpprogrammen /usr/libexec/goblincakes-* går att köra för hand för att se vad de svarar.
- Loggar: `journalctl --user -u <tjänst> -n 50` för användartjänster, `journalctl --user -b -p warning` för allt i
  sessionen. Plasmas widgetar och toppfält loggar under `plasma-plasmashell`.
- Ordning: 1) vad ska delen göra, 2) kör/läs det den bygger på (hjälpprogram, fil, tjänst), 3) jämför med vad
  koden förväntar sig (sökvägar, namn), 4) rätta det som skiljer – bara i användarens egna filer.
- En omstart är ingen förklaring: föreslå den först när du har hittat och rättat det som var fel.
- Står det FINNS INTE vid en sökväg i kontrollen: den filen eller det programmet saknas – jämför stavningen
  med de som finns (`ls`), det är oftast felet.
- Tillbaka till förra systemet efter en dålig uppdatering: `rpm-ostree rollback` och starta om.
- "'lazy_import' object is not callable" i ett av GOBLINCAKES fönster = Python 3.15 (Fedora 45) + PySide6: koden
  skriver `modul.Namn` på ett namn Python importerar lat (t.ex. `concurrent.futures.ThreadPoolExecutor`). Det sitter i
  imagens kod (/usr, skrivskyddat) – du kan inte laga det. Skicka vidare till Claude med fönstrets namn, vad man
  klickade på och felraden. (GoblinAmps GENRER rättades så 21 nov; tools/check.py stoppar nya.)

## Toppfältet: widgeten Spelas nu
Ord: toppfält, toppfältet, panel, widget, spelas nu, nowplaying, batteri, laddning, mus, musen, headset, tangentbord, handkontroll, musik, discord röst, steam nedladdning, kakans steg
- Det som syns mitt i toppfältet: öppna program, musik som spelas (MPRIS), Discord-röstkanal, Steams nedladdning
  och shaders, vad Goblin AI gör (stegen) och batteriet i trådlösa enheter (mus, headset, tangentbord, handkontroll).
- Kod: /usr/share/plasma/plasmoids/org.goblincakes.nowplaying/contents/ui/main.qml (QML). En egen kopia i
  ~/.local/share/plasma/plasmoids/org.goblincakes.nowplaying/ används i stället om den finns.
- Widgeten kör hjälpprogram med fasta sökvägar (egenskaper i main.qml, t.ex. `batteryCommand`):
  - batteri: /usr/libexec/goblincakes-device-battery – skriver en JSON-lista, t.ex.
    `[{"kind": "mouse", "name": "…", "percent": 75, "charging": false}]` (läser UPower; Logitech med sladd och Pulsar-möss frågas direkt). Var 30:e sekund.
  - Discord-röst: /usr/libexec/goblincakes-discord-voice
  - Goblin AI:s steg: /usr/libexec/goblincakes-ai-activity
- Kolla: kör hjälpprogrammet för hand – svarar det rätt? Läs sedan sökvägen i widgetens main.qml (även den egna
  kopian) och jämför exakt med programmets namn: `grep -n Command <main.qml>` och `ls /usr/libexec/goblincakes-*`.
  Är programmet rätt men inget syns, ligger felet i widgeten.
- En ändrad widget läses in först efter `systemctl --user restart plasma-plasmashell` (toppfältet blinkar till).
Kontroll: `/usr/libexec/goblincakes-device-battery`
Kontroll: `grep -n 'Command:' /usr/share/plasma/plasmoids/org.goblincakes.nowplaying/contents/ui/main.qml ~/.local/share/plasma/plasmoids/org.goblincakes.nowplaying/contents/ui/main.qml`
- Enheter utan batteri i UPower (många sladdade headset) syns inte – det är inget fel.
- Pulsar-möss (t.ex. ZywOo The Chosen X, med sladd eller dongel) syns aldrig i UPower – hjälpprogrammet frågar musen själv (kommando 180 på dess tillverkargränssnitt). Avstängd mus bakom donglen = syns inte, inget fel. Behörigheten: `/usr/lib/udev/rules.d/60-goblincakes-pulsar.rules` (kolla `ls -l /dev/hidraw*` – musens ska ha `+`).
- Efter en full laddning visar widgeten 100 % fast musen själv säger t.ex. 91 % – avsiktligt: musens första
  siffra efter laddningen sparas som topp i ~/.cache/goblincakes/device-battery.json och räknas om till 100 %
  (ner till 50 %, under det visas musens egen siffra). Skiljer sig siffran från G HUB/upower är det inget fel.

## Toppfältet: uppdateringspilen och uppdateringar
Ord: startmenyn, grub, latest, backup, uppdatering, uppdatera, update, grön pil, pilen, goblin update, automatiska uppdateringar, ny version, stäng av, rpm-ostree, flatpak
- Grön pil i toppfältet = något nytt (ny GOBLINCAKES-version, en som hämtas, en som väntar på omstart, Flatpaks).
  Widget: /usr/share/plasma/plasmoids/org.goblincakes.updates. Den läser ~/.cache/goblincakes/updates.json som
  /usr/libexec/goblincakes-updates check skriver (tjänsten/timern goblincakes-updates, 2,5 min efter inloggning och var 4:e timme – tills dess visar pilen förra svaret).
- `goblin update` uppdaterar allt (systemet, Flatpaks, AppImages, Discord, Proton, firmware); `--only <del>` en del.
  Firmware som datorn redan nekat (fwupdmgr get-history: misslyckad, samma version) hoppas över tyst – t.ex. Lenovos
  som vägrar Microsofts nya Secure Boot-nyckel (KEK 2023); en ny version provas igen. Kolla: `fwupdmgr get-history`.
- Automatiska uppdateringar: reglage i Config → Uppdatera. Under spel väntar de (spelläget).
- Uppdatera och stäng av ("uppdatera när bygget är klart och stäng sen av datorn"): `goblin update --stäng-av` (Tillåt-kort; = Config → Uppdatera och stäng av) – väntar på bygget som pågår, uppdaterar, väntar på spel, stänger av efter två minuter med Avbryt; aldrig om något misslyckas. En bevakning gör inte detta (bara en notis). Avbryt: `goblin update --avbryt`. Läge: /usr/libexec/goblincakes-update-poweroff status, logg ~/.local/state/goblincakes/update-poweroff.log.
- Bakgrundsjobben ger plats åt användaren (för hårddiskar): Flatpaks automatiska uppdatering (flatpak-system-update/
  flatpak-user-update) körs 20 min efter start eller 04:00, med lägsta disk- och processorprioritet; `flatpak repair`
  bara en gång i veckan (/usr/libexec/goblincakes-idle-jobs repair, stämpel /var/lib/goblincakes/idle-jobs/ resp.
  ~/.local/state/goblincakes/idle-jobs/). Fedoras programlista och manualsidor (fedora-atomic-desktop-appstream-cache-refresh,
  -mandb-update) byggs bara om när imagen ändrats ("Skipped due to 'exec-condition'" i journalen = rätt). Tilläggsfilerna:
  /usr/lib/systemd/{system,user}/<tjänst>.d/goblincakes-*.conf. Kolla: `systemctl list-timers`, `systemd-analyze blame`.
- "Ny Linux-kärna X" för en hämtad version: kärnan läses ur den mapp i dess /usr/lib/modules som har vmlinuz (högsta versionen); en mapp utan vmlinuz räknas inte (bygget tar bort sådana: remove-stray-kernels.sh). Kolla: `ls /usr/lib/modules/*/vmlinuz`.
- Startmenyn (när datorn startar): "GOBLINCAKES <datum> (Latest)" = den senaste versionen, startar av sig själv; "(Backup)" = den
  förra. /usr/libexec/goblincakes-boot-names (tjänsten goblincakes-boot-names, vid start och avstängning) sätter texten i
  /boot/loader/entries – ostree skriver bara om den när kärnan byts. Fel datum där = bara texten, inte versionen som startar.
  Kolla: `grep title /boot/loader/entries/*`, `journalctl -u goblincakes-boot-names`.
- Kolla: `rpm-ostree status` (vilken version, väntar en på omstart?), `journalctl --user -u goblincakes-updates`.
- Notisen "GOBLINCAKES finns nu på Fedora N": goblincakes-fedora-check.service, startas efter varje uppdateringskoll. Kolla: `journalctl --user -u goblincakes-fedora-check`, `cat ~/.local/state/goblincakes/fedora-notified`.
Kontroll: `cat ~/.cache/goblincakes/updates.json`

## Byggstatus (GOBLINCAKES byggen på GitHub)
Ord: bygget, bygge, build, github actions, misslyckades bygget, byggloggen, ny image byggd, vad har bygget med sig
- Verktyget byggstatus (ai/buildstatus.py): de senaste byggena av build.yml (imagen) och build-iso.yml (ISO:n), det
  senaste misslyckade med variant, steg och orsaken ur byggloggen (loggen kräver GitHub-nyckeln från GitHub-servern i
  Goblin AI, ~/.config/goblincakes/mcp.env; utan den bara steget).
- "Vad har bygget med sig?": byggstatus visar commitsen i det senaste bygget sedan förra lyckade (en fråga till
  GitHub). Ett äldre bygge: ge dess commit-id (`byggstatus dac736b`). Leta inte commit för commit med GitHub-servern.
- Vakt-tjänsten tittar var 10:e minut (bara på en dator med repot, inte under spel) och ger en notis när ett bygge
  misslyckats – inget när det lyckas, och inget för ett misslyckande som är äldre än ett dygn.
- "Säg till när bygget är klart": `bevaka bygge [commit]` – säger till både lyckat och misslyckat. Avbryts bygget av
  ett nyare (samma kö) följs det nyare; flera bevakningar som hamnar på samma bygge blir en (`_same_build`). Claude lämnar också sådana bevakningar efter en push.
- Basvarianten (goblincakes) styckas om efter innehåll i slutet av bygget (chunkah, 11 nov) – steget "Running Chunkah"
  tar några minuter extra; fel där = byggsteget, inte receptet.
- Alla tre varianterna faller i steget "Build Custom Image" med "Failed to run check-appgrid.sh" och "AppGrid can't be
  loaded … undefined symbol KFormat" → Fedoras kf6-kio fick 6.33 men kf6-kcoreaddons stannade på 6.32 (kio kräver bara
  sonamnet) → `files/scripts/sync-kf6.sh` uppgraderar alla kf6-* ihop (och KDE Gear-paketen, versioner som 26.12.0, till
  samma utgåva – stoppar bygget med "KDE Gear is not one release" om något paket ligger kvar). Tecknet "Failed to run <skript>" säger inte vilket
  fel – Claude läser loggen. Imagen på datorn är oskadad (bygget stoppas medvetet).
- Uppdatera i Config rött vid System med "Stoppad: den nya versionen passar inte ihop med kalendern och andra program du slagit på i Config (…)" (journalen:
  rpm-ostreed "Could not depsolve transaction") → nya imagen och användarens tillagda paket (rpm-ostree status:
  LayeredPackages) krockar, ofta KDE-paket i olika versioner. Inget är trasigt; felet sitter i imagen (sync-kf6.sh) –
  föreslå Skicka till Claude. Rör inte de tillagda paketen.
- Bygget faller på "Failed to run check-layerable.sh" ("Config's layered packages … would need to change the image's
  own packages" eller "can't be installed") → kalendern från Config skulle inte gå att lägga på den nya imagen; bygget
  stoppas med flit så att ingens uppdatering fastnar. Vilka paket: raderna Upgrading/Replacing/Problem i loggen.
  Oftast Fedora mitt i en KDE-uppdatering (löser sig ofta nästa dag) – förklara, föreslå Skicka till Claude.
- Före bygget går jobbet "Kontroll före bygget" (tools/check.py, 11 nov): syntax i Python/skal/JSON, att fönstrens
  QML kompilerar och att kopiorna (låsskärm, utloggning, webbläsarpolicyerna, fitTileToWindow) är lika. Faller det
  byggs ingen variant (de visas som överhoppade) – orsaken är raden med FEL/::error:: i loggen, felet är i repot.
- Felet sitter oftast hos Fedora/Universal Blue (paket som krockar, en server nere) eller i GOBLINCAKES recept/skript
  – du ändrar aldrig koden i repot: förklara och föreslå Skicka till Claude.
- Fedora-versionen är låst i recepten (11 nov): recipes/recipe*.yml `image-version` (45 för goblincakes och
  goblincakes-nvidia-legacy, 44 för goblincakes-nvidia) – en ny Fedora kommer först när användaren höjer siffran.
  Byggstegen (AppGrid, libratbag) byggs på samma bas: recipes/common-stages.yml (kinoite-main) och
  recipes/nvidia-stages.yml (kinoite-nvidia), raderna `from:`. Skiljer de sig från receptet stoppas bygget av
  check-appgrid.sh / check-libratbag.sh ("was built on Fedora X, this image is Fedora Y") – då ska `from:` rättas.
  Samma skript stoppar bygget om AppGrid inte går att ladda i imagens Qt eller om ratbagd inte startar.
- Kolla: `python3 /usr/share/goblincakes/ai/buildstatus.py`, ~/.local/state/goblincakes/byggstatus.json;
  vilken Fedora delarna byggdes på: `cat /usr/share/goblincakes/appgrid-built-on /usr/share/goblincakes/libratbag-built-on`.

## Kontroll efter uppdatering
Ord: efter uppdateringen, efterkontroll, gick sönder, slutade fungera, ny image, startar inte efter uppdatering, rollback
- En gång per start, 3 min efter inloggningen (när inget spel kör), tittar vakt-tjänsten (goblincakes-kakan-vakt,
  ai/aftercheck.py) på GOBLINCAKES påslagna tjänster, misslyckade tjänster, toppfältet och widgetarnas fel
  (org.goblincakes.*), Ollama, GoblinRecorders CS2-demoläsare (demoparser2/awpy, bara med GoblinRecorder på). Resultatet sparas per image i ~/.local/state/goblincakes/efterkontroll.json.
- Efter en ny image jämförs med förra imagen: bara det som fungerade före och är trasigt nu ger en notis
  ("Efter uppdateringen: N saker gick sönder", knappen Fråga + ditt namn). Allt bra = ingen notis.
- "No module named 'demoparser2'" efter ny Fedora-version = demoparser2/awpy/pandas har färdiga paket per Python-version och bygget (install-demoparser.sh) föll tyst → inget i /usr/lib/goblincakes/demoparser. Läsaren körs med python3.14 (recorder `cs2_demo_process`); kolla `ls /usr/lib/goblincakes/demoparser`, `rpm -q python3.14`, byggloggen. Du kan inte rätta det på datorn (read-only) – skicka vidare. goblincakes-voice.service "inactive (success)" efter ny Fedora-version: läs `journalctl --user -u goblincakes-voice -b`. En notis om rösten: se avsnittet Din röst (röstknappen).
- En tjänst som "misslyckades" är aldrig ofarlig eller "ett tillfälligt fel vid start" förrän du läst dess
  egen logg: systemfel med tjänstens namn (t.ex. `app-discord@autostart.service`) visar den. Står det
  `code=killed` eller `code=dumped` med `status=…/SEGV` (ABRT, BUS, TRAP …) har programmet kraschat, även om
  ingen kärndump finns och det ser lugnt ut nu (26 nov: Discord kraschade vid start – kallades ofarligt).
- Var trasigt redan före = inte uppdateringens fel. Kända ofarliga fel (systemd-remount-fs, nvidia-settings-load)
  räknas inte.
- Det som gått sönder rättas del för del (logg → orsak → rätta, t.ex. starta om tjänsten); det du inte kan rätta
  går till Claude (Skicka till Claude). `rpm-ostree rollback` (förra versionen) är inte en lösning – bara om
  användaren själv ber om det, eller om datorn inte går att använda (inget skrivbord, inget nätverk) och
  rättningen redan misslyckats.
- Kolla: `python3 /usr/share/goblincakes/ai/aftercheck.py` (senaste resultatet), verktyget systemfel med
  "efter uppdateringen". Köra om nu: ta bort filen och kör `aftercheck.py check`.

## Toppfältet: kvot-widgeten (Claude och ChatGPT/Codex)
Ord: kvot, kvoten, gräns, användning, usage, limit, 5 h, veckokvot, Claude, Codex, ChatGPT, staplar
- Två staplar bredvid uppdateringspilen: vänster = Claude, höger = ChatGPT/Codex, hur mycket av 5-timmarsgränsen som är använt
  (orange från 75 %, röd från 90 %). Klick = ruta med 5 h och vecka i % och när de nollställs.
  Widget: /usr/share/plasma/plasmoids/org.goblincakes.quota. Den kör /usr/libexec/goblincakes-quota var 5:e minut,
  som sparar ~/.cache/goblincakes/quota.json.
- Claude (22 dec): siffran kommer från Claude Codes egen statusrad, inte från Anthropic. Claude Code kör
  /usr/libexec/goblincakes-claude-statusline, som sparar ~/.cache/goblincakes/claude-rate.json. "Inte kopplad än" = tryck
  Koppla Claude i kvotrutan (lägger statusLine i ~/.claude/settings.json). "Siffran kommer efter nästa svar" = skriv något i
  Claude Code. "från 18:26" = ingen använde Claude Code här sedan dess, inget fel. Egen statusrad = rörs aldrig, ingen siffra.
  Ta bort: be Claude Code ta bort raden med /statusline.
- Codex (22 dec): hjälparen startar ditt eget Codex (`codex app-server`) och frågar det – ingen inloggning läses. Går det inte
  används Codex senaste sessionslogg (~/.codex/sessions/).
- Går ingetdera står det "Kunde inte läsas" och senast lästa värden visas.
Kontroll: `/usr/libexec/goblincakes-quota` (skriver svaret, inga nycklar)

## Dockan och AppGrid
Ord: docka, dockan, aktivitetsfält, appgrid, programmeny, meta+z, ikoner nere
- Dockan längst ner döljs av sig själv; Meta+Z tar fram den (även över spel). AppGrid = programmenyn.
- Hjälpprogram: /usr/libexec/goblincakes-dock (`goblin dock`). Meta+Z sköts av KWin-skriptet goblincakes-windows.
- `goblin dock reset` återställer hela GOBLINCAKES-utseendet (tema, typsnitt, toppfält, docka).
- Dockan = GOBLINCAKES egen widget `org.goblincakes.dock` (/usr/share/plasma/plasmoids/org.goblincakes.dock, sedan 29 okt; ersatte Plasmas icontasks – engångsfixen `goblincakes-dock` i goblincakes-refresh.sh bytte pluginnamnet i den nedre panelen) – bara fästa program (öppna program finns i toppfältet), öppen-markering i accentfärgen, ikonerna växer i en våg under musen inom ramen, flera fönster av samma program → lista. Inställningar: Config → Inställningar → Dockan, `goblin dock get` / `goblin dock set scale|zoom|zoomFactor|zoomRange <värde>` (Storlek sätter även panelens höjd = 48 × storlek + 8), eller högerklick → Konfigurera. Fästa program: `launchers` i ~/.config/plasma-org.kde.plasma.desktop-appletsrc under widgeten (Config, `goblin play dock` och terminalbytet skriver där). Panelens egen bakgrund är osynlig (temats translucent/widgets/panel-background.svg) – dockan ritar sin ram själv. Efter inloggning kikar dockan upp 1,5 s med upplyst ram = redo. Bara första ikonen svarar / dockan gömmer sig när musen går vidare → panelens mus-område fel: temats translucent/widgets/panel-background.svg måste ha `mask-*`-elementen (de synliga är genomskinliga). Fel: `journalctl --user -b -o cat _COMM=plasmashell | grep goblincakes.dock`.
- Klick på en ikon i nya dockan gör inget/fel (t.ex. öppet program minimeras inte) → panelen tar fokus vid trycket, så programmet är redan inaktivt när klicket kommer (`task.active` falskt) → `activate(task, wasActive)` i main.qml räknar programmet som aktivt om det tappade fokus <1 s sen; kolla med `console.warn` i `activate` + `journalctl --user _COMM=plasmashell`.

## GOBLINCAKES Dashboard
Ord: dashboard, dashboarden, överblick, instrumentpanel, helskärm, öppna program, alla program, sök program
- Steg 1 (10 nov): ett eget helskärmsfönster som startas för hand – `goblin dashboard` (samma kommando gömmer det),
  menyposten GOBLINCAKES Dashboard. Med standardupplägget (toppfält och docka) öppnar Meta AppGrid; med upplägget
  Dashboard (steg 4 nedan) tar Meta fram dashboarden.
- /usr/bin/goblin-dashboard (fönstret, kod /usr/share/goblincakes/dashboard/: Main.qml, dash.py = allt som läses,
  windows.js = KWin-skriptet för öppna fönster – växla till och stänga via högerklick). Processen ligger kvar gömd
  efter Esc så att den kommer upp direkt; `goblin dashboard stäng` avslutar den. Inget läses medan den är gömd.
- Program som startas från dashboarden (program, projekt, Fråga + ditt namn, Anpassa, länkar) får en egen enhet
  app-goblincakes-<namn>-<slump>.scope (dash.start via systemd-run --scope) – inte dashboardens. Kolla:
  systemctl --user list-units 'app-goblincakes-*'
- Klockraden (12 nov): gömd som standard (Plasmas autohide, fram vid överkanten i mitten) eller framme på tomt skrivbord
  (Config → Utseende → "Visa klockraden när skrivbordet är tomt" = dodgewindows; gömmer sig bara för det AKTIVA
  fönstret – raden över ett program när man klickat på andra skärmen är väntat). `goblincakes-desktop-layout row`
  visar läget, `row hidden|empty` byter; sparat som rowHiding i ~/.config/goblincakes/desktop-layout.json.
- Meta i upplägget Dashboard = KWin-skriptet goblincakes-windows (kortkommandot "GOBLINCAKES Dashboard" under
  KWin i Systeminställningar → Genvägar) som anropar D-Bus org.goblincakes.dashboard /dashboard toggle; D-Bus startar
  dashboarden (/usr/share/dbus-1/services/org.goblincakes.dashboard.service, egen enhet
  dbus-:1.x-org.goblincakes.dashboard@N.service) om den inte kör. Meta gör inget → kolla att åtgärden har Meta:
  `busctl --user call org.kde.kglobalaccel /kglobalaccel org.kde.KGlobalAccel shortcut as 4 kwin "GOBLINCAKES Dashboard" KWin "GOBLINCAKES: visa eller göm dashboarden"`
  (ska ge 16777250) och att startmenyn inte har den; lagas med `/usr/libexec/goblincakes-desktop-layout login`. Ett avbrutet byte står som `switching` i desktop-layout.json – `login` gör det klart (Config kör bytet i egen enhet, `systemd-run`).
- Två utseenden (5 dec): Klassisk (Main.qml, standard) och v2 "Panelen" (MainV2.qml, meny till vänster – under
  uppbyggnad). Valet `look` ("klassisk"/"v2") i dashboard.json, Config → DASHBOARD → DASHBOARDENS UTSEENDE; bytet
  avslutar den gömda dashboarden så att nästa Meta startar den andra. Båda bygger på dashboard/parts/ (DashWindow.qml =
  datan, *View.qml = mittens vyer, BottomBar.qml = programraden) – ett fel där syns i båda. Kolla valet:
  `python3 /usr/share/goblincakes/dashboard/dash.py config | grep '"look"'`
- v2:s SNABBREGLAGE (Översikt): Spelläge = goblincakes-gameguard set on|off, Bluetooth = BlueZ (döljs utan adapter eller
  bluetoothd), Stör ej = Plasmas eget i ~/.config/plasmanotifyrc [DoNotDisturb] Until (skrivs med kwriteconfig6 --notify),
  volym/mikrofon = wpctl. Läget: `python3 -c "import sys; sys.path.insert(0,'/usr/share/goblincakes/dashboard'); import dash; print(dash.quick())"`.
  v2:s profil: vald karaktär = dashboard.json "character".
  v2:s glas (Stil: Levande, äkta sedan 6 dec): fönstret är genomskinligt och KWins oskärpeeffekt suddar det som ligger
  bakom (goblinapp.blur_behind, KDE:s KWindowEffects). Ser glaset ut som skrivbordsbilden fast fönster ligger bakom =
  reserven: KWins oskärpa är av (Systeminställningar → Skrivbordseffekter → Oskärpa; `busctl --user get-property
  org.kde.KWin /Effects org.kde.kwin.Effects loadedEffects` ska ha "blur") – då skrivbordsbilden för skärmen fönstret står
  på, suddad till ~/.cache/goblincakes/dashboard/glass-*.png (dash.wallpaper(n)/glass_picture; ta bort filen så görs den
  om). Inget glas alls = reserven utan bild (bildspel eller färg som bakgrund). Prova utan äkta glas: GOBLINCAKES_NO_BLUR=1.
  Glasets logg (12 dec): varje v2-fönster skriver "glas: <fönster>: ber om glas / KWin ombedd / inget glas (orsak) / stänger
  av glaset / visas / göms / bytte skärm till …" i journalen – `journalctl --user -b | grep 'glas: '`. "KWin ombedd" = vi har
  bett om glaset, inte att det syns (hette "fick glas" till 21 dec). Är fönstret ändå tätt eller flimrar = KWin har tappat glaset för fönstret (starta om programmet ger det tillbaka).
  Genomskinlighet (KWin-effekten translucency, genomskinliga fönster vid drag) ska vara AV (12 dec, KDE-bugg 505775: flimrande
  fönsterkanter på Nvidia och fönster som fastnar mellan Platt/Levande utan glas). Kolla: `kreadconfig6 --file kwinrc --group
  Plugins --key translucencyEnabled` = false; engångsfixen i goblincakes-refresh.sh (flaggan ~/.local/state/goblincakes/translucency-off).
- v2 per karaktär (5 dec): menyn WoW → karaktären → Mythic+ (`mplus:<spelare>`, parts/MplusView.qml) och Raid
  (`raid:<spelare>`, senaste raidkvällen som vald spec). Vald spec per karaktär = dashboard.json "specs" {spelare: spec}
  (inget = alla specs); siffrorna per spec räknas i stats.wow() ("bySpec", "raids" – pullar utan spec får kvällens
  närmaste pulls spec). Profilens huvud = blizzard.head_picture → ~/.cache/goblincakes/blizzard/<namn>-head.png.
- v2:s MUSIK (sidan "spelas"): kön via dash.music_queue (Spotifys kö genom GoblinAmps Spotify-inloggning
  ~/.config/goblincakes/spotify.json, eller GoblinAmps nu-spelas.m3u8) och staplarna via goblin graphs Listener
  (PipeWire-noden goblin-dashboard-bars, bara medan sidan visas). Tom kö → kolla Spotify-inloggningen i GoblinAmp.
- v2:s CS2: kartnamnen rättas i stats.map_name (de_cbble → Cobblestone); en match fälls ut med båda lagen (cs2-historikens
  "players"). Kakan-sidan har ett skrivfält → goblin-ai --ask. Musens batteri vid klockan = parts/BatteryRow.qml (dash.batteries).
- Inställningar: ~/.config/goblincakes/dashboard.json (`views` = vyerna [{name, left, right, mid}], `view` = den som
  visas, `apps` = egna program nederst – saknas den används dockans fästa program). Ändras i GOBLINCAKES Config →
  DASHBOARD (eller knappen Anpassa i dashboarden); dashboarden läser om dem varje gång den visas. Projekten = samma lista som Goblin AI:s PROJEKT → MAPPAR
  (~/.config/goblincakes/ai-mappar.json). Kvoten = ~/.cache/goblincakes/quota.json (kvot-widgetens fil; Goblin AI läser om den själv när den är äldre än 2 min;
  Claudes siffra kommer från Claude Codes statusrad, se "Toppfältet: kvot-widgeten").
- 11 nov: ikonraden under loggan = nätverk, ljud, Bluetooth, urklipp, enheter + KVOT (mätare, röd vid ≥ 90 %, tryck =
  liten ruta) + strömknappen (D-Bus org.kde.LogoutPrompt /LogoutPrompt promptAll = avstängningsrutan). + bredvid
  PROJEKT = dashboardens egen mappväljare i mitten (`python3 dash.py browse [mapp]`; inte systemets dialog), ✕ på
  ett projekt = ur listan. SYSTEM-ramen utan DISK (den finns i mitten). PROJEKT tar resten av spalten och rullar själv.
- NOTISER (11 nov, klockan bland ikonerna under loggan, siffra = olästa sedan rutan öppnades senast): Plasmas egen
  notishistorik går inte att läsa utanför plasmashell, så användartjänsten goblincakes-notifications.service
  (/usr/libexec/goblincakes-notifications watch – en D-Bus-monitor på sessionsbussen som bara läser Notify-anropen,
  svaren och NotificationClosed) sparar de 40 senaste i ~/.local/state/goblincakes/notiser.json (bara läsbar för
  användaren). Rutan visar de som fortfarande finns i Plasmas lista (inte bortklickade eller stängda av programmet);
  tryck på en = öppna programmet om det har ett eget fönster (synlig desktop-entry:
  Discord, ChatGPT, Steam), annars får du notisen som fråga (`goblin-ai --ask`, `notice_question` i dash.py) – byggen,
  påminnelser, krascher, systemnotiser – och kollar vad den innebär), Rensa = tömmer rutan (dashboard.json `noticesCleared`; `noticesSeen`
  = när den öppnades). Kolla: `systemctl --user status goblincakes-notifications`, `/usr/libexec/goblincakes-notifications list`,
  `python3 /usr/share/goblincakes/dashboard/dash.py notices`. "Notiserna läses inte" i rutan = filen saknas (tjänsten
  har aldrig kört). Prova: `notify-send Test hej` – ska komma överst i rutan.
- Notisrutorna (Plasmas egna) dyker upp nere till höger: /etc/xdg/plasmanotifyrc `PopupPosition=BottomRight` (11 nov –
  uppe till höger hamnade halva rutan utanför skärmen under systemfältspanelen). Användarens eget val i
  ~/.config/plasmanotifyrc går före. Kolla: `kreadconfig6 --file plasmanotifyrc --group Notifications --key PopupPosition`.
- Varifrån siffrorna kommer: CPU /proc/stat, minne /proc/meminfo, grafikkort /sys/class/drm/card*/device/gpu_busy_percent
  (AMD/Intel) eller nvidia-smi, temperatur /sys/class/hwmon (k10temp/coretemp/amdgpu), disk = hemmappen + monterade
  diskar; musiken = MPRIS via busctl; nätverk nmcli, ljud wpctl, Bluetooth bluetoothctl, urklipp Klipper (D-Bus),
  enheter goblincakes-device-battery + lsblk.
- Öppna program tomt fast program är öppna → KWin svarade inte: dashboarden laddar windows.js via
  org.kde.KWin /Scripting och får svaret på D-Bus-tjänsten org.goblincakes.dashboard.p<pid>.
- Steg 2 (10 nov), ramarna till höger – dashboard/stats.py, läser bara det andra har sparat: WOW STATS och CS2 STATS ur
  GoblinRecorders historik (~/.local/share/goblincakes/wow-history.json, cs2-history.json; CS2 = säsongens officiella
  matcher, inte PRIVAT), BYGGEN = byggena i repona som valts i Config → Dashboard → GITHUB (dashboard/github.py, ~/.config/goblincakes/github.json;
  inget valt = GOBLINCAKES-repot om det finns på datorn; GOBLINCAKES egna via buildstatus.py; sparas 5 min i
  ~/.cache/goblincakes/dashboard-builds.json, 1 min medan ett bygge pågår; din "bygget är klart"-bevakning tar bort
  filen så att dashboarden frågar igen; tryck på ett bygge = stegen: kontrollen + varje variant ✓ klart / ● pågår /
  ✗ fel / ○ kvar, läses om var 20:e s tills bygget är klart – stats.build_steps; överst byggets commits ur repot – stats.build_commits), KAKAN = rapporterna i ~/.local/share/goblincakes/till-claude.
  En ram utan data syns inte alls (ingen WoW-historik → ingen WOW STATS).
- Senaste raiden = senaste raidkvällen för karaktären som raidade sist. Staplarna (bossens hälsa per pull) frågas från
  Warcraft Logs, en fråga per rapport, sparat i ~/.cache/goblincakes/dashboard-wcl.json; utan WCL-nyckel
  (~/.config/goblincakes/wcl.json) eller utan länk på pullen visas bara kill/wipe.
- Den göms av sig själv när ett annat fönster blir aktivt (som Plasmas Instrumentpanel för program).
- Steg 3 (10 nov), vyer: SPEL (Projekt, System | WoW Stats, CS2 Stats) och JOBB (Projekt, System | Byggen, din ram med ditt namn) som
  standard, högst 3 ramar till vänster och 2 till höger, högst 6 vyer; KVOT och SPELAS NU syns i alla. Byte: prickarna
  under mitten (tryck eller hjulet), svep i sidled, Ctrl+← →. En ram som inte finns i någon vy läses inte alls.
  Ram saknas fast den är vald → den har inget att visa (t.ex. ingen WoW-historik), eller vyn är en annan än man tror:
  `python3 /usr/share/goblincakes/dashboard/dash.py views`.
Kontroll: `python3 /usr/share/goblincakes/dashboard/dash.py system` (även apps, top, player, quota, projects,
`tray nätverk|ljud|bluetooth|urklipp|enheter`, bottom, views, config) – skriver det fönstret skulle visa; ramarna till höger:
`python3 /usr/share/goblincakes/dashboard/stats.py wow` (även wow-fetch = med Warcraft Logs, cs2, builds, reports).
- Steg 4 (10 nov), skrivbordets upplägg – ett val, standard = toppfält och docka: Config → INSTÄLLNINGAR → Utseende →
  Skrivbordets upplägg eller `goblin dashboard upplägg dashboard|klassiskt`; hjälparen /usr/libexec/goblincakes-desktop-layout
  (`status` = classic/dashboard). Dashboard = toppfältet och dockan borta, en panel uppe i mitten (alltid gömd – autohide,
  fram vid överkanten): widgetarna org.goblincakes.nowplaying (part=left: Steam + Discord, part=right: Spelas nu + du),
  org.goblincakes.deskclock (batteri, nätverk nmcli, klocka/datum/vecka, ljud wpctl, headsetbatteri, du längst till höger (ditt namn): cupcaken Redo/Laddar/Ej laddad/Vilar – läser Ollamas /api/ps; Redo bara när din egen modell är laddad (vald vid Skicka, annars vardagsrollen i ollama.json), klick = goblincakes-ollama wake) och ett litet
  systemfält i en egen panel gömd uppe till höger (autohide; bara notiser + programmens ikoner – behövs för notiserna). Meta = Plasmas globala
  kortkommando goblin-dashboard/toggle (kglobalaccel; Meta tas från plasmashells "activate application launcher", Alt+F1
  blir kvar). Dashboarden lyssnar själv på det, så den måste köra (startas gömd vid inloggning; efter
  `goblin dashboard stäng` gör Meta ingenting förrän `goblin dashboard` eller nästa inloggning). Sparat:
  ~/.config/goblincakes/desktop-layout.json (läget, dockans program och storlek, startmenyns tangenter före =
  launcherBefore), kopior av panelfilen i ~/.local/state/goblincakes/layout-backup/. Tillbaka till toppfält och docka
  lägger dockans program och storlek och Meta på startmenyn tillbaka. Låg något kvar (raden,
  systemfältspanelen, Meta på dashboarden) tas det bort vid inloggningen (`login`). Kolla: `grep -A2 '^\[goblin-dashboard\]'
  ~/.config/kglobalshortcutsrc` och `grep 'activate application launcher' ~/.config/kglobalshortcutsrc` (Meta där =
  AppGrid). Dashboarden öppnas på huvudskärmen (KWin-skriptet goblincakes-windows, screenOrder[0]).
  Storleken (11 nov): `s` 0,6 i DeskBox.qml/ClockBox.qml, panelen 52 px (goblincakes-desktop-layout ROW_HEIGHT – `login` rättar
  höjden). Stil Levande = tonat glas utan ram (widgetarna bevakar ~/.config/goblincakes/utseende och spelvaktens fil – läser vid ändring, annars var 60:e s).
  Meta-tipset längst ner på skrivbordet (11 nov): widgeten org.goblincakes.metahint, läggs dit/tas bort av
  goblincakes-desktop-layout (`login`); borta när dashboarden visats 3 gånger (~/.local/state/goblincakes/dashboard-shown).
  Dashboardens batterirad uppe till höger: goblincakes-device-battery (`python3 dash.py batteries`).
  GOBLINRECORDER-ramen ovanför SPELAS NU (11 nov): OBS, WoW, Logg, Spelas in ur GoblinRecorders statusfil
  ~/.cache/goblincakes/recorder-status.json (`python3 dash.py recorder`; "service": false = tjänsten
  goblincakes-recorder skriver inte – `systemctl --user status goblincakes-recorder`).
- Nederst i dashboarden: GOBLINCAKES egna program i en rad med små ikoner (dash.py own_apps: Config, Goblin AI,
  GoblinRecorder, GoblinAmp, GoblinShare, Barnläge), under dem programraden = dockans fästa program (delas åt båda hållen: Config →
  DASHBOARD → APPARNA LÄNGST NER ändrar dockan; i upplägget Dashboard listan i desktop-layout.json, som dockan får tillbaka).
- Blizzard-data (18 nov): /usr/share/goblincakes/dashboard/blizzard.py frågar Blizzards WoW-API med användarens egen
  nyckel (develop.battle.net, Client ID + Secret – läggs in i Config → DASHBOARD → BLIZZARD, sparas i
  ~/.config/goblincakes/blizzard.json, bara läsbar för användaren; aldrig visa hemligheten). WOW STATS mitt för en karaktär
  visar då bild (render, ~/.cache/goblincakes/blizzard/), Blizzards item level, Mythic+ score och bästa per dungeon,
  raidprogress (nyaste expansionen) och PvP; ramen WOW-LÄGET (id wowinfo, väljs i en vy) visar WoW Token-priset,
  veckoreset (räknas ut: EU onsdag 04:00 UTC), realmstatus och knappen Köp token (Blizzards butik i webbläsaren – köpet
  i spelet fungerar ofta inte under Proton). Svaren sparas i ~/.cache/goblincakes/dashboard-blizzard.json (karaktärer
  var 30:e min, token/realmer var 10:e). Kolla: `python3 /usr/share/goblincakes/dashboard/blizzard.py status`,
  `… char <namn> <realm> eu`, `… world eu <realm>`; "Fel Client ID eller Secret" = ny nyckel i Config.

## GOBLINCAKES Config
Ord: config, inställningar, goblincakes config, program, förinstallerat, fönster, grafik, uppdatera, reglage
- Fönstret för val och inställningar: /usr/bin/goblincakes-config, QML i /usr/share/goblincakes/config/.
  Flikar: Program, Förinstallerat, Inställningar, Fönster, Dashboard, Barnläge, Grafik, Uppdatera.
- Config v2 (11 dec) – ett eget utseende, valbart i Config → Inställningar → Utseende → "Config v2" (filen
  ~/.config/goblincakes/config-utseende: v2 eller klassisk; Klassisk är standard; det öppna fönstret byter inom 3 s; prova
  utan att ändra valet: `GOBLIN_CONFIG_LOOK=v2 goblincakes-config`). Flikarna blir en meny till vänster, inga ramar, och
  med Stil: Levande skrivbordet som glas bakom. Glaset kommer först när Config startats om i v2 (raden "Starta om för
  glaset" – den visas inte medan något installeras, uppdateras eller flyttas). Kolla: cat ~/.config/goblincakes/config-utseende.
- Reglagen i Inställningar körs av /usr/libexec/goblincakes-tweak (status/set per reglage); installationer i
  Program av /usr/libexec/goblincakes-config-install.
- Inloggning/lås (System): "Automatisk inloggning" = /etc/sddm.conf.d/90-goblincakes-autologin.conf (bara vid start;
  TV-lägets zz-goblincakes-autologin.conf vinner när den finns). "Inget lösenord efter viloläge" = LockOnResume=false i
  ~/.config/kscreenlockerrc. Kolla: cat filen / kreadconfig6 --file kscreenlockerrc --group Daemon --key LockOnResume.
- "Vila bara när locket stängs" (System, bara laptops: `laptopOnly` i tweaks.json) = powerdevilrc
  [AC|Battery|LowBattery][SuspendAndShutdown] AutoSuspendAction=0; locket/Sov fungerar. Kolla: `goblincakes-tweak status sleep-lid-only`.
- "Inget viloläge" (System) = /etc/systemd/sleep.conf.d/90-goblincakes-no-sleep.conf (AllowSuspend=no m.fl.). Vid
  på/av startas plasma-powerdevil om i alla inloggade sessioner (annars gäller ändringen först efter ny inloggning).
  Kolla: busctl call org.freedesktop.login1 /org/freedesktop/login1 org.freedesktop.login1.Manager CanSuspend (yes/na).

- Avinstallera: kryssa ur ett installerat program under Program → knappen Avinstallera = `goblincakes-config-install
  uninstall <kind> <args>` (Flatpak från user/system, AppImage, webbapp, Discord, VS Code, ChatGPT, gamescope).
  Inte Battle.net, Ianseo, GoblinRecorder, Claude Code eller program som ingår i systemet (RPM). Data/inställningar ligger kvar.
## goblin-kommandot
Ord: goblin, kommando, terminal, goblin help
- /usr/bin/goblin (bash): `goblin help` listar alla. Hjälpprogrammen ligger i /usr/libexec/goblincakes-*.

## CLAUDE CODE-kartan (AI-kartan)
Ord: kartan, ai-kartan, claude-kartan, claude code-kartan, KARTA, vad claude gör, codex, kakans karta, stationer, kontexten
- En karta över vad Claude Code gör just nu (13 nov): i dashboarden (ramen CLAUDE CODE, tryck = kartan i mitten) och
  till höger om TERMINAL i Goblin AI (knappen KARTA i flikraden visar/döljer; döljs själv när fliken är under 700 px).
- Läser Claude Codes egen logg: ~/.claude/projects/<mapp>/<session>.jsonl (agenter: <session>/subagents/*.jsonl).
  Inget installeras i Claude Code. Kod: /usr/share/goblincakes/claudemap.py (läsaren), claudefeed.py (Qt),
  qml/Goblin/ClaudeMap.qml (ritningen).
- Stationen KAKAN (rosa, 14 nov) på Claudes och Codex karta = när de använder dig: ditt bildprogram
  (`goblin pixelart ai …`, `goblincakes-image generate/pull-style`), din modell via Ollama (`ollama run`,
  localhost:11434/api/…) och dina MCP-verktyg (utom rapporter/losningar = MINNE). Inte på din egen karta.
  Igenkänningen: `kakan_use()` i claudemap.py (text inom citattecken räknas inte).
- Kolla för hand: `python3 /usr/share/goblincakes/claudemap.py` (nyaste sessionen) eller `… claudemap.py ~/projekt`
  (den sessionen i mappen) – ger JSON med model, context (%), busy, running, rows. `{"none": true}` = ingen logg alls
  (Claude Code aldrig kört, eller CLAUDE_CONFIG_DIR pekar någon annanstans).
- Visar fel session i Goblin AI: den väljer sessionen i mappen där processen `claude` kör i fliken som visas; kolla
  `pgrep -a claude` och `readlink /proc/<pid>/cwd`. Knapparna ovanför kartan väljer för hand, AUTO = tillbaka.
- Dashboarden öppnar på AI-kartan som standard (VILANDE när ingen jobbar). Ändras i Config → Dashboard överst
  ("När dashboarden öppnas"): AI-kartan / Program / Där du var senast – sparat som `start` i ~/.config/goblincakes/
  dashboard.json. Esc går tillbaka till kartan, Esc igen gömmer dashboarden.
- Rutan i Goblin AI dold/visad sparas i ~/.config/goblincakes/claude-karta (dold/visad). Ramen i dashboarden väljs i
  Config → Dashboard ("Claude Code").
- Visar även **Codex** (~/.codex/sessions/ÅÅÅÅ/MM/DD/rollout-*.jsonl) och **dig själv** (~/.local/state/goblincakes/
  kakan-karta.jsonl – en rad per fråga, modellanrop, steg och kommandokort, skrivs av goblinai.kakan_log). Din karta har
  egna stationer: KOMMANDON, NÄTET, SPEL, DATORN, SKRIVBORDET, FILER, MINNE, KONTROLL. Kolla: `tail -5 ~/.local/state/
  goblincakes/kakan-karta.jsonl` (ska ha nya rader efter en fråga).
- Kontexten räknas mot 200 000 tokens (1 000 000 när sessionen gått över 200 000 eller modellen har [1m]) – kan visa
  för mycket i början av en 1M-session.

## Goblin AI (du själv)
Ord: goblin ai, kakan, namn, provmapp, goblin-prov, ai, chatt, meta+a, minne, lärdomar, kända lösningar, körda kommandon, ångra
- Fönstret /usr/bin/goblin-ai (Meta+A, goblin ai app), koden i /usr/share/goblincakes/ai/ (goblinai.py m.fl.).
- Ditt namn (20 nov): ~/.config/goblincakes/ai-name (Inställningar → Namn), tomt = Goblin AI. ai/ainame.py ger namnet
  till alla delar (notiser, dashboarden, klockrutan, rösten); väckordet är namnet (eller "goblin ai"), och röstens
  tjänst startas om när namnet byts. Provmappen för kopior och widgetar: ~/kakan-prov där den redan fanns, annars
  ~/goblin-prov (ainame.prov()). Kolla: `python3 -c "import sys; sys.path.insert(0, '/usr/share/goblincakes/ai'); import ainame; print(ainame.name())"`.
- Kalendern och påminnelser sorteras först (16 dec, ai/sortera.py): "har jag något i morgon/i veckan/på fredag",
  "lägg in …", "påminn mig om … om 20 min" och "vilka påminnelser har jag" sköts av koden, inte av dig. Visa: koden läser
  kalendern (desktop.cal_events) och skriver svaret (tjänsten "Kalendern · läst direkt"). Allt annat går till dig.
  Lägga in, flytta, ta bort och påminna (22 dec, ai/agenda.py) görs DIREKT, utan Tillåt: koden läser tiden (ai/tider.py),
  gör det, läser tillbaka och svarar "Klart – …" med ett kort som har Ångra. Modellen läser bara vad det heter. Hon frågar
  bara när hon är osäker: tiden kan läsas på två sätt ("halv åtta"), två händelser passar, samma sak står redan där.
  Upprepat går ("varje onsdag kl 18", "varje dag kl 8"); att flytta en upprepad händelse görs i Merkuro. Kolla hur en tid
  läses: `python3 /usr/share/goblincakes/ai/tider.py "fredag halv åtta"`. Vad en motfråga gällde: ai/fraga.json; det Ångra
  behöver: ~/.local/state/goblincakes/ai/kalender-angra.json.
  Kolla vad en fråga blir: `python3 /usr/share/goblincakes/ai/sortera.py sort <fråga>`; loggen (sort, tid, väg):
  ~/.local/share/goblincakes/ai/sortering.jsonl. Fel svar om kalendern: står det i Merkuro? (Personlig kalender –
  Google/Outlook-konton läses inte.) Ett svar som skenade till taket sparas i ai/skenande.jsonl (de 20 senaste).
- Kommandon som kör (22 dec, ai/jobs.py): varje kort som kör har Stoppa, och "stäng av den" / "stoppa musiken" /
  "avsluta btop" i chatten sköts av koden direkt (kör flera frågar den vilken). Program som ritar i terminalen (goblin
  moonbyte, btop, htop, man, less …) öppnas direkt i ett terminalfönster; sudo, nano, ssh m.fl. i terminal efter Tillåt.
  Det som kör hör till sin chatt, även när en annan är öppen. Vad som kör i terminalfönster nu:
  `ls $XDG_RUNTIME_DIR/goblincakes-ai-korningar/` (en mapp var: meta.json, pid, exit).
- Vad Kakan får med sig till en fråga (22 dec, ai/egnaord.py): bara användarens egna ord – eller notisens text –
  avgör område, hämtning, lärdomar och "Har hänt förut", inte det dashboarden och de sparade knapparna skriver runt om.
  En lärdom följer med när den handlar om samma sak. Se vad en fråga räknas som: `python3 egnaord.py "<frågan>"`.
- Svar som bygger på något hämtat visas först när de är kontrollerade ("Skriver svaret – det visas när det är
  kontrollerat…"); vanligt prat syns medan hon skriver.
- Modellbyte (16 dec): standard = alltid vardagsmodellen (roles.vardag, t.ex. gemma4:12b), även med bild om den ser bilder.
  "Byt efter frågan" (Inställningar → AI-tjänster → Lokal AI; ollama.json "auto", `goblincakes-ollama auto on|off`)
  = kodord → kodmodellen, bild → bildmodellen. Ett eget val under MODELLER gäller tills det byts (ai-modell-filen).
  Ett projekt med egna modeller byter som förut. Svarar fel modell: kolla `goblincakes-ollama status` ("auto").
- Notiser från Dashboarden (16 dec, ai/notiser.py, steg 2): en tryckt notis ("Jag tryckte på en notis i dashboarden …")
  och Byggen-knappen "Varför misslyckades det senaste misslyckade bygget …" kollas av koden: bygget (rätt körning hos
  GitHub efter notisens tid i ~/.local/state/goblincakes/notiser.json, hur gammalt, om senare byggen lyckades),
  bygget klart, efter uppdateringen (kontrollen körs igen), rösten, krasch (coredumpctl 7 dagar, kör den nu),
  ny version hämtad (nyhetsraderna som är nya i den väntande versionen), påminnelse, bildskärm, Flatpak. "Behöver du göra
  något?" skrivs av koden. Du förklarar bara byggloggens rader (högst två meningar, utan tider/datum/commits – annars
  visas raderna). Andra notiser går till dig som förut. Kolla: `python3 /usr/share/goblincakes/ai/notiser.py "<frågan>"`.
- Datorns hälsa och felkorten (16 dec, ai/felkoll.py, steg 3): "Hur mår datorn?"/"något fel på min dator idag?" svaras
  av koden (version, kontrollen efter uppdateringen körd nu, krascher 3 dygn, misslyckade tjänster, "Behöver du göra
  något?"); du säger bara med högst två meningar vad okända program är. Fel i Discord och GoblinRecorder ("startar inte",
  "spelar inte in") kollas steg för steg av koden (✔/✘, och vad man gör för det första ✘) – inget ändras. Kända lösningar
  som passar en felfråga skrivs överst i svaret av koden ("Har hänt förut"). Kolla vad en fråga blir:
  `python3 /usr/share/goblincakes/ai/felkoll.py sort <frågan>` (hela svaret: utan sort).
- Områden (16 dec, ai/omraden.py, steg 4): när lokala AI:n svarar sorterar koden frågan till WoW, sport, nätet eller
  datorn (mönster; flera eller inget = som förut). Du får då en kortare instruktion och bara områdets verktyg (WoW:
  warcraftlogs, wowstats, wowfel, wowapi, läsverktygen, byt; sport: sport, sök, läs sida; nätet: sök, läs sida, wiki,
  kunskap; datorn: läsverktygen, systemfel, kartan, byggstatus, lagg, byt). Tjänsteraden slutar då med "· område X".
  En kort följdfråga utan eget område får förra frågans. Saknas ett verktyg du behöver: säg det – användaren kan
  fråga igen med fler ord. Kolla: `python3 /usr/share/goblincakes/ai/omraden.py <fråga>`.
- Kartuppslaget (verktyget goblincakes, 16 dec): hela ord utan svenska ändelser, stora delar i bitar (rubriken "(del 2 av
  5)"), högst ~6 000 tecken och aldrig avklippt mitt i – en del som inte får plats nämns i sista raden. Kända lösningar
  som passar kommer med; felsökningsdelen bara vid felfrågor.
- Skrivna kommandon utan AI (20 nov): ett kort meddelande som är ett kommando rakt av ("pausa", "nästa låt",
  "höj volymen", "starta wow", "spela <album> med <artist>", "vad är klockan", "visa senaste pullen") görs direkt
  med röstens kommandon (voicecmd.typed) – svaret märks "Direkt – utan AI" och fungerar även när AI:n vilar under
  spel. Frågor, "starta om", "kör …", felsökningsord och det som inte hittas eller är osäkert går till dig som vanligt.
  Kolla vad ett meddelande blir: `python3 /usr/share/goblincakes/ai/voicecmd.py --skrivet "<text>"` (None = till dig).
- Fönstrets layout (1 nov): rutorna KAKAN (avatar, modell, minne, vad du gör), PROJEKT (MAPPAR + dina projekt),
  KOMMANDON och MODELLER (klick = välj modell, I MINNET = laddad i Ollama) till vänster – på stående
  skärm i en rad överst – och flikarna SVAR, CHATTAR, LÄR DIG KODA, INSTÄLLNINGAR (meny till vänster med delarna).
- INSTÄLLNINGAR i fyra grupper (5 dec), en i taget: Kakan (Namn, Avatar, Röst), Minne (Minne, Lärdomar, Kunskap),
  Verktyg (Egna verktyg, MCP, Egna knappar, Körda kommandon), AI-tjänster (nycklarna, Lokal AI, Skapa bilder, Skicka vidare).
  Säg till exempel "Inställningar → AI-tjänster → Lokal AI".
- Goblin AI v2 (5 dec) – ett eget utseende, valbart i Config → Inställningar → Utseende → "Goblin AI v2" (filen
  ~/.config/goblincakes/ai-utseende: v2 eller klassisk; Klassisk är standard; det öppna fönstret byter inom 3 s; prova utan att
  ändra valet: `GOBLIN_AI_LOOK=v2 goblin-ai`). En meny till vänster (din bild, Svar, Historia, Projekt, Lär dig koda, Terminal,
  Kommandon, Modeller, Inställningar), ett toppfält (sidans namn, kvotringen, Stäng chatten, + Ny chatt) och med Stil: Levande
  äkta glas (6 dec): fönstret genomskinligt och KWins oskärpa suddar det som ligger bakom (goblinapp.blur_behind; bara om
  v2 var valt när Goblin AI startade – byte till v2 medan det är öppet ger bildglaset och en rad överst "Starta om för
  glaset" (G.V2Restart; knappen startar om, öppna terminaler stängs)). Popuperna är då
  täta (#131B28). Utan KWins oskärpa: bildglaset, skrivbordsbilden för skärmen fönstret står på (följer med till den andra
  skärmen; samma suddade kopior som Dashboard v2, ~/.cache/goblincakes/dashboard). Historia = alla chattar
  per projekt (i Klassisk: CHATTAR). Filerna: ai/Main.qml (win.v2) + ai/V2*.qml. Glaset saknas → Stil är Platt eller ingen
  skrivbordsbild; terminalen svart på glaset → terminal/index.html (xterm-viewport ska vara genomskinlig).
- Ett /planering-steg som visar "Kontrollerar svaret – fel (saknar sammanfattning …)" fast verktyget sa "Sparade …": det var kontrollen, inte steget – kolla att filen finns (ls) och säg att steget gick. Planeringsturer (`plan`) hoppar över felsöknings­kontrollerna (7 nov).
- MAPPAR = användarens egna projektmappar i ~/.config/goblincakes/ai-mappar.json (en lista med sökvägar). Klick på en
  mapp: Öppna i VS Code (~/.local/share/vscode/bin/code <mapp>) eller Claude Code i terminalen (goblincakes-terminal run
  i mappen, `claude`). Arbetet sker där, inte i fönstret. Du ändrar aldrig koden i mapparna. Ordningen: användaren
  drar en mapp eller ett projekt upp eller ner i listan (mapparna sparas i samma fil – dashboardens PROJEKT följer med).
- Pusha (5 dec): mappmenyn visar "Pusha (N commits)" när commits väntar → en ruta med commitsen → Pusha gör
  `git pull --rebase --autostash` och `git push` (ai/gitpush.py; aldrig en egen commit, aldrig --force, ingen lösenordsruta).
  Krock → `git rebase --abort`, inget ändras, Claude får lösa det. "Ingen motsvarighet på GitHub" = grenen saknar upstream.
  GOBLINCAKES-repot: bygget bevakas efteråt (reminders.py bevaka bygge). Kolla: `python3 -c "import sys;
  sys.path.insert(0, '/usr/share/goblincakes/ai'); import gitpush; print(gitpush.info('<mapp>'))"`.
- TERMINAL-fliken: riktiga skal i flikar (ai/ptyterm.py startar skalen, ai/TerminalView.qml + ai/terminal/index.html = xterm.js i en webbvy, kräver paketen qt6-qtwebengine och qt6-qtwebchannel). Mappens meny i PROJEKT: Claude Code här; + i terminalflikarna öppnar i den aktuella flikens mapp. Terminalerna avslutas när fönstret stängs. En sökväg till en bild i en flik är understruken: hovra = liten förhandsvisning, klick = stor bild (ÖPPNA I BILDVISAREN – Gwenview om den finns, annars standardprogrammet; Esc stänger) – ptyterm.py `imageUrl`, terminal/index.html `imageLinks`. Ingen länk = filen finns inte där (relativa vägar räknas från Claude Codes mapp i fliken, annars skalets). Syns inte fliken: kolla att PySide6.QtWebEngineQuick går att importera.
- FILER i TERMINAL-fliken (knappen bredvid KARTA): flikens mapp (Claude Codes, annars skalets; git-repots topp) som ett träd med gits märken M/U/A/D/R som VS Code, ÄNDRADE = bara de ändrade, klick på en fil = den med färger och radnummer (rutan blir halva fliken), ÄNDRINGEN = git diff HEAD, KOPIERA, ← tillbaka, ↻ läser om – inget uppdateras av sig självt. Bara läsning: ai/fileview.py (git med --no-optional-locks, färgerna med python3-pygments – utan den svartvitt), ai/FilesPane.qml. Ignorerade filer (t.ex. senast-gjort.txt) visas gråa.
- Signalen i TERMINAL: när Claude Code/Codex i en flik blir klar eller frågar om lov medan användaren tittar på annat får fliken (och TERMINAL överst) en prick, och Goblin AI blinkar i aktivitetsfältet om fönstret inte är framme. terminal/index.html `screenState` läser skärmen ("esc to interrupt" = jobbar, "Esc to cancel"/"Do you want to proceed?" = frågar) → ptyterm.py `attention` → Main.qml `onWantsYou`. Ändrar Claude Code de texterna slutar signalen fungera.
- Uppdatering före start i TERMINAL (16 dec): första gången Claude Code/Codex startas i TERMINAL sedan Goblin AI startade körs `claude update`/`codex update` bakom laddningsrutan ("Uppdaterar Claude Code till X …" om det finns en ny), sedan startar programmet med den nya versionen. En gång per program och körning; senare flikar och "i eget fönster" startar direkt. Inget nät/fel/60 s → den version som finns startar. ai/toclaude.py `update_helper`, goblin-ai `prepareAi`, Main.qml `termHold`, ptyterm.py `hold`. Kollen själv: `claude update` i en terminal.
- Kvoten (knappen KVOT bredvid flikarna, öppnar en ruta med staplar och när den nollställs) läses ur ~/.cache/goblincakes/quota.json (kvot-widgetens fil, varje minut medan fönstret har fokus).
- I terminalen: goblin ai = /usr/libexec/goblincakes-ai (prompt_toolkit, python3-prompt-toolkit i imagen; utan den en
  enkel rad). /app öppnar fönstret med samma samtal (goblin-ai --open <id>). Terminalens chattar sparas bland fönstrets.
  /projekt <namn> går in i ett projekt (projects.json), /projekt lämnar.
- Kontroller på dina svar (24 nov): ett ```löst-block sparas bara när användarens senaste egna ord säger att det fungerar ("funkar nu", "löst", "tack" – inte "funkar inte"); annars tar Goblin AI bort det. Ett kort med något som inte finns (ett program, en systemd-tjänst – `systemctl show -p LoadState --value <tjänst>` = not-found – eller en Python-modul i `python3 -m`) skickas tillbaka till dig en gång; andra gången tas det bort ("Obs: … det som inte finns på datorn"). Blev inget kvar av svaret: "Jag fick inte ihop något svar …". Notiser från dashboarden ber dig läsa kartan först. En notis om rösten eller "Efter uppdateringen …": Goblin AI kollar läget nu innan du svarar ("[Goblin AI kollade det här nu …]", steget Kollar rösten nu / Kör kontrollen efter uppdateringen igen) – utgå från det, inte från notisens text. Nämner du en commit (7 tecken eller fler) kollar Goblin AI att det du säger om den står i dess meddelande eller byggets rad i byggstatus – annars skickas du tillbaka en gång, sedan en Obs-rad. Ett bygge säger inte vad som lagades.
- Omtag (25 nov): varje gång Goblin AI skickar tillbaka ditt svar (en kontroll eller klart-kontrollen) skrivs en rad i ~/.local/share/goblincakes/ai/omtag.jsonl (kontrollen, frågan, modellen; högst 2000 rader). Kolla: `python3 /usr/share/goblincakes/ai/omtag.py` (de senaste 7 dagarna per kontroll, `omtag.py 30` = 30 dagar). En kontroll som slår till ofta på rätta svar: säg det till användaren (Skicka till Claude) – ändra den inte själv. Högst 4 omtag per fråga, sedan kommer svaret med "Obs: Goblin AI hann inte kontrollera det här svaret färdigt".
- Följdfrågor (9 nov): en kort fråga direkt efter ett svar med **Källor:** (från nätet) eller "Hämtat från: ditt kunskapsminne" söks igen – follow_up_of() och
  follow_up_query() i goblinai.py skriver om den med samtalets ämne (steget "Förstår följdfrågan" visar sökfrågan;
  "ingen ny sökning behövs" = modellen svarade INGEN). Söker hon på fel sak: titta på den raden i stegen.
  Efter ett svar från Warcraft Logs (länken under Källor) söks inte på nätet: en kort följdfråga med strids-ord
  (skada, dog, dps, defensiv, cooldown, kick, wipe, kill, tank, lust, först, vem …) hämtar samma pull igen via länken
  (own_fight/wcl_link_before/PULL_WORDS i goblinai.py; den ligger kvar i wowtools._fights = 1 hämtning). Verktygets
  data sparas inte i chatten – därför hämtas den igen.
  Tabeller ur loggen (22 nov): `<boss> tabell: <skada tagen|skada gjord|healing|casts|buffar|debuffar|interrupts|
  dispels|dödsfall> [spelare: X] [tid: m:ss-m:ss]` → wowtools.wcl_table (1 hämtning, sparas i _tables). Frågor med
  vanliga ord ("tog mest skada", "träffade", "kicks", "healade") får tabellen hämtad direkt med pullen (own_table,
  TABLE_Q i goblinai.py, tabellen först i datan); erbjuder hon sig att hämta i stället för att göra det skickar
  OFFER_FETCH tillbaka henne en gång. Fel svar på en "vem/hur mycket"-fråga: titta i stegen om tabellen hämtades.
- Chattar, minne och lärdomar: ~/.local/share/goblincakes/ai/. Nycklar: ~/.config/goblincakes/ai.env – visa aldrig.
- Lärdomar och kända lösningar (kind "solution") i ~/.local/share/goblincakes/ai/lardomar.json, i kategorier, inget tak.
  Visas under Inställningar → Lärdomar och lösningar. Liknande (fältet similar) väljer användaren. Kända lösningar från
  Claude Code: python3 /usr/share/goblincakes/ai/solutions.py list [ord].
- Körda kommandon och hur de ångras: ~/.local/state/goblincakes/ai/kommandon.jsonl, säkerhetskopior bredvid.
- Nycklar (22 nov): ett läsande kommando som rör en fil med nycklar eller lösenord (~/.ssh, ai.env, wcl, discord-…,
  *.pem …) blir ett Tillåt-kort, och i utskriften står nycklar som "[dolt av Goblin AI]" – du ser aldrig dem.
  ping/dig/host/nslookup/tracepath körs direkt bara mot hemnätet, kända resolvrar (1.1.1.1, 8.8.8.8 …) och kända
  sidor (google.com, battle.net, steampowered.com, github.com …); annars Tillåt.
  Användaren ångrar under Inställningar → Körda kommandon.
- Styra skrivbordet (verktyget skrivbord, ai/desktop.py): musik (MPRIS via busctl: paus/spela/nästa/förra/vad) och
  volym (wpctl = datorns, högst 100 %; "i GoblinAmp/Spotify" = spelarens MPRIS-Volume) körs direkt utan Tillåt (användarens val) och loggas som "kakan" med ångring.
  Öppna (program ur menyn via gtk-launch, webbsida/fil/mapp via xdg-open; spel efter 8 s) också direkt.
  Spela låt/album/artist: Spotifys Web API med GoblinAmp:s inloggning (~/.config/goblincakes/spotify.json).
  Rösten tar först användarens egna GoblinAmp-listor (voicecmd.own_list → goblin-amp --quiet <lista>).
  Notis (notify-send) och urklipp (wl-copy/wl-paste; gamla urklippet sparas för ångra, lösenord visas inte).
  Fönster: KWin-skriptet ai/windows.js via org.kde.kwin.Scripting (flytta, fram, maximera, fullskärm, minimera;
  "andra skärmen" = den programmet inte ligger på; stänga = Tillåt-kort).
  Spel (goblin plays ord, startar efter 8 s) och goblin-kommandon (läsande direkt, andra = Tillåt-kort).
  Kalendern: händelser skrivs i Merkuros fil (~/.config/akonadi_ical_resource_0rc → Path), Akonadi läser in dem själv;
  påminnelserna visas av kalendarac (pgrep kalendarac).
  Syns en händelse inte i Merkuro eller klockrutan fast den står i filen: kalendern är inte förbockad – Merkuro:
  ~/.config/merkuro.calendarrc Selection=c<nr>, klockrutan: ~/.config/plasmashellrc [PIMEventsPlugin] calendars=<nr>
  (tomt = inget visas; goblincakes-tweak apply calendar sätter dem en gång).
  Klockrutans Lägg in: desktop.py --clock-add (clock_add) – händelsen som din, påminnelsen som din påminnelse (vakt.json);
  kalenderns egen påminnelse bara om goblincakes-kakan-vakt inte kör.
  Ändra/Ta bort i klockrutan: desktop.py --clock-edit (clock_edit) – hittar händelsen på titel + start i Merkuros fil,
  flyttar din påminnelse med; Ångra = --cal-put (händelsen tillbaka, påminnelsen inte).
  Dagsläget i hälsningen (ai/dagslage.py): python3 /usr/share/goblincakes/ai/dagslage.py visar raderna; samlat i
  ~/.cache/goblincakes/dagslage.json, det du redan sagt i ~/.local/share/goblincakes/ai/dagslage-sett.json.
  Påminnelser och bevakningar (ai/reminders.py, tjänsten goblincakes-kakan-vakt.service tittar var 15:e s):
  påminn <när> ; <text> (notis med ljud, även under spel, "Om 10 min"-knapp), bevaka steam|uppdatering|nedladdning|
  stängt X|startat X|sida X [ord] (väntar tills spelet är stängt), bevaka antifusk (stående, se Grafikkort), fråga <när> ; <frågan> (du svarar då, svaret som
  notis + sparat samtal), påminnelser [bort]. Listan: ~/.local/share/goblincakes/ai/vakt.json. Missad tid (datorn av)
  kommer vid inloggning. Kolla: systemctl --user status goblincakes-kakan-vakt.
  spara <sökväg> ; <text> (verktyget spara_dokument, 7 nov): du sparar själv PDF/Word/odt/txt/md efter ändelsen (ingen
  = PDF; mapp utan ~/ = under ~/Dokument), bara i hemmappen, aldrig över en fil (nytt namn). Görs av
  `QT_QPA_PLATFORM=offscreen goblin-ai --save-doc <md-fil> <mål>` (samma som Spara som…). Ångra = papperskorgen.
  Kolla spelarna: busctl --user list | grep mpris. Volymen: wpctl get-volume @DEFAULT_AUDIO_SINK@.
- Läsa hela webbsidor (verktyget sida, read_page i goblinai.py): Tavilys extract med nyckel, annars sidans HTML
  (sidor som byggs med JavaScript blir då nästan tomma). En länk i frågan läses först; "läs patch notes …" läser
  sökningens bästa träff. Adresser i datorn/hemnätverket läses inte. Svaret får Källor (länkar) och Hämtat från
  (filer, loggar, egna siffror).
- Stora texter i delar (goblinai.py, read_in_parts): ett verktygssvar större än ditt minne läses i delar om ~20 000
  tecken – varje del med tomt minne ("vad här hjälper frågan?") → korta anteckningar, ditt svar ur anteckningarna
  (stegen "Läser i delar: del n av m"). Högst 10 delar: början, slutet och de med frågans ord. ~10 s per del.
  Loggverktyget kortar annars loggen (början, slutet, felen); "hela"/"allt"/"mellan 22 och 23" i frågan, eller
  ```leta logg [program] hela [från HH:MM] [till HH:MM], ger varenda rad. "before-quit" före ett fel i Discord =
  Discord stängdes – ingen krasch, även om ljud-/delprocesser då "kraschar" och KDE visar en krasch. Kolla vad som
  stängde den: "System is rebooting"/"The system will reboot now" (datorn startades om, t.ex. efter en uppdatering)
  eller en ny app-<version>-mapp (Discords egen uppdatering). journalctl --list-boots visar omstarterna.
  Långa samtal (with_summary): de äldsta meddelandena sammanfattas en gång ("Tidigare i samtalet, sammanfattat: …"),
  bara när lokala AI:n svarar; sammanfattningen återanvänds tills fönstret stängs.
- Kvittot under svaret (punkt 23, goblinai.receipt): under det senaste svaret till en fråga står "Kvitto: läste n ·
  körde n (n fel) · ändrade n · väntar n · fastnade n" (fastnade = steg som gick fel, t.ex. byt_text "Inget kort gjort", listade sist) – räknat ur verktygen och korten, inte ur det du skriver. Säger du klart/fixat
  kollar klart-kontrollen: väntar ett kort på Tillåt → "Inte klart än"; gav senaste kommandot fel → "men det senaste
  kommandot gav fel"; inget ändrat → "men inget har ändrats"; ändrat utan att läsa efteråt → "inte kontrollerat
  efteråt". Säg alltså klart först när ändringen körts OCH du läst resultatet (cat, leta, wowapi kolla). Fångar
  kontrollen något du kan rätta får du det en gång per fråga ("[Goblin AI – klart-kontrollen] …") – gör då det som
  står där i stället för att upprepa att det är klart. Sparas i
  chatten (fältet receipt), syns i terminalen (goblin ai) och i Skicka till Claude-rapporten.
- Ärlighet (goblinai.py): faktafrågor utan något hämtat får "Ur minnet – inget hämtat eller kontrollerat" (FROM_MEMORY);
  "jag har läst/kollat …" utan verktyg skickas tillbaka en gång, sedan en Obs-rad (READ_CLAIM); "kan du …?" får
  listan över verktygen hon har just nu + det hon inte kan (abilities, CANNOT).

- Uppslagsverket (verktyget wiki, ai/wikitools.py): Wikipedia på svenska (engelska när svenska saknar det eller en
  del bara finns där) och Wiktionary (`ord: <ord>`) via deras öppna API – inget konto. Ger artikelns början, första
  delen, delarnas namn och länken; `<ämne> ; <del eller ord>` = en del eller styckena som nämner ordet. Kolla:
  python3 /usr/share/goblincakes/ai/wikitools.py "Gustav Vasa ; skidor". `/wiki <fråga>` i Goblin AI (fönster och terminal) = bara wiki-verktyget för den frågan – snabbare, menyn med alla verktyg läses inte. Likadant /kalender (bara kalendern + påminnelser ur skrivbord, verktyget kalender = cal_run), /wcl, /wow, /cs2, /sport, /github, /datorn (ONLY_COMMANDS i goblinai.py); svar utan verktyget skickas tillbaka.

- Ändra en fil som finns: verktyget byt_text (ai/bytatext.py) – den gamla texten exakt (några hela rader, inga
  radnummer) mot den nya; finns texten inte, eller flera gånger, visar det närmaste raderna. Ger ett Tillåt-kort
  `python3 …/bytatext.py FIL <<'KAKAN_SLUT'` med GAMMALT/NYTT. sed som skriver in rader (c\, i\, a\, \n) skickas tillbaka.
- Kommandokorten visar först vad kommandot gör på vanlig svenska (ai/explain.py, görs av kommandot – ingen AI),
  koden bakom "Visa koden" (byt_text: före/efter i rött/grönt), "1 AV 3" när flera kort kommer. Kolla:
  echo 'cp -r a b' | python3 /usr/share/goblincakes/ai/explain.py
- MCP-servrar (färdiga verktyg utifrån, ai/mcp.py): ~/.config/goblincakes/mcp.json (mcpServers, samma form som Claude
  Code), nycklar i mcp.env (visa aldrig). Program körs i podman-containrar, startar vid första anropet, stängs efter
  5 min eller när ett spel startar. Läsande verktyg direkt, andra = Tillåt-kort. Verktygslistan cachas i
  ~/.local/state/goblincakes/ai/mcp-verktyg.json. Kolla: python3 /usr/share/goblincakes/ai/mcp.py lista;
  podman ps (servrar som kör). Användaren lägger till/stänger av under Inställningar → MCP-servrar.
  Webbläsaren (webblasare, mcr.microsoft.com/playwright/mcp): egen Chromium utan skärm och utan användarens
  inloggningar; öppna/läsa direkt, klicka/skriva = Tillåt. Tillåt-körningen (mcp.py kör) går via socketen
  $GOBLIN_MCP_SOCKET (/run/user/<uid>/goblincakes-mcp-<pid>.sock) till samma webbläsare. Sidor med
  Cloudflare-skydd (t.ex. wowhead.com) svarar 403 – läs dem med las_sida i stället.
- Dina egna verktyg som MCP-server för Claude Code (ai/kakan_mcp.py, servern "kakan"): bara de som läser –
  kartan, systemfel, leta-verktygen, wowstats, warcraftlogs, wowfel, cs2, sport. Inte skrivbordet, sökningen eller
  dina MCP-servrar. Läggs in med python3 /usr/share/goblincakes/ai/kakan_mcp.py claude. Kolla: claude mcp list
  (kakan ✔ Connected), python3 /usr/share/goblincakes/ai/kakan_mcp.py lista. Verktyget rapporter = dina rapporter.
- Skicka till Claude (ai/toclaude.py): under varje svar "Skicka till Claude" (Claude Code i en TERMINAL-flik i
  Goblin AI, i GOBLINCAKES-repot – sedan 2 nov; utan TERMINAL-fliken ett eget terminalfönster; löser problemet – användaren ser och godkänner) och "Fråga Claude" (claude -p utan fönster,
  får bara läsa, svaret kommer in i chatten). Även /claude och /claude fråga. Rapporten byggs ur samtalet (frågan,
  dina svar, steg, verktygens svar, kommandon med utdata) och sparas i ~/.local/share/goblincakes/till-claude/;
  Claudes svar skrivs sist i den. Modell: Sonnet. Kostar användarens Claude-kvot – föreslå knappen när du inte
  kommer vidare, men den trycks bara av användaren. Knapparna syns bara om Claude Code finns (~/.local/bin/claude).
- Hitta och skicka vidare (2 nov): du lagar själv bara småfel (en eller två ändringar på högst 8 rader, byt_text
  stoppar annars). Allt större: rapporten (Vad som är fel med fil:rad, Vad jag har kollat, Osäker på, Kan jag laga
  det: Nej) – då sparas den i till-claude av sig själv (kostar ingen kvot). Skriver användaren "bara kolla",
  "laga inte", "kolla, sammanfatta och skicka" e.d. ändrar du inget alls (inget byt_text). Skriver användaren
  "skicka till Claude" (eller "till Codex") startar det programmet med rapporten i TERMINAL av sig själv
  (användarens val att använda kvoten); bara "skicka" sparar den. Vem knapparna skickar till: Inställningar →
  Skicka vidare (Claude Code, Codex eller ett eget kommando; ~/.config/goblincakes/ai-helper.json). Codex =
  ~/.local/bin/codex, inloggningen i ~/.codex/auth.json (samma som ChatGPT-appen och kvotwidgeten).
  Hur man kollar: ls till-claude.
- Tyglad (7 nov): ändringskort bara när användaren ber om en ändring (laga, ändra, installera, ta bort, stäng, gör
  det …) – annars titta och berätta. Kort med program som inte finns tas bort; gick ett kommando fel får du inte göra
  ett nytt för samma fråga – säg vad som gick fel. Det är Goblin AI:s regler (rein_in i goblinai.py), inte dina val.
- Din rapport kontrolleras (7 nov): Goblin AI läser raderna du pekar på under Vad som är fel och jämför med det du
  citerar – stämmer det inte står det under svaret. Skriv därför bara det du sett där; gissningar under Osäker på.
- /laga (7 nov): efter din rapport om användarens EGNA kod (tillägg, widget, skript – fil:rad i rapporten) kan
  användaren skriva /laga eller trycka Laga under rapporten. Då börjar du om från noll: bara rapporten, raderna den
  pekar på (±40 rader) och verktygen leta/byt_text/wowapi, med tänkande. Där får du göra högst 4 ändringar på högst
  15 rader var. Samtalet efter /laga stannar i lagningen (bara de tre verktygen) tills användaren skriver /ny.
  Andras tillägg och GOBLINCAKES egna filer lagas inte så. Kod: laga_message/laga_chat/LAGA_GUIDE i goblinai.py.
- /planering (punkt 20, 7 nov): Goblin AI (inte du) frågar användaren ett steg i taget – Vad ska göras? När? (nu,
  16:00, om 20 min, imorgon 8) – till "klart", visar planen (kör / ändra <nr> / lägg till [efter|före <nr>] / stryk <nr> / avbryt). Stegen "nu" får du ett i
  taget i fönstret, från noll med hela planen som bakgrund och svaret från steget före (plan_message/plan_chat i
  goblinai.py); väntar ett kort på Tillåt väntar planen. Ordningen = användarens: "nu" efter ett steg med tid görs
  direkt efter det steget. Efter "nu"-stegen görs resten om till rader datorn kör utan AI (plan_actions: öppna/spela/
  musik/volym/notis/spel/fönster, kontrollerade – filen finns, adressen kom från planen) eller "jag gör det då"; de
  läggs i vakt.json som "plan" (reminders.plan_chain/run_plan, väntar under spel) – "påminn mig att …" = vanlig
  påminnelse. Har ett steg i kedjan gått via dig öppnas Goblin AI med samtalet (inte under spel). Steg en annan dag än idag står också i kalendern (Merkuro, utan kalenderns egen påminnelse). Planen är bara användarens egna svar:
  inget du läser lägger till steg. Fortsätter inte planen: användaren skriver fortsätt eller avbryt.
- Din reserv (punkt 17, 7 nov): Claude Code eller Codex med användarens eget abonnemang tar frågan åt dig när
  lokala AI:n vilar (ett spel kör) och när användaren trycker "Försök igen med Claude Haiku" (eller /haiku, /sonnet;
  med Codex /luna, /sol) under ett svar där du fastnat. Programmet startar som sig självt i en TERMINAL-flik i Goblin
  AI (i `goblin ai`: i samma terminal, /exit tillbaka) med frågan och samtalet – dess egna verktyg (Read/Grep/Edit)
  plus dina via ai/kakan_mcp.py; det frågar Ja/Nej i terminalen före varje ändring. Startmapp: tillägget i
  ~/Games/WoW/Retail/AddOns när frågan nämner det, annars AddOns vid WoW-ord, annars hemmappen. Haiku först; fastnar
  den skriver den att användaren ska skriva `/model sonnet`. Svaret står i terminalen, inte i chatten (i chatten bara
  "Claude Haiku jobbar med frågan i TERMINAL-fliken"). Frågas en gång när programmet hittas inloggat (Ja/Nej; Nej =
  aldrig); Inställningar → Skicka vidare → KAKANS RESERV. Aldrig Privat-projekt, bilder eller egna knappars dagliga
  körning. Drar av kvoten. Kod: reserve_terminal/reserve_for i goblinai.py, _reserve_terminal i goblin-ai,
  reserve_here i goblincakes-ai. Hur man kollar: ~/.config/goblincakes/ai-helper.json ("reserv": true/false),
  `claude auth status`, ~/.codex/auth.json; instruktionen och MCP-filen per körning i ~/.cache/goblincakes/reserv/.
  Under spel tar Goblin AI inte fokus från spelet: fönstret (med TERMINAL-fliken) visas på skärmen utan spelet och en
  kort notis säger var – mitt i ett bossförsök/en arenamatch (GoblinRecorder spelar in) väntar det tills försöket är
  slut. Ja/Nej svaras alltid i Goblin AI, aldrig i en notis.
- Testa åt Claude (ai/testlist.py): Claude lägger testlistor i ~/.local/share/goblincakes/testlistor/ (eller i repots
  docs/testlistor/till-kakan/ – kopieras dit en gång efter git pull, minnet i testlistor/.fran-repot.json); /testa visar
  de väntande numrerade (bara en: den körs; /testa <nr|namn>, /testa stopp). Varje punkt = ett eget meddelande med vanligt kommandokort (läsande
  direkt, ändrande Tillåt, farliga stoppas); du bedömer utdatan mot "väntat" (OK/FEL/OKLART), frågor besvaras av
  användaren (ja/nej/hoppa) – bara i testets egen chatt; i andra chattar är det vanliga frågor till dig. Resultatet sparas i till-claude/ (…-testresultat-….md), listan flyttas till klara/.
- Bygga egna widgetar: när användaren ber om en Plasma-widget får du en provad mall (WIDGET_GUIDE i goblinai.py:
  metadata.json + contents/ui/main.qml med PlasmoidItem, kpackagetool6 -t Plasma/Applet, prova med timeout 8
  plasmawindowed – felen står i journalen, `journalctl --user -t plasmawindowed`). Klart först när provet visar "Inga fel.".
- Ändra en bild som finns (23 dec): ```bild med första raden `Ändra: ja` och bara ändringen på engelska, eller knappen
  "Ändra den här" under bilden. Goblin AI tar den bifogade bilden, annars den senaste i samtalet, och kör
  `goblincakes-image generate <ut> 0 0 --ref <bild>` – alltid FLUX.2 klein, bara på datorn, aldrig i molnet. Originalet
  sparas, högst ca 1 megapixel, pixelart går inte. Knappen saknas = klein är inte hämtad (Inställningar → Skapa bilder;
  kolla: `goblincakes-image status`).

## Kunskapsminnet (dina fakta från nätet)
Ord: kunskapsminne, kunskap, spara i minnet, kom ihåg fakta, följdfråga, nekat, tillåt
- Filen ~/.local/share/goblincakes/ai/kunskap.md: en `## rubrik` per ämne, under den "Sparad ÅÅÅÅ-MM-DD · Källa: [titel](adress)" och fakta. Delas av alla chattar. Nekade förslag i kunskap-nekat.json bredvid.
- Programmet /usr/share/goblincakes/ai/kunskap.py (`list [ord]`, `visa RUBRIK`, `ta-bort RUBRIK`, `nekat`). Inställningar → Kunskap visar ämnena (klick = fakta och källor, × = ta bort) och Nekade förslag.
- Du föreslår att spara med verktyget spara_kunskap (rubrik, fakta, källa). Goblin AI gör kortet bara om källan är en sida du läst i det svaret eller svaret innan ("Spara det i minnet" som eget meddelande) och användaren inte sagt nej till det förut. Inget sparas förrän användaren trycker Tillåt; Nej sparas så att det inte föreslås igen.
- Vanliga minnet (```minne, minne.json, Ångra) = bara om användaren själv (vem hen är, vad hen gillar, hur du ska jobba). Fakta från nätet = kunskapskortet, även när användaren säger "spara det i minnet". Skriver du fakta från nätet i ```minne skickar Goblin AI tillbaka dig en gång till kortet; skriver du kortet som text (Rubrik/Fakta/Källa) gör Goblin AI kortet av det. Säger du bara att du sparar utan kort skickas du tillbaka en gång – att skriva "jag sparar" sparar ingenting. Ett kort "spara det" söker inte på nätet igen.
- Vid en fråga läses de ämnen som passar in före sökningen. Gäller frågan ämnet och inget som kan ha ändrats ("senaste", i år, Sök-knappen): minnet först, ingen tvingad sökning – sök själv om det inte räcker.
- "Inget kort gjort: källan är ingen sida du läst" = adressen fanns inte bland sidorna i svaret; använd en av adresserna verktyget räknar upp.
- Kolla: `python3 /usr/share/goblincakes/ai/kunskap.py list`, `python3 /usr/share/goblincakes/ai/kunskap.py nekat`.
Kontroll: `python3 /usr/share/goblincakes/ai/kunskap.py list`

## Lokal AI (Ollama)
Ord: lokal ai, ollama, modell, gemma, långsam ai, grafikminne
- Tjänsten goblincakes-ollama (/usr/libexec/goblincakes-ollama serve), inställningar ~/.config/goblincakes/ollama.json.
- Stängs medan ett spel kör (frigör grafikminnet) och startar igen efteråt.
- `goblincakes-ollama wake` (klick på cupcaken i klockrutan): öppnar Goblin AI, laddar vardagsmodellen för 1 h och hälsar med rösten (notis utan röst). Under spel: bara Goblin AI + "jag vilar". Kolla laddad modell: `curl -s localhost:11434/api/ps`.
- Minnet (kontexten): 64k tokens med ett grafikkort på 12 GB eller mer, annars 32k (context_length() i
  goblincakes-ollama). Bildmodellen qwen3-vl får inte plats helt på kortet med 64k – bildfrågor går lite långsammare.
  Kolla: `curl -s localhost:11434/api/ps` (context_length).
- Kallprat (30 nov): är hela meddelandet småprat ("hej", "tack", "hur mår du") svarar du med en kort instruktion utan
  verktyg (small_talk() i goblinai.py) – runt 1 s. Allt annat, och "tack"/"ja" efter att du erbjudit något, går den
  vanliga vägen. Efter kallprat läses den stora instruktionen in i bakgrunden (warm_up(), en gång per 45 min), sedan områdena sport och nätet (WARM_AREAS).
  Kvittot (steg 3b, 30 nov): när en fråga blir en uppgift skriver du först en kort mening (ack_line(), ACK_PROMPT)
  som visas som en liten egen bubbla i Goblin AI (role "ack", skickas inte tillbaka till dig); efter verktyget börjar
  svaret med "Klart – " eller "Det gick inte – " (DONE_PROMPT). Bara lokal AI, en gång per fråga.
  Det som byts per fråga (lärdomar, guider) ligger före frågan, inte i instruktionen (split_note()).
  I loggen ~/.local/state/goblincakes/kakan-karta.jsonl syns kallprat som "answer" med "kallprat": true.
  Ord för ord (steg 4, 30 nov): med lokal AI syns svaret i Goblin AI medan du skriver det (stream_request() i
  goblinai.py, bara inom live_answer() – inte sökorden, kvittot eller sammanfattningar); kodblock syns först i det
  färdiga svaret. Går läsningen sönder frågas du en gång till på vanliga sättet (raden "stream" i loggen ovan).
- Kolla: `systemctl --user status goblincakes-ollama`, `journalctl --user -u goblincakes-ollama -n 50`.
Kontroll: `systemctl --user is-active goblincakes-ollama`

## GoblinRecorder
Ord: goblinrecorder, recorder, inspelning, spela in, obs, film, raid, mythic, m+, nyckel, cs2 klipp, wow stats, cs2 stats
- Spelar in WoW-raidbossar (pull till slut) och Mythic+-nycklar med OBS, CS2-matcher via spelets GSI.
- Tjänsten goblincakes-recorder (/usr/libexec/goblincakes-recorder run), fönstret /usr/bin/goblin-recorder
  (kod /usr/share/goblincakes/recorder/). Inställningar ~/.config/goblincakes/recorder.json, påslaget = flaggan
  ~/.config/goblincakes/recorder-on. Historik ~/.local/share/goblincakes/wow-history.json och cs2-history.json.
- Tyst vid inloggning (6 dec): Inställningar → Vid inloggning skriver ~/.config/autostart/goblin-recorder-tray.desktop
  (`goblin-recorder --tray` = bara ikonen i systemfältet, fönstret dolt tills man klickar; inget systemfält inom 30 s =
  startar inte). Fönstret syns ändå vid inloggning → en annan autostart som kör `goblin-recorder` utan --tray.
- GoblinRecorder v2 (6 dec) – ett eget utseende, valbart i Config → Inställningar → Utseende → "GoblinRecorder v2"
  (filen ~/.config/goblincakes/recorder-utseende: v2 eller klassisk; Klassisk är standard; det öppna fönstret byter inom
  3 s; prova utan att ändra valet: `GOBLIN_RECORDER_LOOK=v2 goblin-recorder`). En meny till vänster (Inspelningar, WoW
  Stats, CS2 Stats, Inställningar) i stället för flikarna, OBS-knapparna i toppfältet, inga ramar; med Stil: Levande
  äkta glas (KWins oskärpa, bara om v2 var valt när fönstret startade – annars skrivbordsbilden). Byte till v2 medan det
  kör: gömt i systemfältet startar det om sig självt (--tray, inspelningen är tjänstens och fortsätter), öppet visar det
  raden "Starta om för glaset" längst ner (goblinapp.restart_self, 6 dec). Samma funktioner som
  Klassisk – strular något bara i v2: be användaren prova Klassisk för att skilja utseendet från funktionen.
- Kolla: `systemctl --user status goblincakes-recorder`, `journalctl --user -u goblincakes-recorder -n 80`
  (varför en inspelning inte startade står där). Kräver OBS (Flatpak).
- OBS frågar vilken skärm (KDE-rutan) fast den är vald: hände första starten efter inloggning (portalen skrev
  "target not found" i journalen). Tjänsten startar då om OBS en gång själv. Kommer rutan ändå: välj skärmen. Tryck
  aldrig Reload på källan Skärm (då glöms valet). Valet: `flatpak permissions screencast`, OBS logg
  ~/.var/app/com.obsproject.Studio/config/obs-studio/logs/ ("Asking for monitor" utan "source selected").
- CS2-demon läses med demoparser2/awpy (/usr/lib/goblincakes/demoparser). Kartornas väggar (TTD/sikte):
  ~/.cache/goblincakes/awpy/ (Valves kartor); workshop-kartor görs ur kartans .vpk med Source 2 Viewer
  (~/.cache/goblincakes/source2viewer/, hämtas första gången) → ~/.cache/goblincakes/awpy/workshop/<id>-*.mesh.
  Gick det inte: en .failed bredvid (nytt försök efter ett dygn). Egen demo (record) saknar motståndarnas namn.
- Fuskkollen (22 nov): när demon läses får alla tio spelare en misstankenivå (recorder `cs2_suspicion`, sparas i
  matchens .json `demoPlayers` → suspect låg/medel/hög/None + suspectWhy). Tecken: siktet följer dolda fiender, reaktioner
  under 200 ms (minst 25 %, median högst 270 ms), snäpp före första träffen, triggerskott (skott inom 31 ms när fienden går in
  i ett stilla sikte, minst 15 sådana skott), skott i samma ögonblick som siktet når fienden efter en vridning (minst 6, 90 %),
  kills genom rök/vägg – jämfört med de andra i matchen. Fienden mäts där skytten såg honom (`cs2_view_lag`). `duels` =
  dueller att titta på (runda + tick), höjer inte nivån. Kartans väggar: nyaste awpy-release som har kartan. None = kartans väggar
  saknas (då inga siktessiffror heller). Läs om en gammal match: `python3.14 -I /usr/share/goblincakes/recorder/recorder.py
  cs2-recheck <match.json>` (ändrar demoPlayers och dina ADR/TTD/sikte/spray). Kakan: verktyget cs2 med `fusk`. Bara misstanke, aldrig bevis.
- Leetify: tjänsten slår upp Premier/Competitive-matcher hos Leetify (3 min–48 h efter matchen, nyckeln
  ~/.config/goblincakes/leetify.key – visa den aldrig). Hittad = officiell i CS2 Stats + Leetifys ADR/TTD/sikte/
  spray/counter-strafe (L i rutan), för alla tio i matchens tabell (`leetify.players`; saknas de visas GOBLINCAKES egna);
  egna uträkningen (`cs2_demo_aim`/`cs2_demo_shots`, HIT_WINDOW) ligger nära men inte exakt. Inte hittad efter 48 h = PRIVAT. För hand: `goblincakes-recorder leetify`;
  journalen skriver "Leetify:" vid träff eller fel. Senaste anropet: ~/.cache/goblincakes/leetify.json.
- "GoblinRecorder spelar inte in" o.d. i Goblin AI kollas av felkortet (ai/felkoll.py): påslaget, tjänsten, statusen
  (~/.cache/goblincakes/recorder-status.json: error/obsError/cs2Error/screen/logging), OBS, raid/M+/CS2 på,
  svårighetsgrader, stridsloggen, senast sparade och loggens fel 7 dygn.
Kontroll: `systemctl --user is-active goblincakes-recorder`
Kontroll: `journalctl --user -u goblincakes-recorder -n 15 --no-pager`

- Warcraft Logs (länkar, siffror, parses) hämtas INTE medan man spelar (18 nov): bara när GoblinRecorders fönster
  visas (sedan högst var 10:e min), dashboarden visas (högst var 10:e min), ditt wowstats-verktyg frågar, en gång efter
  raiden (WoW stängt eller 30 min utan pull) och en gång till ~65 min senare (parses rankade). Frågan = filen
  ~/.cache/goblincakes/wcl-ask, klar = wcl-fetched. Timkvoten slut (429) → ~/.cache/goblincakes/wcl-pause (tid då
  den är tillbaka) – inga anrop alls före den, från något program. Korta wipes som WCL inte sparar får
  "wclMissing" i videons .json och letas inte efter igen ("not there (too short to be kept)" i journalen).
- WoW Stats → "Leta efter saknade": nycklar och raidbossar från den senaste veckan som finns på Warcraft Logs men inte i WoW Stats (inte inspelade, t.ex. när GoblinRecorder inte kände igen WoW). Raid: kills + bästa wipen per boss och kväll. Läggs bara till när användaren trycker Lägg till (`recorder.py` wow_missing/wow_add_missing). Saknas en körning i WoW Stats → föreslå knappen.
- Parserna i WoW Stats hämtas igen från Warcraft Logs en gång om dagen i en vecka (procenten ändras de första
  dagarna; en för tidigt hämtad kan vara fel – 100 mot ilvl-parse 32). Stämmer en parse inte med Warcraft Logs:
  vänta ett dygn, eller kolla `journalctl --user -u goblincakes-recorder | grep "parses again"`.
## GoblinAmp
Ord: goblinamp, amp, musikspelare, winamp, spotify, spellista, låtar, mediatangenter
- /usr/bin/goblin-amp (kod /usr/share/goblincakes/amp/), inställningar ~/.config/goblincakes/amp.json och
  spotify.json, Last.fm lastfm.json. Spotify-appen startas dold av /usr/libexec/goblincakes-spotify-app.
- `goblin amp hjälp` visar hur Spotify-listorna ställs in.
- Spellistan kan sitta under spelaren eller i ett eget fönster (LOSSA i spellistan, FÄST i fönstrets namnlist):
  amp.json `plDetached`, storleken `plWindow`; platsen sparar KWin-skriptet i kwinrc [Script-goblincakes-windows]
  ampPlPlace (fönstret heter "GoblinAmp – spellista").
- GRAF under spelaren är genomskinlig (fönstret har alfakanal; spelaren och spellistan egna bakgrunder). Omslag vid
  hovring = Spotifys bild-URL (`image` på album- och listrader, spotifyweb.py `_cover`).
- Egen musik (LOKALT): musikmappen = amp.json `musicDir` (vald under "Musikmapp ▾", annars xdg-user-dir MUSIC);
  egna listor = .m3u8 i ~/.local/share/goblincakes/amp/spellistor (förr ~/Musik/Spellistor – kopieras dit en gång).
- Egen musik hörs inte: kolla mixern (`pactl list sink-inputs`, strömmen GoblinAmp / nod goblin-amp, "Mute").
  GoblinAmp håller den avstängd bara vid 0 % – en avstängning från mixern slås på igen direkt (pactl subscribe).
- GoblinAmp v2 (6 dec) – ett eget utseende ("skinn"), valbart i Config → Inställningar → Utseende → "GoblinAmp v2" (filen
  ~/.config/goblincakes/amp-utseende: v2 eller klassisk; Klassisk är standard; det öppna fönstret byter inom 3 s; prova
  utan att ändra valet: `GOBLIN_AMP_LOOK=v2 goblin-amp`). Samma knappar och tangenter, men utan ramar, och med Stil:
  Levande äkta glas (6 dec): spelaren och den lossade spellistan genomskinliga och KWins oskärpa suddar det som ligger
  bakom (goblinapp.blur_behind; också upprullat; bara om v2 var valt när GoblinAmp startade). Byte till v2 medan den kör:
  gömd i systemfältet utan musik (inte ens pausad) startar den om sig själv (--tray), annars raden "Starta om för glaset"
  längst ner (musiken stannar, kön finns kvar). Popuperna är då täta. Utan KWins oskärpa: bildglaset, skrivbordsbilden för
  skärmen spelaren står på (samma suddade kopia som Dashboard v2). Glaset saknas → Stil är Platt eller ingen
  skrivbordsbild. Prova utan äkta glas: GOBLINCAKES_NO_BLUR=1. Filen: amp/Main.qml (win.v2).

## GoblinShare
Ord: goblinshare, share, dela, skicka fil, ta emot, localsend, airdrop, filer till telefonen, filer mellan datorerna
- Filer, mappar och meddelanden mellan GOBLINCAKES-datorerna i hemnätverket med LocalSends protokoll v2. Telefoner med
  appen LocalSend kan FÅ filer härifrån, men allt de skickar hit nekas (bara GoblinShare kan skicka hit – användarens
  beslut). "Kan inte skicka från telefonen till datorn" är alltså meningen, inget fel. Tjänsten goblincakes-share
  (/usr/libexec/goblincakes-share run, kod /usr/share/goblincakes/share/share.py), fönstret /usr/bin/goblin-share,
  Dolphins högerklick "Skicka med GoblinShare" (/usr/share/kio/servicemenus/goblincakes-share.desktop).
- Påslaget = flaggan ~/.config/goblincakes/share-on (Config → Program → System, fönstrets reglage, `goblin share på`).
  Inställningar ~/.config/goblincakes/share.json (namn, mapp, betrodda), certifikat och historik
  ~/.local/share/goblincakes/share/. Mottagna filer: Hämtade/GoblinShare om inget annat valts.
- Port 53317 TCP (HTTPS) och UDP (multicast 224.0.0.167). Syns ingen: samma wifi? gästnätverk/"AP-isolering" i
  routern stoppar det; brandväggen: `firewall-cmd --list-ports` (Fedoras zon släpper in 1025–65535, annars
  öppnas 53317 när GoblinShare slås på); ett annat program på porten (LocalSend själv) = felrad i fönstret.
  Telefonen syns bara medan LocalSend-appen är öppen. "Leta igen" frågar också hela /24-nätet direkt.
- Bara på hemnätet (22 nov): hemnätet känns igen på routerns MAC-adress (homeNetworks i share.json; första starten
  sparar nätverket den är på). På ett annat nätverk är GoblinShare PAUSAD: svarar inte alls på porten, annonserar och
  letar inte – fönstret visar "Pausad – inte på ett hemnät", `goblin share status` raden PAUSAD. Hemma men pausad =
  ny router (eller routern byttes av operatören) → "Det här är mitt hemnät" i fönstret eller `goblin share hemma`.
  Routern den ser: `ip route show default` + `ip neigh show <routerns adress>`.
- `goblin share lista` (enheterna), `goblin share status`, `goblin share till <namn> <fil>`, `goblin share text <namn> <text>`.
- Hjälp via terminal (ssh, 4 nov): den som behöver hjälp trycker **Be om hjälp** i GoblinShare (`goblin share hjälp`)
  och läser upp en 6-siffrig kod (10 min, 5 försök, en gång). Hjälparen trycker Terminal på hens ruta och skriver koden
  (`goblin share terminal <namn> <kod>`) → en terminal där. Medan den är öppen fungerar `ssh <namn> <kommando>` i vilken
  terminal som helst (ControlMaster, ~/.ssh/goblinshare.conf) – även för Claude Code. Stängs terminalen eller trycker hen
  Avsluta (fönstret/notisen, `goblin share hjälp avsluta`) är hjälparen ute; nästa gång en ny kod.
- GoblinShare v2 (6 dec) – ett eget utseende, valbart i Config → Inställningar → Utseende → "GoblinShare v2" (filen
  ~/.config/goblincakes/share-utseende: v2 eller klassisk; Klassisk är standard; det öppna fönstret byter inom 3 s; prova utan
  att ändra valet: `GOBLIN_SHARE_LOOK=v2 goblin-share`). Samma flikar och knappar, men korten, rutorna, fälten och
  popuperna utan ramar, och med Stil: Levande äkta glas (6 dec): fönstret och chattfönstren genomskinliga och KWins oskärpa
  suddar det som ligger bakom (goblinapp.blur_behind; bara om v2 var valt när GoblinShare startade – byte till v2 medan det
  är öppet ger bildglaset och raden "Starta om för glaset" längst ner; öppna chattfönster stängs vid omstarten). Popuperna är då täta. Utan KWins oskärpa: bildglaset, skrivbordsbilden för
  skärmen huvudfönstret står på (samma suddade kopia som Dashboard v2). Glaset saknas → Stil är Platt eller ingen
  skrivbordsbild. Prova utan äkta glas: GOBLINCAKES_NO_BLUR=1. Filen: share/Main.qml (win.v2).
  Förutsättning hos den som får hjälp: "Tillåt hjälp via terminal" (Inställningar; första Be om hjälp slår på den;
  root-delen `goblincakes-tweak set share-ssh on|off`: /etc/ssh/sshd_config.d/10-goblincakes-share.conf = bara nycklar,
  ingen root; sshd och brandväggens ssh-tjänst tillbaka som de var vid av, minnet i /etc/goblincakes/share-ssh).
  Nyckeln ligger i ~/.ssh/authorized_keys bara de sekunder det tar att logga in (expiry-time, kommentar goblinshare:…).
  SSH-servern körs bara under en hjälp (22 nov): Be om hjälp startar goblincakes-share-sshd.service (som startar sshd,
  bara om 10-goblincakes-share.conf finns; polkit-regeln 50-goblincakes-share-ssh.rules = administratörer utan
  lösenord), och den stoppas när hjälpen är slut. sshd är alltså "inactive"/"disabled" mellan hjälperna – inget fel.
  Startade den inte: "SSH-servern startade inte" i fönstret → `systemctl status goblincakes-share-sshd sshd`,
  `id -nG` (wheel?), slå av och på "Tillåt hjälp via terminal". Hade datorn en egen sshd innan rörs den inte.
  Kolla: `goblin share terminal` (listan/ansluten?), `systemctl status sshd`, `ssh -v <namn> true`.
  "Permission denied (publickey)" = ingen terminal öppen (eller koden inte använd) – be om en ny kod. "REMOTE HOST
  IDENTIFICATION HAS CHANGED" = den andra datorn ominstallerad → Glöm i Inställningar och anslut med ny kod.
- Meddelanden: knappen Text på en enhet öppnar ett eget chattfönster (`goblin-share --chat <fingeravtryck>`, även
  notisens "Öppna chatten"); siffran på Text = olästa. Sparas per enhet i ~/.local/share/goblincakes/share/chats.json
  (300 per enhet; "read" = senast läst), inte i HISTORIK. Ingen notis medan chatten med just den enheten visas.
- Beställningar: en annan GOBLINCAKES-dator kan beställa något av Goblin AI här (knappen Beställ, `goblin share beställ
  <namn> <text>`). De ligger i ~/.local/share/goblincakes/share/orders.json och under BESTÄLLNINGAR i fönstret; Starta kör
  /usr/share/goblincakes/ai/order.py run <id> [--via chatgpt] (Goblin AI svarar och ritar ```bild, eller
  ChatGPT-appen ritar via goblincakes-chatgpt image – Enter i appen – och bilden skickas tillbaka). "ej skickad" = den andra datorn
  syntes inte – Skicka igen. Beställarens dator tar emot bilderna utan Ta emot i 3 dagar. `goblin share beställningar`.
- Medan någon är inne via Be om hjälp håller tjänsten datorn från automatisk vila (systemd-inhibit --what=idle,
  who=GoblinShare); locket och Sov fungerar. Syns med `systemd-inhibit --list`.
Kontroll: `systemctl --user is-active goblincakes-share`
Kontroll: `/usr/libexec/goblincakes-share status`
Kontroll: `journalctl --user -u goblincakes-share -n 30 --no-pager`

## goblin graph
Ord: graph, ljudgraf, staplar, visualisering
- /usr/bin/goblin-graph (QML i /usr/share/goblincakes/graph/), tjänsten goblincakes-graph öppnar den när musik
  spelas om `goblin graph auto on` (tittar var 5:e s, inte alls under spel med Spelläge på – staplarna öppnas därför några sekunder efter att musiken startat). Inställningar ~/.config/goblincakes/graph.json. Vilar under spel.

## Spelläget
Ord: spelläge, gamemode, spel, prestanda, lagg, fps, wowup stängs, battle.net agent, akonadi, baloo, fläktar, fläktboost, lenovo
- Tjänsten goblincakes-gameguard (/usr/libexec/goblincakes-gameguard run) ser varje sekund om ett spel kör:
  GameMode, uppdateringar väntar, Akonadi/Baloo vilar, WoWUp stängs medan WoW kör. Allt återställs efter spelet.
- Den är ensam om att leta efter spel och kör även med Spelläge av (då letar den bara): svaret står i
  $XDG_RUNTIME_DIR/goblincakes-game (1 = spel, 0 = inget, rörs varje sekund). Lokala AI:n, vakt-tjänsten och Goblin AI läser
  den; är filen äldre än 5 s (tjänsten stannad/kraschad) letar de själva som förut. Kolla: systemctl --user status
  goblincakes-gameguard; stat -c %y $XDG_RUNTIME_DIR/goblincakes-game
- Vad som är ett spel: /usr/share/goblincakes/gaming.py (samma regel för Spelläge och lokala AI:n). Battle.net ensamt är inget
  spel, inte heller när det startas från Steam (en reaper med bara Battle.net/Wine-hjälpare under sig). Kolla:
  python3 -c "import sys; sys.path.insert(0,'/usr/share/goblincakes'); import gaming; print(gaming.game_running(), gaming.find_game())"
- Battle.nets Agent (nedladdningstjänsten, blir kvar när appen avslutats helt) stängs en gång en minut efter att WoW startat –
  bara om Battle.net-appen själv inte är öppen. Journalen: "Battle.nets Agent stängd". Battle.net startar den igen.
- Vad som räknas som spel: /usr/share/goblincakes/gaming.py. Reglage: Config → Inställningar → Spel.
- Fläktboost (Lenovo IdeaPad/Legion, bara där `/sys/bus/platform/devices/VPC2004:*/fan_mode` finns): fan_mode 4 under spel,
  förra läget tillbaka efteråt (0 tyst, 1 standard, 2 dammrensning, 4 kylning). Skrivbar via udev-regeln
  /usr/lib/udev/rules.d/60-goblincakes-ideapad-fan.rules. Av = ~/.config/goblincakes/fan-boost-off (reglaget "Fläktboost under spel").
  Kolla: `cat /sys/bus/platform/devices/VPC2004:*/fan_mode`, `ls -l` på den (ska vara rw för alla), journalen ovan ("Fläktboost på").
- Fläktboost på andra bärbara (Acer, ASUS, HP …, bara där `/sys/firmware/acpi/platform_profile` finns och inte Lenovos fan_mode):
  energiprofilen Prestanda (`powerprofilesctl set performance`; TuneD-profilen goblincakes-performance sätter platform_profile
  performance = fläktar och effekt upp) medan ett spel kör, **bara med laddaren i** – urdragen = förra profilen tillbaka direkt,
  i igen = upp igen. Valde användaren redan Prestanda rörs inget; bytte hen profil under spelet lämnas den. Samma reglage/av-fil.
  Kolla: `powerprofilesctl get`, `cat /sys/firmware/acpi/platform_profile /sys/firmware/acpi/platform_profile_choices`,
  `cat /sys/class/power_supply/*/online`, journalen ("Fläktboost på (energiprofil …)", "Energiprofilen tillbaka", "Laddaren urdragen").
  Acer Nitro/Predator utan profiler: drivrutinen acer-wmi kan behöva `predator_v4=1` – inte inlagt (vänta på användarens beslut).
- Kolla: `goblincakes-gameguard status` (/usr/libexec/), `journalctl --user -u goblincakes-gameguard -n 50`.
Kontroll: `/usr/libexec/goblincakes-gameguard status`

## goblin frames och MangoHud
Ord: frames, fps, mangohud, 1% low, ryck, stutter, frametider
- `goblin frames` visar hur jämnt spelet gick (fps, 1 % low, ryck); mätningen sparas i
  ~/.local/state/goblincakes/frames/. Notis efter spelet: tjänsten goblincakes-frames.
- MangoHud: reglage i Config, inställningar i GOverlay; GOBLINCAKES standard /usr/share/goblincakes/mangohud/.

## WoW och tilläggen
Ord: wow, world of warcraft, battle.net, tillägg, addon, addons, bugsack, lua-fel, wowup, archon, wtf, wowapi, api, .toc
- WoW installeras via Battle.net i Lutris (eller Steam). `goblin wow` länkar alla versioner under ~/Games/WoW/
  (<version>/AddOns, Logs, WTF) – det är länkar till där spelet verkligen ligger (…/_retail_/Interface/AddOns).
- Fel i ett tillägg: verktyget wowfel visar BugSacks fel med fil och radnummer. Läs raden i tilläggets fil, rätta
  den med verktyget byt_text (ett Tillåt-kort – filen säkerhetskopieras först), och be användaren skriva `/reload` i spelet.
  Ett tillägg med en .git-mapp är användarens eget: `git -C <mappen> diff` visar vad som ändrats sedan senast.
- WoW:s funktioner: verktyget wowapi slår upp en funktion, händelse eller ramtyp för spelet just nu, och `kolla <mapp>` jämför ett tilläggs .toc och .lua med spelet (påhittade namn, fel .toc-namn, Interface-raden). Datan: ~/.local/share/goblincakes/wowapi/index.json (hämtas igen efter en vecka; `python3 /usr/share/goblincakes/ai/wowapi.py hämta`). Efter varje ändring i ett tilläggs fil kör Goblin AI kontrollen själv. Kontrollen läser också Lua-koden med `luajit` (samma Lua som WoW): "Lua-fel" = WoW laddar inte filen alls. Den ser även fel antal argument till C_-funktioner och `.fält` på en funktion som ger tillbaka tal. Och variabler som används men aldrig får ett värde (en `local` som försvann). Den ser inte om tillägget gör rätt sak – det provas i spelet (/reload). En `sed` som inte hittade texten säger ändå OK – Goblin AI säger till efteråt.
- Bara användarens egna tillägg får ändras (git-klonerna i AddOns, eller listan ~/.config/goblincakes/egna-tillagg) – andras (BigWigs, EllesmereUI, RaiderIO …) stoppas; förklara felet och föreslå WoWUp eller att säga till den som gjort det. Committa aldrig – användaren sparar ändringen själv.
- Ändra aldrig spelets egna filer – bara tilläggens filer och inställningar.
- WoWUp uppdaterar tilläggen (GoblinUp i dashboarden och `goblin tillägg` styr det – se ## GoblinUp). Ikonerna för Archon, Raider.IO och WowUp i systemfältet är våra (tjänsten
  goblincakes-archon-tray): deras egna ligger bakom pilen (systray.js), eftersom vänsterklick på dem inte gör något
  (Electron) – vårt vänsterklick väljer programmets "Open …"/"Show" i dess meny. Öppnas inget fönster: kör tjänsten?
  (systemctl --user status goblincakes-archon-tray)

## GoblinUp (WoW-tilläggen via WowUp)
Ord: goblinup, uppdatera tilläggen, uppdatera addons, nya tillägg, installera tillägg, tillägg uppdatering, wowup styrs inte
- Ett skal över WowUp-CF (som GoblinAmp över Spotify): WowUp kör kvar i bakgrunden och gör jobbet (hämtar med sin egen
  rätt hos CurseForge); vi läser dess fil och trycker på dess knappar. Bara när WowUp är installerat (~/AppImages/WowUp.AppImage).
- Dashboarden: vyn GOBLINUP (GoblinUp i mitten) och ramen TILLÄGG i SPEL där SYSTEM var – läggs till en gång när WowUp
  finns, tas bort igen om WowUp avinstalleras (dash.goblinup_views, flaggan `goblinup` i ~/.config/goblincakes/dashboard.json).
- "Finns det uppdateringar till wow?" (och "är wow uppdaterat?", "behöver tilläggen uppdateras?"): Goblin AI läser
  `goblin tillägg uppdateringar` åt dig först – spelets version (.build.info i ~/Games/WoW/World of Warcraft) mot
  Blizzards öppna lista (eu.patch.battle.net:1119/<wow|wowf>/versions, sparas 10 min i ~/.cache/goblincakes/wow-patch.json)
  + WowUps tillägg (WowUp kollar först, ca 5 s). Patchen hämtar Battle.net – du kan inte installera den. Tilläggen:
  namnen, sedan "Ska jag uppdatera dem?" → `goblin tillägg uppdatera alla` (Tillåt). `goblincakes-wowup patch` = JSON.
- Kommandot: `goblin tillägg` (listan), `goblin tillägg uppdateringar` (patch + tillägg), `goblin tillägg uppdatera [namn|alla]`,
  `goblin tillägg kolla [namn]`, `goblin tillägg ignorera <namn> [av]`, `goblin tillägg ta bort <namn>`, `goblin tillägg öppna`
  (namn i både Retail och Forever = Retail; `forever <namn>` = det i Forever). I dashboarden: högerklick på ett tillägg =
  Kolla, Uppdatera, Ignorera, Tilläggets sida, Ta bort. Du: listan direkt, resten blir ett Tillåt-kort.
- Nya tillägg: ingen sökning eller installation härifrån (borttagen 2 dec – WowUps sökning gav inga träffar när WowUp
  legat dolt länge, inte ens i dess eget fönster). Användaren öppnar WowUp (dashboardens "Hitta nya tillägg i WowUp" eller
  `goblin tillägg öppna`) och söker under Get Addons. `goblin tillägg sök` svarar bara det.
- Hjälparen /usr/libexec/goblincakes-wowup (status = JSON). Läser ~/.config/WowUpCf/addons.json (WowUp skriver den efter
  varje kontroll; clientType 0 = Retail, 10 = Forever; providerName Unknown = "utanför WowUp", t.ex. användarens egna
  tillägg som inte kommer från WowUp – de uppdateras inte härifrån). Styr via Chromes fjärrstyrningsport, bara för den här
  datorn: WowUp startas med `--remote-debugging-port=9233 --remote-debugging-address=127.0.0.1 --disable-background-timer-throttling` (flaggan: utan den går GoblinUp väldigt långsamt när WowUp legat dolt > 5 min) (autostarten från Config,
  spelvakten, goblincakes-refresh.sh lägger till den i gamla autostartposter). Körs WowUp utan port startar hjälparen om
  det (SIGINT) med porten när en knapp trycks.
- Inget görs medan WoW körs (spelvakten stänger WowUp då). "Hittar inte WowUps knapp … WowUp kan ha bytt utseende" =
  en WowUp-uppdatering har ändrat fönstret: säg det och be användaren skicka till Claude – gissa inte.
- Kolla: `goblincakes-wowup status`, `curl -s http://127.0.0.1:9233/json/version` (ska nämna WowUp),
  `grep Exec ~/.config/autostart/appimage-wowup.desktop` (ska ha --remote-debugging-port).

## Lagmätaren
Ord: lagg, laggar, ping, laggknappen, meta+shift+l, lagmätning, hackar, nätet, paketförlust
- Meta+Shift+L = "laggar nu": noterar klockslaget och startar mätningen om den inte går
  (/usr/libexec/goblincakes-lagmeter mark, kortkommandot i /usr/share/kglobalaccel/goblincakes-lag.desktop).
- Tjänsten goblincakes-lagmeter (startas bara av Meta+Shift+L eller `goblincakes-lagmeter start`) mäter en rad
  per sekund: ping till spelets server och routern, processor, grafikkort (klocka, temp, varför det bromsar),
  RAM/swap, PSI, disk, nät, vilka program som tar processorn. Stannar 15 s efter spelet, efter 15 min utan spel
  eller 6 h. Filerna: ~/.local/state/goblincakes/lagmeter/*.jsonl (20 sparas).
- Frametider/fps kommer från MangoHud (Spelmätning, se goblin frames) – bara om det var på när spelet startade.
- Fönstret Lagmätning (`goblincakes-lagmeter window`, QML /usr/share/goblincakes/lagmeter/Main.qml) öppnas när
  mätningen startar: levande grafer (ping, processor, grafikkort, disk) för de senaste 2 minuterna, röd linje vid
  laggar nu. KWin-skriptet goblincakes-windows lägger det uppe till höger på skärmen där spelet inte är. Stängs en
  minut efter mätningen. Av/på: `goblincakes-lagmeter fönster av|på` (flagga ~/.config/goblincakes/lagmeter-window-off).
- Spelets egna inställningar (30 okt) står sist i rapporten, bara lästa: WoW = <versionsmappen>/WTF/Config.wtf
  (hittas via ~/Games/WoW/<version>/AddOns; grafikläge, raidläge, renderskala, fps-tak, vsync, grafik-API,
  siktavstånd …), CS2 = Steam/userdata/<id>/730/local/cfg/cs2_video.txt + fps_max ur cs2_user_convars/autoexec.cfg.
  "Inställningarna mot mätningen" = vad de betyder bredvid siffrorna (fullt grafikkort + högt grafikläge, inget
  fps-tak, vsync). Föreslå ändringar i spelets meny – filerna ändras aldrig (ändrande kommandon på dem stoppas).
- Kolla: `goblincakes-lagmeter status`, `goblincakes-lagmeter rapport` (= verktyget lagg),
  `journalctl --user -u goblincakes-lagmeter`.
Kontroll: `/usr/libexec/goblincakes-lagmeter status`

## Din röst (röstknappen)
Ord: röst, röstknappen, f8, prata, hör inte, hörde fel, uppläsning, rutan, whisper, piper, menade du, lärt, kakans röst, laga rösten, röstens notis, pip, onnxruntime, no matching distribution, stale, inactive
- Håll F8 (musknapp 4 på G502 = F8) och prata, släpp när du är klar. Tjänsten goblincakes-voice
  (/usr/libexec/goblincakes-voice listen, /usr/lib/systemd/user/goblincakes-voice.service) startar bara om
  miljön finns: ~/.local/share/goblincakes-voice (venv med faster-whisper + Piper, kb-whisper-small, rösterna).
- Uttal: Piper läser rent (inget filter); ord hon säger fel stavas om i SAY_AS i /usr/libexec/goblincakes-voice
  (t.ex. Goblin AI → "Gåbblinn ej-aj", GoblinAmp → "Gåbblinn-amp"). Prova: goblincakes-voice say "<text>".
  Kortkommandot heter "goblincakes-voice" i Systeminställningar → Genvägar. Inte F20–F23 (mikrofon av/pekplatta).
- En notis om rösten (laga/pip/inactive): kolla FÖRST om den redan är lagad – `/usr/libexec/goblincakes-voice status` ("stale": false) och `systemctl --user is-active goblincakes-voice` (active) = rösten fungerar, notisen är gammal; säg det. Behöver den lagas: `goblin update --only voice` (bara röststeget) eller för hand `/usr/libexec/goblincakes-voice install` – inte `--only ollama` (det är den lokala AI:n, inte rösten). "pip misslyckades: No matching distribution" efter lagningen = rösten är trasig (paketen saknas för nya Pythonen; miljön görs med python3.14, finns den inte i imagen → skicka vidare). Bara "Inte lagad nu" = användaren har inte tryckt Laga nu – säg åt hen att köra `goblin update --only voice`.
- Medan knappen hålls tystas bara mikrofonen mot Discord (dess PipeWire source-output), sedan på igen.
- Tal → text (Whisper, ~1,5 s) → enkla kommandon direkt utan språkmodell (/usr/share/goblincakes/ai/voicecmd.py):
  musik (spela album/låt/artist/min spellista/senaste albumet på Spotify via GoblinAmps inloggning), volym, paus,
  nästa, starta spel och program, klockan, senaste pullen, "det laggar" (= lagmätaren mark). Annat → Goblin AI
  öppnas med frågan (`goblin-ai --ask`). Under spel: inget läses upp, bara rutan; frågor får vänta.
- Musiken kontrolleras: dina listor/sparade album/gillade låtar först (~/.cache/goblincakes/voice-words.json,
  hämtas en gång per dygn), osäkert → "Menade du …?" (ja/nej inom en minut), bara artist → "Vilket album eller låt?".
- Hon lär sig felhörningar: ja/nej sparas i ~/.config/goblincakes/voice-learned.json; "nej" direkt efter = glöm.
  Lista/glöm: `/usr/libexec/goblincakes-voice lärt`, `/usr/libexec/goblincakes-voice glöm <nr|alla>`.
- Rutan uppe till höger (`goblincakes-voice box`, /usr/share/goblincakes/voice/Box.qml, layer-shell över helskärm,
  tar inga klick). Syns den inte: kraschar den visas Plasmas egen ruta i stället – se loggen.
- Kolla: `systemctl --user status goblincakes-voice`, `journalctl --user -u goblincakes-voice` (raderna "Hörde",
  "Kommandon", "Svar", "Lärde mig"), `/usr/libexec/goblincakes-voice status`, prova hörseln utan knappen:
  `/usr/libexec/goblincakes-voice test 5`.
- Ny Fedora = ny Python (44 → 45: 3.14 → 3.15): röstens miljö (venv/lib/pythonX.Y) är gjord för den gamla och
  måste göras om – modellerna ligger kvar. Tjänsten märker det vid inloggning och visar notisen "<ditt namn>s röst
  behöver lagas" med knappen Laga nu (inget hämtas utan knappen; stängd notis = frågar igen nästa inloggning, och
  tjänsten är då stoppad utan fel). `goblin update` lagar det också (steget Goblin AI:s röst).
  Kolla: `/usr/libexec/goblincakes-voice status` → "stale": true = behöver lagas; `/usr/libexec/goblincakes-voice
  stale; echo $?` (0 = behöver lagas); laga för hand: `/usr/libexec/goblincakes-voice install`.
Kontroll: `/usr/libexec/goblincakes-voice status`

- Under spel (7 nov): en fråga som inte är ett kommando ("gear planner funkar inte, kolla det") går till Goblin AI
  utan att fönstret kommer över spelet – rutan säger "Jag tar det i Goblin AI – svaret kommer på andra skärmen",
  Claude Haiku (din reserv) startar i TERMINAL-fliken, Goblin AI visas på den lediga skärmen med en notis. Hon
  läser aldrig upp något under spel.
- 8 nov: under spel frågar rutan först "Vill du att Claude tittar på det nu, eller kan det vänta …?" och hon lyssnar
  själv (utan F8) i 6 s: "Claude"/"nu"/"ja" = Goblin AI direkt, "vänta"/inget = sparas i
  ~/.local/share/goblincakes-voice/efter-spelet.json; när spelet stängts (koll var 30:e s) en notis med
  frågorna: Skicka till Claude / Släng (stängd utan val = ligger kvar till nästa spel). "fel"/"glöm det" = slängs direkt.
  Bara ditt namn (eller "hej" + namnet; väckordet följer namnet i Inställningar → Namn, standard Goblin AI) = "Hej <namn från kontot>! Vad kan jag hjälpa dig med?" och sedan lyssnar hon själv.
  Loggen: "Lyssnade själv … s", "Sparad till efter spelet", "Spelet slut – N sparade frågor".
## Steam och spel
Ord: steam, proton, spel startar inte, goblin play, tv-läge, big picture, lutris, heroic
- Steam finns i systemet. `goblin play <namn>` startar Steam-spel från terminalen (/usr/libexec/goblincakes-games),
  egna ord i ~/.config/goblincakes/game-aliases. TV-läge: `goblin tv`.
- Krascher syns med verktyget systemfel: kärndumpar och tjänster som systemd såg dö med en kraschsignal (SEGV,
  ABRT, BUS, TRAP …) – även utan kärndump. Dog den vid utloggning räknas det inte.
- Steam vid inloggning väntar (högst 30 s) tills alla bibliotek i libraryfolders.vdf finns: /usr/libexec/goblincakes-steam-wait-libraries
  (ExecStartPre i /usr/lib/systemd/user/app-steam@autostart.service.d/). Shaderbearbetningen: ~/.local/share/Steam/logs/shader_log.txt
  ("Committed bucket … from 0" = börjar om från noll).

## Discord
Ord: discord, röstkanal, vencord, discord-tema
- Discords egen Linux-version i ~/.local/share/discord-app (inte Flatpak), uppdateras med
  `goblin update --only discord`. Röstkanalen i toppfältet: /usr/libexec/goblincakes-discord-voice.
- GOBLINCAKES-utseendet (Vencord) är ett eget val i Config; tjänsten goblincakes-vencord lägger in det igen efter
  Discord-uppdateringar (/usr/libexec/goblincakes-vencord status/ensure). Bevakaren goblincakes-vencord.path
  vaknar när Discords uppdaterare skriver ~/.config/discord/installer.db (och tjänsten körs vid inloggning).
- goblincakes-vencord.path inaktiv när Discords nya version (phoenix) används = ofarligt (Vencord gäller bara den vanliga
  versionen) – efterkontrollen och hälsosvaret räknar den som känd ofarlig (aftercheck.phoenix, 16 dec).
- Krasch i Discord under skärmdelning/stream (trådarna Voice/VideoEncoderQue/DiscordNvReadTh, signal 5) = Discords
  egen videokodning på Nvidia – inte Vencord. Prova: streama hela skärmen i stället för ett fönster, eller stäng av
  H.264-hårdvaruacceleration i Discord (Röst och video → Avancerat).
- Startar inte vid inloggning efter en Discord-uppdatering, och ~/.config/autostart/discord.desktop pekar på
  …/app-<version>/Discord → Discord har skrivit sin egen sökväg; inloggningen (goblincakes-refresh.sh) byter den mot
  startskriptet ~/.local/share/discord-app/discord. Byt inte versionsnumret för hand: kolla att startskriptet finns
  och be användaren logga ut och in.
- Startar inte alls, loggen för app-discord@autostart säger SEGV direkt vid start, och
  ~/.local/share/discord-app/discord börjar inte med #! men innehåller texten GOBLINCAKES → rader har skjutits in
  i Discords program. Kör `/usr/libexec/goblincakes-config-install discord-launcher` (lagar från och med imagen
  efter 26 nov; äldre gör inget) och starta Discord igen. Rätt läge: `discord` är vårt lilla skript, Discords eget
  program ligger bredvid som discord.bin.
- `goblin update --only discord` eller Config säger "Discord kunde inte installeras" → kör
  `~/.local/share/discord-app/updater_bootstrap --help` och jämför flaggorna med dem i
  goblincakes-config-install (26 nov: --no-zenity hade bytt namn till --no-gui).
- Discords nya version ("phoenix", byggd i Rust, ett prov Discord ger en del användare): väljs i
  ~/.config/discord/launcher_settings.toml (distribution = "phoenix"), programmet heter discord-phoenix och ligger i
  ~/.config/discord/phoenix-<version>/, loggen i ~/.config/discord/phoenix/logs/discord-desktop.log. Röstkanalen i
  toppfältet läser den loggen ("voice: joined call"/"voice: left call"). Vencord och Nvidia-flaggan
  --ozone-platform=x11 gäller bara den vanliga versionen.
- "Discord startar inte" o.d. i Goblin AI kollas av felkortet (ai/felkoll.py): startskriptet, discord.bin, phoenix,
  om Discord kör, autostarten, app-discord@autostart, krascher 3 dygn.
Kontroll: `/usr/libexec/goblincakes-discord-voice`

## Ianseo
Ord: ianseo, bågskytte, tävling, resultat, container
- Ianseo körs i containrar (podman, filer i /usr/share/goblincakes/ianseo/), styrs av /usr/libexec/goblincakes-ianseo.
  Startar när man öppnar det, inte vid inloggning (sedan 1 jan 2027). Är det delat i nätverket eller via internet startar
  ikonen i systemfältet det efter inloggningen. Att behållarna inte är igång är alltså normalt, inget fel.
  Säkerhetskopia av databasen var 30:e minut medan det är igång (goblincakes-ianseo-backup). Ikon i systemfältet när den nås från andra
  enheter (goblincakes-ianseo-tray). Rör aldrig dess lagring (volymerna).
- Kolla: `podman ps`, `/usr/libexec/goblincakes-ianseo network status` och `internet status`.

## Skärmar och fönster
Ord: skärm, skärmar, hz, uppdateringsfrekvens, fönster, tiling, rutor, layout, goblin screen, goblin tile, kwin
- Battle.net (Proton/Wine) maximeras aldrig på riktigt: maximera (knappen, dubbelklick, Meta+↑) gör det till ett vanligt
  fönster som fyller skärmen (KWin-skriptet `goblincakes-windows`; maximerat hamnade klicken bredvid knapparna – Wine/CEF).
  Battle.nets menyer (högerklick på ikonen) är egna fönster och lämnas i fred. Klicken fel ändå → är fönstret maximerat?
- Vilken skärm ett program öppnas på: `goblin screen` (/usr/libexec/goblincakes-screen). Olika Hz: goblincakes-screens.
- Rotera skärm: `goblin screen rotate 2` (skärm 2 stående), `rotate normal` (alla liggande), `rotate håll vänster|höger` (åt vilket håll, sparas i ~/.config/goblincakes/screen-portrait). Kortkommandon Meta+← (skärm 2), Meta+→ (skärm 1), Meta+↑ (alla) i /usr/share/kglobalaccel/goblincakes-rotate.desktop; KWins "Fönster snabbt sida vid sida" flyttas bort från dem en gång (flaggan ~/.local/state/goblincakes/meta-arrows-rotate). Samma anrop lägger skärmarna kant i kant i samma ordning, centrerade på höjden (layout(); glapp = musen fastnar). Kolla: `kscreen-doctor -o` (Rotation: 1 = liggande, 2 = vänster, 8 = höger).
- Rutor/layouter: `goblin tile` och Config → Fönster, ~/.config/goblincakes/tile-layouts.json.
- KWin-skriptet /usr/share/kwin/scripts/goblincakes-windows placerar fönster (Config i mitten, spel på rätt skärm,
  rutor, Meta+Z). Kolla `journalctl --user -b | grep -i goblincakes-windows`.

## Grafikkort och drivrutiner
Ord: grafikkort, gpu, nvidia, drivrutin, amd, secure boot, variant, anticheat, easy anti-cheat, fortnite, tpm, faceit, ricochet, javelin, battlefield, call of duty, antifusk
- Tre varianter: goblincakes (AMD/Intel), goblincakes-nvidia, goblincakes-nvidia-legacy (GTX 900/10).
  Byte: Config → Grafik (/usr/libexec/goblincakes-gpu). Vilken som körs: `rpm-ostree status`.
- Kolla: `nvidia-smi`, `lspci -k | grep -A3 -i vga`.
- Easy Anti-Cheat v2 (Fortnite m.fl., Epics krav för Linux): `goblin anticheat` (läser bara) visar tio kontroller –
  signerad kärna/drivrutiner, TPM 2.0, Secure Boot, bara kända MOK-nycklar, measured boot, IOMMU, lockdown, kexec av,
  BPF-LSM. Hjälparen /usr/libexec/goblincakes-anticheat (`check --json`; lockdown och TPM-loggen läses som root via
  pkexec, polkit org.goblincakes.anticheat, inget lösenord). `goblin anticheat fixa` ändrar kärnans argument
  (rpm-ostree kargs, gäller efter omstart), `ångra` tar tillbaka dem; vad som ändrats: ~/.local/state/goblincakes/anticheat-kargs.json.
  BIOS-delarna (Secure Boot, TPM, IOMMU) kan bara användaren slå på. Kort i Config → Grafik. Kolla: `rpm-ostree kargs`.
- Varför Secure Boot spelar roll för anti-fusket: Easy Anti-Cheat v2 på Linux vill kunna lita på att datorn startade
  med en orörd, signerad kärna och signerade drivrutiner – så att inget fuskprogram kan ha laddats in i systemet innan
  spelet. Secure Boot (och TPM, som intygar hur datorn startade) är beviset; utan det startar spelet inte, eller kör utan
  anti-fusk-kraven. Det handlar inte om att spelet självt eller grafikdrivrutinen saknar signatur. Fortnite finns inte för Linux än.
- Bevakning av anti-fusk för Linux (användaren vill spela CS2 på FACEIT, Call of Duty och Battlefield utan Windows):
  `bevaka antifusk` (lagd på användarens dator 5 nov, en gång) läser en gång om dagen areweanticheatyet.coms lista
  (ai/anticheatwatch.py, games.json på GitHub) och ger en notis när status ändras för spel med FACEIT, Ricochet (CoD)
  eller EA Javelin (Battlefield), en ny rad i ett spels historik eller ett nytt spel. Läget nu: `python3
  /usr/share/goblincakes/ai/anticheatwatch.py` (läser bara). Senast sett: posten "antifusk" i vakt.json. Sluta:
  `påminnelser bort antifusk`. Bakgrund: Epics EAC v2 (se ovan) är modellen de andra kan kopiera; EA har sagt att de
  undersöker Linux för Javelin, Activision och FACEIT har inga planer (5 nov).

## Diskar
Ord: disk, diskar, hårddisk, usb, montera, automount, ägare, rättigheter
- Alla diskar monteras vid inloggning (/usr/libexec/goblincakes-automount) under /run/media/$USER/<namn>;
  goblincakes-disk-owner gör användaren till ägare av nya Linux-diskar.
- Program på en annan disk (2 dec): Config → Program → Var programmen ligger (/usr/libexec/goblincakes-program-disk,
  `status` visar läget). Flatpak-programmen (~/.local/share/flatpak) och deras data (~/.var/app) kopieras till
  <disk>/.goblincakes-program/<användare>/ och monteras tillbaka på samma ställen (blocket "goblincakes-program-disk" i
  /etc/fstab; disken monteras då redan vid uppstart, på samma /run/media-plats). Sökvägarna är alltså desamma som förut.
  Gamla kopian: ~/.local/share/flatpak-gammal och ~/.var/app-gammal tills "Ta bort gamla kopian".
  Startar inga Flatpak-program och mapparna är tomma: disken saknas – kolla `findmnt ~/.var/app` och att disken är inkopplad.
  Mapparna under monteringarna är låsta (chattr +i) så att inget installeras på systemdisken när disken saknas.

## Utseende och färg
Ord: utseende, tema, färg, accent, accentfärg, låsskärm, inloggning, sddm, ikoner, typsnitt, fönsterram, namnlist, aurorae
- Accentfärgen: `goblin färg` / Config (/usr/libexec/goblincakes-accent, även inloggningsskärmen via
  goblincakes-sddm-accent). Utseendet läggs på vid första inloggningen av /usr/libexec/goblincakes-firstlogin.
- `goblin dock reset` återställer allt utseende.
- Stil (11 nov): Config → Inställningar → Utseende → Stil = Platt (standard) eller Levande; valet i
  ~/.config/goblincakes/utseende (`platt`/`levande`, ingen fil = platt), läses av /usr/share/goblincakes/accent.py
  (`look()`) och följs direkt av GOBLINCAKES egna fönster (QML-egenskapen `look`). Levande byggs i omgångar.
  Med Levande tonar knappar/kryssrutor/reglage/fält och knappar trycks ner 1 px (steg 2) – men bara när `look.motion`:
  inget spel kör ($XDG_RUNTIME_DIR/goblincakes-gaming från goblincakes-gameguard) och Plasmas animationer inte är
  avstängda (kdeglobals AnimationDurationFactor). Ljuset i ramarna (qml/Goblin/Light.qml) och bakgrunden (Backdrop.qml)
  syns med Levande, även under spel. Kolla: `python3 -c "import sys; sys.path.insert(0,'/usr/share/goblincakes'); import accent; print(accent.look())"`.
- Stil Levande byter Plasma-temat till goblincakes-levande (toppfältet som tonat glas; byggs i imagen av
  files/scripts/desktoptheme-levande.sh från goblincakes-temat), Platt tillbaka till goblincakes – bara om ett av de två
  används. Vid inloggning rättar goblincakes-refresh.sh temat efter valet. Kolla: `kreadconfig6 --file plasmarc --group
  Theme --key name`. Dockan och toppfältets widgetar (Spelas nu, kvot, uppdateringar, klockraden) läser valet när filen byts (FolderListModel), annars var 60:e s.
- Glasets toning (6 dec): Config → Inställningar → Utseende → Glasets toning (syns med Levande), steglöst 15–85 %,
  gemensamt för v2-programmen (Dashboard, Goblin AI, GoblinShare, GoblinAmp, GoblinRecorder). Valet i
  ~/.config/goblincakes/glas (en siffra, ingen fil = 62 = som förut), `look.glass` i accent.py; fönstren räknar om sina
  mörka toner med qml/Goblin/glass.js och följer direkt. Popuperna är alltid täta. Glaset för genomskinligt/mörkt →
  kolla filen: `cat ~/.config/goblincakes/glas`.
- Dolphin (15 dec): markering = accent.dim med accentkant och tunn accentlinje som tangentbordsfokus, ritat av
  Kvantum-temat (/usr/share/Kvantum/GoblinCakes, delarna itemview-* och focus-*; accentkopian
  ~/.config/Kvantum/GoblinCakes-Accent görs om av goblincakes-accent) – gäller alla Qt-program med temat. Större ikoner:
  /etc/xdg/dolphinrc [IconsMode] PreviewSize=80. Platserna (Nätverk, Senaste platser, systemets rot och /boot dolda,
  Projekt och Spel tillagda) en gång av /usr/libexec/goblincakes-dolphin-places från goblincakes-refresh.sh (flaggan
  ~/.local/state/goblincakes/dolphin-places) i ~/.local/share/user-places.xbel – dolt syns igen med högerklick →
  Visa alla poster. Kolla: `/usr/libexec/goblincakes-dolphin-places --dry-run`.
- GOBLINCAKES egna fönster delar knappar, kryssrutor, reglage, textfält, rullister och ramar:
  /usr/share/goblincakes/qml/Goblin/ (FlatButton.qml m.fl.). Ser alla fönstrens knappar fel ut → där.
- Fönsterramarna: Aurorae-temat /usr/share/aurorae/themes/goblincakes, ritat av Aurorae v2 (kwinrc
  [org.kde.kdecoration2] library=org.kde.kwin.aurorae.v2). Death Knight: eget tema goblincakes-dk i
  ~/.local/share/aurorae/themes (orange stäng). Kolla: `kreadconfig6 --file kwinrc --group org.kde.kdecoration2 --key theme`
  och `--key library`. Genomskinlig namnlist (bara titeln syns) = v2 minns en borttagen temamapp – logga ut och in.

## Terminalen (Ghostty, Konsole, Kitty)
Ord: terminal, ghostty, konsole, kitty, terminalval
- Valet i Config → Program → Terminal: /usr/libexec/goblincakes-terminal (`status`, `set ghostty|konsole|kitty`,
  `run <kommando>`); valet i ~/.config/goblincakes/terminal (ingen fil = Ghostty). Sätter kdeglobals
  TerminalApplication/TerminalService och byter terminalen i dockan.
- Ghostty i imagen, utseendet ~/.config/ghostty/config.ghostty (temat /usr/share/ghostty/themes/GoblinCakes).
  Konsole i imagen, profilen /usr/share/konsole/GoblinCakes.profile.
- Kitty: Kittys egen version i ~/.local/kitty.app (hämtas från GitHub när man väljer den, version i
  .goblincakes-version), ~/.local/bin/kitty, menyposten ~/.local/share/applications/kitty.desktop. Uppdateras med
  `goblin update --only kitty`. Utseendet ~/.config/kitty/kitty.conf (include /usr/share/goblincakes/kitty/GoblinCakes.conf
  + goblincakes-accent.conf = accentfärgen från goblincakes-accent). `goblincakes-terminal kitty-config --reset` = ny
  kitty.conf (den gamla som .bak). Kolla: `goblincakes-terminal status`, `~/.local/bin/kitty --version`.
- Accentfärgen i terminalerna (goblincakes-accent): Ghostty ~/.config/ghostty/themes/GoblinCakes (kopia av temat med
  markörfärgen, borta vid blå; läses när Ghostty startar), Konsole ~/.local/share/konsole/GoblinCakes.profile
  (CustomCursorColor), Kitty goblincakes-accent.conf.

## Yazi (filhanterare i terminalen)
Ord: yazi, filhanterare i terminalen, meta+e, fd, zoxide
- Installeras i Config → Program → System (`goblincakes-config-install yazi`, `check yazi`, `uninstall yazi`): Yazis
  egen version från GitHub i ~/.local/share/yazi-app (version i .goblincakes-version), ~/.local/bin/yazi + ya,
  menyposten ~/.local/share/applications/goblincakes-yazi.desktop (öppnar `/usr/libexec/goblincakes-yazi open` = Yazi
  i den valda terminalen; saknas Yazi öppnas Dolphin). Uppdateras med `goblin update --only yazi`. Dolphin är
  fortfarande filhanteraren som andra program öppnar.
- Utseendet: ~/.config/yazi/theme.toml väljer flavorn goblincakes (~/.config/yazi/flavors/goblincakes.yazi/flavor.toml,
  skrivs av `goblincakes-accent yazi` från /usr/share/goblincakes/yazi/flavor.toml med accentfärgen; första raden
  är märket – utan den lämnas filen). yazi.toml/theme.toml kopieras bara om de saknas. SVG visas med ImageMagick
  (resvg finns inte i Fedora). Hjälparna fd, zoxide (`z` i bash via /etc/profile.d/goblincakes-zoxide.sh), chafa,
  ffmpeg, 7z, jq, poppler, ripgrep, fzf och ImageMagick ligger i imagen.
- Meta+E: reglaget på Yazi-kortet, `goblincakes-yazi metae status|yazi|dolphin`. KDE:s kortkommandotjänst
  (kglobalaccel): Dolphins `org.kde.dolphin.desktop` `_launch` ↔ `goblincakes-yazi.desktop` `_launch`, sparas under
  [services] i ~/.config/kglobalshortcutsrc. Kolla: `busctl --user call org.kde.kglobalaccel /kglobalaccel
  org.kde.KGlobalAccel shortcut as 4 goblincakes-yazi.desktop _launch "" ""` (268435525 = Meta+E). Avinstallation
  ger Meta+E tillbaka till Dolphin.

## Webbläsare och webbappar
Ord: webbläsare, chrome, firefox, brave, webapp, webbapp
- Huvudwebbläsaren: Config → Program (/usr/libexec/goblincakes-browser). Webbappar får ikon av
  goblincakes-webapp-icon.
- Firefox i terminalstil (Config → Utseende → Firefox → Terminalstil, `goblincakes-firefox-terminal
  on|off|status|sync`): tunn flikrad, adressraden + bokmärkena fälls ner vid musen på flikraden / Ctrl+L /
  Ctrl+T. CSS:en: /usr/share/goblincakes/firefox/terminal/, kopieras in mellan märkena "GOBLINCAKES terminal"
  i varje profils chrome/userChrome.css + userContent.css (flagga ~/.config/goblincakes/firefox-terminal;
  sync vid inloggning och accentbyte). Ser Firefox konstig ut (raderna borta, fel ny flik): `… off` +
  starta om Firefox = exakt som förut. Firefox Felsökningsläge startar också utan den.
  Adressraden med fokus (Ctrl+L/Ctrl+T/klick) blir en ruta 50 px ner i Goblin AI-snabbfrågans stil
  (förslagen när man skriver); Esc stänger den. Står den fel/syns inte: Firefox har bytt namn på adressradens delar.

- Firefox på en ny installation: hämtas efter första starten av system-flatpak-setup.service (Flatpak, tillsammans med
  Piper och Chromium), länken i dockan finns före programmet. Notiserna "Firefox hämtas"/"Firefox är klar":
  /usr/libexec/goblincakes-firefox-wait (autostart, tyst när ~/.local/state/goblincakes/firefox-klar finns). Kolla:
  `systemctl status system-flatpak-setup.service` och `flatpak list --app`. Gick det inte: starta om med internet på.

## Musinställningar (Piper och OpenMouse)
Ord: mus, musen, dpi, musknappar, polling, openmouse, piper, ratbag, musinställningar, spelmus
- Piper (i imagen) ställer in Logitech-möss via ratbagd (libratbag, systemtjänst). Musen syns inte → `ratbagctl list`.
- OpenMouse = webbappen openmouse.app i Chromium (Config → Program → System; filen
  ~/.local/share/applications/goblincakes-webapp-openmouse.desktop). Den pratar med musen via WebHID, alltså /dev/hidraw*.
- Behörigheten: /usr/lib/udev/rules.d/60-goblincakes-mice.rules ger den inloggade (`uaccess`) åtkomst till hidraw för
  de märken OpenMouse stöder (tillverkarnumret, t.ex. 046d Logitech, 1532 Razer); Pulsar har 60-goblincakes-pulsar.rules.
  Märken som bara använder en chiptillverkares nummer (t.ex. 258a Sinowealth, 1915 Nordic, 093a Pixart) är med avsikt
  inte med – en sådan mus syns i OpenMouse men "Failed to open the device". Det är inget fel att laga själv: skicka till Claude
  med `lsusb`-raden för musen.
- Firefox kan inte (ingen WebHID). Razer-möss behöver även Razers Bridge-program från openmouse.app.
Kontroll: `ls -l /dev/hidraw*` och `getfacl -p /dev/hidrawN` – musens nod ska ha en rad `user:<namn>:rw-`.

## Ljud
Ord: ljud, pipewire, latens, mikrofon, headset, högtalare
- PipeWire med låg latens: /usr/share/goblincakes/pipewire/. Kolla: `wpctl status`, `pactl list sinks short`.

## Tangentbord: dubbla tryck
Ord: tangentbord, dubbla tryck, två tryck, studsar, studsande tangenter, key chatter, tangentupprepning, press and hold
- Fråga först VAR det händer. Bara i WoW (spells med charges/utan GCD går iväg två gånger): nästan alltid WoW:s
  "Press and Hold Casting" (CVar `ActionButtonUseKeyHeldSpell 1` i WTF/Config.wtf eller WTF/Account/*/config-cache.wtf –
  läs med grep, ändra aldrig). Lösning: i spelet Options → Gameplay → Combat → kryssa ur Press and Hold Casting.
- Överallt (även i text): kolla tangentupprepningen i ~/.config/kcminputrc, gruppen [Keyboard] (`KeyRepeat=`,
  `RepeatDelay=`). Mycket kort RepeatDelay ger dubbla tecken.
- Säg inte "studsande tangent" (kontaktstuds) innan det är provat: be användaren köra i terminalen
  `sudo timeout 20 libinput debug-events --show-keycodes` och trycka lugnt på tangenten. Ett tryck = en `pressed` +
  en `released`; två `pressed` på ett tryck = tangenten studsar. Då: Systeminställningar → Hjälpmedel →
  Tangentbordsfilter → Studsande tangenter → Aktivera (fördröjning ~30–50 ms), eller rengör/byt switchen.

## Laptop
Ord: laptop, bärbar, batteri laptop, dubbla grafikkort
- /usr/libexec/goblincakes-laptop körs vid inloggning (gör inget på stationära). Laptop = chassityp eller eget batteri (inte musens/headsetets) – kolla: `/usr/libexec/goblincakes-gpu hw` ("laptop", "hybrid").
- Prestanda (strömmenyn/Config → Prestandaläge) = tuned-profilen goblincakes-performance (/usr/lib/tuned/profiles/,
  vald i /etc/tuned/ppd.conf): Fedoras throughput-performance men med liten skrivbuffert (dirty 10 %/3 % i stället
  för 40 %) – annars frös en hårddisk i flera sekunder. Kolla: `tuned-adm active`, `cat /proc/sys/vm/dirty_ratio`.
- Förvärmning (bara med hårddisk): användartjänsten goblincakes-prewarm (timer 60 s efter inloggning, lägsta
  prioritet) läser de mest startade programmen (användarens journal, 14 dagar, högst 6 st / 2 GB) in i minnet –
  annars tog Firefox 23 s första gången efter start. /usr/libexec/goblincakes-prewarm --list visar vad;
  "SSD – inget att förvärma" = rätt på SSD. Kolla: `journalctl --user -u goblincakes-prewarm`.
- Wifi utan strömsparläge på alla datorer: /usr/lib/NetworkManager/conf.d/90-goblincakes-wifi-powersave.conf
  (wifi.powersave = 2). Kolla: iw dev <wlp…> get power_save → "off". Står det "on": har anslutningen egen
  inställning? nmcli -f 802-11-wireless.powersave connection show <namn> (0 = följer vår fil).

## ChatGPT-appen
Ord: chatgpt, openai-appen
- OpenAIs app uppackad i hemmappen, startas med /usr/libexec/goblincakes-chatgpt; uppdateras med goblin update.

## Barnläge
Ord: barnläge, barn, sandlåda, kids, PIN-kod barnläge, goblin barn
- Fönstret: /usr/bin/goblin-kids (PySide6) + /usr/share/goblincakes/kids/ (Main.qml, Splash.qml, Scene.qml, kids.py,
  kwin-on.js/kwin-off.js). Start: `goblin barn`, AppGrid "Barnläge" eller Config → BARNLÄGE → Starta barnläget.
- Inställningar: ~/.config/goblincakes/kids.json (spelen i ordning, PIN-koden som pbkdf2-hash – aldrig i klartext,
  volym, bakgrund). Föräldrens bilder: ~/.local/share/goblincakes/kids/bilder/. Omslag och ljud: ~/.cache/goblincakes/kids/.
- Medan det är på: ~/.local/state/goblincakes/kids-active.json (vad som ska tillbaka). KWin-skriptet goblincakes-kids
  laddat, fönsterregeln goblincakes-kids i ~/.config/kwinrulesrc (inga globala kortkommandon), PowerButtonAction 0 i
  ~/.config/powerdevilrc, "no_display" under raden "# goblincakes-barnläge …" i ~/.config/MangoHud/MangoHud.conf.
- Kolla om det är på: `cat ~/.local/state/goblincakes/kids-active.json` (pid). Fast på / kortkommandon döda efter en
  krasch: `goblin barn stopp` (eller `goblin-kids --restore`, körs också vid varje inloggning). Glömd PIN:
  Ctrl+Alt+F3, logga in, `goblin barn stopp`.
- Steam-spel startas med `goblincakes-games run-id <appid> --kids` (som goblin play). Steam-överlägget per spel:
  OverlayAppEnable i Steams userdata/<id>/config/localconfig.vdf (kopia .goblincakes-bak när Config ändrat den).
- Kontrollen (14 nov): barnläget läser alla handkontroller via /dev/input/js* (kids.pad_events i en tråd): spak/
  styrkors flyttar markeringen, A = klick, B = tillbaka – bara när barnlägets fönster är aktivt (inte under ett spel).
  Svarar inte kontrollen: `ls -l /dev/input/js*` (finns den, och har användaren läsrätt – ACL "+"?). Ett mjukt
  "blipp" när musen eller kontrollen når ett kort (kids.sound("blipp"), ~/.cache/goblincakes/kids/blipp-1.wav).
  Coris uppläsning av namnen är borttagen (14 nov) – gamla ljud kan ligga kvar i ~/.local/share/goblincakes/kids/namn/.
- Musikbilden: GOBLINCAKES låtar (/usr/share/goblincakes/songs) spelas med ffmpeg | pw-cat (egen processgrupp,
  Stopp = TERM sedan KILL). Hörs inget: `pgrep -a pw-cat` medan en låt ska spela. Av/på i kids.json "music".
- RetroDECK-spelen (14 nov, bara om föräldern slagit på dem): kids.json "retro": true + "retro_games"
  [{system, rom, name}] (Config → BARNLÄGE → SPEL FRÅN RETRODECK). Rutan "Spel" i barnläget → spelmeny. Ett spel
  startas med `flatpak run net.retrodeck.retrodeck -e "<RetroDECKs kommando för systemet> --appendconfig …" -s
  <system> <rom>`; låsinställningarna (ingen meny, Start+Select två gånger = tillbaka, inget sparas) ligger i
  ~/.cache/goblincakes/kids/retroarch-barnlage.cfg och gäller bara den starten – RetroArchs egen retroarch.cfg rörs
  inte. Var spelen och omslagen ligger: ~/.var/app/net.retrodeck.retrodeck/config/retrodeck/retrodeck.json
  (roms_path, downloaded_media_path/<system>/covers/). Kolla vad barnläget ser:
  `python3 -c "import sys; sys.path.insert(0,'/usr/share/goblincakes/kids'); import kids as K; print(K.retro_games(K.load()))"`
  – tom lista = avslaget, inga valda eller disken med spelen inte monterad. Spelet startar inte: kör kommandot ur
  `K.retro_command(spel)` i en terminal och läs felet.

- Pixelart (14 nov): de fyra bakgrunderna visas i dina pixelbilder (du ritade alla 15, användaren godkände dem):
  /usr/share/goblincakes/kids/pixelart/<id>.png, Scene.qml → PixelScene.qml (Pix.qml = skarp hel förstoring);
  den gamla ritade versionen = DrawnScene.qml, väljs med "pixelart": false i kids.json. Splashen (Splash.qml,
  Glint.qml; färgade gnistor = tools/pixelart-tint.py), rutorna/knapparna (PixelFrame.qml, PixelGlyph.qml, MusicArt.qml)
  och typsnittet Pixelify Sans (kids/fonts/) också. Rita om: `goblin pixelart` →
  /usr/libexec/goblincakes-pixelart, listan /usr/share/goblincakes/kids/pixelart.json. `ai <id>` (eller `kakan <id>`) = du ritar med
  bildprogrammet (`goblincakes-image generate … --style pixelart`: Z-Image-Turbo + pixelart-tillägget i
  <bildmappen>/loras/, hämtas första gången), `chatgpt <id>` = Codex i ChatGPT-appen (användaren trycker Enter; stilen
  står i ~/.codex/AGENTS.md mellan raderna "goblincakes-pixelart: början/slut"), `jämför` = jämförelsebilden.
  Allt i ~/Bilder/Barnläge/pixelart/<kakan|chatgpt>/: <id>-rå.png (som ritad), <id>.png (städad, riktiga pixlar),
  <id>-stor.png (×6). Kolla stilen: `goblincakes-image status` → "styles". Fel "kräver Z-Image-Turbo" = hämta den
  under AI-tjänster → Skapa bilder. I chatten: ```bild med raden `Stil: pixelart` efter Format.
