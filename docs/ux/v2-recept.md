# Receptet: ett Goblin-program i v2-stil

Hur Goblin AI v2 byggdes (5 dec), så att nästa program kan göras likadant snabbare. Förebilden är Dashboard v2. Användaren bad om receptet ("IFALL jag får feeling att göra på andra goblin program som en v2 med"). Detaljerna per sida står i `docs/anteckningar.md` under "Goblin AI v2".

## 1. Grundbesluten (fråga om dem igen för varje nytt program)
- **Klassisk är kvar och förvald.** v2 är ett eget val, och frun och nya användare märker inget. Valet ligger som en av/på-rad i Config → Inställningar → Utseende (`config/tweaks.json` + ett `case` i `libexec/goblincakes-tweak` som skriver en fil i `~/.config/goblincakes/`).
- **Samma QML-fil, inte en kopia.** Lägg `readonly property bool v2` på fönstret och styr allt nytt med `win.v2`. Nya sidor blir egna filer (`V2<Sida>.qml`). Undantag: Dashboard v2 är en egen `MainV2.qml`, eftersom hela upplägget byttes.
- **Fönstret byter utan omstart.** Backend läser valfilen var 3:e sekund (`_check_look` → `uiLookChanged`). Sidor som bara finns i v2 går tillbaka till startsidan i `onV2Changed`.
- **Ordningen:** basen (meny + toppfält + glas) först. Sedan sida för sida, med bilder efter varje sida, och användaren säger "kör på". Sist Config-valet, nyheterna, kartan, testlistan och det här receptet.

