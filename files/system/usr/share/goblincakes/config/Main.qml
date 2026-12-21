// GOBLINCAKES Config: install apps (Program), settings (Inställningar), graphics drivers (Grafik).
// Flat, square, in the GOBLINCAKES palette. Backend: /usr/bin/goblincakes-config ("backend").
import QtQuick
import "../qml/Goblin" as G
import "../qml/Goblin/glass.js" as Glass
import QtQuick.Window

Window {
    G.Backdrop { visible: !win.glassOn }   // Stil: Levande – the soft background (qml/Goblin); the glass instead when it is on
    id: win

    // Everything is drawn at G.Zoom's zoom (docs/ux/norm.md 2, 22 Nov): 94 % at the start size, 104 % maximized
    // (the user 5 Nov), × the screen factor on a 1440p screen. The sizes below are the layout's own units.
    G.Zoom { id: zoomer; win: win; startW: 1180; startH: 800 }
    width: zoomer.startWidth
    height: zoomer.startHeight
    minimumWidth: zoomer.px(win.v2 ? 1000 : 760)   // v2: the menu takes 240 – the pages keep their room
    minimumHeight: zoomer.px(560)
    visible: true
    title: "GOBLINCAKES Config"
    // real glass (v2 in Levande): see-through, KWin blurs what lies behind (backend.realGlass); else dark as before
    color: backend.realGlass ? "transparent" : "#07090D"
    onScreenChanged: backend.screenMoved()

    // Config v2 (11 Dec, docs/ux/v2-recept.md – the user: Klassisk stays the default, as the others): a menu at the
    // left (G.V2Menu: the logo, the name and the version on top, then the eight pages – the tabs' place), a top bar
    // (the page's name and its line) and in Stil: Levande the glass. The pages themselves as Klassisk until their
    // turn. Config → Utseende.
    readonly property bool v2: backend.uiLook === "v2"
    readonly property int v2SideW: 240
    readonly property int v2TopH: 76
    readonly property bool glassWanted: v2 && typeof look !== "undefined" && !!look && look.living === true
    onGlassWantedChanged: backend.wantGlass(glassWanted)
    readonly property bool glassOn: glassWanted && (backend.realGlass || backend.glassPicture !== "")
    // Glasets toning (Config → Utseende, 6 Dec): every dark tone over the glass follows the chosen coverage
    function glassA(b) { return Glass.a(b, typeof look !== "undefined" ? look : null); }
    readonly property color softColor: glassOn ? Qt.rgba(0.043, 0.063, 0.094, win.glassA(0.42)) : "#0B1018"   // as Dashboard v2
    // On the glass the dark fills see-through (as Goblin AI v2): a page's ground clear, a card a faint lift, a field a
    // little of the menu's tone; frames' lines faint; a box over the rest tight. Else as given.
    function fill(c) {
        if (!glassOn)
            return c;
        return c === "#0B1018" ? "transparent" : c === "#0E1420" ? Qt.rgba(0.9, 0.93, 0.96, 0.04)
             : c === "#07090D" ? Qt.rgba(0.043, 0.063, 0.094, win.glassA(0.3)) : c;
    }
    function line(c) { return glassOn ? Qt.rgba(0.9, 0.93, 0.96, 0.08) : c; }
    function solid(c) { return glassOn ? "#131B28" : c; }
    // v2: a card is a faint light lift without a frame (as V2Tile: white 4.5 %, 9 % under the mouse); a track a little more
    function tile(c, hot) { return v2 ? Qt.rgba(0.9, 0.93, 0.96, hot ? 0.09 : 0.045) : c; }
    function track(c) { return v2 ? Qt.rgba(0.9, 0.93, 0.96, 0.08) : c; }
    // v2: a field – a little of the menu's tone on the glass, a faint lift without it
    readonly property color fieldTone: glassOn ? Qt.rgba(0.043, 0.063, 0.094, win.glassA(0.3)) : Qt.rgba(0.9, 0.93, 0.96, 0.045)
    // v2: the accent line at the left where the frame was (the chosen card, under the mouse, a field being written in)
    component V2Edge: Rectangle {
        property bool on: true
        visible: win.v2 && on
        anchors { left: parent.left; top: parent.top; bottom: parent.bottom }
        width: 2
        color: accent.color
        z: 3
    }
    // v2: a box over the rest – the glass under it, a little darker, the accent line on top, no frame (recipe rule 5)
    component V2PopGlass: G.V2PopGlass { glass: glassBg; on: win.glassOn && !backend.realGlass; tone: win.softColor; zoom: zoomer.zoom }
    component V2PopTop: G.V2PopTop { visible: win.v2 }
    G.V2Glass { id: glassBg; z: -0.5; on: win.glassOn; real: backend.realGlass; source: backend.glassPicture }   // over G.Backdrop
    // v2 chosen while the window was open: "Starta om för glaset" – not offered while installing, updating or moving
    // the programs (a restart would end that work)
    G.V2Restart {
        wanted: win.glassWanted && backend.glassRestart && win.page !== "install" && win.updateState !== "running"
                && !win.programDiskBusy
        onRestart: backend.restartForGlass(win.tab)
    }

    // Closed while installing or updating: hide and carry on, notify when finished, then quit
    onClosing: close => {
        if (page === "install" || updateState === "running" || backend.programDiskBusy) {
            close.accepted = false;
            hide();
        } else {
            Qt.quit();
        }
    }

    readonly property var catalog: JSON.parse(backend.catalog)
    property var chosen: ({})
    property int chosenCount: 0
    // Installed apps whose tick was taken away: uninstalled with the button (29 Oct)
    property var removing: ({})
    property int removeCount: 0
    property string page: "choose" // choose → install → done
    property int failedCount: 0
    property string tab: startTab // apps | system | tweaks | windows | dashboard | graphics | update
    readonly property var gpu: JSON.parse(backend.gpu)
    property string gpuMessage: ""
    readonly property var anticheat: JSON.parse(backend.anticheat) // Grafik → Easy Anti-Cheat (goblincakes-anticheat check --json)
    property string anticheatMessage: ""
    // Program → Var programmen ligger (goblincakes-program-disk status --json)
    readonly property var programDisk: JSON.parse(backend.programDisk)
    property string programDiskMessage: ""
    readonly property bool programDiskBusy: backend.programDiskBusy
    onProgramDiskBusyChanged: {
        // Closed while moving: the window only hid – say it's finished, then quit
        if (!programDiskBusy && !visible) {
            backend.notifyHidden("Flytten av programmen är klar", programDiskMessage, false);
            if (page !== "install" && updateState !== "running")
                Qt.quit();
        }
    }
    readonly property string mainBrowser: backend.mainBrowser // app id, "" = Firefox
    readonly property var autostart: JSON.parse(backend.autostart) // installed app id → starts at login
    readonly property var fullscreen: JSON.parse(backend.fullscreen) // web app id → opens in fullscreen
    readonly property var webapps: JSON.parse(backend.webapps)
    property string webappStatus: ""
    property bool webappBusy: false
    property var expanded: ({}) // category id → open
    // Uppdatera tab
    property string updateState: "idle" // idle → running → done
    // "Kolla efter uppdateringar" (quick check, nothing downloaded): "" → checking → done
    property string checkState: ""
    property string checkText: ""
    property bool checkFound: false
    property bool checkStaged: false  // already fetched: offer "Starta om nu" right away
    property real updateFrac: 0
    property string updateTitle: ""
    property string updateStatus: ""
    property bool updateOk: true
    property bool updateReboot: false
    // Förinstallerat tab
    readonly property var systemApps: JSON.parse(backend.systemApps)
    property string appFilter: ""
    onTabChanged: {
        if (tab === "apps")
            backend.refreshProgramDisk();
        if (tab === "system")
            backend.refreshSystemApps();
        if (tab === "graphics")
            backend.refreshAnticheat();
    }
    Component.onCompleted: {
        zoomer.fit();
        backend.wantGlass(glassWanted);
        if (tab === "apps")
            backend.refreshProgramDisk();
        if (tab === "system")
            backend.refreshSystemApps();
        if (tab === "graphics")
            backend.refreshAnticheat();
        showCheck(backend.knownUpdates(), true);
    }

    function toggleCategory(id) {
        const e = Object.assign({}, expanded);
        e[id] = !e[id];
        expanded = e;
    }

    function isInstalled(id) {
        for (const a of catalog.apps)
            if (a.id === id)
                return a.installed;
        return false;
    }

    // Switch under a browser: on = install it if needed and make it the main browser
    function setMainBrowser(id, on) {
        if (on && !isInstalled(id) && !chosen[id])
            toggle(id);
        backend.setMainBrowser(on ? id : "");
    }

    function toggle(id) {
        const c = Object.assign({}, chosen);
        if (c[id]) {
            delete c[id];
            // Not installing it after all: it can't be the main browser either
            if (id === mainBrowser && !isInstalled(id))
                backend.setMainBrowser("");
        } else
            c[id] = true;
        chosen = c;
        chosenCount = Object.keys(c).length;
    }

    function toggleRemove(id) {
        const r = Object.assign({}, removing);
        if (r[id])
            delete r[id];
        else
            r[id] = true;
        removing = r;
        removeCount = Object.keys(r).length;
    }

    function appName(id) {
        for (const a of catalog.apps)
            if (a.id === id)
                return a.name;
        return id;
    }

    function startInstall() {
        page = "install";
        backend.install(JSON.stringify(Object.keys(chosen)), JSON.stringify(Object.keys(removing)));
    }

    function finish() {
        backend.markDone();
        Qt.quit();
    }

    // After installing: back to choosing apps (failed ones can be picked again)
    function goBack() {
        progressModel.clear();
        chosen = {};
        chosenCount = 0;
        removing = {};
        removeCount = 0;
        failedCount = 0;
        backend.refreshCatalog();
        page = "choose";
    }

    ListModel { id: progressModel }
    // Uppdatera och stäng av (24 Oct): the helper's state, shown while it runs and an hour after
    readonly property var poweroffState: backend.poweroff ? JSON.parse(backend.poweroff) : null
    readonly property bool poweroffRunning: !!(poweroffState && poweroffState.running)
    readonly property bool poweroffShown: !!poweroffState && (poweroffRunning
        || (poweroffState.phase !== "done" && Date.now() / 1000 - poweroffState.since < 3600))
    ListModel { id: updateResults }
    ListModel { id: updateNews }

    // parts: "" = everything (Uppdatera allt), else goblin update --only (one row's Uppdatera)
    function startUpdate(parts) {
        if (poweroffRunning)
            return; // Uppdatera och stäng av runs goblin update itself
        updateResults.clear();
        updateNews.clear();
        updateFrac = 0;
        updateTitle = "Förbereder…";
        updateStatus = "";
        updateReboot = false;
        updateState = "running";
        backend.startUpdate(parts || "");
    }

    ListModel {
        id: tweakModel
        Component.onCompleted: {
            for (const t of JSON.parse(backend.tweaks).tweaks)
                append({ "tweakId": t.id, "section": t.section || "", "name": t.name, "desc": t.desc,
                         "status": t.state, "message": "", "note": t.note || "" });
            win.tweakRev++;
        }
    }
    // INSTÄLLNINGAR: a section heading above the first setting of each section that is shown
    // (settings that don't fit this computer are hidden, so whole sections can be empty)
    property int tweakRev: 0
    function sectionShown(name) {
        for (let i = 0; i < tweakModel.count; i++) {
            const item = tweakModel.get(i);
            if (item.section === name && item.status !== "unavailable")
                return true;
        }
        return false;
    }
    function tweakSectionStart(index) {
        const item = tweakModel.get(index);
        if (!item || item.status === "unavailable")
            return false;
        for (let i = index - 1; i >= 0; i--) {
            const prev = tweakModel.get(i);
            if (prev.section !== item.section)
                break;
            if (prev.status !== "unavailable")
                return false;
        }
        return true;
    }

    // Result of a check: the "Kolla efter uppdateringar" button, or (fromCache) what the update
    // arrow's automatic check found last, read when the window opens. "Uppdatera allt" is only
    // offered when something was found (the user's choice, 10 Oct).
    // What a check found, one row per part with its own Uppdatera (11 Oct, the user's wish)
    ListModel { id: checkParts }
    function showCheck(json, fromCache) {
        let st;
        try { st = JSON.parse(json); } catch (e) { st = null; }
        if (!st) {
            if (fromCache)
                return;  // never checked: just the button
            win.checkState = "done";
            win.checkFound = false;
            win.checkStaged = false;
            win.checkText = "Det gick inte att kolla just nu – är datorn ansluten till internet?";
            return;
        }
        const apps = st.flatpaks || [];
        const runtimes = st.flatpakRuntimes || 0;
        const other = st.other || [];
        const lines = [];
        const news = (st.news || []).map(line => "  • " + line);
        if (st.system === "new")
            lines.push("Ny GOBLINCAKES-version finns" + (news.length > 0 ? ":" : "."), ...news);
        else if (st.system === "staged" && st.stagedImage !== false)
            lines.push("En ny GOBLINCAKES-version är redan hämtad – den används efter en omstart"
                       + (news.length > 0 ? ":" : "."), ...news);
        // Programs added to or removed from the system (the calendar, goblin remove), 11 Oct
        const changes = st.system === "staged" ? (st.stagedChanges || []) : [];
        if (changes.length > 0)
            lines.push((st.stagedImage === false ? "Väntar på en omstart:" : "Efter omstarten också:"),
                       ...changes.map(line => "  • " + line));
        else if (st.system === "staged" && st.stagedImage === false)
            lines.push("Ändringar i systemet väntar på en omstart.");
        const parts = [];
        if (st.system === "new")
            parts.push({ "part": "system", "title": "GOBLINCAKES", "detail": "Ny version – används efter en omstart" });
        if (apps.length > 0 || runtimes > 0)
            parts.push({ "part": "flatpak", "title": "Flatpak-program",
                         "detail": (apps.length > 0 ? apps.join(", ") + (runtimes > 0 ? " + " + runtimes + " systemdelar" : "")
                                                    : runtimes + (runtimes === 1 ? " systemdel" : " systemdelar") + " för programmen")
                                   // They also update quietly in the background once a day (Universal Blue's timer, 4 Nov)
                                   + "\nUppdateras också tyst i bakgrunden en gång om dagen" });
        const groups = [["appimages", "AppImage-program"], ["vscode", "VS Code"], ["chatgpt", "ChatGPT"], ["discord", "Discord"],
                        ["kitty", "Kitty"], ["yazi", "Yazi"], ["proton", "GE-Proton"], ["firmware", "Firmware"]];
        for (const [id, title] of groups) {
            const names = other.filter(o => o.part === id).map(o => o.name);
            if (names.length > 0)
                parts.push({ "part": id, "title": title, "detail": names.join(", ") });
        }
        checkParts.clear();
        for (const p of parts)
            checkParts.append(p);
        const found = parts.length > 0;
        if (fromCache && !found && st.system !== "staged")
            return;  // nothing known: just the button
        win.checkFound = found;
        win.checkStaged = st.system === "staged";
        win.checkText = lines.length > 0 ? lines.join("\n")
                      : found ? "Det här kan uppdateras – en del i taget eller allt på en gång:"
                      : "Allt är redan uppdaterat.";
        win.checkState = "done";
    }

    Connections {
        target: backend
        // Config started again while open (the update arrow, AppGrid, Meta+C): this window, on that tab
        function onCheckDone(json) { win.showCheck(json, false); }
        function onShowTab(tab) {
            if (tab !== "")
                win.tab = tab;
            if (tab === "update" && win.updateState === "idle")
                win.showCheck(backend.knownUpdates(), true);  // e.g. the arrow: what it found
            win.show();
            win.raise();
            win.requestActivate();
        }
        function onWebappProgress(text) { win.webappStatus = text; }
        function onWebappDone(ok) {
            win.webappBusy = false;
            if (ok) {
                win.webappStatus = "Klar – finns nu i AppGrid";
                webUrl.text = "";
                webName.text = "";
            } else if (!win.webappStatus.startsWith("Det där"))
                win.webappStatus = "Det gick inte – kolla adressen och nätverket";
        }
        function onProgress(id, state, message) {
            for (let i = 0; i < progressModel.count; i++) {
                if (progressModel.get(i).appId === id) {
                    progressModel.set(i, { "status": state, "message": message });
                    return;
                }
            }
            progressModel.append({ "appId": id, "name": win.appName(id), "status": state, "message": message });
        }
        function onAllDone(failed) {
            win.failedCount = failed;
            win.page = "done";
            if (!win.visible) {
                backend.notifyHidden("Programmen är installerade",
                                     failed ? failed + " gick inte att installera – öppna GOBLINCAKES Config igen" : "", false);
                if (win.updateState !== "running")
                    Qt.quit();
            }
        }
        function onGpuProgress(text) {
            win.gpuMessage = text;
        }
        function onAnticheatProgress(text) {
            win.anticheatMessage = text;
        }
        function onProgramDiskProgress(text) {
            win.programDiskMessage = text;
        }
        function onUpdateProgress(frac, title, status) {
            win.updateFrac = frac;
            win.updateTitle = title;
            win.updateStatus = status;
        }
        function onUpdateResult(name, ok, summary) {
            updateResults.append({ "name": name, "ok": ok, "summary": summary });
        }
        function onUpdateNews(text) {
            updateNews.append({ "text": text });
        }
        function onUpdateDone(ok, reboot) {
            win.updateOk = ok;
            win.updateReboot = reboot;
            win.updateState = "done";
            if (!win.visible) {
                backend.notifyHidden(ok ? "GOBLINCAKES är uppdaterat" : "Uppdateringen är klar – något gick inte",
                                     reboot ? "Den nya versionen används efter en omstart" : "", reboot);
                if (win.page !== "install")
                    Qt.quit();
            }
        }
        function onGpuDone(ok) {
            if (ok)
                win.gpuMessage = "";
        }
        function onTweakChanged(id, state, message) {
            for (let i = 0; i < tweakModel.count; i++)
                if (tweakModel.get(i).tweakId === id)
                    tweakModel.set(i, { "status": state, "message": message });
            win.tweakRev++;
        }
    }

    // ── Pieces ───────────────────────────────────────────────

    // Flat text field with a grey hint while empty
    // Mouse wheel: each notch moves the list a fixed step at once (Flickable's own wheel
    // handling only gives it a small push that slows down – sluggish on a real computer)
    component FastWheel: G.FastWheel {}   // shared (qml/Goblin, P16)

    component FlatField: G.FlatField { v2: win.v2 }

    component FlatButton: G.FlatButton { v2: win.v2 }   // the shared button (qml/Goblin) – Config's sizes are its standard

    // Square check box, filled blue with a check mark when on
    component CheckSquare: G.CheckSquare { v2: win.v2 }

    // Result of a step: green square with a check (done) or red square with a cross (failed),
    // drawn like the check box (no font glyphs – "✓" looked like a V)
    component ResultMark: Rectangle {
        property bool ok: true
        property int size: 22
        width: size
        height: size
        color: ok ? "#0F2418" : accent.error
        border.width: 1
        antialiasing: true   // a 1-unit border at 90–94 % is < 1 px: without this a side vanishes (22 Nov)
        border.color: ok ? "#3FB950" : accent.error
        Canvas {
            anchors.fill: parent
            property bool ok: parent.ok
            onOkChanged: requestPaint()
            onPaint: {
                const ctx = getContext("2d");
                const s = width / 22;
                ctx.reset();
                ctx.lineWidth = 2.5 * s;
                ctx.beginPath();
                if (ok) {
                    ctx.strokeStyle = "#3FB950";
                    ctx.moveTo(5.5 * s, 11.5 * s);
                    ctx.lineTo(9.5 * s, 15.5 * s);
                    ctx.lineTo(16.5 * s, 7 * s);
                } else {
                    ctx.strokeStyle = "#E6ECF5";
                    ctx.moveTo(7 * s, 7 * s);
                    ctx.lineTo(15 * s, 15 * s);
                    ctx.moveTo(15 * s, 7 * s);
                    ctx.lineTo(7 * s, 15 * s);
                }
                ctx.stroke();
            }
        }
    }

    // Initials on a square tile, instead of icons (most apps aren't installed yet)
    component Monogram: G.Monogram { v2: win.v2 }

    // Flat, square scroll bar along the right edge of a list – only when it doesn't fit.
    // Drag the handle, or click the track to jump there (the mouse wheel works as well).
    component FlatScrollBar: G.FlatScrollBar { trackClick: true; trackColor: win.v2 ? win.track("") : "#0E1420" }   // v2: a faint lift

    // ── Header (G.PageHeader: the version moves under the title when narrow; norm 1) ──

    G.PageHeader {
        id: header
        anchors { left: parent.left; right: parent.right; top: parent.top }
        // v2: the menu and the top bar instead – the header keeps the top bar's height, so the pages start under it
        visible: !win.v2
        height: win.v2 ? win.v2TopH : implicitHeight
        logo: logoUrl
        rightOnTop: true
        title: win.tab === "system" ? "FÖRINSTALLERAT"
               : win.tab === "update"
               ? (win.updateState === "running" ? "UPPDATERAR…" : win.updateState === "done" ? "UPPDATERAT" : "UPPDATERA")
               : win.tab === "graphics" ? "GRAFIK"
               : win.tab === "windows" ? "FÖNSTER"
               : win.tab === "dashboard" ? "DASHBOARD"
               : win.tab === "kids" ? "BARNLÄGE"
               : win.tab === "tweaks" ? "INSTÄLLNINGAR"
               : win.page === "choose" ? "VÄLJ DINA PROGRAM"
               : win.page === "install" ? (win.chosenCount === 0 ? "AVINSTALLERAR…" : "INSTALLERAR…") : "KLART"
        subtitle: win.tab === "system"
                  ? "Programmen som följer med GOBLINCAKES. Dölj det du inte använder – det finns kvar och fungerar, men syns inte i AppGrid."
                  : win.tab === "update"
                  ? (win.updateState === "running" ? "Du kan använda datorn under tiden. Stäng inte fönstret."
                  : win.updateState === "done" ? (win.updateOk ? "Allt är uppdaterat." : "Klart, men något gick inte – se listan nedan.")
                  : "Systemet, program, VS Code, Discord, AppImages, GE-Proton och firmware – samma som goblin update.")
                  : win.tab === "windows"
                  ? "Hur fönstren ligger på skärmarna – egna rutor och vilket program som öppnas var. Byt layout med Meta+Ctrl+1–9."
                  : win.tab === "dashboard"
                  ? "GOBLINCAKES Dashboard: vyerna, vad ramarna till vänster och höger visar och vilka program som ligger längst ner."
                  : win.tab === "kids"
                  ? "En sandlåda för barnen i din egen session: bara spelen och programmen du väljer här, en skärm, PIN-kod för att gå ut."
                  : win.tab === "graphics"
                  ? "Drivrutiner för ditt grafikkort. Den gamla varianten finns kvar i startmenyn om något går fel."
                  : win.tab === "tweaks"
                  ? "Prestanda, spel, ljud, system och utseende. Slå på det du vill ha – allt går att slå av igen."
                  : win.page === "choose"
                  ? "Kryssa i det du vill ha. Allt går att lägga till senare – sök på GOBLINCAKES Config i AppGrid."
                  : win.page === "install"
                  ? "Du kan använda datorn under tiden. Stäng inte fönstret."
                  : win.failedCount === 0 ? (win.chosenCount === 0 ? "Klart – programmen är avinstallerade."
                  : "Allt är installerat. Programmen finns i AppGrid.")
                  : win.failedCount + " program gick inte – tryck Tillbaka för att försöka igen."

        // Which GOBLINCAKES is running
        actions: Text {
            text: backend.version
            color: "#8B98AD"
            font.family: "IBM Plex Mono"
            font.pixelSize: G.Type.small
        }

        // From the USB stick (live): what differs from the installed GOBLINCAKES
        below: Rectangle {
            visible: backend.live
            width: parent.width
            height: visible ? liveNote.implicitHeight + 20 : 0
            color: "#0E1420"
            border.color: accent.color
            border.width: 1
            antialiasing: true   // a 1-unit border at 90–94 % is < 1 px: without this a side vanishes (22 Nov)
            Text {
                id: liveNote
                anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter
                          leftMargin: 14; rightMargin: 14 }
                text: "Du provar GOBLINCAKES från USB-minnet. Steam och TV-läget finns inte här, men installeras direkt i systemet när du installerar GOBLINCAKES. Det du väljer här försvinner när datorn startas om."
                color: "#E6ECF5"
                wrapMode: Text.WordWrap
                font.family: "IBM Plex Sans"
                font.pixelSize: G.Type.small
            }
        }

        // The tabs scroll sideways when they don't fit, the word is clickable (G.TabBar)
        tabs: G.TabBar {
            width: parent.width
            gap: 22   // 32 until Barnläge made the eighth tab (13 Nov)
            model: [{ "id": "apps", "label": "PROGRAM" }, { "id": "system", "label": "FÖRINSTALLERAT" }, { "id": "tweaks", "label": "INSTÄLLNINGAR" }, { "id": "windows", "label": "FÖNSTER" }, { "id": "dashboard", "label": "DASHBOARD" }, { "id": "kids", "label": "BARNLÄGE" }, { "id": "graphics", "label": "GRAFIK" }, { "id": "update", "label": "UPPDATERA" }]
            current: win.tab
            onSelected: id => win.tab = id
        }
    }

    // ── Config v2 (11 Dec): the menu at the left (G.V2Menu) and the top bar ──
    G.V2Menu {
        id: v2Side
        visible: win.v2
        width: win.v2SideW
        height: parent.height
        z: 2
        color: win.softColor
        // The tabs' pages, in their order (an SVG path each, 24 × 24)
        rows: [{ "name": "Program", "to": "apps", "icon": "M4 4h6v6H4zM14 4h6v6h-6zM4 14h6v6H4zM14 14h6v6h-6z" },
               { "name": "Förinstallerat", "to": "system", "icon": "M4 8l8-4 8 4v8l-8 4-8-4zM4 8l8 4 8-4M12 12v8" },
               { "name": "Inställningar", "to": "tweaks", "icon": "M4 7h10M18 7h2M4 17h4M12 17h8M16 5v4M10 15v4" },
               { "name": "Fönster", "to": "windows", "icon": "M3 5h18v14H3zM12 5v14M12 12h9" },
               { "name": "Dashboard", "to": "dashboard", "icon": "M4 4h16v16H4zM4 9h16M9 9v11" },
               { "name": "Barnläge", "to": "kids", "icon": "M12 3l2.6 5.6 6.1 0.7-4.5 4.2 1.2 6L12 16.6 6.6 19.5l1.2-6L3.3 9.3l6.1-0.7z" },
               { "name": "Grafik", "to": "graphics", "icon": "M7 7h10v10H7zM10 3v4M14 3v4M10 17v4M14 17v4M3 10h4M3 14h4M17 10h4M17 14h4" },
               { "name": "Uppdatera", "to": "update", "icon": "M12 3v12M7 10l5 5 5-5M4 19h16" }]
        current: win.tab
        onPicked: to => win.tab = to
        // The top: the GOBLINCAKES logo, the name, which GOBLINCAKES is running (Klassisk's version at the top right)
        profile: Column {
            x: 20
            y: 22
            width: v2Side.width - 40
            bottomPadding: 18
            spacing: 6
            Image {
                anchors.horizontalCenter: parent.horizontalCenter
                source: logoUrl
                sourceSize: Qt.size(72, 72)
                width: 72
                height: 72
                fillMode: Image.PreserveAspectFit
                smooth: true
            }
            Item { width: 1; height: 4 }
            Text {
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                text: "GOBLINCAKES"
                color: "#E6ECF5"
                font.family: "Chakra Petch"
                font.weight: Font.DemiBold
                font.pixelSize: 20
            }
            Text {
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                text: "Config"
                color: "#8B98AD"
                font.family: "IBM Plex Sans"
                font.pixelSize: G.Type.body
            }
            Text {
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.WordWrap
                text: backend.version
                color: "#5C6880"
                font.family: "IBM Plex Mono"
                font.pixelSize: G.Type.small
            }
        }
    }
    // The top bar: the page's name (Klassisk's title, not in capitals) with its line under it
    Rectangle {
        id: v2Top
        visible: win.v2
        x: win.v2SideW
        width: parent.width - x
        height: win.v2TopH
        z: 2
        color: win.softColor
        Column {
            anchors { left: parent.left; leftMargin: 24; right: parent.right; rightMargin: 24; verticalCenter: parent.verticalCenter }
            spacing: 3
            Text {
                text: header.title.charAt(0) + header.title.slice(1).toLowerCase()
                color: "#E6ECF5"
                font.family: "Chakra Petch"
                font.weight: Font.DemiBold
                font.pixelSize: 20
            }
            G.FadeText {
                width: parent.width
                wrapMode: Text.WordWrap
                maximumLineCount: 2
                elide: Text.ElideRight
                value: header.subtitle
                color: "#8B98AD"
                font.family: "IBM Plex Sans"
                font.pixelSize: G.Type.small
            }
        }
    }

    // ── Choose ───────────────────────────────────────────────

    Flickable {
        id: chooser
        FastWheel { flick: chooser }
        visible: win.tab === "apps" && win.page === "choose"
        anchors { left: parent.left; leftMargin: win.v2 ? win.v2SideW : 0; right: parent.right; top: header.bottom; bottom: footer.top }
        contentHeight: sections.height + 64
        clip: true
        boundsBehavior: Flickable.StopAtBounds

        Column {
            id: sections
            x: G.Norm.pageX(chooser.width)   // the centred page (norm 1)
            y: 32
            width: G.Norm.pageWidth(chooser.width)
            spacing: 12

            // ── Terminal: Ghostty (standard), Konsole or Kitty, same GOBLINCAKES look ──
            Column {
                width: sections.width
                spacing: 14
                bottomPadding: 22

                Text {
                    text: "TERMINAL"
                    color: "#8B98AD"
                    font.family: "Chakra Petch"
                    font.weight: Font.DemiBold
                    font.pixelSize: G.Type.body
                    font.letterSpacing: 2.5
                }
                Text {
                    width: parent.width
                    text: "Vilken terminal vill du använda? Alla tre har GOBLINCAKES färger och typsnitt. Den du väljer ligger i dockan och öppnas när GOBLINCAKES behöver en terminal. Du kan byta här när du vill."
                    color: "#8B98AD"
                    font.family: "IBM Plex Sans"
                    font.pixelSize: G.Type.label
                    wrapMode: Text.WordWrap
                    lineHeight: 1.15
                }
                Row {
                    spacing: 16
                    Repeater {
                        model: [
                            {id: "ghostty", name: "Ghostty", desc: "Snabb och enkel. GOBLINCAKES standard."},
                            {id: "konsole", name: "Konsole", desc: "KDE:s egen terminal, med flikar, delad vy och inställningar i menyerna."},
                            {id: "kitty", name: "Kitty", desc: "Snabb, med flikar och delade fönster. Hämtas när du väljer den."}
                        ]
                        Rectangle {
                            G.Light { hovered: !win.v2 && termArea.containsMouse }
                            V2Edge { on: termCard.chosen || termArea.containsMouse }
                            id: termCard
                            required property var modelData
                            readonly property bool chosen: backend.terminal === modelData.id
                            width: Math.min(420, (sections.width - 32) / 3)
                            height: 104
                            color: win.v2 ? (chosen ? accent.dim : win.tile("", termArea.containsMouse))
                                 : termArea.containsMouse && !chosen ? "#111A2A" : "#0E1420"
                            border.width: win.v2 ? 0 : 1
                            antialiasing: true   // a 1-unit border at 90–94 % is < 1 px: without this a side vanishes (22 Nov)
                            border.color: chosen ? accent.color : termArea.containsMouse ? "#2A3852" : "#1E2A40"

                            Monogram {
                                id: termMono
                                name: termCard.modelData.name
                                anchors { left: parent.left; leftMargin: 18; verticalCenter: parent.verticalCenter }
                            }
                            Column {
                                anchors {
                                    left: termMono.right; leftMargin: 16
                                    right: termCheck.left; rightMargin: 14
                                    verticalCenter: parent.verticalCenter
                                }
                                spacing: 5
                                Text {
                                    text: termCard.modelData.name
                                    color: "#E6ECF5"
                                    font.family: "IBM Plex Sans"
                                    font.weight: Font.DemiBold
                                    font.pixelSize: G.Type.body
                                }
                                Text {
                                    width: parent.width
                                    text: termCard.modelData.desc
                                    color: "#8B98AD"
                                    font.family: "IBM Plex Sans"
                                    font.pixelSize: G.Type.small
                                    wrapMode: Text.WordWrap
                                    maximumLineCount: 3
                                    elide: Text.ElideRight
                                }
                            }
                            CheckSquare {
                                id: termCheck
                                anchors { right: parent.right; rightMargin: 18; verticalCenter: parent.verticalCenter }
                                checked: termCard.chosen
                            }
                            MouseArea {
                                id: termArea
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: termCard.chosen || backend.terminalBusy ? Qt.ArrowCursor : Qt.PointingHandCursor
                                onClicked: backend.setTerminal(termCard.modelData.id)
                            }
                        }
                    }
                }
                // Kitty being fetched (or why it failed)
                Text {
                    visible: backend.terminalStatus !== ""
                    width: parent.width
                    text: backend.terminalStatus
                    color: backend.terminalBusy ? accent.text : "#8B98AD"
                    font.family: "IBM Plex Sans"
                    font.pixelSize: G.Type.small
                    wrapMode: Text.WordWrap
                }
            }

            // ── Egen webbapp: any link as its own app ──
            Column {
                width: sections.width
                spacing: 14
                bottomPadding: 22

                function create() {
                    if (win.webappBusy || !webUrl.text.trim())
                        return;
                    win.webappBusy = true;
                    win.webappStatus = "Skapar…";
                    backend.createWebapp(webUrl.text, webName.text);
                }

                Text {
                    text: "EGEN WEBBAPP"
                    color: "#8B98AD"
                    font.family: "Chakra Petch"
                    font.weight: Font.DemiBold
                    font.pixelSize: G.Type.body
                    font.letterSpacing: 2.5
                }
                Text {
                    width: parent.width
                    text: "Klistra in länken till en webbsida, så blir den en egen app med ikon i AppGrid – i ett eget fönster utan adressfält (Google Chrome om den är installerad, annars Chromium). Namnet tas från sidan om du inte skriver ett eget."
                    color: "#8B98AD"
                    font.family: "IBM Plex Sans"
                    font.pixelSize: G.Type.label
                    wrapMode: Text.WordWrap
                    lineHeight: 1.15
                }
                Row {
                    id: webRow
                    spacing: 12
                    readonly property real buttonWidth: 150
                    FlatField {
                        id: webUrl
                        width: (sections.width - webRow.buttonWidth - 24) * 0.62
                        hint: "Länk, t.ex. https://mail.proton.me"
                        onAccepted: parent.parent.create()
                    }
                    FlatField {
                        id: webName
                        width: (sections.width - webRow.buttonWidth - 24) * 0.38
                        hint: "Namn (valfritt)"
                        onAccepted: parent.parent.create()
                    }
                    FlatButton {
                        width: webRow.buttonWidth
                        text: "Skapa app"
                        primary: true
                        enabledState: !win.webappBusy && webUrl.text.trim().length > 0
                        onClicked: parent.parent.create()
                    }
                }
                Text {
                    visible: win.webappStatus !== ""
                    text: win.webappStatus
                    color: "#E6ECF5"
                    font.family: "IBM Plex Sans"
                    font.pixelSize: G.Type.small
                }

            }

            Repeater {
                model: win.catalog.categories

                Column {
                    id: section
                    required property var modelData
                    readonly property var apps: win.catalog.apps.filter(a => a.category === modelData.id)
                    readonly property int columns: Math.max(1, Math.floor((sections.width + 16) / 340))

                    readonly property bool open: !!win.expanded[modelData.id]
                    readonly property int chosenHere: apps.filter(a => !!win.chosen[a.id]).length
                    readonly property int installedHere: apps.filter(a => a.installed).length

                    width: sections.width
                    spacing: 14

                    // Category header: click to open/close (closed from the start)
                    Rectangle {
                        G.Light { hovered: !win.v2 && headerArea.containsMouse }
                        V2Edge { on: headerArea.containsMouse }
                        width: section.width
                        height: 52
                        color: win.v2 ? win.tile("", headerArea.containsMouse) : headerArea.containsMouse ? "#111A2A" : "#0E1420"
                        border.width: win.v2 ? 0 : 1
                        antialiasing: true   // a 1-unit border at 90–94 % is < 1 px: without this a side vanishes (22 Nov)
                        border.color: section.open ? "#2A3852" : "#1E2A40"

                        Text {
                            id: arrow
                            anchors { left: parent.left; leftMargin: 18; verticalCenter: parent.verticalCenter }
                            text: "\u203A"
                            rotation: section.open ? 90 : 0
                            color: "#E6ECF5"
                            font.family: "IBM Plex Sans"
                            font.pixelSize: 22
                            Behavior on rotation { NumberAnimation { duration: 120 } }
                        }
                        Text {
                            anchors { left: arrow.right; leftMargin: 14; verticalCenter: parent.verticalCenter }
                            text: section.modelData.name.toUpperCase()
                            color: "#E6ECF5"
                            font.family: "Chakra Petch"
                            font.weight: Font.DemiBold
                            font.pixelSize: G.Type.body
                            font.letterSpacing: 2.5
                        }
                        Text {
                            anchors { right: parent.right; rightMargin: 18; verticalCenter: parent.verticalCenter }
                            text: (section.chosenHere ? section.chosenHere + (section.chosenHere === 1 ? " vald · " : " valda · ") : "")
                                  + (section.installedHere ? section.installedHere + (section.installedHere === 1 ? " installerad · " : " installerade · ") : "")
                                  + section.apps.length + " program"
                            color: section.chosenHere ? accent.text : "#8B98AD"
                            font.family: "IBM Plex Sans"
                            font.pixelSize: G.Type.label
                        }
                        MouseArea {
                            id: headerArea
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: win.toggleCategory(section.modelData.id)
                        }
                    }
                    Text {
                        visible: section.open && !!section.modelData.note
                        width: section.width
                        text: section.modelData.note || ""
                        color: "#8B98AD"
                        font.family: "IBM Plex Sans"
                        font.pixelSize: G.Type.small
                        wrapMode: Text.WordWrap
                        lineHeight: 1.15
                    }

                    Grid {
                        visible: section.open
                        columns: section.columns
                        columnSpacing: 16
                        rowSpacing: 16

                        Repeater {
                            model: section.apps

                            G.Card {   // the shared program card (qml/Goblin, granskning #15)
                                id: card
                                v2: win.v2
                                required property var modelData
                                readonly property bool installed: modelData.installed
                                readonly property bool removable: !!modelData.removable
                                readonly property bool removing: !!win.removing[modelData.id]
                                readonly property bool browser: !!modelData.browser
                                // Installed and has something to start: "Starta vid inloggning"
                                readonly property bool canAutostart: installed && win.autostart[modelData.id] !== undefined
                                // Installed web apps (streaming services, Claude): "Helskärm"
                                readonly property string webapp: modelData.check[0] === "webapp" ? modelData.check[1] : ""
                                readonly property bool canFullscreen: installed && webapp !== "" && win.fullscreen[webapp] !== undefined
                                // Yazi installed: what Meta+E opens (Dolphin is KDE's standard)
                                readonly property bool canMetaE: installed && modelData.id === "yazi" && backend.metaE !== ""

                                width: (sections.width - 16 * (section.columns - 1)) / section.columns
                                height: 112 + 48 * ((browser ? 1 : 0) + (canAutostart ? 1 : 0) + (canFullscreen ? 1 : 0) + (canMetaE ? 1 : 0))
                                title: modelData.name
                                description: removing ? "Avinstalleras när du trycker på knappen nere till höger. Inställningarna sparas."
                                    : installed && removable ? "Installerad – ta bort krysset för att avinstallera"
                                    : installed ? "Redan installerad" : modelData.desc
                                descriptionColor: removing ? accent.errorBright : "#8B98AD"
                                checked: !!win.chosen[modelData.id] || (installed && !removing)
                                selected: removing || !!win.chosen[modelData.id]
                                tone: removing ? accent.error : accent.color
                                interactive: !installed || removable
                                // Stays bright when installed if a switch is still in use (or it is hovered/being removed)
                                opacity: installed && !removing && !(removable && hovered)
                                         && !browser && !canAutostart && !canFullscreen && !canMetaE ? 0.55 : 1
                                icon: Monogram { name: card.modelData.name }
                                onClicked: {
                                    if (!card.installed)
                                        win.toggle(card.modelData.id);
                                    else if (card.removable)
                                        win.toggleRemove(card.modelData.id);
                                }

                                // Switches at the bottom of the card, each on its own row
                                Column {
                                    anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
                                    anchors { leftMargin: 18; rightMargin: 18; bottomMargin: 14 }
                                    spacing: 18

                                    // Browsers: installs it and makes it the main browser
                                    CardSwitch {
                                        visible: card.browser
                                        text: "Huvudwebbläsare"
                                        on: win.mainBrowser === card.modelData.id
                                        onToggled: win.setMainBrowser(card.modelData.id, !on)
                                    }
                                    // Installed apps: start it at every login (~/.config/autostart)
                                    CardSwitch {
                                        visible: card.canAutostart
                                        text: "Starta vid inloggning"
                                        on: !!win.autostart[card.modelData.id]
                                        onToggled: backend.setAutostart(card.modelData.id, !on)
                                    }
                                    // Web apps: open in fullscreen (F11 leaves it)
                                    CardSwitch {
                                        visible: card.canFullscreen
                                        text: "Helskärm"
                                        on: !!win.fullscreen[card.webapp]
                                        onToggled: backend.setFullscreen(card.webapp, !on)
                                    }
                                    // Yazi: Meta+E opens Yazi instead of Dolphin (off = Dolphin again)
                                    CardSwitch {
                                        visible: card.canMetaE
                                        text: "Meta+E öppnar Yazi"
                                        on: backend.metaE === "yazi"
                                        onToggled: backend.setMetaE(!on)
                                    }
                                }
                            }
                        }
                    }
                }
            }


            // ── The user's own web apps, at the bottom ──
            Column {
                visible: win.webapps.length > 0
                width: sections.width
                spacing: 14
                topPadding: 22

                Text {
                    text: "DINA WEBBAPPAR"
                    color: "#8B98AD"
                    font.family: "Chakra Petch"
                    font.weight: Font.DemiBold
                    font.pixelSize: G.Type.body
                    font.letterSpacing: 2.5
                }

                // The ones made so far, with a button to remove each
                Repeater {
                    model: win.webapps
                    Rectangle {
                        G.Light {}
                        required property var modelData
                        width: sections.width
                        height: 52
                        color: win.tile("#0E1420", false)
                        border.width: win.v2 ? 0 : 1
                        antialiasing: true   // a 1-unit border at 90–94 % is < 1 px: without this a side vanishes (22 Nov)
                        border.color: "#1E2A40"
                        Monogram {
                            id: webMono
                            name: parent.modelData.name
                            anchors { left: parent.left; leftMargin: 12; verticalCenter: parent.verticalCenter }
                            scale: 0.7
                        }
                        Column {
                            anchors { left: webMono.right; leftMargin: 10; right: fullLabel.left; rightMargin: 12; verticalCenter: parent.verticalCenter }
                            Text {
                                width: parent.width
                                text: parent.parent.modelData.name
                                color: "#E6ECF5"
                                font.family: "IBM Plex Sans"
                                font.weight: Font.DemiBold
                                font.pixelSize: G.Type.body
                                elide: Text.ElideRight
                            }
                            Text {
                                width: parent.width
                                text: parent.parent.modelData.url
                                color: "#8B98AD"
                                font.family: "IBM Plex Sans"
                                font.pixelSize: G.Type.small
                                elide: Text.ElideMiddle
                            }
                        }
                        // Open in fullscreen (F11 leaves it)
                        Text {
                            id: fullLabel
                            anchors { right: fullSwitch.left; rightMargin: 10; verticalCenter: parent.verticalCenter }
                            text: "Helskärm"
                            color: fullSwitch.on ? "#E6ECF5" : "#8B98AD"
                            font.family: "IBM Plex Sans"
                            font.pixelSize: G.Type.small
                        }
                        ToggleSwitch {
                            id: fullSwitch
                            anchors { right: removeBtn.left; rightMargin: 16; verticalCenter: parent.verticalCenter }
                            on: !!win.fullscreen[parent.modelData.id]
                            onToggled: backend.setFullscreen(parent.modelData.id, !on)
                        }
                        FlatButton {
                            id: removeBtn
                            anchors { right: parent.right; rightMargin: 8; verticalCenter: parent.verticalCenter }
                            height: 36
                            width: 110
                            text: "Ta bort"
                            onClicked: backend.removeWebapp(parent.modelData.id)
                        }
                    }
                }
            }

            // ── Var programmen ligger: the Flatpak programs and their data on another disk ──
            // goblincakes-program-disk copies them (as root, pkexec) and mounts them back on the same
            // folders, so nothing else changes. Only on computers with another Linux disk (2 Dec).
            Column {
                id: pdSection
                readonly property var pd: win.programDisk
                readonly property bool loaded: pd.system !== undefined
                readonly property var disks: pd.disks || []
                readonly property var running: pd.running || []
                property string confirm: ""   // "" | <disk path> | "cleanup" | "back"
                function gbText(n) { return (n / 1e9).toFixed(1).replace(".", ",") + " GB"; }
                visible: loaded && (!!pd.moved || disks.some(d => d.linux))
                width: sections.width
                spacing: 14
                topPadding: 22
                bottomPadding: 22

                Text {
                    text: "VAR PROGRAMMEN LIGGER"
                    color: "#8B98AD"
                    font.family: "Chakra Petch"
                    font.weight: Font.DemiBold
                    font.pixelSize: G.Type.body
                    font.letterSpacing: 2.5
                }
                Text {
                    width: parent.width
                    text: "Programmen från Flatpak och deras inställningar kan ligga på en annan disk än systemet. Det ger plats på systemdisken, och uppdateringar går lättare när den inte är full. Programmen fungerar som vanligt – bara filerna ligger någon annanstans."
                    color: "#8B98AD"
                    font.family: "IBM Plex Sans"
                    font.pixelSize: G.Type.label
                    wrapMode: Text.WordWrap
                    lineHeight: 1.15
                }

                Rectangle {
                    G.Light {}
                    width: parent.width
                    height: pdCol.height + 40
                    color: win.tile("#0E1420", false)
                    border.width: win.v2 ? 0 : 1
                    // v2: the frame's colour (asking / the disk is missing) as the line at the left
                    V2Edge { on: pdSection.confirm !== "" || !!pdSection.pd.missing; color: pdSection.confirm !== "" ? accent.color : accent.error }
                    antialiasing: true   // a 1-unit border at 90–94 % is < 1 px: without this a side vanishes (22 Nov)
                    border.color: pdSection.confirm !== "" ? accent.color : pdSection.pd.missing ? accent.error : "#1E2A40"
                    Column {
                        id: pdCol
                        x: 22
                        y: 20
                        width: parent.width - 44
                        spacing: 14

                        // The system disk
                        Text {
                            width: parent.width
                            wrapMode: Text.WordWrap
                            text: pdSection.loaded
                                ? "Systemdisken: " + pdSection.pd.system.percent + " % full – " + pdSection.gbText(pdSection.pd.system.free) + " ledigt av " + pdSection.gbText(pdSection.pd.system.size)
                                : ""
                            color: pdSection.loaded && pdSection.pd.system.percent >= 85 ? accent.errorBright : "#E6ECF5"
                            font.family: "IBM Plex Sans"
                            font.weight: Font.DemiBold
                            font.pixelSize: G.Type.body
                        }
                        Text {
                            width: parent.width
                            wrapMode: Text.WordWrap
                            lineHeight: 1.15
                            color: pdSection.pd.missing ? accent.errorBright : "#8B98AD"
                            font.family: "IBM Plex Sans"
                            font.pixelSize: G.Type.body
                            text: pdSection.pd.missing
                                ? "Programmen ligger på disken " + pdSection.pd.name + ", men den är inte inkopplad just nu. Koppla in den och starta om datorn – tills dess startar inte Flatpak-programmen."
                                : pdSection.pd.moved
                                ? "Programmen och deras data ligger på disken " + pdSection.pd.name + "."
                                  + (pdSection.pd.old > 0 ? " Den gamla kopian (" + pdSection.gbText(pdSection.pd.old) + ") ligger kvar på systemdisken tills du tar bort den. Starta om datorn först och kolla att programmen fungerar." : "")
                                : "Programmen och deras data tar " + pdSection.gbText(pdSection.pd.need) + " på systemdisken. Välj en disk att flytta dem till:"
                        }

                        // The disks that can take them
                        Repeater {
                            model: pdSection.pd.moved ? [] : pdSection.disks.filter(d => d.linux)
                            delegate: Rectangle {
                                required property var modelData
                                width: pdCol.width
                                height: 64
                                color: win.v2 ? win.fieldTone : "#0B111B"
                                border.width: win.v2 ? 0 : 1
                                V2Edge { on: pdSection.confirm === modelData.path }
                                antialiasing: true
                                border.color: pdSection.confirm === modelData.path ? accent.color : "#1E2A40"
                                Column {
                                    anchors { left: parent.left; leftMargin: 16; right: diskBtn.left; rightMargin: 16; verticalCenter: parent.verticalCenter }
                                    spacing: 3
                                    Text {
                                        width: parent.width
                                        elide: Text.ElideRight
                                        text: modelData.name
                                        color: "#E6ECF5"
                                        font.family: "IBM Plex Sans"
                                        font.weight: Font.DemiBold
                                        font.pixelSize: G.Type.body
                                    }
                                    Text {
                                        width: parent.width
                                        elide: Text.ElideRight
                                        text: modelData.ok
                                            ? pdSection.gbText(modelData.free) + " ledigt av " + pdSection.gbText(modelData.size) + " · " + modelData.fstype
                                            : modelData.why
                                        color: modelData.ok ? "#8B98AD" : accent.errorBright
                                        font.family: "IBM Plex Sans"
                                        font.pixelSize: G.Type.small
                                    }
                                }
                                FlatButton {
                                    id: diskBtn
                                    anchors { right: parent.right; rightMargin: 12; verticalCenter: parent.verticalCenter }
                                    visible: modelData.ok
                                    enabledState: !win.programDiskBusy && pdSection.running.length === 0
                                    text: "Flytta hit…"
                                    onClicked: { win.programDiskMessage = ""; pdSection.confirm = modelData.path; }
                                }
                            }
                        }

                        // What happens – asked once before anything is done
                        Text {
                            visible: pdSection.confirm !== ""
                            width: parent.width
                            wrapMode: Text.WordWrap
                            lineHeight: 1.15
                            color: "#E6ECF5"
                            font.family: "IBM Plex Sans"
                            font.pixelSize: G.Type.small
                            text: pdSection.confirm === "cleanup"
                                ? "Den gamla kopian på systemdisken tas bort för gott. Gör det bara om du har startat om datorn och programmen fungerar."
                                : pdSection.confirm === "back"
                                ? "Programmen kopieras tillbaka till systemdisken (det tar några minuter) och kopian på " + pdSection.pd.name + " tas bort. Flatpak-programmen måste vara stängda. Du skriver ditt lösenord."
                                : "Programmen och deras data (" + pdSection.gbText(pdSection.pd.need) + ") kopieras till " + pdSection.confirm.split("/").pop()
                                  + ". Det tar en stund – du kan använda datorn under tiden, men inte Flatpak-programmen. Disken monteras sedan varje gång datorn startar. Den gamla kopian ligger kvar på systemdisken tills du tar bort den. Du skriver ditt lösenord."
                        }

                        Text {
                            visible: pdSection.running.length > 0 && !win.programDiskBusy && pdSection.pd.missing !== true
                            width: parent.width
                            wrapMode: Text.WordWrap
                            color: "#8B98AD"
                            font.family: "IBM Plex Sans"
                            font.pixelSize: G.Type.small
                            text: "Stäng de här programmen först: " + pdSection.running.join(", ") + ". Tryck sedan Kolla igen."
                        }
                        Text {
                            visible: win.programDiskMessage !== "" || (pdSection.loaded === false && backend.programDiskChecking)
                            width: parent.width
                            wrapMode: Text.WordWrap
                            color: "#E6ECF5"
                            font.family: "IBM Plex Sans"
                            font.pixelSize: G.Type.small
                            text: win.programDiskMessage !== "" ? win.programDiskMessage : "Kollar diskarna…"
                        }

                        Row {
                            spacing: 12
                            FlatButton {
                                visible: pdSection.confirm !== ""
                                enabledState: !win.programDiskBusy
                                text: "Avbryt"
                                onClicked: pdSection.confirm = ""
                            }
                            FlatButton {
                                visible: pdSection.confirm !== ""
                                enabledState: !win.programDiskBusy && (pdSection.confirm === "cleanup" || pdSection.running.length === 0)
                                primary: true
                                text: pdSection.confirm === "cleanup" ? "Ta bort gamla kopian" : pdSection.confirm === "back" ? "Flytta tillbaka" : "Flytta"
                                onClicked: {
                                    win.programDiskMessage = "";
                                    if (pdSection.confirm === "cleanup")
                                        backend.cleanupProgramDisk();
                                    else if (pdSection.confirm === "back")
                                        backend.backProgramDisk();
                                    else
                                        backend.moveProgramDisk(pdSection.confirm);
                                    pdSection.confirm = "";
                                }
                            }
                            FlatButton {
                                visible: pdSection.confirm === "" && !!pdSection.pd.moved && pdSection.pd.old > 0 && !pdSection.pd.missing
                                enabledState: !win.programDiskBusy
                                text: "Ta bort gamla kopian…"
                                onClicked: { win.programDiskMessage = ""; pdSection.confirm = "cleanup"; }
                            }
                            FlatButton {
                                visible: pdSection.confirm === "" && !!pdSection.pd.moved && !pdSection.pd.missing
                                enabledState: !win.programDiskBusy && pdSection.running.length === 0
                                text: "Flytta tillbaka…"
                                onClicked: { win.programDiskMessage = ""; pdSection.confirm = "back"; }
                            }
                            FlatButton {
                                visible: pdSection.confirm === "" && (win.programDiskMessage.indexOf("Starta om") >= 0 || !!pdSection.pd.missing)
                                primary: true
                                text: "Starta om nu"
                                onClicked: backend.reboot()
                            }
                            FlatButton {
                                visible: pdSection.confirm === ""
                                enabledState: !win.programDiskBusy && !backend.programDiskChecking
                                text: backend.programDiskChecking ? "Kollar…" : "Kolla igen"
                                onClicked: { win.programDiskMessage = ""; backend.refreshProgramDisk(); }
                            }
                        }
                    }
                }
            }
        }
    }

    // ── Install / done ───────────────────────────────────────

    Flickable {
        id: progressView
        FastWheel { flick: progressView }
        visible: win.tab === "apps" && win.page !== "choose"
        anchors { left: parent.left; leftMargin: win.v2 ? win.v2SideW : 0; right: parent.right; top: header.bottom; bottom: footer.top }
        contentHeight: rows.height + 64
        clip: true
        boundsBehavior: Flickable.StopAtBounds

        Column {
            id: rows
            x: G.Norm.pageX(progressView.width)   // the centred page (norm 1)
            y: 32
            width: G.Norm.pageWidth(progressView.width)
            spacing: 10

            Repeater {
                model: progressModel

                Rectangle {
                    G.Light {}
                    id: row
                    required property string name
                    required property string status
                    required property string message

                    width: rows.width
                    height: 64
                    color: win.tile("#0E1420", false)
                    border.width: win.v2 ? 0 : 1
                    // v2: the frame's colour (running / failed) as the line at the left
                    V2Edge { on: row.status === "running" || row.status === "failed"; color: row.status === "failed" ? accent.error : accent.color }
                    antialiasing: true   // a 1-unit border at 90–94 % is < 1 px: without this a side vanishes (22 Nov)
                    border.color: status === "running" ? accent.color : status === "failed" ? accent.error : "#1E2A40"

                    Monogram {
                        id: rowMono
                        name: row.name
                        width: 40
                        height: 40
                        anchors { left: parent.left; leftMargin: 14; verticalCenter: parent.verticalCenter }
                    }
                    Text {
                        id: rowName
                        anchors { left: rowMono.right; leftMargin: 16; verticalCenter: parent.verticalCenter }
                        width: 200
                        text: row.name
                        color: "#E6ECF5"
                        font.family: "IBM Plex Sans"
                        font.weight: Font.DemiBold
                        font.pixelSize: G.Type.body
                        elide: Text.ElideRight
                    }
                    Text {
                        anchors {
                            left: rowName.right; leftMargin: 16
                            right: rowState.left; rightMargin: 16
                            verticalCenter: parent.verticalCenter
                        }
                        text: row.message
                        color: row.status === "failed" ? "#E6ECF5" : "#8B98AD"
                        font.family: "IBM Plex Sans"
                        font.pixelSize: G.Type.small
                        elide: Text.ElideRight
                    }

                    // Waiting: empty square. Running: blue bar sliding. Done: green check. Failed: red cross.
                    Item {
                        id: rowState
                        anchors { right: parent.right; rightMargin: 18; verticalCenter: parent.verticalCenter }
                        width: row.status === "running" ? 120 : 22
                        height: 22

                        CheckSquare {
                            anchors.right: parent.right
                            visible: row.status === "waiting"
                            checked: false
                        }
                        ResultMark {
                            anchors.right: parent.right
                            visible: row.status === "done" || row.status === "failed"
                            ok: row.status === "done"
                            size: 22
                        }
                        Rectangle {
                            visible: row.status === "running"
                            anchors.verticalCenter: parent.verticalCenter
                            width: parent.width
                            height: 3
                            color: "#12203A"
                            clip: true
                            Rectangle {
                                width: 40
                                height: parent.height
                                color: accent.color
                                SequentialAnimation on x {
                                    running: row.status === "running"
                                    loops: Animation.Infinite
                                    NumberAnimation { from: -40; to: 120; duration: 1100; easing.type: Easing.InOutQuad }
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    // ── Optimisations ────────────────────────────────────────

    // Square on/off switch: blue with the knob to the right when on
    // A row at the bottom of an app card: line above, label left, switch right
    component CardSwitch: Item {
        id: row
        property string text
        property bool on
        signal toggled()
        width: parent ? parent.width : 0
        height: 30
        Rectangle {
            anchors { left: parent.left; right: parent.right; top: parent.top }
            anchors.topMargin: -8
            height: 1
            antialiasing: true   // a 1-unit line at 90–94 % is < 1 px – without this it can vanish (22 Nov)
            color: win.v2 ? Qt.rgba(0.9, 0.93, 0.96, 0.08) : "#1E2A40"
        }
        Text {
            anchors { left: parent.left; verticalCenter: rowSwitch.verticalCenter }
            text: row.text
            color: row.on ? "#E6ECF5" : "#8B98AD"
            font.family: "IBM Plex Sans"
            font.pixelSize: G.Type.small
        }
        ToggleSwitch {
            id: rowSwitch
            anchors { right: parent.right; bottom: parent.bottom }
            on: row.on
            onToggled: row.toggled()
        }
    }

    component ToggleSwitch: G.ToggleSwitch {}

    Flickable {
        id: tweaksView
        FastWheel { flick: tweaksView }
        visible: win.tab === "tweaks"
        anchors { left: parent.left; leftMargin: win.v2 ? win.v2SideW : 0; right: parent.right; top: header.bottom; bottom: footer.top }
        contentHeight: tweakRows.height + 64
        clip: true
        boundsBehavior: Flickable.StopAtBounds

        Column {
            id: tweakRows
            x: G.Norm.pageX(tweaksView.width)   // the centred page (norm 1)
            y: 32
            width: G.Norm.pageWidth(tweaksView.width)
            spacing: 12

            Repeater {
                model: tweakModel

                Column {
                    id: tweakRow
                    required property int index
                    required property string tweakId
                    required property string section
                    required property string name
                    required property string desc
                    required property string status
                    required property string message
                    required property string note
                    readonly property bool available: status !== "unavailable"
                    readonly property bool sectionStart: { win.tweakRev; return win.tweakSectionStart(index); }

                    // Settings that don't fit this computer (no Nvidia card, one graphics card…) aren't shown
                    visible: available
                    width: tweakRows.width
                    spacing: 12

                    Text {
                        visible: tweakRow.sectionStart
                        topPadding: tweakRow.index > 0 ? 20 : 0
                        text: tweakRow.section.toUpperCase()
                        color: "#8B98AD"
                        font.family: "Chakra Petch"
                        font.weight: Font.DemiBold
                        font.pixelSize: G.Type.body
                        font.letterSpacing: 2.5
                    }

                Rectangle {
                    G.Light {}
                    width: parent.width
                    height: Math.max(92, tweakText.height + 36)
                    color: win.tile("#0E1420", false)
                    border.width: win.v2 ? 0 : 1
                    V2Edge { on: tweakRow.status === "on" }
                    antialiasing: true   // a 1-unit border at 90–94 % is < 1 px: without this a side vanishes (22 Nov)
                    border.color: tweakRow.status === "on" ? accent.color : "#1E2A40"

                    Column {
                        id: tweakText
                        anchors {
                            left: parent.left; leftMargin: 22
                            right: tweakSwitch.left; rightMargin: 24
                            verticalCenter: parent.verticalCenter
                        }
                        spacing: 5
                        Text {
                            width: parent.width
                            text: tweakRow.name
                            color: "#E6ECF5"
                            font.family: "IBM Plex Sans"
                            font.weight: Font.DemiBold
                            font.pixelSize: G.Type.body
                        }
                        Text {
                            width: parent.width
                            text: tweakRow.available ? tweakRow.desc : tweakRow.desc + " (Finns inte på den här datorn.)"
                            color: "#8B98AD"
                            font.family: "IBM Plex Sans"
                            font.pixelSize: G.Type.small
                            wrapMode: Text.WordWrap
                            lineHeight: 1.15
                        }
                        Text {
                            visible: tweakRow.note !== ""
                            width: parent.width
                            wrapMode: Text.WordWrap
                            text: tweakRow.note
                            color: "#E6ECF5"
                            font.family: "IBM Plex Sans"
                            font.pixelSize: G.Type.small
                        }
                        Text {
                            visible: tweakRow.message !== ""
                            text: tweakRow.message
                            color: "#E6ECF5"
                            font.family: "IBM Plex Sans"
                            font.pixelSize: G.Type.small
                        }
                    }

                    ToggleSwitch {
                        id: tweakSwitch
                        anchors { right: parent.right; rightMargin: 22; verticalCenter: parent.verticalCenter }
                        on: tweakRow.status === "on"
                        enabledState: tweakRow.available && tweakRow.status !== "busy"
                        onToggled: backend.setTweak(tweakRow.tweakId, !on)
                    }
                }
                }
            }

            Text {
                topPadding: 20
                visible: { win.tweakRev; return !win.sectionShown("Utseende"); } // else drawn above the season switch
                text: "UTSEENDE"
                color: "#8B98AD"
                font.family: "Chakra Petch"
                font.weight: Font.DemiBold
                font.pixelSize: G.Type.body
                font.letterSpacing: 2.5
            }

            // The accent colour: buttons, frames, switches, ticks, scroll bars and highlights in
            // Plasma, KDE programs, these windows, Firefox and the login screen (goblincakes-accent).
            Rectangle {
                G.Light {}
                id: colourRow
                readonly property var list: JSON.parse(backend.accents)
                readonly property var chosen: list.find(a => a.chosen) || ({ "name": "GOBLINCAKES blå" })
                property string hovered: ""
                width: tweakRows.width
                height: colourCol.height + 40
                color: win.tile("#0E1420", false)
                border.width: win.v2 ? 0 : 1
                antialiasing: true   // a 1-unit border at 90–94 % is < 1 px: without this a side vanishes (22 Nov)
                border.color: "#1E2A40"

                Column {
                    id: colourCol
                    anchors { left: parent.left; leftMargin: 22; right: parent.right; rightMargin: 22; top: parent.top; topMargin: 20 }
                    spacing: 14
                    Column {
                        width: parent.width
                        spacing: 5
                        Text {
                            text: "Färg"
                            color: "#E6ECF5"
                            font.family: "IBM Plex Sans"
                            font.weight: Font.DemiBold
                            font.pixelSize: G.Type.body
                        }
                        Text {
                            width: parent.width
                            text: "Knappar, ramar, reglage, kryssrutor, rullningslister och markeringar – i Plasma, KDE-program, GOBLINCAKES-fönstren, Firefox och inloggningen. Ändras direkt; vissa program och Firefox får färgen när de startas om."
                            color: "#8B98AD"
                            font.family: "IBM Plex Sans"
                            font.pixelSize: G.Type.small
                            wrapMode: Text.WordWrap
                            lineHeight: 1.15
                        }
                    }
                    Flow {
                        width: parent.width
                        spacing: 10
                        Repeater {
                            model: colourRow.list
                            Rectangle {
                                id: swatch
                                required property var modelData
                                readonly property bool busy: backend.accentBusy === modelData.id
                                width: 40
                                height: 40
                                color: "transparent"
                                border.width: modelData.chosen ? 2 : (swatchArea.containsMouse ? 1 : 0)
                                antialiasing: true   // a 1-unit border at 90–94 % is < 1 px: without this a side vanishes (22 Nov)
                                border.color: modelData.chosen ? "#E6ECF5" : "#8B98AD"
                                Rectangle {
                                    anchors { fill: parent; margins: 4 }
                                    color: swatch.modelData.color
                                    opacity: swatch.busy ? 0.5 : 1
                                    Canvas {
                                        anchors.fill: parent
                                        visible: swatch.modelData.chosen
                                        property color mark: swatch.modelData.on
                                        onMarkChanged: requestPaint()
                                        onPaint: {
                                            const ctx = getContext("2d");
                                            ctx.reset();
                                            ctx.strokeStyle = mark;
                                            ctx.lineWidth = 2.5;
                                            ctx.beginPath();
                                            ctx.moveTo(width / 2 - 7, height / 2);
                                            ctx.lineTo(width / 2 - 2.5, height / 2 + 4.5);
                                            ctx.lineTo(width / 2 + 6.5, height / 2 - 5);
                                            ctx.stroke();
                                        }
                                    }
                                }
                                MouseArea {
                                    id: swatchArea
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onContainsMouseChanged: colourRow.hovered = containsMouse ? swatch.modelData.name : ""
                                    onClicked: if (!swatch.modelData.chosen) backend.setAccent(swatch.modelData.id)
                                }
                            }
                        }
                    }
                    Text {
                        text: backend.accentBusy ? "Byter färg…"
                            : colourRow.hovered ? colourRow.hovered
                            : "Vald: " + colourRow.chosen.name
                        color: colourRow.hovered || backend.accentBusy ? "#E6ECF5" : "#8B98AD"
                        font.family: "IBM Plex Sans"
                        font.pixelSize: G.Type.small
                    }
                }
            }

            // Stil (Levande utseende, 11 Nov – the user: one choice, Platt as standard): Platt = exactly the flat look;
            // Levande = movement, light and tinted glass together (accent.py look, followed live by every window)
            Rectangle {
                G.Light {}
                id: styleRow
                width: tweakRows.width
                height: styleCol.height + 40
                color: win.tile("#0E1420", false)
                border.width: win.v2 ? 0 : 1
                antialiasing: true   // a 1-unit border at 90–94 % is < 1 px: without this a side vanishes (22 Nov)
                border.color: "#1E2A40"

                Column {
                    id: styleCol
                    anchors { left: parent.left; leftMargin: 22; right: parent.right; rightMargin: 22; top: parent.top; topMargin: 20 }
                    spacing: 14
                    Column {
                        width: parent.width
                        spacing: 5
                        Text {
                            text: "Stil"
                            color: "#E6ECF5"
                            font.family: "IBM Plex Sans"
                            font.weight: Font.DemiBold
                            font.pixelSize: G.Type.body
                        }
                        Text {
                            width: parent.width
                            text: "Samma färger, typsnitt och raka hörn i båda – Levande lägger till rörelse och ljus. Gäller GOBLINCAKES egna fönster och skrivbordet, och ändras direkt."
                            color: "#8B98AD"
                            font.family: "IBM Plex Sans"
                            font.pixelSize: G.Type.small
                            wrapMode: Text.WordWrap
                            lineHeight: 1.15
                        }
                    }
                    Flow {
                        width: parent.width
                        spacing: 16
                        Repeater {
                            model: [
                                {id: "platt", name: "Platt", desc: "Som det alltid har sett ut: platt och stilla. GOBLINCAKES standard."},
                                {id: "levande", name: "Levande", desc: "Knappar och ramar som tonar och lyser svagt, siffror som glider och tonat glas på skrivbordet. Rörelserna stannar medan ett spel kör."}
                            ]
                            Rectangle {
                                G.Light { hovered: !win.v2 && styleArea.containsMouse }
                                V2Edge { on: styleCard.chosen || styleArea.containsMouse }
                                id: styleCard
                                required property var modelData
                                readonly property bool chosen: backend.look === modelData.id
                                width: Math.min(420, (styleCol.width - 16) / 2)
                                height: 104
                                color: win.v2 ? (chosen ? accent.dim : win.tile("", styleArea.containsMouse))
                                     : styleArea.containsMouse && !chosen ? "#111A2A" : "#0E1420"
                                border.width: win.v2 ? 0 : 1
                                antialiasing: true   // a 1-unit border at 90–94 % is < 1 px: without this a side vanishes (22 Nov)
                                border.color: chosen ? accent.color : styleArea.containsMouse ? "#2A3852" : "#1E2A40"

                                Column {
                                    anchors {
                                        left: parent.left; leftMargin: 18
                                        right: styleCheck.left; rightMargin: 14
                                        verticalCenter: parent.verticalCenter
                                    }
                                    spacing: 5
                                    Text {
                                        text: styleCard.modelData.name
                                        color: "#E6ECF5"
                                        font.family: "IBM Plex Sans"
                                        font.weight: Font.DemiBold
                                        font.pixelSize: G.Type.body
                                    }
                                    Text {
                                        width: parent.width
                                        text: styleCard.modelData.desc
                                        color: "#8B98AD"
                                        font.family: "IBM Plex Sans"
                                        font.pixelSize: G.Type.small
                                        wrapMode: Text.WordWrap
                                        maximumLineCount: 3
                                        elide: Text.ElideRight
                                    }
                                }
                                CheckSquare {
                                    id: styleCheck
                                    anchors { right: parent.right; rightMargin: 18; verticalCenter: parent.verticalCenter }
                                    checked: styleCard.chosen
                                }
                                MouseArea {
                                    id: styleArea
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: styleCard.chosen ? Qt.ArrowCursor : Qt.PointingHandCursor
                                    onClicked: if (!styleCard.chosen) backend.setLook(styleCard.modelData.id)
                                }
                            }
                        }
                    }
                    // What Levande also does (step 7): the Plasma theme
                    Text {
                        visible: backend.look === "levande"
                        width: parent.width
                        text: "Levande byter också Plasma-temat till GOBLINCAKES Levande: toppfältet blir tonat glas och dockan får ljus och glöd. Inget rör sig medan ett spel kör."
                        color: accent.text
                        font.family: "IBM Plex Sans"
                        font.pixelSize: G.Type.small
                        wrapMode: Text.WordWrap
                    }
                    // Glasets toning (6 Dec, the user: steglöst, 15–85 %, one for all the v2 programs): how covered the
                    // dark tone over v2's glass is – the open windows follow while it is dragged (accent.py look.glass)
                    Column {
                        visible: backend.look === "levande"
                        width: parent.width
                        spacing: 8
                        Text {
                            text: "Glasets toning"
                            color: "#E6ECF5"
                            font.family: "IBM Plex Sans"
                            font.weight: Font.DemiBold
                            font.pixelSize: G.Type.body
                        }
                        Text {
                            width: parent.width
                            text: "Hur mycket av det som ligger bakom som syns genom glaset i v2-programmen (Dashboard, Goblin AI, GoblinShare, GoblinAmp, GoblinRecorder och Config). Öppna fönster ändras medan du drar. 62 % är som förut."
                            color: "#8B98AD"
                            font.family: "IBM Plex Sans"
                            font.pixelSize: G.Type.small
                            wrapMode: Text.WordWrap
                            lineHeight: 1.15
                        }
                        Item {
                            width: parent.width
                            height: 28
                            Text {
                                id: glassLess
                                anchors.verticalCenter: parent.verticalCenter
                                text: "Mer glas"
                                color: "#8B98AD"
                                font.family: "IBM Plex Sans"
                                font.pixelSize: G.Type.small
                            }
                            G.FlatSlider {
                                id: glassSlider
                                // 15–85 % on the whole track; shown at once while dragged, the file's value else
                                property int chosen: backend.glass
                                anchors { left: glassLess.right; leftMargin: 16; right: glassMore.left; rightMargin: 16; verticalCenter: parent.verticalCenter }
                                value: (chosen - 15) / 70 * 100
                                onMoved: percent => { chosen = Math.round(15 + percent * 70 / 100); backend.setGlass(chosen); }
                            }
                            Text {
                                id: glassMore
                                anchors { right: glassPct.left; rightMargin: 16; verticalCenter: parent.verticalCenter }
                                text: "Mer täckt"
                                color: "#8B98AD"
                                font.family: "IBM Plex Sans"
                                font.pixelSize: G.Type.small
                            }
                            Text {
                                id: glassPct
                                anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                                width: 44
                                horizontalAlignment: Text.AlignRight
                                text: glassSlider.chosen + " %"
                                color: "#8B98AD"
                                font.family: "IBM Plex Mono"
                                font.pixelSize: G.Type.small
                            }
                        }
                    }
                }
            }

            // Skrivbordets upplägg (dashboard step 4, 10 Nov): the top bar + dock (standard) or the dashboard with the
            // desktop row – goblincakes-desktop-layout; both ways, the dock's apps and settings are kept
            Rectangle {
                G.Light {}
                id: layoutRow
                width: tweakRows.width
                height: layoutCol.height + 40
                color: win.tile("#0E1420", false)
                border.width: win.v2 ? 0 : 1
                antialiasing: true   // a 1-unit border at 90–94 % is < 1 px: without this a side vanishes (22 Nov)
                border.color: "#1E2A40"

                Column {
                    id: layoutCol
                    anchors { left: parent.left; leftMargin: 22; right: parent.right; rightMargin: 22; top: parent.top; topMargin: 20 }
                    spacing: 14
                    Column {
                        width: parent.width
                        spacing: 5
                        Text {
                            text: "Skrivbordets upplägg"
                            color: "#E6ECF5"
                            font.family: "IBM Plex Sans"
                            font.weight: Font.DemiBold
                            font.pixelSize: G.Type.body
                        }
                        Text {
                            width: parent.width
                            text: "Toppfältet och dockan som vanligt – eller dashboarden: inget toppfält och ingen docka, Meta tar fram dashboarden och uppe i mitten av skrivbordet ligger en rad med klockan, nätverk, ljud, Discord och det som spelas (den gömmer sig bakom fönster och kommer fram när musen går mot överkanten). Du kan byta tillbaka när du vill – dockans program och inställningar sparas."
                            color: "#8B98AD"
                            font.family: "IBM Plex Sans"
                            font.pixelSize: G.Type.small
                            wrapMode: Text.WordWrap
                            lineHeight: 1.15
                        }
                    }
                    Flow {
                        width: parent.width
                        spacing: 16
                        Repeater {
                            model: [
                                {id: "classic", name: "Toppfält och docka", desc: "Toppfältet med öppna program och systemfältet, dockan längst ner, Meta öppnar AppGrid. GOBLINCAKES standard."},
                                {id: "dashboard", name: "Dashboard", desc: "Inget toppfält och ingen docka. Meta tar fram dashboarden; på skrivbordet bara raden uppe i mitten."}
                            ]
                            Rectangle {
                                G.Light { hovered: !win.v2 && layoutArea.containsMouse }
                                V2Edge { on: layoutCard.chosen || layoutArea.containsMouse }
                                id: layoutCard
                                required property var modelData
                                readonly property bool chosen: backend.desktopLayout === modelData.id
                                width: Math.min(420, (layoutCol.width - 16) / 2)
                                height: 104
                                color: win.v2 ? (chosen ? accent.dim : win.tile("", layoutArea.containsMouse))
                                     : layoutArea.containsMouse && !chosen ? "#111A2A" : "#0E1420"
                                border.width: win.v2 ? 0 : 1
                                antialiasing: true   // a 1-unit border at 90–94 % is < 1 px: without this a side vanishes (22 Nov)
                                border.color: chosen ? accent.color : layoutArea.containsMouse ? "#2A3852" : "#1E2A40"
                                opacity: backend.desktopLayoutBusy && !chosen ? 0.5 : 1

                                Column {
                                    anchors {
                                        left: parent.left; leftMargin: 18
                                        right: layoutCheck.left; rightMargin: 14
                                        verticalCenter: parent.verticalCenter
                                    }
                                    spacing: 5
                                    Text {
                                        text: layoutCard.modelData.name
                                        color: "#E6ECF5"
                                        font.family: "IBM Plex Sans"
                                        font.weight: Font.DemiBold
                                        font.pixelSize: G.Type.body
                                    }
                                    Text {
                                        width: parent.width
                                        text: layoutCard.modelData.desc
                                        color: "#8B98AD"
                                        font.family: "IBM Plex Sans"
                                        font.pixelSize: G.Type.small
                                        wrapMode: Text.WordWrap
                                        maximumLineCount: 3
                                        elide: Text.ElideRight
                                    }
                                }
                                CheckSquare {
                                    id: layoutCheck
                                    anchors { right: parent.right; rightMargin: 18; verticalCenter: parent.verticalCenter }
                                    checked: layoutCard.chosen
                                }
                                MouseArea {
                                    id: layoutArea
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: layoutCard.chosen || backend.desktopLayoutBusy ? Qt.ArrowCursor : Qt.PointingHandCursor
                                    onClicked: backend.setDesktopLayout(layoutCard.modelData.id)
                                }
                            }
                        }
                    }
                    // The dashboard layout's clock row: always hidden (standard) or out on an empty desktop
                    Row {
                        visible: backend.desktopLayout === "dashboard"
                        width: parent.width
                        spacing: 14
                        ToggleSwitch {
                            id: rowSwitch
                            anchors.verticalCenter: parent.verticalCenter
                            on: backend.rowHiding === "empty"
                            onToggled: backend.setRowHiding(on ? "hidden" : "empty")
                        }
                        Column {
                            anchors.verticalCenter: parent.verticalCenter
                            width: parent.width - rowSwitch.width - 14
                            spacing: 3
                            Text {
                                text: "Visa klockraden när skrivbordet är tomt"
                                color: "#E6ECF5"
                                font.family: "IBM Plex Sans"
                                font.pixelSize: G.Type.small
                            }
                            Text {
                                width: parent.width
                                text: "Av: raden är alltid gömd och kommer fram när musen går mot överkanten i mitten. På: den syns tills ett program ligger där – bakom program kommer den fram vid överkanten som vanligt."
                                color: "#8B98AD"
                                font.family: "IBM Plex Sans"
                                font.pixelSize: G.Type.small
                                wrapMode: Text.WordWrap
                            }
                        }
                    }
                    Text {
                        visible: backend.desktopLayoutStatus !== ""
                        width: parent.width
                        text: backend.desktopLayoutStatus
                        color: backend.desktopLayoutBusy ? accent.text : "#8B98AD"
                        font.family: "IBM Plex Sans"
                        font.pixelSize: G.Type.small
                        wrapMode: Text.WordWrap
                    }
                }
            }

            // The dock (org.goblincakes.dock): size, the wave – the same as right click →
            // Konfigurera on the dock, through goblincakes-dock get/set (the panel's height follows the size)
            Rectangle {
                G.Light {}
                id: dockRow
                readonly property var d: backend.dock ? JSON.parse(backend.dock) : null
                visible: d !== null
                width: tweakRows.width
                height: dockCol.height + 40
                color: win.tile("#0E1420", false)
                border.width: win.v2 ? 0 : 1
                antialiasing: true   // a 1-unit border at 90–94 % is < 1 px: without this a side vanishes (22 Nov)
                border.color: "#1E2A40"

                // A value with − and +: shown with a comma, sent as a number
                component Stepper: Row {
                    id: st
                    property string label
                    property real value
                    property real step: 0.1
                    property real from
                    property real to
                    property string unit: ""
                    property string key
                    property bool enabledState: true
                    spacing: 10
                    opacity: enabledState ? 1 : 0.35
                    Text {
                        width: 130
                        anchors.verticalCenter: parent.verticalCenter
                        text: st.label
                        color: "#E6ECF5"
                        font.family: "IBM Plex Sans"
                        font.pixelSize: G.Type.body
                    }
                    SmallButton {
                        text: "−"
                        enabledState: st.enabledState && st.value > st.from + 0.001
                        onClicked: backend.setDock(st.key, String(Math.max(st.from, st.value - st.step)))
                    }
                    Text {
                        width: 100
                        anchors.verticalCenter: parent.verticalCenter
                        horizontalAlignment: Text.AlignHCenter
                        text: st.value.toFixed(1).replace(".", ",") + st.unit
                        color: "#E6ECF5"
                        font.family: "IBM Plex Mono"
                        font.pixelSize: G.Type.body
                    }
                    SmallButton {
                        text: "+"
                        enabledState: st.enabledState && st.value < st.to - 0.001
                        onClicked: backend.setDock(st.key, String(Math.min(st.to, st.value + st.step)))
                    }
                }

                Column {
                    id: dockCol
                    anchors { left: parent.left; leftMargin: 22; right: parent.right; rightMargin: 22; top: parent.top; topMargin: 20 }
                    spacing: 14
                    Column {
                        width: parent.width
                        spacing: 5
                        Text {
                            text: "Dockan"
                            color: "#E6ECF5"
                            font.family: "IBM Plex Sans"
                            font.weight: Font.DemiBold
                            font.pixelSize: G.Type.body
                        }
                        Text {
                            width: parent.width
                            text: "Hur stor dockan är och hur ikonerna växer under musen. Storlek 1,0 = 48 pixlar hög."
                            color: "#8B98AD"
                            font.family: "IBM Plex Sans"
                            font.pixelSize: G.Type.small
                            wrapMode: Text.WordWrap
                            lineHeight: 1.15
                        }
                    }
                    Stepper {
                        label: "Storlek"
                        key: "scale"
                        value: dockRow.d ? dockRow.d.scale : 1
                        from: 0.5; to: 2.0
                    }
                    Row {
                        spacing: 10
                        Text {
                            width: 130
                            anchors.verticalCenter: parent.verticalCenter
                            text: "Våg"
                            color: "#E6ECF5"
                            font.family: "IBM Plex Sans"
                            font.pixelSize: G.Type.body
                        }
                        ToggleSwitch {
                            on: dockRow.d ? dockRow.d.zoom : true
                            onToggled: backend.setDock("zoom", on ? "false" : "true")
                        }
                    }
                    Stepper {
                        label: "Förstoring"
                        key: "zoomFactor"
                        value: dockRow.d ? dockRow.d.zoomFactor : 1.4
                        from: 1.0; to: 1.5
                        unit: "×"
                        enabledState: dockRow.d ? dockRow.d.zoom : true
                    }
                    Stepper {
                        label: "Vågens bredd"
                        key: "zoomRange"
                        value: dockRow.d ? dockRow.d.zoomRange : 2.5
                        from: 1.5; to: 4.0; step: 0.5
                        unit: " ikoner"
                        enabledState: dockRow.d ? dockRow.d.zoom : true
                    }
                }
            }

            // Firefox i terminalstil (goblincakes-firefox-terminal, 25 Nov): a thin tab row, the address bar and
            // the bookmarks fold down on hover / Ctrl+L / Ctrl+T, IBM Plex Mono – Firefox reads it at start
            Rectangle {
                G.Light {}
                id: firefoxRow
                width: tweakRows.width
                height: firefoxCol.height + 40
                color: win.tile("#0E1420", false)
                border.width: win.v2 ? 0 : 1
                antialiasing: true   // a 1-unit border at 90–94 % is < 1 px: without this a side vanishes (22 Nov)
                border.color: "#1E2A40"

                Column {
                    id: firefoxCol
                    anchors { left: parent.left; leftMargin: 22; right: parent.right; rightMargin: 22; top: parent.top; topMargin: 20 }
                    spacing: 14
                    Text {
                        text: "Firefox"
                        color: "#E6ECF5"
                        font.family: "IBM Plex Sans"
                        font.weight: Font.DemiBold
                        font.pixelSize: G.Type.body
                    }
                    Row {
                        width: parent.width
                        spacing: 14
                        ToggleSwitch {
                            id: firefoxSwitch
                            anchors.verticalCenter: parent.verticalCenter
                            on: backend.firefoxTerminal
                            onToggled: backend.setFirefoxTerminal(!on)
                        }
                        Column {
                            anchors.verticalCenter: parent.verticalCenter
                            width: parent.width - firefoxSwitch.width - 14
                            spacing: 3
                            Text {
                                text: "Terminalstil"
                                color: "#E6ECF5"
                                font.family: "IBM Plex Sans"
                                font.pixelSize: G.Type.small
                            }
                            Text {
                                width: parent.width
                                text: "Bara en tunn flikrad syns – adressraden och bokmärkena fälls ner när musen är på flikraden, eller med Ctrl+L och Ctrl+T. Terminaltypsnitt, prompt i adressraden och en ny flik i terminalstil. Musen fungerar som vanligt. Gäller när Firefox startas om."
                                color: "#8B98AD"
                                font.family: "IBM Plex Sans"
                                font.pixelSize: G.Type.small
                                wrapMode: Text.WordWrap
                            }
                        }
                    }
                    Text {
                        visible: backend.firefoxTerminalStatus !== ""
                        width: parent.width
                        text: backend.firefoxTerminalStatus
                        color: "#8B98AD"
                        font.family: "IBM Plex Sans"
                        font.pixelSize: G.Type.small
                        wrapMode: Text.WordWrap
                    }
                }
            }

            // The whole GOBLINCAKES look back (goblincakes-firstlogin --reset = `goblin dock reset`).
            // Other themes are fine – this is only the way back. Asks once before doing anything.
            Rectangle {
                G.Light {}
                id: lookRow
                property string state_: "idle"  // idle | confirm | done
                width: tweakRows.width
                height: Math.max(92, lookText.height + 36)
                color: win.tile("#0E1420", false)
                border.width: win.v2 ? 0 : 1
                V2Edge { on: lookRow.state_ === "confirm"; color: accent.error }
                antialiasing: true   // a 1-unit border at 90–94 % is < 1 px: without this a side vanishes (22 Nov)
                border.color: state_ === "confirm" ? accent.error : "#1E2A40"

                Column {
                    id: lookText
                    anchors {
                        left: parent.left; leftMargin: 22
                        right: lookButtons.left; rightMargin: 24
                        verticalCenter: parent.verticalCenter
                    }
                    spacing: 5
                    Text {
                        width: parent.width
                        text: "Återställ GOBLINCAKES-utseendet"
                        color: "#E6ECF5"
                        font.family: "IBM Plex Sans"
                        font.weight: Font.DemiBold
                        font.pixelSize: G.Type.body
                    }
                    Text {
                        width: parent.width
                        text: lookRow.state_ === "confirm"
                            ? "Tema, färger, typsnitt, terminalen, toppfältet och dockan blir som från början. Egna paneler och fästa program i dockan försvinner. Din terminalinställning sparas som config.ghostty.bak."
                            : lookRow.state_ === "done"
                            ? "Klart. Logga ut och in igen så att alla program får det."
                            : "Har du bytt tema i Systeminställningar och vill tillbaka? Det här ställer tillbaka allt till GOBLINCAKES."
                        color: lookRow.state_ === "done" ? "#E6ECF5" : "#8B98AD"
                        font.family: "IBM Plex Sans"
                        font.pixelSize: G.Type.small
                        wrapMode: Text.WordWrap
                        lineHeight: 1.15
                    }
                }

                Row {
                    id: lookButtons
                    anchors { right: parent.right; rightMargin: 22; verticalCenter: parent.verticalCenter }
                    spacing: 8
                    FlatButton {
                        visible: lookRow.state_ === "idle"
                        text: "Återställ…"
                        onClicked: lookRow.state_ = "confirm"
                    }
                    FlatButton {
                        visible: lookRow.state_ === "confirm"
                        text: "Avbryt"
                        onClicked: lookRow.state_ = "idle"
                    }
                    FlatButton {
                        visible: lookRow.state_ === "confirm"
                        primary: true
                        text: "Återställ"
                        onClicked: { backend.resetLook(); lookRow.state_ = "done"; }
                    }
                }
            }
        }
    }

    // ── Fönster: window layouts (goblincakes-tile, Meta+Ctrl+1–9) ─────────
    // KDE's own tiles per screen, drawn here: split, drag the borders, templates, and which
    // program opens in which tile. Several named layouts (Raid, Jobb …), each on Meta+Ctrl+N.
    // The tree: {dir: "h"|"v", children: [{size, …}]} or a tile {apps: [desktop ids]}.

    // A small flat button (templates, tile tools)
    // v2: no frame – white 6 %, 14 % under the mouse, chosen accent.dim with a line under (as V2Button)
    component SmallButton: Rectangle {
        G.Light { hovered: !win.v2 && sbArea.containsMouse }
        id: sb
        property string text
        property bool on: false
        property bool enabledState: true
        signal clicked()
        width: sbLabel.implicitWidth + 24
        height: 30
        opacity: enabledState ? 1 : 0.35
        color: on ? accent.dim : win.v2 ? Qt.rgba(0.9, 0.93, 0.96, sbArea.containsMouse && enabledState ? 0.14 : 0.06)
             : sbArea.containsMouse && enabledState ? "#12203A" : "transparent"
        border.width: win.v2 ? 0 : 1
        antialiasing: true   // a 1-unit border at 90–94 % is < 1 px: without this a side vanishes (22 Nov)
        border.color: on ? accent.color : "#2A3852"
        Rectangle { visible: win.v2 && sb.on; anchors.bottom: parent.bottom; width: parent.width; height: 2; color: accent.color }
        Text {
            id: sbLabel
            anchors.centerIn: parent
            text: sb.text
            color: "#E6ECF5"
            font.family: "IBM Plex Sans"
            font.pixelSize: G.Type.small
        }
        MouseArea {
            id: sbArea
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: sb.enabledState ? Qt.PointingHandCursor : Qt.ArrowCursor
            onClicked: if (sb.enabledState) sb.clicked()
        }
    }

    // ── Dashboard: the views of GOBLINCAKES Dashboard, what each frame shows, the programs at the bottom ──
    // Read and saved by the dashboard's own dash.py (~/.config/goblincakes/dashboard.json); the dashboard
    // uses it the next time it is shown. Mockup: the Config board of the dashboard mockup (9 Nov).

    // ── Barnläge (13 Nov): config/KidsView.qml
    KidsView {
        id: kidsView
        v2: win.v2
        visible: win.tab === "kids"
        anchors { left: parent.left; leftMargin: win.v2 ? win.v2SideW : 0; right: parent.right; top: header.bottom; bottom: footer.top }
    }

    Flickable {
        id: dashView
        visible: win.tab === "dashboard"
        anchors { left: parent.left; leftMargin: win.v2 ? win.v2SideW : 0; right: parent.right; top: header.bottom; bottom: footer.top }
        contentHeight: dashCol.height + 64
        clip: true
        boundsBehavior: Flickable.StopAtBounds

        property var info: null
        property int sel: 0                  // the view being changed
        property string slot: "left"         // the frame being changed: side …
        property int slotIndex: 0            // … and place
        property bool adding: false          // + Lägg till app: the list of every program is open
        property string appFilter: ""
        property string status: ""
        readonly property var view: viewAt(info, sel)
        // Read straight from info: in onSelChanged the binding of `view` may not have followed yet
        function viewAt(i, n) {
            return i && i.views.length ? i.views[Math.min(n, i.views.length - 1)] : null;
        }
        function showName() {
            const v = viewAt(info, sel);
            nameField.text = v ? v.name : "";
        }
        readonly property var framesById: {
            const m = {};
            for (const f of (info ? info.frames : []))
                m[f.id] = f;
            return m;
        }
        readonly property var appsById: {
            const m = {};
            for (const a of (info ? info.apps : []))
                m[a.id] = a;
            return m;
        }
        // The programs at the bottom = the dock's pinned apps (shared both ways, 10 Nov). Sent to dash.py only when
        // changed here – and never when Plasma didn't answer (an empty list would then empty the dock)
        readonly property var bottomIds: info ? info.chosen : []
        property string loadedApps: "[]"
        readonly property var addable: {
            if (!info || !adding)
                return [];
            const words = appFilter.toLowerCase().split(/\s+/).filter(w => w);
            return info.apps.filter(a => bottomIds.indexOf(a.id) < 0
                                     && words.every(w => (a.name + " " + a.id).toLowerCase().indexOf(w) >= 0)).slice(0, 48);
        }

        // v2 "Panelen" (5 Dec): the views, their frames and where it opens are Klassisk's – hidden while v2 is chosen
        readonly property bool v2: !!info && info.look === "v2"
        onVisibleChanged: if (visible && !info) backend.loadDashboard()
        Component.onCompleted: if (visible) backend.loadDashboard()   // Config started on this tab (Anpassa)
        onSelChanged: { slot = "left"; slotIndex = 0; showName(); }

        Connections {
            target: backend
            function onDashboardLoaded(json) {
                try {
                    dashView.info = JSON.parse(json);
                    dashView.loadedApps = JSON.stringify(dashView.info.chosen || []);
                    dashView.sel = dashView.info.view || 0;
                    dashView.showName();
                    dashView.status = "";
                } catch (e) {
                    dashView.status = "Kunde inte läsa dashboardens inställningar.";
                }
            }
            function onDashboardSaved(ok) {
                dashView.status = ok ? "Sparat – gäller nästa gång dashboarden öppnas." : "Kunde inte spara.";
            }
        }
        Timer {
            id: dashSave
            interval: 500
            onTriggered: {
                const data = { "views": dashView.info.views, "start": dashView.info.start, "look": dashView.info.look };
                const apps = JSON.stringify(dashView.info.chosen);
                if (apps !== dashView.loadedApps && dashView.info.dockOk) {
                    data.apps = dashView.info.chosen;
                    dashView.loadedApps = apps;
                }
                backend.saveDashboard(JSON.stringify(data));
            }
        }

        // Every change: a copy of info, changed by fn, saved half a second later
        function change(fn) {
            const copy = JSON.parse(JSON.stringify(info));
            fn(copy);
            info = copy;
            dashSave.restart();
        }
        function framesOn(side) {
            const most = info ? info.sides[side] : 0;
            const out = [];
            for (let i = 0; i < most; i++)
                out.push(view && view[side][i] ? view[side][i] : "none");
            return out;
        }
        // A frame is in a view only once: choosing it moves it here
        function pick(id) {
            const side = slot, at = slotIndex;
            change(c => {
                const v = c.views[Math.min(sel, c.views.length - 1)];
                const slots = { "left": [], "right": [] };
                for (const s of ["left", "right"])
                    for (let i = 0; i < c.sides[s]; i++)
                        slots[s].push(v[s][i] || "none");
                if (id !== "none")
                    for (const s of ["left", "right"])
                        slots[s] = slots[s].map(f => f === id ? "none" : f);
                slots[side][at] = id;
                v.left = slots.left.filter(f => f !== "none");
                v.right = slots.right.filter(f => f !== "none");
            });
        }
        function usedAt(id) {
            for (const s of ["left", "right"]) {
                const i = view ? view[s].indexOf(id) : -1;
                if (i >= 0 && !(s === slot && i === slotIndex))
                    return (s === "left" ? "vänster" : "höger") + " ram " + (i + 1);
            }
            return "";
        }
        function editApps(fn) {
            change(c => fn(c.chosen));    // the dock's pinned apps – saved into the dock too
        }

        Column {
            id: dashCol
            x: G.Norm.pageX(dashView.width)   // the centred page (norm 1)
            y: 32
            width: G.Norm.pageWidth(dashView.width)
            spacing: 22

            Text {
                visible: !dashView.info
                text: dashView.status || "Läser…"
                color: "#8B98AD"
                font.family: "IBM Plex Sans"
                font.pixelSize: G.Type.tab
            }

            // ── UTSEENDE (Dashboard v2, 5 Dec): Klassisk (standard) or v2 "Panelen" – a change ends the hidden dashboard ──
            Column {
                visible: !!dashView.info && !!dashView.info.looks
                width: parent.width
                spacing: 10
                Text {
                    text: "DASHBOARDENS UTSEENDE"
                    color: "#8B98AD"
                    font.family: "Chakra Petch"
                    font.pixelSize: G.Type.label
                    font.letterSpacing: 2
                }
                Flow {
                    width: parent.width
                    spacing: 8
                    Repeater {
                        model: dashView.info && dashView.info.looks ? dashView.info.looks : []
                        Rectangle {
                            G.Light { hovered: !win.v2 && lookArea.containsMouse }
                            V2Edge { on: parent.on || lookArea.containsMouse }
                            required property var modelData
                            readonly property bool on: dashView.info.look === modelData.id
                            width: Math.max(lookName.implicitWidth, lookNote.implicitWidth) + 36
                            height: 60
                            color: win.v2 ? (on ? accent.dim : win.tile("", lookArea.containsMouse))
                                 : on ? "#12203A" : lookArea.containsMouse ? "#0E1420" : "transparent"
                            border.width: win.v2 ? 0 : on ? 2 : 1
                            antialiasing: true   // a 1-unit border at 90–94 % is < 1 px: without this a side vanishes (22 Nov)
                            border.color: on ? accent.color : "#1E2A40"
                            Column {
                                anchors { left: parent.left; leftMargin: 18; verticalCenter: parent.verticalCenter }
                                spacing: 3
                                Text {
                                    id: lookName
                                    text: modelData.name
                                    color: "#E6ECF5"
                                    font.family: "IBM Plex Sans"
                                    font.weight: Font.DemiBold
                                    font.pixelSize: G.Type.body
                                }
                                Text {
                                    id: lookNote
                                    text: modelData.note
                                    color: "#8B98AD"
                                    font.family: "IBM Plex Sans"
                                    font.pixelSize: G.Type.small
                                }
                            }
                            MouseArea {
                                id: lookArea
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: dashView.change(c => c.look = parent.modelData.id)
                            }
                        }
                    }
                }
            }

            // ── NÄR DASHBOARDEN ÖPPNAS (13 Nov, the user): the AI map (standard), the programs or where you were ──
            Column {
                visible: !!dashView.info && !!dashView.info.starts && !dashView.v2
                width: parent.width
                spacing: 10
                Text {
                    text: "NÄR DASHBOARDEN ÖPPNAS (META) VISAS I MITTEN"
                    color: "#8B98AD"
                    font.family: "Chakra Petch"
                    font.pixelSize: G.Type.label
                    font.letterSpacing: 2
                }
                Flow {
                    width: parent.width
                    spacing: 8
                    Repeater {
                        model: dashView.info && dashView.info.starts ? dashView.info.starts : []
                        Rectangle {
                            G.Light { hovered: !win.v2 && startArea.containsMouse }
                            V2Edge { on: parent.on || startArea.containsMouse }
                            required property var modelData
                            readonly property bool on: dashView.info.start === modelData.id
                            width: Math.max(startName.implicitWidth, startNote.implicitWidth) + 36
                            height: 60
                            color: win.v2 ? (on ? accent.dim : win.tile("", startArea.containsMouse))
                                 : on ? "#12203A" : startArea.containsMouse ? "#0E1420" : "transparent"
                            border.width: win.v2 ? 0 : on ? 2 : 1
                            antialiasing: true   // a 1-unit border at 90–94 % is < 1 px: without this a side vanishes (22 Nov)
                            border.color: on ? accent.color : "#1E2A40"
                            Column {
                                anchors { left: parent.left; leftMargin: 18; verticalCenter: parent.verticalCenter }
                                spacing: 3
                                Text {
                                    id: startName
                                    text: modelData.name
                                    color: "#E6ECF5"
                                    font.family: "IBM Plex Sans"
                                    font.weight: Font.DemiBold
                                    font.pixelSize: G.Type.body
                                }
                                Text {
                                    id: startNote
                                    text: modelData.note
                                    color: "#8B98AD"
                                    font.family: "IBM Plex Sans"
                                    font.pixelSize: G.Type.small
                                }
                            }
                            MouseArea {
                                id: startArea
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: dashView.change(c => c.start = parent.modelData.id)
                            }
                        }
                    }
                }
            }

            // ── VYER ──
            Column {
                visible: !!dashView.info && !dashView.v2
                width: parent.width
                spacing: 10
                Text {
                    text: "VYER – BLÄDDRA MELLAN DEM I DASHBOARDEN MED HJULET ELLER CTRL+← →"
                    color: "#8B98AD"
                    font.family: "Chakra Petch"
                    font.pixelSize: G.Type.label
                    font.letterSpacing: 2
                }
                Flow {
                    width: parent.width
                    spacing: 8
                    Repeater {
                        model: dashView.info ? dashView.info.views : []
                        Rectangle {
                            G.Light { hovered: !win.v2 && viewArea.containsMouse }
                            V2Edge { on: parent.on || viewArea.containsMouse }
                            required property var modelData
                            required property int index
                            readonly property bool on: index === dashView.sel
                            width: viewLabel.implicitWidth + 36
                            height: 44
                            color: win.v2 ? (on ? accent.dim : win.tile("", viewArea.containsMouse))
                                 : on ? "#12203A" : viewArea.containsMouse ? "#0E1420" : "transparent"
                            border.width: win.v2 ? 0 : on ? 2 : 1
                            antialiasing: true   // a 1-unit border at 90–94 % is < 1 px: without this a side vanishes (22 Nov)
                            border.color: on ? accent.color : "#1E2A40"
                            Text {
                                id: viewLabel
                                anchors.centerIn: parent
                                text: modelData.name
                                color: "#E6ECF5"
                                font.family: "Chakra Petch"
                                font.weight: Font.DemiBold
                                font.pixelSize: G.Type.body
                                font.letterSpacing: 2
                            }
                            MouseArea {
                                id: viewArea
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: dashView.sel = index
                            }
                        }
                    }
                    Rectangle {
                        G.Light { hovered: !win.v2 && newViewArea.containsMouse }
                        V2Edge { on: newViewArea.containsMouse }
                        visible: !!dashView.info && dashView.info.views.length < dashView.info.maxViews
                        width: newViewLabel.implicitWidth + 32
                        height: 44
                        color: win.v2 ? win.tile("", newViewArea.containsMouse) : newViewArea.containsMouse ? "#0E1420" : "transparent"
                        border.width: win.v2 ? 0 : 1
                        antialiasing: true   // a 1-unit border at 90–94 % is < 1 px: without this a side vanishes (22 Nov)
                        border.color: "#1E2A40"
                        Text {
                            id: newViewLabel
                            anchors.centerIn: parent
                            text: "+ Ny vy"
                            color: "#8B98AD"
                            font.family: "IBM Plex Sans"
                            font.pixelSize: G.Type.small
                        }
                        MouseArea {
                            id: newViewArea
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                dashView.change(c => c.views.push({ "name": "VY " + (c.views.length + 1), "left": ["projects", "system"],
                                                                    "right": [], "mid": "apps" }));
                                dashView.sel = dashView.info.views.length - 1;
                                dashView.showName();
                                nameField.forceActiveFocus();
                            }
                        }
                    }
                }
                Row {
                    spacing: 10
                    FlatField {
                        id: nameField
                        width: 260
                        hint: "Vyns namn"
                        onTextChanged: {
                            const name = text.trim().toUpperCase().slice(0, 16);
                            const v = dashView.viewAt(dashView.info, dashView.sel);
                            if (v && name && name !== v.name)
                                dashView.change(c => c.views[Math.min(dashView.sel, c.views.length - 1)].name = name);
                        }
                    }
                    SmallButton {
                        anchors.verticalCenter: parent.verticalCenter
                        text: "◀ Flytta"
                        enabledState: dashView.sel > 0
                        onClicked: {
                            const i = dashView.sel;
                            dashView.change(c => c.views.splice(i - 1, 0, c.views.splice(i, 1)[0]));
                            dashView.sel = i - 1;
                        }
                    }
                    SmallButton {
                        anchors.verticalCenter: parent.verticalCenter
                        text: "Flytta ▶"
                        enabledState: !!dashView.info && dashView.sel < dashView.info.views.length - 1
                        onClicked: {
                            const i = dashView.sel;
                            dashView.change(c => c.views.splice(i + 1, 0, c.views.splice(i, 1)[0]));
                            dashView.sel = i + 1;
                        }
                    }
                    SmallButton {
                        anchors.verticalCenter: parent.verticalCenter
                        text: "Ta bort vyn"
                        enabledState: !!dashView.info && dashView.info.views.length > 1
                        onClicked: {
                            const i = dashView.sel;
                            dashView.change(c => { c.views.splice(i, 1); c.view = Math.min(c.view, c.views.length - 1); });
                            dashView.sel = Math.max(0, i - 1);
                            dashView.showName();
                        }
                    }
                }
            }

            // ── RAMARNA: the view's places to the left and right, and what the chosen one shows ──
            Item {
                visible: !!dashView.view && !dashView.v2
                width: parent.width
                height: Math.max(slotsCol.height, optionsPanel.height)

                Column {
                    id: slotsCol
                    width: parent.width - optionsPanel.width - 24
                    spacing: 14
                    Repeater {
                        model: [{ "side": "left", "title": "VÄNSTER · 1–3 RAMAR" }, { "side": "right", "title": "HÖGER · 1–2 RAMAR" }]
                        Column {
                            id: sideCol
                            required property var modelData
                            width: slotsCol.width
                            spacing: 8
                            Text {
                                text: sideCol.modelData.title
                                color: "#8B98AD"
                                font.family: "Chakra Petch"
                                font.pixelSize: G.Type.label
                                font.letterSpacing: 2
                            }
                            Repeater {
                                model: dashView.framesOn(sideCol.modelData.side)
                                Rectangle {
                                    G.Light { hovered: !win.v2 && slotArea.containsMouse }
                                    V2Edge { on: parent.on || slotArea.containsMouse }
                                    required property string modelData
                                    required property int index
                                    readonly property bool on: dashView.slot === sideCol.modelData.side && dashView.slotIndex === index
                                    width: sideCol.width
                                    height: 52
                                    color: win.v2 ? (on ? accent.dim : win.tile("", slotArea.containsMouse))
                                         : on ? "#12203A" : slotArea.containsMouse ? "#12203A" : "#0E1420"
                                    border.width: win.v2 ? 0 : on ? 2 : 1
                                    antialiasing: true   // a 1-unit border at 90–94 % is < 1 px: without this a side vanishes (22 Nov)
                                    border.color: on ? accent.color : "#1E2A40"
                                    Text {
                                        x: 14
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: "Ram " + (index + 1)
                                        color: "#8B98AD"
                                        font.family: "IBM Plex Sans"
                                        font.pixelSize: G.Type.small
                                    }
                                    Text {
                                        x: 90
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: modelData === "none" ? "– Ingen –" : (dashView.framesById[modelData] || {}).name || modelData
                                        color: modelData === "none" ? "#8B98AD" : "#E6ECF5"
                                        font.family: "IBM Plex Sans"
                                        font.pixelSize: G.Type.body
                                    }
                                    Text {
                                        anchors { right: parent.right; rightMargin: 14; verticalCenter: parent.verticalCenter }
                                        text: "ändra"
                                        color: "#8B98AD"
                                        font.family: "IBM Plex Sans"
                                        font.pixelSize: G.Type.small
                                    }
                                    MouseArea {
                                        id: slotArea
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: { dashView.slot = sideCol.modelData.side; dashView.slotIndex = index; }
                                    }
                                }
                            }
                        }
                    }
                    Text {
                        width: parent.width
                        wrapMode: Text.WordWrap
                        text: "KVOT (nere till vänster) och SPELAS NU (nere till höger) syns i alla vyer. En ram utan något att visa "
                              + "(t.ex. WoW Stats innan GoblinRecorder har sparat något) döljs, och mitten blir bredare. "
                              + "Ingen ram till vänster = vänsterspalten försvinner."
                        color: "#8B98AD"
                        font.family: "IBM Plex Sans"
                        font.pixelSize: G.Type.small
                    }
                }

                Rectangle {
                    G.Light {}
                    id: optionsPanel
                    anchors.right: parent.right
                    width: 380
                    height: optionsCol.height + 32
                    color: win.v2 ? win.softColor : "#0B1018"
                    border.width: win.v2 ? 0 : 1
                    antialiasing: true   // a 1-unit border at 90–94 % is < 1 px: without this a side vanishes (22 Nov)
                    border.color: "#1E2A40"
                    Column {
                        id: optionsCol
                        x: 16
                        y: 16
                        width: parent.width - 32
                        spacing: 6
                        Text {
                            bottomPadding: 4
                            text: (dashView.slot === "left" ? "VÄNSTER" : "HÖGER") + " RAM " + (dashView.slotIndex + 1) + " VISAR"
                            color: "#8B98AD"
                            font.family: "Chakra Petch"
                            font.pixelSize: G.Type.label
                            font.letterSpacing: 2
                        }
                        Repeater {
                            model: dashView.info ? dashView.info.frames.concat([{ "id": "none", "name": "– Ingen –", "note": "ramen visas inte" }]) : []
                            Rectangle {
                                required property var modelData
                                readonly property bool on: (dashView.framesOn(dashView.slot)[dashView.slotIndex] || "none") === modelData.id
                                readonly property string elsewhere: modelData.id === "none" ? "" : dashView.usedAt(modelData.id)
                                width: optionsCol.width
                                height: 50
                                color: on ? (win.v2 ? accent.dim : "#12203A") : optArea.containsMouse ? (win.v2 ? win.tile("", true) : "#0E1420") : "transparent"
                                border.width: win.v2 ? 0 : 1
                                V2Edge { on: parent.on || optArea.containsMouse }
                                antialiasing: true   // a 1-unit border at 90–94 % is < 1 px: without this a side vanishes (22 Nov)
                                border.color: on ? accent.color : "transparent"
                                Column {
                                    x: 10
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: parent.width - 20
                                    spacing: 2
                                    Text {
                                        text: modelData.name
                                        color: "#E6ECF5"
                                        font.family: "IBM Plex Sans"
                                        font.pixelSize: G.Type.small
                                    }
                                    Text {
                                        width: parent.width
                                        elide: Text.ElideRight
                                        text: elsewhere ? "flyttas hit från " + elsewhere : modelData.note
                                        color: elsewhere ? accent.text : "#8B98AD"
                                        font.family: "IBM Plex Sans"
                                        font.pixelSize: G.Type.meta
                                    }
                                }
                                MouseArea {
                                    id: optArea
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: dashView.pick(modelData.id)
                                }
                            }
                        }
                    }
                }
            }

            // ── BLIZZARD (18 Nov): the user's own API client – WoW Stats' picture, M+, raid progress, PvP and WOW-LÄGET ──
            Column {
                id: bzSection
                visible: !!dashView.info
                width: parent.width
                spacing: 10
                property bool busy: false
                property string said: ""
                readonly property bool on: !!(dashView.info && dashView.info.blizzard && dashView.info.blizzard.configured)
                Connections {
                    target: backend
                    function onBlizzardDone(json) {
                        bzSection.busy = false;
                        let out = {};
                        try {
                            out = JSON.parse(json);
                        } catch (e) {
                            out = { "ok": false, "why": "blizzard.py svarade inte" };
                        }
                        bzSection.said = out.ok ? (out.configured ? "Nyckeln fungerar och är sparad – dashboarden hämtar inom en minut." : "Nyckeln är borttagen.")
                                                : (out.why || "Det gick inte");
                        if (out.ok) {
                            bzId.text = "";
                            bzSecret.text = "";
                            dashView.info = Object.assign({}, dashView.info, { "blizzard": Object.assign({}, dashView.info.blizzard, { "configured": out.configured }) });
                        }
                    }
                }
                Text {
                    text: "BLIZZARD – BILD, MYTHIC+, RAIDPROGRESS, PVP OCH WOW-LÄGET"
                    color: "#8B98AD"
                    font.family: "Chakra Petch"
                    font.pixelSize: G.Type.label
                    font.letterSpacing: 2
                }
                Text {
                    width: Math.min(820, parent.width)
                    wrapMode: Text.WordWrap
                    lineHeight: 1.15
                    color: "#E6ECF5"
                    font.family: "IBM Plex Sans"
                    font.pixelSize: G.Type.body
                    text: bzSection.on
                        ? "Kopplat. WoW Stats visar karaktärens bild, item level, Mythic+ score, raidprogress och PvP från Blizzard, och ramen WoW-läget (lägg till den i en vy ovan) visar token-priset med Köp token, veckoreset och realmstatus. Hämtas var 30:e minut (token och realmer var 10:e)."
                        : "Gratis nyckel från Blizzard, sparas bara på den här datorn: tryck på knappen och logga in med ditt Battle.net-konto, Create Client, skriv ett eget namn (unikt för alla Blizzards användare – t.ex. GOBLINCAKES-dittnamn; \"500 INTERNAL_SERVER_ERROR\" betyder oftast att namnet är upptaget), en Redirect URL (t.ex. http://localhost), kryssa i I do not have a service URL och skriv kort under Intended Use vad den ska användas till. Klistra sedan in Client ID och Client Secret här. Ingen inloggning i dashboarden – bara det som syns publikt på Armory."
                }
                Row {
                    visible: !bzSection.on
                    spacing: 12
                    FlatButton { text: "Skapa nyckel …"; onClicked: backend.openLink(dashView.info.blizzard.clients) }
                    FlatField { id: bzId; width: 260; hint: "Client ID" }
                    FlatField { id: bzSecret; width: 260; hint: "Client Secret"; echoMode: TextInput.Password }
                    FlatButton {
                        primary: true
                        enabledState: bzId.text.trim().length > 10 && bzSecret.text.trim().length > 10 && !bzSection.busy
                        text: bzSection.busy ? "Provar …" : "Spara"
                        onClicked: {
                            bzSection.busy = true;
                            bzSection.said = "";
                            backend.setBlizzard(bzId.text, bzSecret.text);
                        }
                    }
                }
                FlatButton {
                    visible: bzSection.on
                    text: "Ta bort Blizzard-nyckeln"
                    onClicked: {
                        bzSection.busy = true;
                        backend.forgetBlizzard();
                    }
                }
                Text {
                    visible: bzSection.said !== ""
                    text: bzSection.said
                    color: "#8B98AD"
                    font.family: "IBM Plex Sans"
                    font.pixelSize: G.Type.small
                }
            }

            // ── GITHUB (18 Nov): whose builds BYGGEN shows – anyone's own repos (the dashboard's github.py) ──
            Column {
                id: ghSection
                visible: !!dashView.info && !!dashView.info.github
                width: parent.width
                spacing: 10
                property bool busy: false
                property string said: ""
                property var repos: []          // the account's repos once fetched: [{repo, name, private, pushed}]
                property var picked: []         // owner/name, the ones ticked
                readonly property var gh: (dashView.info && dashView.info.github) || ({})
                readonly property var shown: {   // the GOBLINCAKES repo (its builder) and the chosen ones are always there
                    let out = ghSection.repos.slice();
                    for (const r of [gh.own || ""].concat(gh.chosen || []))
                        if (r && !out.some(o => o.repo === r))
                            out.unshift({ "repo": r, "name": r.split("/")[1], "private": false });
                    return out;
                }
                onGhChanged: picked = (gh.chosen || []).slice()
                function toggle(repo) {
                    let p = picked.slice();
                    const i = p.indexOf(repo);
                    if (i >= 0)
                        p.splice(i, 1);
                    else if (p.length < (gh.max || 8))
                        p.push(repo);
                    picked = p;
                }
                readonly property bool changed: JSON.stringify(picked.slice().sort()) !== JSON.stringify((gh.chosen || []).slice().sort())
                Connections {
                    target: backend
                    function onGithubDone(json) {
                        ghSection.busy = false;
                        let out = {};
                        try {
                            out = JSON.parse(json);
                        } catch (e) {
                            out = { "ok": false, "why": "github.py svarade inte" };
                        }
                        if (out.repos)
                            ghSection.repos = out.repos;
                        ghSection.said = out.ok ? (out.repos ? out.repos.length + " repon hittade – kryssa i vilka BYGGEN ska visa och tryck Spara valet."
                                                             : "Klart – BYGGEN i dashboarden ändras nästa gång den öppnas.")
                                                : (out.why || "Det gick inte");
                        if (out.ok) {
                            ghKey.text = "";
                            let g = {};
                            for (const k of ["user", "hasKey", "chosen", "own", "tokenPage", "max"])
                                if (out[k] !== undefined)
                                    g[k] = out[k];
                            dashView.info = Object.assign({}, dashView.info, { "github": Object.assign({}, dashView.info.github, g) });
                        }
                    }
                }
                Text {
                    text: "GITHUB – VILKA BYGGEN SOM SYNS I BYGGEN"
                    color: "#8B98AD"
                    font.family: "Chakra Petch"
                    font.pixelSize: G.Type.label
                    font.letterSpacing: 2
                }
                Text {
                    width: Math.min(820, parent.width)
                    wrapMode: Text.WordWrap
                    lineHeight: 1.15
                    color: "#E6ECF5"
                    font.family: "IBM Plex Sans"
                    font.pixelSize: G.Type.body
                    text: ((ghSection.gh.chosen || []).length
                           ? "BYGGEN visar nu: " + ghSection.gh.chosen.map(r => r.split("/")[1]).join(", ") + ". "
                           : "BYGGEN visar byggena (GitHub Actions) i dina egna repon. ")
                          + "Skriv ditt GitHub-namn och tryck Hämta mina repon – offentliga repon fungerar utan inloggning. "
                          + "Privata repon, eller fler än några få, behöver en nyckel (GitHub tillåter 60 frågor i timmen utan): "
                          + "Skapa nyckel … → läsrätt till Actions och Contents räcker. Sparas bara på den här datorn."
                }
                Row {
                    spacing: 12
                    FlatField { id: ghUser; width: 220; hint: "GitHub-namn"; text: ghSection.gh.user || "" }
                    FlatField { id: ghKey; width: 260; hint: ghSection.gh.hasKey ? "Nyckel sparad" : "Nyckel (valfri)"; echoMode: TextInput.Password }
                    FlatButton {
                        primary: true
                        enabledState: (ghUser.text.trim().length > 0 || ghKey.text.trim().length > 10) && !ghSection.busy
                        text: ghSection.busy ? "Hämtar …" : "Hämta mina repon"
                        onClicked: {
                            ghSection.busy = true;
                            ghSection.said = "";
                            backend.setGithub(ghUser.text, ghKey.text);   // an empty key field keeps the saved key
                        }
                    }
                    FlatButton { text: "Skapa nyckel …"; onClicked: backend.openLink(ghSection.gh.tokenPage) }
                }
                Column {
                    visible: ghSection.repos.length > 0
                    width: Math.min(820, parent.width)
                    spacing: 0
                    Repeater {
                        model: ghSection.shown
                        Rectangle {
                            id: ghRow
                            required property var modelData
                            readonly property bool on: ghSection.picked.indexOf(modelData.repo) >= 0
                            width: parent.width
                            height: 40
                            color: ghArea.containsMouse ? (win.v2 ? win.tile("", true) : "#101A2C") : "transparent"
                            Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: win.v2 ? Qt.rgba(0.9, 0.93, 0.96, 0.08) : "#1A2438" }
                            V2Edge { on: ghArea.containsMouse }
                            CheckSquare { x: 10; size: 18; anchors.verticalCenter: parent.verticalCenter; checked: ghRow.on }
                            Text {
                                x: 40
                                anchors.verticalCenter: parent.verticalCenter
                                text: ghRow.modelData.repo + (ghRow.modelData.private ? "   · privat" : "")
                                      + (ghRow.modelData.repo === ghSection.gh.own ? "   · GOBLINCAKES" : "")
                                color: "#E6ECF5"
                                font.family: "IBM Plex Sans"
                                font.pixelSize: G.Type.body
                            }
                            MouseArea {
                                id: ghArea
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: ghSection.toggle(ghRow.modelData.repo)
                            }
                        }
                    }
                }
                Row {
                    spacing: 12
                    FlatButton {
                        visible: ghSection.repos.length > 0
                        primary: true
                        enabledState: ghSection.changed && !ghSection.busy
                        text: "Spara valet (" + ghSection.picked.length + " av högst " + (ghSection.gh.max || 8) + ")"
                        onClicked: {
                            ghSection.busy = true;
                            backend.chooseGithub(JSON.stringify(ghSection.picked));
                        }
                    }
                    FlatButton {
                        visible: !!ghSection.gh.hasKey
                        text: "Ta bort nyckeln"
                        onClicked: {
                            ghSection.busy = true;
                            backend.forgetGithubKey();
                        }
                    }
                    FlatButton {
                        visible: !!ghSection.gh.user
                        text: "Glöm GitHub-kontot"
                        onClicked: {
                            ghSection.busy = true;
                            ghSection.repos = [];
                            ghUser.text = "";
                            backend.forgetGithub();
                        }
                    }
                }
                Text {
                    visible: ghSection.said !== ""
                    width: Math.min(820, parent.width)
                    wrapMode: Text.WordWrap
                    text: ghSection.said
                    color: "#8B98AD"
                    font.family: "IBM Plex Sans"
                    font.pixelSize: G.Type.small
                }
            }

            // ── APPARNA LÄNGST NER ──
            Column {
                visible: !!dashView.info
                width: parent.width
                spacing: 10
                Text {
                    text: "APPARNA LÄNGST NER"
                    color: "#8B98AD"
                    font.family: "Chakra Petch"
                    font.pixelSize: G.Type.label
                    font.letterSpacing: 2
                }
                Text {
                    width: parent.width
                    wrapMode: Text.WordWrap
                    text: !dashView.info ? "" : !dashView.info.dockOk
                          ? "Plasma svarade inte, så dockans program gick inte att läsa – ändringar här sparas inte. Öppna sidan igen om en stund."
                          : "Samma program som i dockan – ändrar du här ändras dockan också, och tvärtom (dashboarden visar högst 14). ‹ › flyttar, ✕ tar bort."
                    color: "#8B98AD"
                    font.family: "IBM Plex Sans"
                    font.pixelSize: G.Type.label
                }
                Flow {
                    width: parent.width
                    spacing: 8
                    Repeater {
                        model: dashView.bottomIds
                        Rectangle {
                            G.Light {}
                            id: dashChip
                            required property string modelData
                            required property int index
                            readonly property var app: dashView.appsById[modelData] || ({ "name": modelData.replace(/\.desktop$/, ""), "icon": "" })
                            width: dashChipRow.implicitWidth + 16
                            height: 40
                            color: win.tile("#0E1420", false)
                            border.width: win.v2 ? 0 : 1
                            antialiasing: true   // a 1-unit border at 90–94 % is < 1 px: without this a side vanishes (22 Nov)
                            border.color: "#1E2A40"
                            opacity: dashView.info.dockOk ? 1 : 0.7
                            Row {
                                id: dashChipRow
                                x: 10
                                anchors.verticalCenter: parent.verticalCenter
                                spacing: 6
                                Image {
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: 20
                                    height: 20
                                    sourceSize: Qt.size(40, 40)
                                    source: dashChip.app.icon ? "image://icon/" + dashChip.app.icon : ""
                                    asynchronous: true
                                }
                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    rightPadding: 4
                                    text: dashChip.app.name
                                    color: "#E6ECF5"
                                    font.family: "IBM Plex Sans"
                                    font.pixelSize: G.Type.small
                                }
                                Repeater {
                                    model: [{ "t": "‹", "d": -1 }, { "t": "›", "d": 1 }, { "t": "✕", "d": 0 }]
                                    Rectangle {
                                        required property var modelData
                                        readonly property bool can: modelData.d === 0 || (dashChip.index + modelData.d >= 0
                                                                                            && dashChip.index + modelData.d < dashView.bottomIds.length)
                                        anchors.verticalCenter: parent.verticalCenter
                                        width: 26
                                        height: 28
                                        opacity: can ? 1 : 0.3
                                        color: dashChipBtn.containsMouse && can ? "#1A2438" : "transparent"
                                        Text {
                                            anchors.centerIn: parent
                                            text: parent.modelData.t
                                            color: "#8B98AD"
                                            font.pixelSize: parent.modelData.d === 0 ? 12 : 16
                                        }
                                        MouseArea {
                                            id: dashChipBtn
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: parent.can ? Qt.PointingHandCursor : Qt.ArrowCursor
                                            onClicked: {
                                                if (!parent.can)
                                                    return;
                                                const i = dashChip.index, d = parent.modelData.d;
                                                dashView.editApps(rows => d === 0 ? rows.splice(i, 1) : rows.splice(i + d, 0, rows.splice(i, 1)[0]));
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                    Rectangle {
                        G.Light { hovered: !win.v2 && addArea2.containsMouse }
                        V2Edge { on: dashView.adding || addArea2.containsMouse }
                        visible: dashView.bottomIds.length < 14
                        width: addLabel.implicitWidth + 28
                        height: 40
                        color: win.v2 ? (dashView.adding ? accent.dim : win.tile("", addArea2.containsMouse))
                             : dashView.adding ? "#12203A" : addArea2.containsMouse ? "#0E1420" : "transparent"
                        border.width: win.v2 ? 0 : 1
                        antialiasing: true   // a 1-unit border at 90–94 % is < 1 px: without this a side vanishes (22 Nov)
                        border.color: dashView.adding ? accent.color : "#1E2A40"
                        Text {
                            id: addLabel
                            anchors.centerIn: parent
                            text: dashView.adding ? "Klar" : "+ Lägg till app"
                            color: "#8B98AD"
                            font.family: "IBM Plex Sans"
                            font.pixelSize: G.Type.small
                        }
                        MouseArea {
                            id: addArea2
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: { dashView.adding = !dashView.adding; if (dashView.adding) dashAppSearch.forceActiveFocus(); }
                        }
                    }
                }
                FlatField {
                    id: dashAppSearch
                    visible: dashView.adding
                    width: Math.min(parent.width, 520)
                    hint: "Sök bland programmen"
                    onTextChanged: dashView.appFilter = text
                }
                Grid {
                    visible: dashView.adding
                    width: parent.width
                    columns: Math.max(1, Math.floor((parent.width + 8) / 268))
                    spacing: 8
                    Repeater {
                        model: dashView.addable
                        Rectangle {
                            G.Light { hovered: !win.v2 && pickArea.containsMouse }
                            V2Edge { on: pickArea.containsMouse }
                            required property var modelData
                            width: 260
                            height: 44
                            color: win.v2 ? win.tile("", pickArea.containsMouse) : pickArea.containsMouse ? "#12203A" : "#0E1420"
                            border.width: win.v2 ? 0 : 1
                            antialiasing: true   // a 1-unit border at 90–94 % is < 1 px: without this a side vanishes (22 Nov)
                            border.color: "#1E2A40"
                            Image {
                                id: pickIcon
                                x: 10
                                anchors.verticalCenter: parent.verticalCenter
                                width: 24
                                height: 24
                                sourceSize: Qt.size(48, 48)
                                source: modelData.icon ? "image://icon/" + modelData.icon : ""
                                asynchronous: true
                            }
                            Text {
                                anchors { left: pickIcon.right; leftMargin: 10; right: parent.right; rightMargin: 10; verticalCenter: parent.verticalCenter }
                                elide: Text.ElideRight
                                text: modelData.name
                                color: "#E6ECF5"
                                font.family: "IBM Plex Sans"
                                font.pixelSize: G.Type.body
                            }
                            MouseArea {
                                id: pickArea
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: dashView.editApps(rows => { if (rows.length < 14) rows.push(modelData.id); })
                            }
                        }
                    }
                }
            }
        }
        FastWheel { flick: dashView }
    }

    Item {
        id: windowsView
        visible: win.tab === "windows"
        anchors { left: parent.left; leftMargin: win.v2 ? win.v2SideW : 0; right: parent.right; top: header.bottom; bottom: footer.top }

        property var info: ({ "screens": [], "layouts": [], "apps": [], "current": {}, "active": "",
                              "suggest": { "main": [], "others": [], "from": "open", "second": true } })
        property bool suggesting: false
        property bool loaded: false
        property int sel: 0                 // the layout being edited
        property string selScreen: ""
        property var selPath: null          // the chosen tile (path in its screen's tree)
        property string pendingApp: ""      // clicked in the list: the next tile clicked gets it
        property string status: ""
        property string filter: ""
        readonly property var layout: info.layouts.length ? info.layouts[Math.min(sel, info.layouts.length - 1)] : null
        readonly property var appsById: {
            const m = {};
            for (const a of info.apps) m[a.id] = a;
            return m;
        }

        onVisibleChanged: if (visible && !loaded) backend.loadTiles()

        Connections {
            target: backend
            function onTilesLoaded(json) {
                if (!json) {
                    windowsView.status = "Kunde inte läsa skärmarna.";
                    return;
                }
                windowsView.info = JSON.parse(json);
                windowsView.loaded = true;
                const i = windowsView.info.layouts.findIndex(l => l.name === windowsView.info.active);
                windowsView.sel = Math.max(0, i);
            }
            function onTilesCaptured(json) {
                if (!json || !windowsView.layout)
                    return;
                const got = JSON.parse(json).screens || {};
                windowsView.edit(d => { Object.assign(d.layouts[windowsView.sel].screens, got); });
                windowsView.status = "Sparat som det ser ut nu.";
            }
            function onTilesSuggested(json) {
                windowsView.suggesting = false;
                const got = json ? JSON.parse(json) : null;
                if (!got || !Object.keys(got.screens || {}).length) {
                    windowsView.status = "Inget förslag – välj huvudfönster (★) eller program att ha med.";
                    return;
                }
                let at = windowsView.info.layouts.findIndex(l => l.name === got.name);
                if (at < 0 && windowsView.info.layouts.length >= 9) {
                    windowsView.status = "Du har redan 9 layouter – ta bort en först.";
                    return;
                }
                windowsView.edit(d => {
                    const screens = {};
                    for (const s of d.screens)  // screens the suggestion leaves out keep KDE's tiles as they are
                        screens[s.name] = JSON.parse(JSON.stringify(d.current[s.name] || {}));
                    Object.assign(screens, got.screens);
                    if (at < 0)
                        d.layouts.push({ "name": got.name, "screens": screens });
                    else
                        d.layouts[at].screens = screens;
                });
                windowsView.sel = at < 0 ? windowsView.info.layouts.length - 1 : at;
                windowsView.selPath = null;
                windowsView.status = "Förslaget är klart. Dra i kanterna eller flytta program om du vill – tryck sedan Använd.";
            }
            function onTileDone(message) {
                windowsView.status = message || "Klart.";
                windowsView.info = Object.assign({}, windowsView.info, { "active": windowsView.layout ? windowsView.layout.name : "",
                                                                         "enabled": true });  // a layout turns the tiles on
            }
        }

        Timer {
            id: saveTimer
            interval: 500
            onTriggered: backend.saveLayouts(JSON.stringify({ "active": windowsView.info.active, "layouts": windowsView.info.layouts,
                                                              "suggest": windowsView.info.suggest }))
        }

        // ── Changing the layouts (a copy, then saved half a second later) ──
        function edit(fn) {
            const d = JSON.parse(JSON.stringify(info));
            fn(d);
            info = d;
            saveTimer.restart();
        }
        function treeOf(d, conn) {
            const L = d.layouts[sel];
            if (!L.screens[conn])
                L.screens[conn] = {};
            return L.screens[conn];
        }
        function nodeAt(tree, path) {
            let n = tree;
            for (const i of path)
                n = n.children[i];
            return n;
        }
        function leavesOf(tree) {
            const kids = tree && tree.children ? tree.children : [];
            if (kids.length < 2)
                return [tree || {}];
            let out = [];
            for (const c of kids)
                out = out.concat(leavesOf(c));
            return out;
        }
        function flatten(node, x, y, w, h, path, out) {
            const kids = node && node.children ? node.children : [];
            if (kids.length >= 2) {
                const horiz = node.dir !== "v";
                let pos = 0;
                for (let i = 0; i < kids.length; i++) {
                    const s = kids[i].size;
                    const cx = horiz ? x + pos * w : x, cy = horiz ? y : y + pos * h;
                    const cw = horiz ? s * w : w, ch = horiz ? h : s * h;
                    flatten(kids[i], cx, cy, cw, ch, path.concat([i]), out);
                    if (i < kids.length - 1)
                        out.seps.push({ "horiz": horiz, "x": horiz ? cx + cw : x, "y": horiz ? y : cy + ch,
                                        "len": horiz ? h : w, "path": path, "index": i,
                                        "start": horiz ? cx : cy, "extent": horiz ? w : h, "pair": s + kids[i + 1].size });
                    pos += s;
                }
            } else {
                out.leaves.push({ "x": x, "y": y, "w": w, "h": h, "path": path,
                                  "apps": (node && node.apps) || [], "n": out.leaves.length + 1 });
            }
        }
        function samePath(a, b) {
            return !!a && !!b && a.length === b.length && a.every((v, i) => v === b[i]);
        }
        function toggleMain(app) {
            edit(d => {
                const m = d.suggest.main, i = m.indexOf(app);
                if (i >= 0) m.splice(i, 1); else m.push(app);
                d.suggest.others = d.suggest.others.filter(a => a !== app);
            });
        }
        function toggleOther(app) {
            edit(d => {
                const o = d.suggest.others, i = o.indexOf(app);
                if (i >= 0) o.splice(i, 1); else o.push(app);
                d.suggest.main = d.suggest.main.filter(a => a !== app);
            });
        }
        function setEnabled(on) {
            info = Object.assign({}, info, { "enabled": on, "active": on ? info.active : "" });
            status = on ? "Rutorna är på – välj en layout och tryck Använd, eller dela skärmen med Meta+T."
                        : "Rutorna är av – fönstren släpps där de står.";
            backend.tilesEnabled(on);
        }
        function setAuto(on) {
            info = Object.assign({}, info, { "auto": on });
            backend.tileAuto(on);
        }
        function setOwnDesktop(on) {
            const i = sel;
            edit(d => { d.layouts[i].desktop = on ? i + 1 : 0; });
            status = on ? "Layouten får skrivbord " + (i + 1) + " – Använd eller Meta+Ctrl+" + (i + 1) + " byter dit."
                        : "Layouten använder skrivbordet som visas.";
        }
        function setSuggest(key, value) {
            edit(d => { d.suggest[key] = value; });
        }
        function suggestNow() {
            suggesting = true;
            status = info.suggest.from === "open" ? "Tittar vilka program som är öppna…" : "Gör ett förslag…";
            backend.suggestTiles(JSON.stringify(info.suggest));
        }
        function newLayout() {
            const names = info.layouts.map(l => l.name);
            let n = info.layouts.length + 1, name = "Layout " + n;
            while (names.indexOf(name) >= 0)
                name = "Layout " + (++n);
            edit(d => {
                const screens = {};
                for (const s of d.screens)
                    screens[s.name] = JSON.parse(JSON.stringify(d.current[s.name] || {}));
                d.layouts.push({ "name": name, "screens": screens });
            });
            sel = info.layouts.length - 1;
            selPath = null;
            status = "Ny layout med KDE:s rutor som de är nu. Ändra, dra in program och tryck Använd.";
        }
        function removeLayout() {
            const i = sel;
            edit(d => { d.layouts.splice(i, 1); if (d.active === (info.layouts[i] || {}).name) d.active = ""; });
            sel = Math.max(0, i - 1);
            selPath = null;
        }
        function rename(name) {
            name = name.trim();
            if (!name || !layout || name === layout.name || info.layouts.some(l => l.name === name))
                return;
            const old = layout.name;
            edit(d => { d.layouts[sel].name = name; if (d.active === old) d.active = name; });
        }
        function split(dir) {
            const conn = selScreen, path = selPath;
            if (!conn || !path)
                return;
            let next = path;
            edit(d => {
                const tree = treeOf(d, conn);
                if (!path.length) {
                    d.layouts[sel].screens[conn] = { "dir": dir, "children": [{ "size": 0.5, "apps": tree.apps || [] }, { "size": 0.5 }] };
                    next = [0];
                    return;
                }
                const parent = nodeAt(tree, path.slice(0, -1)), i = path[path.length - 1], node = parent.children[i];
                if (parent.dir === dir) {
                    node.size /= 2;
                    parent.children.splice(i + 1, 0, { "size": node.size });
                } else {
                    parent.children[i] = { "dir": dir, "size": node.size, "children": [{ "size": 0.5, "apps": node.apps || [] }, { "size": 0.5 }] };
                    next = path.concat([0]);
                }
            });
            selPath = next;
        }
        function removeTile() {
            const conn = selScreen, path = selPath;
            if (!conn || !path || !path.length)
                return;
            edit(d => {
                const tree = treeOf(d, conn);
                const parent = nodeAt(tree, path.slice(0, -1)), i = path[path.length - 1];
                const gone = parent.children.splice(i, 1)[0];
                const neighbour = parent.children[Math.max(0, i - 1)];
                neighbour.size += gone.size;
                if (!neighbour.children && gone.apps)
                    neighbour.apps = (neighbour.apps || []).concat(gone.apps);
                if (parent.children.length === 1) {
                    const only = parent.children[0];
                    if (path.length === 1) {
                        delete only.size;
                        d.layouts[sel].screens[conn] = only;
                    } else {
                        only.size = parent.size;
                        nodeAt(tree, path.slice(0, -2)).children[path[path.length - 2]] = only;
                    }
                }
            });
            selPath = null;
        }
        function template(kind) {
            const conn = selScreen || (info.screens[0] || {}).name;
            if (!conn)
                return;
            const half = (a, b) => ({ "dir": "h", "children": [{ "size": a }, { "size": b }] });
            const trees = {
                "full": {},
                "half": half(0.5, 0.5),
                "twothirds": half(0.667, 0.333),
                "three": { "dir": "h", "children": [{ "size": 0.334 }, { "size": 0.333 }, { "size": 0.333 }] },
                "grid": { "dir": "h", "children": [
                    { "size": 0.5, "dir": "v", "children": [{ "size": 0.5 }, { "size": 0.5 }] },
                    { "size": 0.5, "dir": "v", "children": [{ "size": 0.5 }, { "size": 0.5 }] }] },
                "bigtwo": { "dir": "h", "children": [{ "size": 0.6 },
                    { "size": 0.4, "dir": "v", "children": [{ "size": 0.5 }, { "size": 0.5 }] }] }
            };
            edit(d => {
                const old = leavesOf(treeOf(d, conn)).map(l => l.apps || []);
                const tree = JSON.parse(JSON.stringify(trees[kind]));
                const fresh = leavesOf(tree);
                old.forEach((apps, i) => {
                    if (!apps.length) return;
                    const leaf = fresh[Math.min(i, fresh.length - 1)];
                    leaf.apps = (leaf.apps || []).concat(apps);
                });
                d.layouts[sel].screens[conn] = tree;
            });
            selScreen = conn;
            selPath = null;
        }
        function assign(conn, path, app) {
            if (!app)
                return;
            edit(d => {
                const L = d.layouts[sel];
                for (const c in L.screens)
                    for (const leaf of leavesOf(L.screens[c]))
                        if (leaf.apps)
                            leaf.apps = leaf.apps.filter(a => a !== app);
                const leaf = path.length ? nodeAt(treeOf(d, conn), path) : treeOf(d, conn);
                leaf.apps = (leaf.apps || []).concat([app]);
            });
            pendingApp = "";
            selScreen = conn;
            selPath = path;
        }
        function unassign(conn, path, app) {
            edit(d => {
                const leaf = path.length ? nodeAt(treeOf(d, conn), path) : treeOf(d, conn);
                leaf.apps = (leaf.apps || []).filter(a => a !== app);
            });
        }
        function resize(conn, sep, size) {
            edit(d => {
                const parent = nodeAt(treeOf(d, conn), sep.path);
                parent.children[sep.index].size = size;
                parent.children[sep.index + 1].size = sep.pair - size;
            });
        }

        // ── Left: the layouts and the screens ──
        Flickable {
            id: windowsFlick
            FastWheel { flick: windowsFlick }
            anchors { left: parent.left; right: appPane.left; rightMargin: 24; top: parent.top; bottom: parent.bottom }
            contentHeight: winCol.height + 56
            clip: true
            boundsBehavior: Flickable.StopAtBounds

            Column {
                id: winCol
                x: 48
                y: 28
                width: windowsFlick.width - 48
                spacing: 16

                Text {
                    width: parent.width
                    visible: !windowsView.loaded
                    text: windowsView.status || "Läser skärmarna…"
                    color: "#8B98AD"
                    font.family: "IBM Plex Sans"
                    font.pixelSize: G.Type.body
                }

                // The layouts: 1 Raid, 2 Jobb … (Meta+Ctrl+number)
                Flow {
                    width: parent.width
                    spacing: 8
                    visible: windowsView.loaded
                    Repeater {
                        model: windowsView.info.layouts
                        Rectangle {
                            G.Light { hovered: !win.v2 && chipArea.containsMouse }
                            V2Edge { on: chip.chosen || chipArea.containsMouse }
                            id: chip
                            required property var modelData
                            required property int index
                            readonly property bool chosen: index === windowsView.sel
                            width: chipRow.implicitWidth + 28
                            height: 36
                            color: chosen ? accent.dim : win.v2 ? win.tile("", chipArea.containsMouse) : chipArea.containsMouse ? "#111A2A" : "#0E1420"
                            border.width: win.v2 ? 0 : 1
                            antialiasing: true   // a 1-unit border at 90–94 % is < 1 px: without this a side vanishes (22 Nov)
                            border.color: chosen ? accent.color : "#1E2A40"
                            Row {
                                id: chipRow
                                anchors.centerIn: parent
                                spacing: 8
                                Text {
                                    text: chip.index + 1
                                    color: chip.chosen ? "#E6ECF5" : "#8B98AD"
                                    font.family: "IBM Plex Mono"
                                    font.pixelSize: G.Type.small
                                    anchors.verticalCenter: parent.verticalCenter
                                }
                                Text {
                                    text: chip.modelData.name
                                    color: "#E6ECF5"
                                    font.family: "IBM Plex Sans"
                                    font.weight: chip.chosen ? Font.DemiBold : Font.Normal
                                    font.pixelSize: G.Type.body
                                    anchors.verticalCenter: parent.verticalCenter
                                }
                                Rectangle {
                                    visible: chip.modelData.name === windowsView.info.active
                                    width: 7
                                    height: 7
                                    color: "#3FB950"
                                    anchors.verticalCenter: parent.verticalCenter
                                }
                            }
                            MouseArea {
                                id: chipArea
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: { windowsView.sel = chip.index; windowsView.selPath = null; }
                            }
                        }
                    }
                    SmallButton {
                        height: 36
                        visible: windowsView.info.layouts.length < 9
                        text: "+ Ny layout"
                        onClicked: windowsView.newLayout()
                    }
                }

                // All tiles on/off (15 Oct, the user's wish)
                Row {
                    visible: windowsView.loaded
                    width: parent.width
                    spacing: 12
                    SmallButton {
                        anchors.verticalCenter: parent.verticalCenter
                        on: windowsView.info.enabled !== false
                        text: windowsView.info.enabled !== false ? "Rutor: på" : "Rutor: av"
                        onClicked: windowsView.setEnabled(windowsView.info.enabled === false)
                    }
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        width: parent.width - 220
                        text: windowsView.info.enabled !== false
                              ? "Av = inga program läggs i rutor, fönstren som ligger i rutor släpps och KDE:s rutor tas bort. Layouterna sparas."
                              : "Inga program läggs i rutor. Använd en layout (eller Meta+Ctrl+1–9) så slås rutorna på igen."
                        color: "#8B98AD"
                        font.family: "IBM Plex Sans"
                        font.pixelSize: G.Type.small
                        wrapMode: Text.WordWrap
                    }
                }

                // Automatic tiles (15 Oct): new windows fill free tiles, drag = swap
                Row {
                    visible: windowsView.loaded && windowsView.info.enabled !== false
                    width: parent.width
                    spacing: 12
                    SmallButton {
                        anchors.verticalCenter: parent.verticalCenter
                        on: !!windowsView.info.auto
                        text: windowsView.info.auto ? "Automatiska rutor: på" : "Automatiska rutor: av"
                        onClicked: windowsView.setAuto(!windowsView.info.auto)
                    }
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        width: parent.width - 220
                        text: "Nya fönster läggs i nästa lediga ruta, och drar du ett fönster till en annan ruta byter de två plats. "
                              + "Meta+Shift+T tar ut ett fönster ur rutorna (eller tillbaka)."
                        color: "#8B98AD"
                        font.family: "IBM Plex Sans"
                        font.pixelSize: G.Type.small
                        wrapMode: Text.WordWrap
                    }
                }

                // Main windows → a suggested layout (15 Oct, the user's idea)
                Rectangle {
                    G.Light {}
                    visible: windowsView.loaded
                    width: parent.width
                    height: suggestCol.implicitHeight + 28
                    color: win.tile("#0E1420", false)
                    border.width: win.v2 ? 0 : 1
                    antialiasing: true   // a 1-unit border at 90–94 % is < 1 px: without this a side vanishes (22 Nov)
                    border.color: "#1E2A40"
                    Column {
                        id: suggestCol
                        x: 16
                        y: 14
                        width: parent.width - 32
                        spacing: 10
                        Flow {
                            width: parent.width
                            spacing: 8
                            Text {
                                height: 30
                                verticalAlignment: Text.AlignVCenter
                                text: "HUVUDFÖNSTER"
                                color: "#8B98AD"
                                font.family: "Chakra Petch"
                                font.weight: Font.DemiBold
                                font.pixelSize: G.Type.label
                                font.letterSpacing: 2
                            }
                            Repeater {
                                model: windowsView.info.suggest.main
                                SmallButton {
                                    required property string modelData
                                    on: true
                                    text: "★ " + (windowsView.appsById[modelData] || { "name": modelData }).name + "  ✕"
                                    onClicked: windowsView.toggleMain(modelData)
                                }
                            }
                            Text {
                                visible: !windowsView.info.suggest.main.length
                                height: 30
                                verticalAlignment: Text.AlignVCenter
                                text: "Markera dina viktigaste program med ★ i listan till höger."
                                color: "#8B98AD"
                                font.family: "IBM Plex Sans"
                                font.pixelSize: G.Type.small
                            }
                        }
                        Flow {
                            width: parent.width
                            spacing: 8
                            Text {
                                height: 30
                                verticalAlignment: Text.AlignVCenter
                                text: "De andra:"
                                color: "#8B98AD"
                                font.family: "IBM Plex Sans"
                                font.pixelSize: G.Type.small
                            }
                            SmallButton {
                                text: "Programmen som är öppna nu"
                                on: windowsView.info.suggest.from === "open"
                                onClicked: windowsView.setSuggest("from", "open")
                            }
                            SmallButton {
                                text: "Valda i listan (✓)" + (windowsView.info.suggest.others.length ? " · " + windowsView.info.suggest.others.length : "")
                                on: windowsView.info.suggest.from === "chosen"
                                onClicked: windowsView.setSuggest("from", "chosen")
                            }
                            Item { width: 8; height: 1 }
                            SmallButton {
                                visible: windowsView.info.screens.length > 1
                                text: "På skärm 2"
                                on: windowsView.info.suggest.second
                                onClicked: windowsView.setSuggest("second", true)
                            }
                            SmallButton {
                                visible: windowsView.info.screens.length > 1
                                text: "Allt på huvudskärmen"
                                on: !windowsView.info.suggest.second
                                onClicked: windowsView.setSuggest("second", false)
                            }
                        }
                        Row {
                            spacing: 12
                            FlatButton {
                                primary: true
                                enabledState: !windowsView.suggesting && (windowsView.info.suggest.main.length > 0
                                              || (windowsView.info.suggest.from === "chosen" && windowsView.info.suggest.others.length > 0)
                                              || windowsView.info.suggest.from === "open")
                                text: windowsView.suggesting ? "Gör förslag…" : "Föreslå layout"
                                onClicked: windowsView.suggestNow()
                            }
                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                width: suggestCol.width - 200
                                text: windowsView.info.suggest.main.length === 1
                                    ? "Huvudfönstret i mitten, de andra på sidorna."
                                    : windowsView.info.suggest.main.length > 1
                                    ? "Huvudfönstren stora bredvid varandra (⅔ av höjden), de andra i en rad under."
                                    : "Utan huvudfönster delas skärmen lika."
                                color: "#8B98AD"
                                font.family: "IBM Plex Sans"
                                font.pixelSize: G.Type.small
                                wrapMode: Text.WordWrap
                            }
                        }
                    }
                }

                Text {
                    width: parent.width
                    visible: windowsView.loaded && !windowsView.layout
                    text: "Gör en layout: hur rutorna ligger på varje skärm och vilket program som öppnas i vilken ruta. Spara flera – till exempel Raid, Jobb och Ianseo – och byt med Meta+Ctrl+1, 2, 3 …"
                    color: "#8B98AD"
                    font.family: "IBM Plex Sans"
                    font.pixelSize: G.Type.small
                    wrapMode: Text.WordWrap
                    lineHeight: 1.2
                }

                // Name, shortcut, save as it is now, remove
                Row {
                    visible: !!windowsView.layout
                    spacing: 10
                    FlatField {
                        id: layoutName
                        width: 220
                        height: 36
                        hint: "Namn"
                        text: windowsView.layout ? windowsView.layout.name : ""
                        onAccepted: windowsView.rename(text)
                        onActiveFocusChanged: if (!activeFocus) windowsView.rename(text)
                    }
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: "Meta+Ctrl+" + (windowsView.sel + 1)
                        color: accent.text
                        font.family: "IBM Plex Mono"
                        font.pixelSize: G.Type.small
                    }
                    SmallButton {
                        height: 36
                        text: "Spara som det ser ut nu"
                        onClicked: { windowsView.status = "Läser KDE:s rutor…"; backend.captureTiles(); }
                    }
                    SmallButton {
                        height: 36
                        on: !!(windowsView.layout && windowsView.layout.desktop)
                        text: windowsView.layout && windowsView.layout.desktop
                              ? "Eget skrivbord (" + windowsView.layout.desktop + ")" : "Eget skrivbord"
                        onClicked: windowsView.setOwnDesktop(!(windowsView.layout && windowsView.layout.desktop))
                    }
                    SmallButton {
                        height: 36
                        text: "Ta bort layouten"
                        onClicked: windowsView.removeLayout()
                    }
                }

                // The screens side by side, as in System Settings → Display
                Item {
                    id: screensArea
                    visible: !!windowsView.layout
                    width: parent.width
                    readonly property var box: {
                        const s = windowsView.info.screens;
                        if (!s.length) return { "x": 0, "y": 0, "w": 1, "h": 1 };
                        const x0 = Math.min(...s.map(o => o.x)), y0 = Math.min(...s.map(o => o.y));
                        const x1 = Math.max(...s.map(o => o.x + o.w)), y1 = Math.max(...s.map(o => o.y + o.h));
                        return { "x": x0, "y": y0, "w": x1 - x0, "h": y1 - y0 };
                    }
                    readonly property real scale: Math.min((width - 12) / box.w, 330 / box.h)
                    height: box.h * scale + 30

                    Repeater {
                        model: windowsView.info.screens
                        Item {
                            id: scr
                            required property var modelData
                            readonly property string conn: modelData.name
                            readonly property var tree: windowsView.layout ? (windowsView.layout.screens[conn] || {}) : {}
                            readonly property var flat: {
                                const out = { "leaves": [], "seps": [] };
                                windowsView.flatten(tree, 0, 0, screenBox.width, screenBox.height, [], out);
                                return out;
                            }
                            x: (modelData.x - screensArea.box.x) * screensArea.scale + 4
                            y: (modelData.y - screensArea.box.y) * screensArea.scale
                            width: modelData.w * screensArea.scale - 8
                            height: modelData.h * screensArea.scale + 26

                            Text {
                                text: "Skärm " + scr.modelData.n + " · " + scr.conn + (scr.modelData.n === 1 ? " · huvudskärm" : "")
                                color: windowsView.selScreen === scr.conn ? "#E6ECF5" : "#8B98AD"
                                font.family: "IBM Plex Sans"
                                font.pixelSize: G.Type.small
                            }
                            Rectangle {
                                id: screenBox
                                y: 22
                                width: parent.width
                                height: scr.modelData.h * screensArea.scale
                                color: win.v2 ? Qt.rgba(0.043, 0.063, 0.094, win.glassOn ? win.glassA(0.5) : 1) : "#07090D"
                                border.width: win.v2 ? 0 : 1
                                antialiasing: true   // a 1-unit border at 90–94 % is < 1 px: without this a side vanishes (22 Nov)
                                border.color: "#2A3852"

                                Repeater {
                                    model: scr.flat.leaves
                                    Rectangle {
                                        G.Light { hovered: !win.v2 && leafArea.containsMouse }
                                        V2Edge { on: leaf.chosen || drop.containsDrag || leafArea.containsMouse }
                                        id: leaf
                                        required property var modelData
                                        readonly property bool chosen: windowsView.selScreen === scr.conn && windowsView.samePath(windowsView.selPath, modelData.path)
                                        x: modelData.x + 3
                                        y: modelData.y + 3
                                        width: modelData.w - 6
                                        height: modelData.h - 6
                                        // v2: a chosen tile is big – a faint accent tone and the line, not a blue block (recipe 6)
                                        color: drop.containsDrag ? accent.dim : win.v2 && chosen ? Qt.rgba(accent.color.r, accent.color.g, accent.color.b, 0.16)
                                             : win.v2 ? win.tile("", leafArea.containsMouse)
                                             : leafArea.containsMouse ? "#111A2A" : "#0B1018"
                                        border.width: win.v2 ? 0 : chosen || drop.containsDrag ? 2 : 1
                                        antialiasing: true   // a 1-unit border at 90–94 % is < 1 px: without this a side vanishes (22 Nov)
                                        border.color: chosen || drop.containsDrag ? accent.color : "#1E2A40"
                                        Text {
                                            x: 8
                                            y: 6
                                            text: leaf.modelData.n
                                            color: leaf.chosen ? accent.text : "#5C6880"
                                            font.family: "Chakra Petch"
                                            font.weight: Font.Bold
                                            font.pixelSize: G.Type.tab
                                        }
                                        MouseArea {
                                            id: leafArea
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: {
                                                if (windowsView.pendingApp)
                                                    windowsView.assign(scr.conn, leaf.modelData.path, windowsView.pendingApp);
                                                windowsView.selScreen = scr.conn;
                                                windowsView.selPath = leaf.modelData.path;
                                            }
                                        }
                                        Column {
                                            anchors { left: parent.left; leftMargin: 8; right: parent.right; rightMargin: 8; top: parent.top; topMargin: 28 }
                                            spacing: 4
                                            clip: true
                                            Repeater {
                                                model: leaf.modelData.apps
                                                Rectangle {
                                                    G.Light {}
                                                    id: appChip
                                                    required property string modelData
                                                    readonly property var app: windowsView.appsById[modelData] || { "name": modelData, "icon": "" }
                                                    width: parent.width
                                                    height: 24
                                                    color: win.v2 ? win.tile("", true) : "#12203A"
                                                    border.width: win.v2 ? 0 : 1
                                                    antialiasing: true   // a 1-unit border at 90–94 % is < 1 px: without this a side vanishes (22 Nov)
                                                    border.color: "#2A3852"
                                                    Image {
                                                        id: chipIcon
                                                        x: 4
                                                        anchors.verticalCenter: parent.verticalCenter
                                                        width: 16
                                                        height: 16
                                                        sourceSize.width: 32
                                                        sourceSize.height: 32
                                                        source: appChip.app.icon ? "image://icon/" + appChip.app.icon : ""
                                                    }
                                                    Text {
                                                        anchors { left: chipIcon.right; leftMargin: 6; right: chipX.left; verticalCenter: parent.verticalCenter }
                                                        text: appChip.app.name
                                                        color: "#E6ECF5"
                                                        font.family: "IBM Plex Sans"
                                                        font.pixelSize: G.Type.small
                                                        elide: Text.ElideRight
                                                    }
                                                    Text {
                                                        id: chipX
                                                        anchors { right: parent.right; rightMargin: 6; verticalCenter: parent.verticalCenter }
                                                        text: "✕"
                                                        color: chipXArea.containsMouse ? accent.errorBright : "#8B98AD"
                                                        font.pixelSize: G.Type.meta
                                                        MouseArea {
                                                            id: chipXArea
                                                            anchors { fill: parent; margins: -5 }
                                                            hoverEnabled: true
                                                            cursorShape: Qt.PointingHandCursor
                                                            onClicked: windowsView.unassign(scr.conn, leaf.modelData.path, appChip.modelData)
                                                        }
                                                    }
                                                }
                                            }
                                        }
                                        DropArea {
                                            id: drop
                                            anchors.fill: parent
                                            keys: ["goblincakes-app"]
                                            onDropped: drop => windowsView.assign(scr.conn, leaf.modelData.path, drop.source.appId)
                                        }
                                    }
                                }

                                // The borders between tiles: drag to make one bigger (shown while dragging,
                                // set when let go – the tiles are drawn again from the new sizes)
                                Repeater {
                                    model: scr.flat.seps
                                    Item {
                                        id: sep
                                        required property var modelData
                                        property real offset: 0
                                        x: modelData.horiz ? modelData.x - 5 + offset : modelData.x
                                        y: modelData.horiz ? modelData.y : modelData.y - 5 + offset
                                        width: modelData.horiz ? 10 : modelData.len
                                        height: modelData.horiz ? modelData.len : 10
                                        Rectangle {
                                            anchors.centerIn: parent
                                            width: sep.modelData.horiz ? 2 : parent.width
                                            height: sep.modelData.horiz ? parent.height : 2
                                            color: sepArea.pressed || sepArea.containsMouse ? accent.color : "transparent"
                                        }
                                        MouseArea {
                                            id: sepArea
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: sep.modelData.horiz ? Qt.SplitHCursor : Qt.SplitVCursor
                                            property real pressAt: 0
                                            onPressed: mouse => { pressAt = sep.modelData.horiz ? mapToItem(screenBox, mouse.x, 0).x : mapToItem(screenBox, 0, mouse.y).y; }
                                            onPositionChanged: mouse => {
                                                if (!pressed) return;
                                                const at = sep.modelData.horiz ? mapToItem(screenBox, mouse.x, 0).x : mapToItem(screenBox, 0, mouse.y).y;
                                                sep.offset = at - pressAt;
                                            }
                                            onReleased: {
                                                const m = sep.modelData;
                                                const edge = (m.horiz ? m.x : m.y) + sep.offset;
                                                const size = Math.max(0.08, Math.min(m.pair - 0.08, (edge - m.start) / m.extent));
                                                sep.offset = 0;
                                                windowsView.resize(scr.conn, m, size);
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }

                // Tools for the chosen tile and templates for its screen
                Flow {
                    visible: !!windowsView.layout
                    width: parent.width
                    spacing: 8
                    SmallButton {
                        text: "Dela sida vid sida"
                        enabledState: !!windowsView.selPath
                        onClicked: windowsView.split("h")
                    }
                    SmallButton {
                        text: "Dela uppe/nere"
                        enabledState: !!windowsView.selPath
                        onClicked: windowsView.split("v")
                    }
                    SmallButton {
                        text: "Ta bort rutan"
                        enabledState: !!windowsView.selPath && windowsView.selPath.length > 0
                        onClicked: windowsView.removeTile()
                    }
                }
                Flow {
                    visible: !!windowsView.layout
                    width: parent.width
                    spacing: 8
                    Text {
                        height: 30
                        verticalAlignment: Text.AlignVCenter
                        text: "Mall för " + (windowsView.selScreen || "skärm 1") + ":"
                        color: "#8B98AD"
                        font.family: "IBM Plex Sans"
                        font.pixelSize: G.Type.small
                    }
                    Repeater {
                        model: [["full", "Hel"], ["half", "50/50"], ["twothirds", "⅔ + ⅓"], ["three", "Tre kolumner"],
                                ["grid", "2 × 2"], ["bigtwo", "Stor + två små"]]
                        SmallButton {
                            required property var modelData
                            text: modelData[1]
                            onClicked: windowsView.template(modelData[0])
                        }
                    }
                }

                Text {
                    width: parent.width
                    visible: !!windowsView.layout
                    text: windowsView.status || "Klicka på en ruta för att dela den, dra i kanterna mellan rutorna, och dra ett program från listan till en ruta. Spel och dialogrutor lämnas i fred."
                    color: windowsView.status ? "#E6ECF5" : "#8B98AD"
                    font.family: "IBM Plex Sans"
                    font.pixelSize: G.Type.small
                    wrapMode: Text.WordWrap
                    lineHeight: 1.15
                }
            }
        }
        FlatScrollBar { flick: windowsFlick }

        // ── Right: the programs to drag into the tiles ──
        Rectangle {
            G.Light {}
            id: appPane
            visible: windowsView.loaded
            anchors { right: parent.right; rightMargin: 48; top: parent.top; topMargin: 28; bottom: parent.bottom; bottomMargin: 20 }
            width: 270
            color: win.v2 ? win.softColor : "#0E1420"
            border.width: win.v2 ? 0 : 1
            antialiasing: true   // a 1-unit border at 90–94 % is < 1 px: without this a side vanishes (22 Nov)
            border.color: "#1E2A40"

            FlatField {
                id: appSearch
                anchors { left: parent.left; right: parent.right; top: parent.top; margins: 10 }
                height: 36
                hint: "Sök program"
                onTextChanged: windowsView.filter = text.toLowerCase()
            }
            Text {
                id: appHint
                anchors { left: parent.left; right: parent.right; top: appSearch.bottom; margins: 10; topMargin: 8 }
                text: windowsView.pendingApp ? "Klicka på rutan där " + (windowsView.appsById[windowsView.pendingApp] || {}).name + " ska öppnas."
                                             : "Dra till en ruta – eller klicka här och sedan på rutan. ★ = huvudfönster"
                                               + (windowsView.info.suggest.from === "chosen" ? ", ✓ = med i förslaget." : ".")
                color: windowsView.pendingApp ? accent.text : "#8B98AD"
                font.family: "IBM Plex Sans"
                font.pixelSize: G.Type.small
                wrapMode: Text.WordWrap
            }
            ListView {
                id: appList
                FastWheel { flick: appList }
                anchors { left: parent.left; right: parent.right; top: appHint.bottom; bottom: parent.bottom; topMargin: 8; bottomMargin: 6 }
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                model: windowsView.info.apps.filter(a => !windowsView.filter || a.name.toLowerCase().indexOf(windowsView.filter) >= 0 || a.word.indexOf(windowsView.filter) >= 0)
                delegate: Rectangle {
                    id: appRow
                    required property var modelData
                    width: appList.width
                    height: 34
                    color: windowsView.pendingApp === modelData.id ? accent.dim : rowArea.containsMouse ? (win.v2 ? win.tile("", true) : "#111A2A") : "transparent"
                    V2Edge { on: windowsView.pendingApp === appRow.modelData.id || rowArea.containsMouse }
                    Image {
                        id: rowIcon
                        x: 12
                        anchors.verticalCenter: parent.verticalCenter
                        width: 20
                        height: 20
                        sourceSize.width: 40
                        sourceSize.height: 40
                        source: appRow.modelData.icon ? "image://icon/" + appRow.modelData.icon : ""
                    }
                    readonly property bool isMain: windowsView.info.suggest.main.indexOf(modelData.id) >= 0
                    readonly property bool isOther: windowsView.info.suggest.others.indexOf(modelData.id) >= 0
                    Text {
                        anchors { left: rowIcon.right; leftMargin: 10; right: rowMarks.left; rightMargin: 6; verticalCenter: parent.verticalCenter }
                        text: appRow.modelData.name
                        color: "#E6ECF5"
                        font.family: "IBM Plex Sans"
                        font.pixelSize: G.Type.body
                        elide: Text.ElideRight
                    }
                    Row { // ★ = main window, ✓ = one of the others (when "Valda i listan")
                        id: rowMarks
                        z: 2
                        anchors { right: parent.right; rightMargin: 8; verticalCenter: parent.verticalCenter }
                        spacing: 2
                        Text {
                            visible: windowsView.info.suggest.from === "chosen" && !appRow.isMain
                            width: 24
                            height: 26
                            horizontalAlignment: Text.AlignHCenter
                            verticalAlignment: Text.AlignVCenter
                            text: "✓"
                            color: appRow.isOther ? accent.text : (checkArea.containsMouse ? "#8B98AD" : win.v2 ? "#5C6880" : "#2A3852")
                            font.pixelSize: G.Type.body
                            MouseArea {
                                id: checkArea
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: windowsView.toggleOther(appRow.modelData.id)
                            }
                        }
                        Text {
                            width: 24
                            height: 26
                            horizontalAlignment: Text.AlignHCenter
                            verticalAlignment: Text.AlignVCenter
                            text: appRow.isMain ? "★" : "☆"
                            color: appRow.isMain ? accent.text : (starArea.containsMouse ? "#8B98AD" : win.v2 ? "#5C6880" : "#2A3852")
                            font.pixelSize: G.Type.body
                            MouseArea {
                                id: starArea
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: windowsView.toggleMain(appRow.modelData.id)
                            }
                        }
                    }
                    MouseArea {
                        id: rowArea
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.OpenHandCursor
                        drag.target: appGhost
                        drag.threshold: 6
                        onPressed: mouse => {
                            const p = mapToItem(appGhost.parent, mouse.x, mouse.y);
                            appGhost.appId = appRow.modelData.id;
                            appGhost.label = appRow.modelData.name;
                            appGhost.x = p.x - 16;
                            appGhost.y = p.y - 14;
                        }
                        onPositionChanged: if (drag.active) appGhost.dragging = true
                        onReleased: {
                            if (appGhost.dragging) {
                                appGhost.Drag.drop();
                                appGhost.dragging = false;
                            } else {
                                windowsView.pendingApp = windowsView.pendingApp === appRow.modelData.id ? "" : appRow.modelData.id;
                            }
                        }
                    }
                }
            }
            FlatScrollBar { flick: appList }
        }
    }

    // A program being dragged from the list to a tile
    Rectangle {
        id: appGhost
        property string appId
        property string label
        property bool dragging: false
        parent: zoomer.layer
        z: 100
        visible: dragging
        width: ghostText.implicitWidth + 24
        height: 28
        color: accent.color
        opacity: 0.92
        Drag.active: dragging
        Drag.keys: ["goblincakes-app"]
        Drag.hotSpot.x: 16
        Drag.hotSpot.y: 14
        Text {
            id: ghostText
            anchors.centerIn: parent
            text: appGhost.label
            color: accent.on
            font.family: "IBM Plex Sans"
            font.pixelSize: G.Type.small
        }
    }

    // ── Graphics drivers ─────────────────────────────────────

    Flickable {
        id: graphicsView
        FastWheel { flick: graphicsView }
        visible: win.tab === "graphics"
        anchors { left: parent.left; leftMargin: win.v2 ? win.v2SideW : 0; right: parent.right; top: header.bottom; bottom: footer.top }
        contentHeight: gfxCol.height + 64
        clip: true
        boundsBehavior: Flickable.StopAtBounds

        readonly property bool switching: backend.gpuBusy
        readonly property bool pendingChange: !!win.gpu.pending && win.gpu.pending !== win.gpu.variant
        // Installed from the ISO with the Nvidia variant chosen: fetched after the first start
        readonly property bool fetching: !!win.gpu.origin && win.gpu.origin !== win.gpu.variant && !win.gpu.pending
        readonly property string after: win.gpu.pending || win.gpu.variant || "base"
        // The Nvidia variants: nvidia (current driver, RTX 20/GTX 16 and newer) and
        // nvidia-legacy (Nvidia's 580 driver for GTX 750/900/10, which 590+ dropped)
        readonly property bool onNvidia: win.gpu.variant === "nvidia" || win.gpu.variant === "nvidia-legacy"
        readonly property string legacyCard: ((win.gpu.cards || []).find(c => c.legacy) || {}).name || "Nvidia-kortet"
        function driverName(v) {
            return v === "nvidia-legacy" ? "Nvidias legacy-drivrutin" : v === "nvidia" ? "Nvidia-drivrutinerna" : "Grundvarianten";
        }
        function headline() {
            const g = win.gpu;
            if (fetching)
                return driverName(g.origin) + (g.origin === "nvidia" ? " hämtas" : " hämtas") + " i bakgrunden.";
            if (pendingChange)
                return g.pending === "base" ? "Nvidia-drivrutinerna tas bort när du startar om."
                    : driverName(g.pending) + (g.pending === "nvidia" ? " är nedladdade" : " är nedladdad") + " – starta om för att använda " + (g.pending === "nvidia" ? "dem." : "den.");
            if (g.variant === "nvidia-legacy")
                return g.nvidiaLegacy ? "Nvidias legacy-drivrutin (580) är installerad." : "Nvidias legacy-drivrutin är installerad, men den passar inte det här grafikkortet.";
            if (g.variant === "nvidia")
                return g.nvidiaSupported ? "Nvidia-drivrutinerna är installerade."
                    : g.nvidiaLegacy ? "Nvidia-drivrutinerna är installerade, men " + legacyCard + " behöver legacy-drivrutinen."
                    : g.hasNvidia ? "Nvidia-drivrutinerna är installerade, men de stöder inte det här kortet."
                    : "Nvidia-drivrutinerna är installerade, men datorn har inget Nvidia-kort.";
            if (g.nvidiaLegacy && !g.nvidiaSupported)
                return legacyCard + " behöver Nvidias legacy-drivrutin.";
            return g.hasNvidia ? "Nvidia-kortet kör med den öppna grunddrivrutinen." : "Du har redan rätt drivrutiner.";
        }
        function detail() {
            const g = win.gpu;
            if (fetching)
                return "Installationen valde dem efter ditt grafikkort. Du får en notis när de är klara – sedan räcker en omstart.";
            if (pendingChange)
                return "Vill du inte byta ändå: tryck Ångra. Den nuvarande varianten finns kvar i startmenyn.";
            if (g.variant === "nvidia-legacy")
                return g.nvidiaLegacy
                    ? "Allt är klart för spel. Drivrutinen uppdateras med goblin update. Nvidia ger 580-serien bara säkerhetsuppdateringar (till oktober 2028), inga förbättringar för nya spel."
                    : g.nvidiaSupported ? "Kortet klarar Nvidias nya drivrutin – byt till den för bäst stöd."
                    : "Ta bort den för ett renare system.";
            if (g.variant === "nvidia")
                return g.nvidiaSupported ? "Allt är klart för spel."
                    : g.nvidiaLegacy ? "Nvidias nya drivrutin stöder inte GTX 750/900/10 – byt till legacy-drivrutinen (580)."
                    : "De tar plats och lägger till Nvidia-inställningar vid start. Ta bort dem för ett renare system (ungefär 1 GB).";
            if (g.nvidiaLegacy && !g.nvidiaSupported)
                return "GTX 750/900/10-kort fungerar bara med Nvidias äldre 580-drivrutin – Nvidias nya stöder dem inte längre. Utan den kör kortet med den öppna drivrutinen: skrivbordet fungerar, men spel går mycket långsamt. Den laddas ner (bara skillnaden, ungefär 1 GB), används efter en omstart och uppdateras sedan med goblin update.";
            if (g.hasNvidia && !g.nvidiaSupported)
                return "Kortet är för gammalt för Nvidias drivrutiner för dagens Linux. Den öppna drivrutinen fungerar för skrivbordet, men ger lägre prestanda i spel.";
            if (g.hasNvidia)
                return "Skrivbordet fungerar, men spel går mycket bättre med Nvidias egna drivrutiner. De laddas ner (bara skillnaden, ungefär 1 GB) och används efter en omstart.";
            return "AMD och Intel använder de öppna drivrutinerna (Mesa), som redan finns i GOBLINCAKES. Inget behöver laddas ner.";
        }

        Column {
            id: gfxCol
            x: G.Norm.pageX(graphicsView.width)   // the centred page (norm 1)
            y: 32
            width: G.Norm.pageWidth(graphicsView.width)
            spacing: 14

            Text {
                text: "DITT GRAFIKKORT"
                color: "#8B98AD"
                font.family: "Chakra Petch"
                font.weight: Font.DemiBold
                font.pixelSize: G.Type.body
                font.letterSpacing: 2.5
            }

            Repeater {
                model: win.gpu.cards || []
                Rectangle {
                    G.Light {}
                    required property var modelData
                    width: gfxCol.width
                    height: 72
                    color: win.tile("#0E1420", false)
                    border.width: win.v2 ? 0 : 1
                    antialiasing: true   // a 1-unit border at 90–94 % is < 1 px: without this a side vanishes (22 Nov)
                    border.color: "#1E2A40"
                    Monogram {
                        id: cardMono
                        name: modelData.vendor === "nvidia" ? "Nvidia" : modelData.vendor === "amd" ? "AMD" : modelData.vendor === "intel" ? "Intel" : "?"
                        anchors { left: parent.left; leftMargin: 14; verticalCenter: parent.verticalCenter }
                    }
                    Text {
                        anchors { left: cardMono.right; leftMargin: 16; right: parent.right; rightMargin: 16; verticalCenter: parent.verticalCenter }
                        text: modelData.name
                        elide: Text.ElideRight
                        color: "#E6ECF5"
                        font.family: "IBM Plex Sans"
                        font.weight: Font.DemiBold
                        font.pixelSize: G.Type.body
                    }
                }
            }

            // Laptop with two cards: which one does what
            Rectangle {
                G.Light {}
                visible: !!win.gpu.hybrid
                width: gfxCol.width
                height: hybridText.height + 36
                color: win.tile("#0E1420", false)
                border.width: win.v2 ? 0 : 1
                antialiasing: true   // a 1-unit border at 90–94 % is < 1 px: without this a side vanishes (22 Nov)
                border.color: "#1E2A40"
                Text {
                    id: hybridText
                    x: 22
                    y: 18
                    width: parent.width - 44
                    wrapMode: Text.WordWrap
                    lineHeight: 1.15
                    color: "#8B98AD"
                    font.family: "IBM Plex Sans"
                    font.pixelSize: G.Type.small
                    textFormat: Text.StyledText
                    text: "<font color='#E6ECF5'><b>" + (win.gpu.laptop ? "Laptop" : "Dator") + " med två grafikkort.</b></font> "
                        + "Skrivbordet körs på det inbyggda kortet, som sparar ström. Spel från Steam, Lutris och Heroic startar på det kraftfulla "
                        + (win.gpu.dgpu === "nvidia" ? "Nvidia-kortet" : win.gpu.dgpu === "amd" ? "AMD-kortet" : "kortet")
                        + " (Inställningar → Spel på det kraftfulla grafikkortet). Andra program: högerklicka → Kör med dedikerat grafikkort."
                }
            }

            Item { width: 1; height: 10 }

            Text {
                text: "DRIVRUTINER"
                color: "#8B98AD"
                font.family: "Chakra Petch"
                font.weight: Font.DemiBold
                font.pixelSize: G.Type.body
                font.letterSpacing: 2.5
            }

            Rectangle {
                G.Light {}
                width: gfxCol.width
                height: driverCol.height + 40
                color: win.tile("#0E1420", false)
                border.width: win.v2 ? 0 : 1
                antialiasing: true   // a 1-unit border at 90–94 % is < 1 px: without this a side vanishes (22 Nov)
                border.color: graphicsView.pendingChange || graphicsView.switching ? accent.color : "#1E2A40"
                V2Edge { on: graphicsView.pendingChange || graphicsView.switching }

                Column {
                    id: driverCol
                    x: 22
                    y: 20
                    width: parent.width - 44
                    spacing: 14

                    Text {
                        width: parent.width
                        wrapMode: Text.WordWrap
                        color: "#E6ECF5"
                        font.family: "IBM Plex Sans"
                        font.weight: Font.DemiBold
                        font.pixelSize: G.Type.body
                        text: graphicsView.headline()
                    }
                    Text {
                        width: parent.width
                        wrapMode: Text.WordWrap
                        color: "#8B98AD"
                        font.family: "IBM Plex Sans"
                        font.pixelSize: G.Type.body
                        lineHeight: 1.15
                        text: graphicsView.detail()
                    }

                    // While switching: status + sliding bar
                    Column {
                        visible: graphicsView.switching
                        spacing: 8
                        Text {
                            text: win.gpuMessage || "Startar…"
                            color: "#E6ECF5"
                            font.family: "IBM Plex Sans"
                            font.pixelSize: G.Type.body
                        }
                        Rectangle {
                            width: 200
                            height: 3
                            color: "#12203A"
                            clip: true
                            Rectangle {
                                width: 48
                                height: parent.height
                                color: accent.color
                                SequentialAnimation on x {
                                    running: graphicsView.switching
                                    loops: Animation.Infinite
                                    NumberAnimation { from: -48; to: 200; duration: 1100; easing.type: Easing.InOutQuad }
                                }
                            }
                        }
                    }
                    Text {
                        visible: !graphicsView.switching && win.gpuMessage !== ""
                        text: win.gpuMessage
                        color: "#E6ECF5"
                        font.family: "IBM Plex Sans"
                        font.pixelSize: G.Type.body
                    }

                    Row {
                        visible: !graphicsView.switching
                        spacing: 12
                        FlatButton {
                            visible: !graphicsView.pendingChange && !graphicsView.fetching && win.gpu.variant === "base" && !!win.gpu.nvidiaSupported
                            primary: true
                            text: "Installera Nvidia-drivrutiner"
                            onClicked: { win.gpuMessage = ""; backend.switchVariant("nvidia"); }
                        }
                        FlatButton {
                            // GTX 750/900/10: Nvidia's 580 driver (goblincakes-nvidia-legacy)
                            visible: !graphicsView.pendingChange && !graphicsView.fetching && win.gpu.variant !== "nvidia-legacy"
                                     && !!win.gpu.nvidiaLegacy && !win.gpu.nvidiaSupported
                            primary: true
                            text: win.gpu.variant === "nvidia" ? "Byt till legacy-drivrutinen" : "Installera Nvidias legacy-drivrutin"
                            onClicked: { win.gpuMessage = ""; backend.switchVariant("nvidia-legacy"); }
                        }
                        FlatButton {
                            visible: !graphicsView.pendingChange && !graphicsView.fetching && win.gpu.variant === "nvidia-legacy" && !!win.gpu.nvidiaSupported
                            primary: true
                            text: "Byt till Nvidias nya drivrutin"
                            onClicked: { win.gpuMessage = ""; backend.switchVariant("nvidia"); }
                        }
                        FlatButton {
                            visible: !graphicsView.pendingChange && !graphicsView.fetching && graphicsView.onNvidia
                            primary: !win.gpu.hasNvidia
                            text: "Ta bort Nvidia-drivrutinerna"
                            onClicked: { win.gpuMessage = ""; backend.switchVariant("base"); }
                        }
                        FlatButton {
                            visible: graphicsView.pendingChange
                            primary: true
                            text: "Starta om nu"
                            onClicked: backend.reboot()
                        }
                        FlatButton {
                            visible: graphicsView.pendingChange
                            text: "Ångra"
                            onClicked: { win.gpuMessage = ""; backend.undoSwitch(); }
                        }
                    }
                }
            }

            // Secure Boot: Nvidia's and the Xbox controllers' drivers need Universal Blue's key, confirmed once
            Rectangle {
                G.Light {}
                visible: !!win.gpu.secureBoot && !win.gpu.keyEnrolled
                width: gfxCol.width
                height: sbCol.height + 40
                color: win.tile("#0E1420", false)
                border.width: win.v2 ? 0 : 1
                antialiasing: true   // a 1-unit border at 90–94 % is < 1 px: without this a side vanishes (22 Nov)
                border.color: "#1E2A40"
                Column {
                    id: sbCol
                    x: 22
                    y: 20
                    width: parent.width - 44
                    spacing: 12
                    Text {
                        text: "Secure Boot är påslaget"
                        color: "#E6ECF5"
                        font.family: "IBM Plex Sans"
                        font.weight: Font.DemiBold
                        font.pixelSize: G.Type.body
                    }
                    Text {
                        width: parent.width
                        wrapMode: Text.WordWrap
                        lineHeight: 1.15
                        color: "#8B98AD"
                        font.family: "IBM Plex Sans"
                        font.pixelSize: G.Type.body
                        text: win.gpu.keyFile
                            ? "Drivrutinerna för Nvidia och Xbox-handkontroller är signerade med Universal Blues nyckel, som datorn behöver godkänna en gång. Tryck på knappen, välj ett lösenord, och skriv det i den blå skärmen vid nästa start (Enroll MOK → Continue → Yes → lösenordet → Reboot)."
                            : "Drivrutinerna för Nvidia och Xbox-handkontroller är signerade med Universal Blues nyckel, som datorn behöver godkänna en gång. Öppna Grafik igen efter omstarten, så finns knappen här."
                    }
                    FlatButton {
                        visible: !!win.gpu.keyFile
                        text: "Godkänn nyckeln"
                        onClicked: backend.enrollKey()
                    }
                }
            }

            // Easy Anti-Cheat Linux v2 (Fortnite …): Epic's requirements, checked by goblincakes-anticheat
            Rectangle {
                G.Light {}
                id: acCard
                readonly property var checks: win.anticheat.checks || []
                readonly property bool checked: checks.length > 0
                readonly property bool busy: backend.anticheatBusy
                width: gfxCol.width
                height: acCol.height + 40
                color: win.tile("#0E1420", false)
                border.width: win.v2 ? 0 : 1
                antialiasing: true   // a 1-unit border at 90–94 % is < 1 px: without this a side vanishes (22 Nov)
                border.color: win.anticheat.restartPending ? accent.color : "#1E2A40"
                V2Edge { on: !!win.anticheat.restartPending }
                Column {
                    id: acCol
                    x: 22
                    y: 20
                    width: parent.width - 44
                    spacing: 14
                    Text {
                        width: parent.width
                        wrapMode: Text.WordWrap
                        text: "Easy Anti-Cheat v2 (Fortnite m.fl.)"
                        color: "#E6ECF5"
                        font.family: "IBM Plex Sans"
                        font.weight: Font.DemiBold
                        font.pixelSize: G.Type.body
                    }
                    Text {
                        width: parent.width
                        wrapMode: Text.WordWrap
                        lineHeight: 1.15
                        color: "#8B98AD"
                        font.family: "IBM Plex Sans"
                        font.pixelSize: G.Type.body
                        text: !acCard.checked
                            ? (acCard.busy ? "Kollar datorn…" : "Kunde inte kolla datorn. Prova goblin anticheat i terminalen.")
                            : win.anticheat.ready
                            ? "Datorn uppfyller Epics krav för det nya anti-fusket. Spelen finns inte för Linux än – kraven kan ändras när de kommer."
                            : win.anticheat.passed + " av " + win.anticheat.total + " klara. Epics nya anti-fusk för Linux kräver en signerad och låst dator. Spelen finns inte för Linux än – det här visar om datorn är redo när de kommer."
                    }
                    Text {
                        visible: !!win.anticheat.valve
                        width: parent.width
                        wrapMode: Text.WordWrap
                        lineHeight: 1.15
                        color: accent.errorBright
                        font.family: "IBM Plex Sans"
                        font.weight: Font.DemiBold
                        font.pixelSize: G.Type.body
                        text: "Steam Deck / Steam Machine: slå inte på Secure Boot – det kan göra enheten obrukbar. Valves firmware klarar inte Easy Anti-Cheat v2 än."
                    }

                    Column {
                        visible: acCard.checked
                        width: parent.width
                        spacing: 12
                        Repeater {
                            model: acCard.checks
                            delegate: Row {
                                required property var modelData
                                width: acCol.width
                                spacing: 14
                                Item {
                                    width: 22
                                    height: 22
                                    CheckSquare {
                                        visible: modelData.ok === true
                                        checked: true
                                    }
                                    Rectangle {
                                        visible: modelData.ok !== true
                                        anchors.fill: parent
                                        color: "transparent"
                                        border.width: 1
                                        antialiasing: true   // a 1-unit border at 90–94 % is < 1 px: without this a side vanishes (22 Nov)
                                        // v2: the "?" mark's edge light, as the empty tick box (dark vanished on the glass)
                                        border.color: modelData.ok === false ? accent.errorBright : win.v2 ? Qt.rgba(0.9, 0.93, 0.96, 0.42) : "#2A3852"
                                        Text {
                                            anchors.centerIn: parent
                                            text: modelData.ok === false ? "✕" : "?"
                                            color: modelData.ok === false ? accent.errorBright : "#8B98AD"
                                            font.family: "IBM Plex Sans"
                                            font.weight: Font.DemiBold
                                            font.pixelSize: G.Type.small
                                        }
                                    }
                                }
                                Column {
                                    width: parent.width - 36
                                    spacing: 3
                                    Row {
                                        spacing: 10
                                        Text {
                                            text: modelData.name
                                            color: "#E6ECF5"
                                            font.family: "IBM Plex Sans"
                                            font.weight: Font.Medium
                                            font.pixelSize: G.Type.body
                                        }
                                        Text {
                                            // Where it's fixed: in BIOS, or by GOBLINCAKES (Gör systemet redo)
                                            visible: modelData.ok === false && (modelData.fix || "") !== ""
                                            topPadding: 3
                                            text: modelData.fix === "bios" ? "BIOS"
                                                : modelData.fix === "system" ? "GOBLINCAKES" : "BIOS + GOBLINCAKES"
                                            color: accent.text
                                            font.family: "IBM Plex Mono"
                                            font.pixelSize: G.Type.meta
                                            font.letterSpacing: 1
                                        }
                                    }
                                    Text {
                                        width: parent.width
                                        wrapMode: Text.WordWrap
                                        lineHeight: 1.1
                                        text: modelData.text
                                        color: "#8B98AD"
                                        font.family: "IBM Plex Sans"
                                        font.pixelSize: G.Type.small
                                    }
                                }
                            }
                        }
                    }

                    Text {
                        visible: win.anticheatMessage !== "" || !!win.anticheat.restartPending
                        width: parent.width
                        wrapMode: Text.WordWrap
                        color: "#E6ECF5"
                        font.family: "IBM Plex Sans"
                        font.pixelSize: G.Type.small
                        text: backend.anticheatBusy && win.anticheatMessage !== "" ? win.anticheatMessage
                            : win.anticheat.restartPending ? "Starta om datorn för att ändringarna ska gälla."
                            : win.anticheatMessage
                    }
                    Text {
                        visible: acCard.checked && !win.anticheat.ready
                                 && acCard.checks.some(c => c.ok === false && (c.fix || "").indexOf("bios") >= 0)
                        width: parent.width
                        wrapMode: Text.WordWrap
                        lineHeight: 1.15
                        color: "#8B98AD"
                        font.family: "IBM Plex Sans"
                        font.pixelSize: G.Type.small
                        text: "BIOS = datorns inställningar, som du kommer till med Del eller F2 när datorn startar."
                    }

                    Row {
                        spacing: 12
                        FlatButton {
                            visible: !!win.anticheat.fixable && !win.anticheat.restartPending
                            enabledState: !acCard.busy
                            primary: true
                            text: "Gör systemet redo"
                            onClicked: { win.anticheatMessage = ""; backend.fixAnticheat(); }
                        }
                        FlatButton {
                            visible: !!win.anticheat.restartPending
                            primary: true
                            text: "Starta om nu"
                            onClicked: backend.reboot()
                        }
                        FlatButton {
                            enabledState: !acCard.busy
                            text: acCard.busy && !acCard.checked ? "Kollar…" : "Kolla igen"
                            onClicked: { win.anticheatMessage = ""; backend.refreshAnticheat(); }
                        }
                        FlatButton {
                            visible: !!win.anticheat.changed
                            enabledState: !acCard.busy
                            text: "Ångra ändringarna"
                            onClicked: { win.anticheatMessage = ""; backend.undoAnticheat(); }
                        }
                    }
                }
            }
        }
    }

    // ── Förinstallerat: show/hide the programs that come with GOBLINCAKES ──

    Flickable {
        id: systemView
        FastWheel { flick: systemView }
        visible: win.tab === "system"
        anchors { left: parent.left; leftMargin: win.v2 ? win.v2SideW : 0; right: parent.right; top: header.bottom; bottom: footer.top }
        contentHeight: sysCol.height + 64
        clip: true
        boundsBehavior: Flickable.StopAtBounds

        Column {
            id: sysCol
            x: G.Norm.pageX(systemView.width)   // the centred page (norm 1)
            y: 32
            width: G.Norm.pageWidth(systemView.width)
            spacing: 10

            FlatField {
                width: sysCol.width
                hint: "Sök bland programmen"
                onTextChanged: win.appFilter = text
            }

            Text {
                visible: win.systemApps.length === 0
                text: "Läser in programmen…"
                color: "#8B98AD"
                font.family: "IBM Plex Sans"
                font.pixelSize: G.Type.body
            }

            Repeater {
                model: win.systemApps.filter(a => !win.appFilter
                    || (a.name + " " + a.comment + " " + a.source).toLowerCase().includes(win.appFilter.toLowerCase()))
                Rectangle {
                    G.Light {}
                    id: appRow
                    required property var modelData
                    property bool shown: modelData.visible
                    width: sysCol.width
                    height: 64
                    color: win.tile("#0E1420", false)
                    border.width: win.v2 ? 0 : 1
                    antialiasing: true   // a 1-unit border at 90–94 % is < 1 px: without this a side vanishes (22 Nov)
                    border.color: "#1E2A40"
                    opacity: shown ? 1 : 0.6

                    Image {
                        id: appIcon
                        anchors { left: parent.left; leftMargin: 16; verticalCenter: parent.verticalCenter }
                        width: 32
                        height: 32
                        sourceSize.width: 64
                        sourceSize.height: 64
                        source: modelData.icon ? "image://icon/" + modelData.icon : ""
                        asynchronous: true
                    }
                    Column {
                        anchors { left: appIcon.right; leftMargin: 14; right: appSource.left; rightMargin: 12; verticalCenter: parent.verticalCenter }
                        spacing: 2
                        Text {
                            width: parent.width
                            elide: Text.ElideRight
                            text: modelData.name + (modelData.default ? "" : "  · dold från start")
                            color: "#E6ECF5"
                            font.family: "IBM Plex Sans"
                            font.weight: Font.DemiBold
                            font.pixelSize: G.Type.body
                        }
                        Text {
                            width: parent.width
                            elide: Text.ElideRight
                            visible: text !== ""
                            text: modelData.comment
                            color: "#8B98AD"
                            font.family: "IBM Plex Sans"
                            font.pixelSize: G.Type.small
                        }
                    }
                    Text {
                        id: appSource
                        anchors { right: appSwitch.left; rightMargin: 18; verticalCenter: parent.verticalCenter }
                        text: modelData.source
                        color: win.v2 ? "#8B98AD" : "#5C6880"   // v2: readable on the glass
                        font.family: "IBM Plex Mono"
                        font.pixelSize: G.Type.meta
                    }
                    ToggleSwitch {
                        id: appSwitch
                        anchors { right: parent.right; rightMargin: 16; verticalCenter: parent.verticalCenter }
                        on: appRow.shown
                        onToggled: {
                            appRow.shown = !appRow.shown;
                            backend.setAppVisible(appRow.modelData.id, appRow.shown);
                        }
                    }
                }
            }
        }
    }

    // ── Uppdatera: goblin update in a window ─────────────────

    Flickable {
        id: updateView
        FastWheel { flick: updateView }
        visible: win.tab === "update"
        anchors { left: parent.left; leftMargin: win.v2 ? win.v2SideW : 0; right: parent.right; top: header.bottom; bottom: footer.top }
        contentHeight: updCol.height + 64
        clip: true
        boundsBehavior: Flickable.StopAtBounds

        Column {
            id: updCol
            x: G.Norm.pageX(updateView.width)   // the centred page (norm 1)
            y: 32
            width: G.Norm.pageWidth(updateView.width)
            spacing: 14

            // Before the first run: what it does
            Text {
                visible: win.updateState === "idle"
                width: updCol.width
                wrapMode: Text.WordWrap
                lineHeight: 1.2
                color: "#8B98AD"
                font.family: "IBM Plex Sans"
                font.pixelSize: G.Type.body
                textFormat: Text.StyledText
                text: "Hämtar den senaste GOBLINCAKES-versionen och uppdaterar dina program (Flatpak), VS Code, Discord, AppImages som WowUp och Raider.IO, "
                    + "GE-Proton och firmware. Den nya GOBLINCAKES-versionen används efter en omstart – den förra finns kvar i startmenyn.<br><br>"
                    + "<font color='#E6ECF5'>Tryck Kolla efter uppdateringar</font> för att se vad som är nytt – det kollas också av sig själv när du loggar in. Inget hämtas förrän du trycker Uppdatera på en del eller Uppdatera allt. Systemet kan fråga efter ditt lösenord."
            }

            // Uppdatera och stäng av: what it does right now
            Rectangle {
                G.Light {}
                visible: win.poweroffShown
                width: updCol.width
                height: poweroffLabel.height + 28
                color: win.tile("#0E1420", false)
                border.width: win.v2 ? 0 : 1
                antialiasing: true   // a 1-unit border at 90–94 % is < 1 px: without this a side vanishes (22 Nov)
                border.color: win.poweroffRunning ? accent.color : win.poweroffState && win.poweroffState.phase === "failed" ? accent.errorBright : "#1E2A40"
                V2Edge { on: win.poweroffRunning || !!win.poweroffState && win.poweroffState.phase === "failed"; color: win.poweroffRunning ? accent.color : accent.errorBright }
                Text {
                    id: poweroffLabel
                    anchors { left: parent.left; right: parent.right; margins: 16; verticalCenter: parent.verticalCenter }
                    wrapMode: Text.WordWrap
                    lineHeight: 1.2
                    color: "#E6ECF5"
                    font.family: "IBM Plex Sans"
                    font.pixelSize: G.Type.body
                    textFormat: Text.StyledText
                    text: !win.poweroffState ? "" : (win.poweroffRunning ? "<font color='#8B98AD'>UPPDATERA OCH STÄNG AV</font><br>" : "")
                        + win.poweroffState.text
                        + (win.poweroffRunning && win.poweroffState.phase !== "countdown"
                           ? "<br><font color='#8B98AD'>Datorn stängs av när allt är klart – du kan stänga det här fönstret.</font>" : "")
                        + (win.poweroffState.failed && win.poweroffState.failed.length
                           ? "<br><font color='#8B98AD'>Gick inte att uppdatera: " + win.poweroffState.failed.join(", ") + "</font>" : "")
                }
            }

            // Result of "Kolla efter uppdateringar"
            Rectangle {
                G.Light {}
                visible: win.updateState === "idle" && win.checkState !== ""
                width: updCol.width
                // Whole pixels + antialiasing: at the start zoom (94 %) the 1 px bottom edge fell between two pixel
                // rows and vanished – the text's lineHeight 1.2 gives a fractional height (9 Nov, the user)
                height: Math.ceil(checkLabel.height) + 28
                antialiasing: true
                color: win.tile("#0E1420", false)
                border.width: win.v2 ? 0 : 1
                border.color: win.checkFound ? "#3FB950" : "#1E2A40"
                V2Edge { on: win.checkFound; color: "#3FB950" }
                Text {
                    id: checkLabel
                    anchors { left: parent.left; right: parent.right; margins: 16; verticalCenter: parent.verticalCenter }
                    wrapMode: Text.WordWrap
                    lineHeight: 1.2
                    color: "#E6ECF5"
                    font.family: "IBM Plex Sans"
                    font.pixelSize: G.Type.body
                    text: win.checkState === "checking" ? "Kollar efter uppdateringar…" : win.checkText
                }
            }

            // One row per part with something new, each updated on its own
            Repeater {
                model: win.updateState === "idle" && win.checkState === "done" ? checkParts : null
                Rectangle {
                    G.Light {}
                    required property string part
                    required property string title
                    required property string detail
                    width: updCol.width
                    height: Math.max(64, partText.height + 24)
                    color: win.tile("#0E1420", false)
                    border.width: win.v2 ? 0 : 1
                    antialiasing: true   // a 1-unit border at 90–94 % is < 1 px: without this a side vanishes (22 Nov)
                    border.color: "#1E2A40"
                    Column {
                        id: partText
                        anchors { left: parent.left; leftMargin: 16; right: partButton.left; rightMargin: 16
                                  verticalCenter: parent.verticalCenter }
                        spacing: 2
                        Text {
                            text: title
                            color: "#E6ECF5"
                            font.family: "IBM Plex Sans"
                            font.weight: Font.DemiBold
                            font.pixelSize: G.Type.body
                        }
                        Text {
                            width: parent.width
                            wrapMode: Text.WordWrap
                            text: detail
                            color: "#8B98AD"
                            font.family: "IBM Plex Sans"
                            font.pixelSize: G.Type.small
                        }
                    }
                    FlatButton {
                        id: partButton
                        anchors { right: parent.right; rightMargin: 12; verticalCenter: parent.verticalCenter }
                        visible: !win.poweroffRunning
                        text: "Uppdatera"
                        onClicked: win.startUpdate(part)
                    }
                }
            }

            // Progress
            Text {
                visible: win.updateState !== "idle"
                text: win.updateState === "done" ? "KLART" : win.updateTitle.toUpperCase()
                color: "#8B98AD"
                font.family: "Chakra Petch"
                font.weight: Font.DemiBold
                font.pixelSize: G.Type.body
                font.letterSpacing: 2.5
            }
            Rectangle {
                G.Light {}
                visible: win.updateState !== "idle"
                width: updCol.width
                height: 12
                color: win.tile("#0E1420", false)
                border.width: win.v2 ? 0 : 1
                antialiasing: true   // a 1-unit border at 90–94 % is < 1 px: without this a side vanishes (22 Nov)
                border.color: "#1E2A40"
                Rectangle {
                    x: 1
                    y: 1
                    height: parent.height - 2
                    width: Math.max(0, (parent.width - 2) * (win.updateState === "done" ? 1 : win.updateFrac))
                    color: win.updateState === "done" && !win.updateOk ? accent.error : accent.color
                    Behavior on width { NumberAnimation { duration: 250 } }
                }
            }
            Text {
                visible: win.updateState === "running"
                width: updCol.width
                elide: Text.ElideRight
                text: win.updateStatus || "…"
                color: "#8B98AD"
                font.family: "IBM Plex Mono"
                font.pixelSize: G.Type.label
            }

            Item { width: 1; height: 8; visible: updateResults.count > 0 }

            // What was updated
            Text {
                visible: updateResults.count > 0
                text: "UPPDATERAT"
                color: "#8B98AD"
                font.family: "Chakra Petch"
                font.weight: Font.DemiBold
                font.pixelSize: G.Type.body
                font.letterSpacing: 2.5
            }
            Repeater {
                model: updateResults
                Rectangle {
                    G.Light {}
                    required property string name
                    required property bool ok
                    required property string summary
                    width: updCol.width
                    height: Math.max(56, resultText.height + 28)
                    color: win.tile("#0E1420", false)
                    border.width: win.v2 ? 0 : 1
                    antialiasing: true   // a 1-unit border at 90–94 % is < 1 px: without this a side vanishes (22 Nov)
                    border.color: ok ? "#1E2A40" : accent.error
                    V2Edge { on: !ok; color: accent.error }
                    ResultMark {
                        id: resultMark
                        anchors { left: parent.left; leftMargin: 16; verticalCenter: parent.verticalCenter }
                        ok: parent.ok
                        size: 24
                    }
                    Text {
                        id: resultName
                        anchors { left: resultMark.right; leftMargin: 16; verticalCenter: parent.verticalCenter }
                        width: 190
                        elide: Text.ElideRight
                        text: name
                        color: "#E6ECF5"
                        font.family: "IBM Plex Sans"
                        font.weight: Font.DemiBold
                        font.pixelSize: G.Type.body
                    }
                    Text {
                        id: resultText
                        anchors { left: resultName.right; leftMargin: 12; right: parent.right; rightMargin: 16; verticalCenter: parent.verticalCenter }
                        wrapMode: Text.WordWrap
                        text: summary
                        color: "#8B98AD"
                        font.family: "IBM Plex Sans"
                        font.pixelSize: G.Type.body
                    }
                }
            }

            Item { width: 1; height: 8; visible: updateNews.count > 0 }

            // What's new in the downloaded GOBLINCAKES version
            Text {
                visible: updateNews.count > 0
                text: "NYTT I GOBLINCAKES"
                color: "#8B98AD"
                font.family: "Chakra Petch"
                font.weight: Font.DemiBold
                font.pixelSize: G.Type.body
                font.letterSpacing: 2.5
            }
            Rectangle {
                G.Light {}
                visible: updateNews.count > 0
                width: updCol.width
                height: newsCol.height + 32
                color: win.tile("#0E1420", false)
                border.width: win.v2 ? 0 : 1
                antialiasing: true   // a 1-unit border at 90–94 % is < 1 px: without this a side vanishes (22 Nov)
                border.color: "#1E2A40"
                Column {
                    id: newsCol
                    x: 20
                    y: 16
                    width: parent.width - 40
                    spacing: 8
                    Repeater {
                        model: updateNews
                        Row {
                            required property string text
                            width: newsCol.width
                            spacing: 10
                            Text {
                                text: parent.text.startsWith("Fedora:") ? " " : "•"
                                color: accent.text
                                font.family: "IBM Plex Sans"
                                font.pixelSize: G.Type.small
                            }
                            Text {
                                width: newsCol.width - 20
                                wrapMode: Text.WordWrap
                                text: parent.text
                                color: parent.text.startsWith("Fedora:") ? "#8B98AD" : "#E6ECF5"
                                font.family: "IBM Plex Sans"
                                font.pixelSize: G.Type.small
                            }
                        }
                    }
                }
            }
        }
    }

    // Scroll bars for the lists above (shown only when a list is longer than the window)
    FlatScrollBar { flick: chooser }
    FlatScrollBar { flick: progressView }
    FlatScrollBar { flick: tweaksView }
    FlatScrollBar { flick: graphicsView }
    FlatScrollBar { flick: updateView }
    FlatScrollBar { flick: systemView }
    FlatScrollBar { flick: dashView }

    // ── Footer (G.Footer: the text and the buttons at the page's edges; norm 1) ──

    G.Footer {
        id: footer
        anchors { left: parent.left; leftMargin: win.v2 ? win.v2SideW : 0; right: parent.right; bottom: parent.bottom }
        color: win.v2 ? win.softColor : "#0B1018"   // v2: the menu's tone, its line only without the glass
        divider: !win.v2   // v2: no line above the foot, also in Platt (the user 12 Dec – recipe rule 1)

        info: Text {
            width: parent.width
            elide: Text.ElideRight
            visible: win.tab !== "apps" || win.page === "choose"
            text: win.tab === "system" ? "Gäller direkt och bara för dig. Avinstallera helt med knappen till höger."
                : win.tab === "update"
                    ? (win.updateState === "done" && win.updateReboot ? "Den nya versionen används efter en omstart."
                       : win.updateState === "running" ? "Uppdaterar…" : "Samma sak som goblin update i terminalen.")
                : win.tab === "graphics" ? "Bytet frågar efter ditt lösenord."
                : win.tab === "windows" ? "Sparas av sig själv. Använd = rutorna och fönstren på plats nu."
                : win.tab === "dashboard" ? (dashView.status || "Sparas av sig själv. Gäller nästa gång dashboarden öppnas.")
                : win.tab === "kids" ? (kidsView.status || (kidsView.canStart ? "Sparas av sig själv. Starta med knappen, goblin barn eller Barnläge i AppGrid."
                                                            : "Lägg till spel och en PIN-kod – sedan kan barnläget startas."))
                : win.tab === "tweaks" ? "Ändringar gäller direkt. Systeminställningar frågar efter ditt lösenord."
                : win.chosenCount === 0 && win.removeCount === 0 ? "Inget valt"
                : [win.chosenCount === 0 ? "" : win.chosenCount === 1 ? "1 program valt" : win.chosenCount + " program valda",
                   win.removeCount === 0 ? "" : win.removeCount + " avinstalleras"].filter(t => t).join(" · ")
            color: "#8B98AD"
            font.family: "IBM Plex Sans"
            font.pixelSize: G.Type.body
        }

        actions: [
            FlatButton {
                visible: win.tab === "apps" && win.page === "choose"
                text: "Hoppa över"
                onClicked: win.finish()
            },
            FlatButton {
                visible: win.tab === "apps" && win.page === "choose"
                primary: true
                enabledState: win.chosenCount > 0 || win.removeCount > 0
                text: win.removeCount === 0 ? "Installera" : win.chosenCount === 0 ? "Avinstallera" : "Verkställ"
                onClicked: win.startInstall()
            },
            FlatButton {
                visible: win.tab === "apps" && win.page === "done"
                text: "Tillbaka"
                onClicked: win.goBack()
            },
            FlatButton {
                visible: win.tab === "apps" && win.page !== "choose"
                primary: true
                enabledState: win.page === "done"
                text: "Klar"
                onClicked: win.finish()
            },
            FlatButton {
                visible: win.tab === "windows" && !!windowsView.layout
                text: "Använd"
                onClicked: { windowsView.status = "Ordnar fönstren…"; backend.useLayout(windowsView.layout.name, false); }
            },
            FlatButton {
                visible: win.tab === "windows" && !!windowsView.layout
                primary: true
                text: "Öppna hela layouten"
                onClicked: { windowsView.status = "Ordnar fönstren och startar programmen…"; backend.useLayout(windowsView.layout.name, true); }
            },
            FlatButton {
                visible: win.tab === "dashboard"
                text: "Öppna dashboarden"
                onClicked: backend.openDashboard()
            },
            FlatButton {
                visible: win.tab === "kids"
                primary: true
                enabledState: kidsView.canStart
                text: "Starta barnläget"
                onClicked: { backend.startKids(); win.finish(); }
            },
            FlatButton {
                visible: win.tab === "system"
                text: "Avinstallera program…"
                onClicked: backend.openRemover()
            },
            FlatButton {
                visible: win.tab === "update" && win.poweroffRunning
                text: "Avbryt avstängningen"
                onClicked: backend.cancelPoweroff()
            },
            FlatButton {
                // Waits for a version being built, updates everything, turns the computer off (24 Oct, the user's wish)
                visible: win.tab === "update" && win.updateState !== "running" && !win.poweroffRunning
                text: "Uppdatera och stäng av"
                onClicked: backend.startPoweroff()
            },
            FlatButton {
                visible: win.tab === "update" && win.updateState === "idle" && !win.poweroffRunning
                primary: !win.checkFound && !win.checkStaged
                enabledState: win.checkState !== "checking"
                text: win.checkState === "checking" ? "Kollar…" : "Kolla efter uppdateringar"
                onClicked: { win.checkState = "checking"; backend.checkUpdates(); }
            },
            FlatButton {
                // Only when there is something to update (a check found it), or again after a run
                visible: win.tab === "update" && !win.poweroffRunning && (win.updateState === "done" || (win.updateState === "idle" && win.checkFound))
                primary: !(win.updateState === "done" && win.updateReboot)
                text: win.updateState === "done" ? "Uppdatera igen" : "Uppdatera allt"
                onClicked: win.startUpdate("")
            },
            FlatButton {
                visible: win.tab === "update" && ((win.updateState === "done" && win.updateReboot)
                                                   || (win.updateState === "idle" && win.checkStaged))
                primary: true
                text: "Starta om nu"
                onClicked: backend.reboot()
            },
            FlatButton {
                visible: win.tab !== "apps"
                primary: win.tab !== "update" && win.tab !== "kids"
                // Not while apps are installing or the system is updating
                enabledState: win.page !== "install" && win.updateState !== "running"
                text: "Stäng"
                onClicked: win.finish()
            }
        ]
    }
}