## 2. Byggstenarna
| Del | Var | Vad |
|---|---|---|
| Glaset | `backend.glass` = `dash.glass_picture(dash.wallpaper())` i en tråd | Skrivbordsbilden suddad (samma cache som dashboarden), en `Image` + #07090D i 62 % över hela fönstret. Bara med Stil: Levande (`glassOn`) |
| Tonerna | `win.fill(c)`, `win.line(c)`, `win.solid(c)` | `fill`: #0B1018 → genomskinlig, #0E1420 → vit 4 %, #07090D → menyns ton 30 %. `line`: ramlinjer → vit 8 %. `solid`: popuper → #131B28. Utan glas: färgen som förut |
| Menyn | `V2Side.qml` | Profilen (bild utan ram, namn, modell, två siffror), raderna med SVG-ikoner, valda raden accent.dim + linje till höger, Projekt fälls ut, dra för att sortera. Stående fönster = bara ikoner (64 px) |
| Toppfältet | `v2Top` i Main.qml | Sidans namn, `G.Ring` (kvoten, flyttad till qml/Goblin) och knapparna |
| Rutor | `V2Tile.qml` | Ikon, rubrik, under­rad (`subMono`), not, `chosen`, `gear`. Vit 4,5 %, under musen 9 % |
| Knappar | `V2Button.qml` | Ingen ram. Vanlig: vit 6 → 14 % och en accentlinje som växer ut från mitten av underkanten. `primary`: accent.dim + linje under, fylls med accent under musen. 1 px ned vid tryck |
| Kort med ram | `V2Edge {}` + `border.width: win.v2 ? 0 : 1` | Ramen bort. Var ramen accentfärgad (installerat, nyckel inlagd) blir det en linje till vänster |
| Popuper | `V2PopGlass {}` + `V2PopTop {}` + `border.width: win.v2 ? 0 : 1`, färgen `win.solid(c)` | Glaset under rutan (en `ShaderEffectSource` av fönstrets glas, `sourceRect` från `mapToItem`) med samma mörka ton som ytterramen (`softColor`), ingen ram, accentlinje 2 px överst. Utan glas: tät ton (#131B28) |
| Rutor som frågar (Pusha-rutan) | samma popup-mönster + knapparna två gånger: `FlatButton { visible: !win.v2 }` och `V2Button { visible: win.v2 }` | En ny funktion ska fungera i båda utseendena: Klassisk med ram och vanliga knappar, v2 med glas och ramlösa knappar |
| Utfällbara menyrader | Projekt i Goblin AI v2, WoW och Projekt i Dashboard v2 | Underraderna syns bara när man är där (eller fällt ut), med en egen första sida (WoW: karaktärskorten) |

### Äkta glas (6 dec – Dashboard v2 först)
`goblinapp.blur_behind(window, True, done)` ber KWin sudda det som ligger bakom fönstret. Fönstret måste vara genomskinligt (`QQuickWindow.setDefaultAlphaBuffer(True)` före laddningen, genomskinlig färg). Anropa igen vid varje show. Utan KWins blur: bildglaset från fönstrets skärm (`dash.wallpaper(goblinapp.screen_index(win))`). Mönstret: goblin-dashboard `apply_glass`. Detaljerna: anteckningarna "Äkta glas".

### Glasets toning (6 dec)
Varje mörk ton över glaset går genom `win.glassA(bas)` (fönstrets funktion) eller `Glass.a(bas, look)` (`import "../qml/Goblin/glass.js" as Glass`) – aldrig en fast alfa. Basen är värdet vid 62 % (som förut); Config → Utseende → Glasets toning (15–85 %, `~/.config/goblincakes/glas`, `look.glass`) skalar alla i samma proportion, högst 0,95. Popupernas täta `solid()` (#131B28) skalas inte. Prov: `shoot-ai.py … wfile:glas=15 wait:800 shot:…`.

### Delat i qml/Goblin sedan GoblinShare v2 (6 dec) – använd dem, kopiera inte
- `G.V2Menu` (GoblinRecorder v2, 6 dec): menyn till vänster utan Goblin AI:s egna delar – `rows [{name,to,icon}]`, `current`, `onPicked`, `profile: Column { … }` (programmets bild, namn och läge), `foot`, `compact`. Använd den i nästa program med meny.
- `G.V2Button`, `G.V2Tile`, `G.V2Glass { id: glassBg; on: win.glassOn; source: backend.glass }` (lägg `z: -0.5` om fönstret har `G.Backdrop {}` – annars ritas Backdrop över glaset), `G.V2PopGlass { glass; on; tone; zoom }`, `G.V2PopTop`. Goblin AI:s egna V2Button/V2Tile är tunna omslag.
- **`v2: win.v2` på fönstrets `component FlatButton` och `component FlatField`:** då får alla knappar och fält v2-utseendet på en gång (inga dubbla knappar). Av som standard – andra fönster rörs inte.
- `G.PageHeader { divider: !win.v2 }` tar bort strecket under rubriken.
- Backend: `ui_look("<prog>-utseende", "GOBLIN_<PROG>_LOOK")` och `glass_async(done)` i `goblinapp.py` (se goblin-share: `uiLook`, `glass`, `_check_look` var 3:e s).
- Fönstrets egna hjälpare (share/Main.qml): `win.tile(c, hot)` (kort: vit 4,5 %/9 %), `win.fieldTone`, `component V2Edge { on: … }` (accentlinjen till vänster där ramen var accentfärgad, under musen och i fält som skrivs i).

## 3. Användarens regler (rättelser under bygget – följ dem från början)
1. **Inga ramar.** Inte runt huvudrutan, korten, popuperna, terminalen eller fälten, och inga skiljestreck bredvid menyer ("en ram jag inte är nöjd med", "ett strek i inställningar", "en ram i terminalen"). **Gäller Platt också** (12 dec): inga linjer vid menyn, under rubriken/profilen eller ovanför foten bara för att glaset är av – tonen skiljer ytorna.
2. **Inget mörkare än dashboardens vänstermeny** ("Tona ner det mörka").
3. **Under musen = accentlinje till vänster**, inte i överkanten. G.Light:s hovringslinje plus den valdas vänsterlinje blev "en halv ram". Använd `G.Light {}` utan `hovered`.
4. **Vald = accent.dim + accentlinje.** I menyer ligger linjen till höger (som dashboarden), på rutor och listrader till vänster.
5. **Popuper har glaset bakom sig, lite mörkare, med accentlinjen överst** ("samma mörka som ytterramen har med accenten kvar i top"). Inte genomskinliga med `fill` – mappmenyn blev oläsbar.
6. **Knappar ska vara levande.** Det ska synas skillnad under musen, inte bara 6 → 11 % ("ser nästan likadana ut").
7. **Svarens knappar syns bara under musen** ("det blir snyggt"). Platsen ligger kvar så att inget hoppar.
8. **Allt ska vara skinnat.** Användaren hittar det som glömts: knappar i toppfältet, kartans flikar, mappmenyn. Gå igenom alla popuper, chips och listrader med `grep -n 'border.width: 1'` innan du säger att en sida är klar.
9. **v2 ska fungera som Klassisk.** Sortering, menyer och genvägar finns kvar. Bara utseendet byts.

## 4. Så provas det
- **GoblinAmp:** `python3 tools/shoot-amp.py <mapp> play:<json> pl:<json> shot:…` – påhittad musik och spellista, inget riktigt läses. `AMPLOOK=v2|klassisk`. Ett litet fönster: `G.V2Glass { fillMode: Image.PreserveAspectCrop }`.
- **GoblinShare:** `python3 tools/shoot-share.py <mapp> status:<json> shot:…` – fönstret med påhittad status (datorer, beställningar, historik) i stället för tjänstens, `chat:<fp>` + `cset:messages=<json>` + `cshot:` för chattfönstret. `SHARELOOK=v2|klassisk`, `LOOK=levande|platt`.
- **GoblinRecorder:** `python3 tools/shoot-recorder.py <mapp> tab:<videos|wowstats|cs2stats|settings> set:… click:… move:… wheel:x,y,dy shot:…` – påhittade inspelningar (också en CS2-match med demo och klipp), WoW- och CS2-historik och en tom filmmapp; dina filmer och tjänsten rörs inte. `RECLOOK=v2|klassisk`. Text med mellanslag i ett steg: lägg stegen i en bash-lista (`S=(…); … "${S[@]}"`).
- **Config:** `python3 tools/shoot-config.py <mapp> tab:<program|system|tweaks|windows|dashboard|kids|graphics|update> fake:<prog> <arg>=<svar> click:… wheel:… shot:…` (stegen överst i skriptet) – egen HOME med kopior, bara läsningarna körs på riktigt, allt som ändrar något fångas (`calls.log`). `CFGLOOK=v2|klassisk`, `LOOK=levande|platt`. Klassisk pixel-lik: samma steg före/efter med `git stash push -- <filerna>`. Config hade redan `glass` (tonings-procenten) – bildglaset heter där `glassPicture`; en sida i egen fil (KidsView.qml) får `v2` som egenskap.
- **Bilder:** `python3 tools/shoot-ai.py <mapp> view:… shot:…` (stegen står överst i skriptet). Det körs offscreen på kopior av inställningarna och chattarna. Ta v2 liggande och stående (`SCREEN=1080x1920`). För långa sidor: `SCREEN=1920x2200 W=1920 H=2100`.
- **Klassisk pixel-lik:** samma bilder före och efter (`git stash` / `git stash pop`), jämförda med `ImageChops.difference(...).getbbox()`. Bara markörens blink och "Repo <hash>"-raderna får skilja. Jämför med stash, inte med äldre bilder, för chattarna och kartan ändras under tiden.
- **Hål genom fönstret (Qt 6.11, 6 dec):** läser något `.border` på en `Rectangle` som aldrig fått en kantlinje, får den Qts egen (1 px svart) – och är rutan `"transparent"` ritas den som ett hål på riktiga skärmen (snabbfrågans modellista över WoW; offscreen såg det rätt ut). `G.Light` och Goblin AI:s `V2Edge` läser kanten och nollställer därför en sådan kant själva (`noHole()`). Ny kod som läser `parent.border`/`box.border`: gör likadant. Prov på riktiga skärmen: kopia av `tools/shoot-ai.py` utan offscreen-raden + `spectacle -b -n -f`, eller ett litet fönster med `grabWindow()` (hål = genomskinligt).
- **WebEngine (terminalen):** genomskinligt fungerar offscreen också. Är det svart, målar något under raderna (xterm.css `.xterm-viewport`). Prova på riktiga skärmen med ett litet testfönster med röd bakgrund.
- **Klick i bilderna:** `click:x,y` i fönstrets koordinater. Ta en bild först och läs av var raden ligger (v2 i Goblin AI: Projekt fälls ut med `click:130,420`, första mappen `click:90,486`).
- **Egna provdata:** `wfile:ai-mappar.json=["<provmapp>"]` + `bcall:addFolder=<annan mapp>` lägger in ett provrepo i kopians mapplista (bcall = ett backend-anrop). Så provades Pusha mot påhittade repon utan att röra de riktiga.
- **Testlista åt Kakan** för det som bara syns på riktigt: valet i Config, bytet medan fönstret är öppet, glaset och popuperna.

## 5. Ett annat program – gången
1. Kartlägg: fönstrets delar, popuperna, alla `border.width: 1`, vad som har egna mörka bakgrunder.
2. Plan till användaren: vilka sidor, meny eller flikar, vad som finns kvar i Klassisk, ordningen.
3. Kopiera mönstret: `v2`-egenskapen, glaset, `fill`/`line`/`solid`, och V2Tile/V2Button/V2Edge/V2PopTop (flytta dem till `qml/Goblin` när ett andra program behöver dem).
4. Sida för sida med bilder. Klassisk-jämförelse efter varje.
5. Config-raden, nyheter, kartan (`ai/karta.md`), testlista, anteckningar.

## 6. Lärdomar från Goblin AI (det som tog tid)
- **"En halv ram":** `G.Light {}` med `hovered` ritar en linje i överkanten. Tillsammans med den valdas vänsterlinje såg det ut som en halv ram. Bara vänsterlinjen under musen.
- **Svart terminal på glaset:** xterm.css målar `.xterm-viewport` svart. Lös med `background-color: transparent !important` i sidan, inte i QML.
- **Klassisk ska inte röra sig en pixel:** villkora ändrade ankare (`verticalCenter: win.v2 ? parent.verticalCenter : undefined`) i stället för att ändra dem rakt av.
- **Popuper med `fill()` blir genomskinliga** – använd `solid()` och V2PopGlass.
- **Användaren hittar det som glömts sist** (toppfältets knappar, kartans flikar, mappmenyn, ett streck i Inställningar, en ram i terminalen). Gå igenom varje popup, chip och ram före "klart".
- **Långa listor delas i grupper** (Inställningar: Kakan, Minne, Verktyg, AI-tjänster – en grupp i taget). Grupperna gäller i Klassisk också, när användaren säger det.
- **Ett valt kort som fälls ut ska inte bli ett blått block** (GoblinRecorder: CS2-matchen). Bara kortets huvud i accent.dim, det utfällda på en lugn mörk botten (`Qt.rgba(0.043, 0.063, 0.094, 0.35)` på glaset), accentlinjen längs hela kanten.
- **En sidokolumn** (Spelas in) får menyns ton (`softColor`) och inget skiljestreck på glaset. Rullningslisternas spår: `win.track("")`, inte #0E1420.
- **Ordningen användaren valde för Dashboard + Goblin AI:** en sak i taget, bild efter varje, "kör på" – sedan nästa. Ta inte flera sidor på en gång.

## 7. Nästa program – starta så här
Säg till exempel "v2 av GOBLINCAKES Config". Claude läser det här receptet och kartlägger programmet (punkt 5.1). Sedan kommer en plan med sidorna och ordningen. Inget byggs förrän du sagt "kör".

