// Goblin AI: chat with free AI services. Flat, square, in the GOBLINCAKES palette.
// Backend: /usr/bin/goblin-ai ("backend").
import QtQuick
import "../qml/Goblin" as G
import "../qml/Goblin/glass.js" as Glass
import QtQuick.Window
import QtQuick.Dialogs

Window {
    G.Backdrop { visible: !win.glassOn }   // Stil: Levande – the soft background (qml/Goblin); the glass instead when it is on (as dashboard/MainV2.qml)
    id: win

    // A 1440p screen draws a little bigger – the same rule as G.Zoom in the other windows (docs/ux/norm.md 2,
    // 22 Nov): 1 + 0.5 × (height/1080 − 1), at most 1.3; 1 when Plasma or the user already scales
    readonly property real screenFactor: Math.abs(Screen.devicePixelRatio - 1) > 0.01 ? 1
        : Math.max(1, Math.min(1.3, 1 + 0.5 * (Screen.height / 1080 - 1)))
    width: 1320 * uiScale * screenFactor
    height: 860 * uiScale * screenFactor
    minimumWidth: 1000 * uiScale * screenFactor
    minimumHeight: 600 * uiScale * screenFactor
    visible: !startQuick && !startHidden  // started for the quick box only: the window comes with the answer
    onActiveChanged: backend.setWindowActive(active)
    onVisibleChanged: backend.setWindowVisible(visible)
    title: "Goblin AI"
    // real glass (6 Dec): see-through, KWin blurs what lies behind (backend.realGlass); else dark as before
    color: backend.realGlass ? "transparent" : "#07090D"
    onScreenChanged: backend.screenMoved()
    // v2 in Levande: the picture glass (backend.glass – the window's screen's), darkened, behind all; with real glass
    // only the tone (real: the picture hidden)
    G.V2Glass { id: glassBg; on: win.glassOn; real: backend.realGlass; source: backend.glass }   // qml/Goblin since GoblinShare v2
    // Running terminals (the TERMINAL tab) end with the window: the first close only warns
    property bool closeAnyway: false
    onClosing: close => {
        if (terminals.count() > 0 && !closeAnyway) {
            close.accepted = false;
            closeAnyway = true;
            closeAgain.restart();
            toast.show("Terminalerna avslutas när fönstret stängs – stäng igen för att stänga ändå");
            return;
        }
        Qt.quit();
    }
    Timer { id: closeAgain; interval: 5000; onTriggered: win.closeAnyway = false }

    property string view: backend.hasKeys ? "chat" : "settings"
    // The layout (1 Nov, the user's wish – the sketch "Goblin AI – skiss ny layout"): boxes KAKAN, PROJEKT,
    // KOMMANDON and MODELLER left of the big box with the tabs SVAR · CHATTAR · LÄR DIG KODA · INSTÄLLNINGAR;
    // on a standing screen (portrait) the boxes are a row above it. Square corners, the accent only.
    readonly property bool portrait: zoomRoot.height > zoomRoot.width
    // Goblin AI v2 (5 Dec, the user: "i samma look som v2 dashboard har"): the menu at the left (V2Side.qml), the
    // top bar (v2Top) and in Stil: Levande the glass – the views themselves as Klassisk. Config → Goblin AI.
    readonly property bool v2: backend.uiLook === "v2"
    // Config can switch while the window is open: the pages only v2 has (Projekt, Kommandon, Modeller) → Svar
    onV2Changed: if (!v2 && ["projects", "commands", "models"].indexOf(view) >= 0) view = "chat"
    readonly property bool glassWanted: v2 && typeof look !== "undefined" && !!look && look.living === true
    onGlassWantedChanged: backend.wantGlass(glassWanted)
    readonly property bool glassOn: glassWanted && (backend.realGlass || backend.glass !== "")
    // Glasets toning (Config → Utseende, 6 Dec): every dark tone over the glass follows the chosen coverage
    function glassA(b) { return Glass.a(b, typeof look !== "undefined" ? look : null); }
    readonly property color softColor: glassOn ? Qt.rgba(0.043, 0.063, 0.094, win.glassA(0.42)) : "#0B1018"   // as Dashboard v2
    readonly property int v2SideW: portrait ? 64 : 260   // a standing window: the menu's icons only
    readonly property int v2TopH: 56
    function openFolderMenu(row, f) { folderMenu.openAt(row, f); }
    function addFolder() { addFolderDialog.open(); }
    // a /command pressed (KOMMANDON – the box, and v2's page): run it, or write it in the input when it needs more
    function useCommand(c) {
        view = "chat";
        if (c.args) {
            input.text = "/" + c.name + " ";
            input.cursorPosition = input.text.length;
            input.forceActiveFocus();
        } else {
            runCommand("/" + c.name);
        }
    }
    // v2 on the glass (the user 5 Dec: "Tona ner det mörka, inget mörkare än vänstra delen på dashboarden"): the
    // pages' dark fills see-through – a page's ground (#0B1018) clear, a card or a hover (#0E1420) a faint lift, a
    // field or code (#07090D) a little of the menu's tone, never as dark as it; the frames' lines faint. Else as given.
    function fill(c) {
        if (!glassOn)
            return c;
        return c === "#0B1018" ? "transparent" : c === "#0E1420" ? Qt.rgba(0.9, 0.93, 0.96, 0.04)
             : c === "#07090D" ? Qt.rgba(0.043, 0.063, 0.094, win.glassA(0.3)) : c;
    }
    function line(c) { return glassOn ? Qt.rgba(0.9, 0.93, 0.96, 0.08) : c; }
    // a box over the rest (a folder's menu, the screenshot menu, KVOT …): tight on the glass, else what lies under
    // shows through (the user's picture 5 Dec – the folder menu over the chat)
    function solid(c) { return glassOn ? "#131B28" : c; }
    property bool shownOnce: !startQuick
    // the size the window last had (maximized or not) – hidden or minimized doesn't change it: a question from outside
    // (a notice, Fråga Kakan) brings it back as it was; show() alone gave the normal size (the user 9 Dec)
    property bool wasMaximized: true
    onVisibilityChanged: {
        if (visibility === Window.Maximized || visibility === Window.FullScreen)
            wasMaximized = true;
        else if (visibility === Window.Windowed)
            wasMaximized = false;
    }
    readonly property int gap: 10
    readonly property int sideWidth: 330   // the boxes' column (lying screen)
    readonly property int rowHeight: 300   // the boxes' row (standing screen)
    readonly property string ai: backend.aiName || "Goblin AI"  // the AI's name (Inställningar → Namn), Goblin AI by default
    readonly property string aiGen: /[A-Z]{2}$/.test(ai) ? ai + ":s" : /[sxz]$/i.test(ai) ? ai : ai + "s"   // Swedish genitive: Goblin AI:s, Kakans
    // INSTÄLLNINGAR in groups (5 Dec, the user: "dela upp istället för att ha en enda lång lista") – the one shown
    property string settingsGroup: backend.hasKeys ? "kakan" : "tjanster"
    onViewChanged: if (view === "settings" && !backend.hasKeys) settingsGroup = "tjanster"   // first: a key
    property string settingsJump: ""       // a section to show when INSTÄLLNINGAR opens (Kakan, Lokal AI …)
    property string attachment: ""
    property var pendingSave: null // {index, seg} while the "save as" dialog is open
    property string pendingImage: "" // the picture being saved with "Spara som…"
    property bool pictureMode: false // the Skapa bild button: the words go straight to the picture
    property string editPicture: ""  // Ändra den här (23 Dec): the picture the words change, while pictureMode is on
    onPictureModeChanged: if (!pictureMode) editPicture = ""

    readonly property var examples: [
        "Rätta stavningen i en fil",
        "Ge mig ett recept på kanelbullar",
        "Varför startar inte Steam?",
        "Hur mycket diskutrymme har jag kvar?"
    ]

    // What a small mark under an answer does (♥, 👎): floats above it, outside the row's layout – a text that grew
    // on hover made the wrapping row jump away from the mouse and back (30 Oct)
    component HoverHint: Rectangle {
        G.Light {}
        property bool shown
        property alias text: hintText.text
        visible: shown
        z: 10
        x: 0
        y: -height - 4
        width: hintText.implicitWidth + 16
        height: 24
        color: "#0B1018"
        border.width: 1
        antialiasing: true   // a 1-unit border at 90–94 % is < 1 px: without this a side vanishes (22 Nov)
        border.color: "#1E2A40"
        Text {
            id: hintText
            anchors.centerIn: parent
            color: "#E6ECF5"
            font.family: "IBM Plex Sans"
            font.pixelSize: G.Type.small
        }
    }

    // Which model is best in its group (BÄST, BÄST TILL KOD, SNABBAST …), see goblinai.model_choices
    component ModelTag: Rectangle {
        property string tag
        visible: tag !== ""
        width: tagText.implicitWidth + 10
        height: 16
        color: "transparent"
        border.width: 1
        antialiasing: true   // a 1-unit border at 90–94 % is < 1 px: without this a side vanishes (22 Nov)
        border.color: tag === "SNABBAST" ? "#2A3852" : accent.color
        Text {
            id: tagText
            anchors.centerIn: parent
            text: parent.tag
            color: parent.tag === "SNABBAST" ? "#8B98AD" : accent.text
            font.family: "Chakra Petch"
            font.weight: Font.DemiBold
            font.pixelSize: G.Type.meta
            font.letterSpacing: 1
        }
    }

    // What the AI did for a question, step by step (the work loop, 25 Oct): ✓ done, ✗ failed, ■ stopped,
    // – a limit, a moving mark while it runs. Live in the footer while it works, foldable over the answer after.
    component StepList: Column {
        id: stepList
        property var steps: []
        spacing: 4
        Repeater {
            model: stepList.steps
            Row {
                id: stepRow
                required property var modelData
                spacing: 8
                width: stepList.width
                Text {
                    width: 14
                    text: ({ ok: "✓", fel: "✗", stopp: "■", "gräns": "–" })[stepRow.modelData.state] || "›"
                    color: stepRow.modelData.state === "fel" || stepRow.modelData.state === "stopp" ? accent.errorBright
                         : stepRow.modelData.state === "run" ? accent.text : "#8B98AD"
                    font.family: "IBM Plex Mono"
                    font.pixelSize: G.Type.small
                    SequentialAnimation on opacity {
                        running: stepRow.modelData.state === "run"
                        loops: Animation.Infinite
                        NumberAnimation { from: 1; to: 0.3; duration: 600 }
                        NumberAnimation { from: 0.3; to: 1; duration: 600 }
                    }
                }
                Text {
                    width: stepList.width - 22
                    text: stepRow.modelData.text
                          + (stepRow.modelData.secs !== undefined ? "  ·  " + stepRow.modelData.secs.toLocaleString(Qt.locale("sv_SE"), "f", 1) + " s" : "")
                          + (stepRow.modelData.note ? "  ·  " + stepRow.modelData.note : "")
                    color: stepRow.modelData.state === "run" ? "#E6ECF5" : "#8B98AD"
                    wrapMode: Text.Wrap
                    maximumLineCount: 2
                    elide: Text.ElideRight
                    font.family: "IBM Plex Sans"
                    font.pixelSize: G.Type.small
                }
            }
        }
    }

    // The button's text: "Automatiskt" or the chosen model (the part after the service id)
    function modelName(choice) {
        if (!choice)
            return "Automatiskt";
        const items = JSON.parse(backend.modelChoices);
        const hit = items.find(i => i.id === choice);
        return hit ? hit.name : choice.slice(choice.indexOf(":") + 1);
    }

    // A picture (by its name): attached pictures are shown and sent to the AI as pictures
    function isImage(path) {
        return /\.(png|jpe?g|webp|gif|bmp)$/i.test(path || "");
    }
    function fileUrl(path) {
        return path.startsWith("file:") ? path : "file://" + path;
    }

    function send(override) {
        const text = override !== undefined ? override : input.text;
        if (pictureMode) {
            if (text.trim() === "")
                return;
            if (override === undefined)
                remember(text);
            if (editPicture !== "")
                backend.editImage(text, editPicture);
            else if (backend.canDraw)
                backend.createImage(text);
            else
                backend.drawChatGPT(text); // only ChatGPT can draw here
            input.text = "";
            pictureMode = false;
            return;
        }
        if (backend.busy || (text.trim() === "" && attachment === ""))
            return;
        if (override === undefined)
            remember(text);
        backend.send(text, attachment);
        input.text = "";
        attachment = "";
    }

    // Rita i ChatGPT (23 Oct, the user's wish): the description as a new chat in the ChatGPT app
    function sendChatGPT() {
        if (input.text.trim() === "")
            return;
        remember(input.text);
        backend.drawChatGPT(input.text);
        input.text = "";
        pictureMode = false;
    }

    // ── The input like a terminal (26 Oct, the user's wish: like Claude Code) ──
    // ↑/↓ = what was typed before (on the first/last line), Ctrl+R = search in it, / = commands.

    property var history: []          // oldest first, also from earlier sessions (backend.inputHistory)
    property int historyIndex: -1     // -1 = the line being written
    property string historyDraft: ""  // that line, back with ↓ after the newest
    property bool historySearch: false
    property int popupIndex: 0
    property bool popupClosed: false  // Esc: the list stays closed until the text changes
    property bool modelsAsked: false

    function remember(text) {
        text = text.trim();
        historyIndex = -1;
        if (text === "")
            return;
        history = history.filter(t => t !== text).concat([text]).slice(-500);
        backend.addHistory(text);
    }

    function recall(step) {
        if (step < 0) {
            if (historyIndex < 0) {
                historyDraft = input.text;
                historyIndex = history.length - 1;
            } else if (historyIndex > 0) {
                historyIndex--;
            } else {
                return;
            }
            input.text = history[historyIndex];
        } else {
            historyIndex++;
            if (historyIndex >= history.length) {
                historyIndex = -1;
                input.text = historyDraft;
            } else {
                input.text = history[historyIndex];
            }
        }
        input.cursorPosition = input.text.length;
        popupClosed = true;  // a remembered "/modell …" must not open the list
    }

    // å/ä/ö optional: /lar, /hjalp, /skarmbild, /sok and /installningar work too
    function plain(t) {
        return t.toLowerCase().replace(/[åä]/g, "a").replace(/ö/g, "o").replace(/é/g, "e");
    }

    readonly property var ownCommands: JSON.parse(backend.daily).map((d, i) => ({
        name: d.name.toLowerCase().trim().split(/\s+/).join("-"), note: "egen knapp – " + d.text, button: i }))
    readonly property var commands: [
        { name: "ny", note: "nytt samtal", aliases: ["new", "clear"] },
        { name: "bild", note: "skapa en bild – skriv vad den ska visa", args: true, hidden: !backend.canDraw && !backend.chatgpt },
        { name: "modell", note: "byt modell – t.ex. /modell claude", args: true },
        { name: "sök", note: "sök på nätet – med en fråga söker den direkt", args: true, hidden: !backend.canSearch },
        { name: "bifoga", note: "bifoga en fil" },
        { name: "skärmbild", note: "ta en skärmbild och bifoga den", args: true },
        { name: "projekt", note: "byt projekt – utan namn: lämna projektet", args: true },
        { name: "lär", note: "lärläget Lär dig koda, på eller av" },
        { name: "minne", note: "vad Goblin AI kommer ihåg om dig" },
        { name: "claude", note: "skicka senaste svaret till Claude Code – /claude fråga = bara läsa, svaret kommer hit", args: true, hidden: !backend.claude },
        { name: "laga", note: "laga felen i " + win.aiGen + " senaste rapport – hon börjar om med bara rapporten och koden (dina egna tillägg och skript)" },
        { name: (reserveInfo.commands || {}).fast || "haiku", reserve: "fast", args: true, hidden: reserveInfo.on !== true || !reserveInfo.helper,
          note: "fråga " + (reserveInfo.fast || "") + " (ditt abonnemang) – utan fråga: försök igen med den förra" },
        { name: (reserveInfo.commands || {}).strong || "sonnet", reserve: "strong", args: true, hidden: reserveInfo.on !== true || !reserveInfo.helper,
          note: "fråga " + (reserveInfo.strong || "") + " (ditt abonnemang) – utan fråga: försök igen med den förra" },
        { name: "planering", note: "planera flera saker – jag frågar ett steg i taget (vad, när), sedan kör jag planen", aliases: ["plan", "uppdrag"] },
        { name: "testa", note: "Claudes testlistor – /testa visar dem, /testa <nr>, /testa stopp", args: true },
        { name: "pdf", note: "spara senaste svaret som PDF" },
        { name: "word", note: "spara senaste svaret som Word" },
        { name: "terminal", note: "en terminal här i fönstret – /terminal <kommando> kör det i den", args: true, hidden: !hasWeb },
        { name: "inställningar", note: "inställningar och AI-tjänster", aliases: ["settings"] },
        { name: "hjälp", note: "alla kommandon", aliases: ["help", "?"] }
    ].filter(c => !c.hidden).concat(onlyCommands).concat(ownCommands)
    // /wiki, /wcl … <fråga>: only those tools for the question (goblinai.ONLY_COMMANDS)
    readonly property var onlyCommands: JSON.parse(backend.onlyCommands).map(c => ({
        name: c.name, note: c.note + " (snabbare)", args: true, only: true }))

    function findCommand(word) {
        const w = plain(word);
        return commands.find(c => plain(c.name) === w || (c.aliases || []).indexOf(w) >= 0) || null;
    }

    function commandArgs(name) {
        if (name === "modell")
            return [{ arg: "auto", note: "Automatiskt – GOBLINCAKES väljer" }].concat(
                JSON.parse(backend.modelChoices).filter(m => m.name !== "").map(m => ({ arg: m.name, note: m.group || m.note || "" })));
        if (name === "projekt")
            return win.projects.map(p => ({ arg: p.name, note: p.id === backend.currentProject ? "valt nu" : "" }));
        if (name === "skärmbild")
            return [{ arg: "skärm", note: "skärmen där muspekaren är" }, { arg: "båda", note: "båda skärmarna" },
                    { arg: "område", note: "dra en ruta – Esc avbryter" }];
        return [];
    }

    // The list above the input: commands, their choices, or (Ctrl+R) what was typed before
    readonly property var popupItems: {
        const t = input.text;
        if (popupClosed || view !== "chat")
            return [];
        if (historySearch) {
            const q = t.toLowerCase();
            return history.slice().reverse().filter(h => h.toLowerCase().indexOf(q) >= 0).slice(0, 30)
                .map(h => ({ fill: h, label: h.split("\n")[0], note: "" }));
        }
        if (!t.startsWith("/") || t.indexOf("\n") >= 0)
            return [];
        const space = t.indexOf(" ");
        if (space < 0) {
            const w = plain(t.slice(1));
            return commands.filter(c => plain(c.name).startsWith(w))
                .map(c => ({ fill: "/" + c.name, label: "/" + c.name, note: c.note, args: !!c.args }));
        }
        const c = findCommand(t.slice(1, space));
        if (!c || !c.args)
            return [];
        const w = plain(t.slice(space + 1).trim());
        const rank = a => { const p = plain(a.arg); return p === w ? 0 : p.startsWith(w) ? 1 : 2; };
        return commandArgs(c.name).filter(a => plain(a.arg).indexOf(w) >= 0)
            .sort((a, b) => rank(a) - rank(b))
            .map(a => ({ fill: "/" + c.name + " " + a.arg, label: a.arg, note: a.note }));
    }

    function takePopup(item, run) {
        if (historySearch) {
            historySearch = false;
            input.text = item.fill;
            input.cursorPosition = input.text.length;
            popupClosed = true;
        } else if (run) {
            runCommand(item.fill);
        } else {
            input.text = item.fill + (item.args ? " " : "");
            input.cursorPosition = input.text.length;
        }
        input.forceActiveFocus();
    }

    function submit() {
        if (input.text.trim().startsWith("/") && !pictureMode && runCommand(input.text))
            return;
        send();
    }

    // Keys in the input. Shift+Enter = a new line (not accepted: the TextEdit writes it).
    function inputKey(event) {
        const ctrl = event.modifiers & Qt.ControlModifier;
        const enter = event.key === Qt.Key_Return || event.key === Qt.Key_Enter;
        const items = popupItems;
        const n = items.length;
        if (event.key === Qt.Key_R && ctrl) {
            if (!historySearch) {
                historyDraft = input.text;
                historySearch = true;
                input.text = "";
            } else if (n) {
                popupIndex = Math.min(popupIndex + 1, n - 1);  // Ctrl+R again: one older
            }
            event.accepted = true;
            return;
        }
        if (event.key === Qt.Key_Escape) {
            if (historySearch) {
                historySearch = false;
                input.text = historyDraft;
                input.cursorPosition = input.text.length;
                popupClosed = true;
            } else if (n) {
                popupClosed = true;
            } else if (modelMenu.visible || shotMenu.visible) {
                modelMenu.visible = shotMenu.visible = false;
            } else if (backend.stoppable) {
                backend.stop();
            }
            event.accepted = true;
            return;
        }
        if (n && !(event.modifiers & Qt.ShiftModifier)) {
            const i = Math.min(popupIndex, n - 1);
            if (event.key === Qt.Key_Up || event.key === Qt.Key_Down) {
                popupIndex = (i + (event.key === Qt.Key_Up ? n - 1 : 1)) % n;
                event.accepted = true;
                return;
            }
            if (event.key === Qt.Key_Tab || enter) {
                takePopup(items[i], enter);
                event.accepted = true;
                return;
            }
        }
        if (enter) {
            if (event.modifiers & Qt.ShiftModifier)
                return;
            if (historySearch) {  // nothing matched: keep the words, out of the search
                historySearch = false;
                popupClosed = true;
            } else {
                submit();
            }
            event.accepted = true;
            return;
        }
        if (historySearch || ctrl || !history.length)
            return;
        const caret = input.cursorRectangle;
        if (event.key === Qt.Key_Up && caret.y < 1) {
            recall(-1);
            event.accepted = true;
        } else if (event.key === Qt.Key_Down && historyIndex >= 0 && caret.y + caret.height >= input.contentHeight - 1) {
            recall(1);
            event.accepted = true;
        }
    }

    // A /command: done here, nothing is sent. False = not a command (sent as a question).
    function runCommand(text) {
        const m = text.trim().match(/^\/(\S+)\s*([\s\S]*)$/);
        const c = m ? findCommand(m[1]) : null;
        if (!c)
            return false;
        const arg = m[2].trim();
        remember(text);
        input.text = "";
        popupClosed = false;
        if (c.button !== undefined) {
            if (backend.busy)
                toast.show("Vänta tills svaret är klart.");
            else
                backend.runButton(c.button);
            return true;
        }
        if (c.reserve) {  // /haiku, /sonnet (Kakans reserv)
            if (backend.busy)
                toast.show("Vänta tills svaret är klart.");
            else
                backend.sendReserve(c.reserve, arg);
            return true;
        }
        if (c.only) {
            if (arg === "")
                toast.show("Skriv frågan efter /" + c.name + ", t.ex. /wiki när grundades Metallica?");
            else if (backend.busy)
                toast.show("Vänta tills svaret är klart.");
            else
                backend.sendOnly(c.name, arg);
            return true;
        }
        switch (c.name) {
        case "ny":
            backend.newConversation();
            view = backend.hasKeys ? "chat" : "settings";
            break;
        case "bild":
            if (arg === "") {
                pictureMode = !pictureMode;
            } else {
                pictureMode = true;
                send(arg);
            }
            break;
        case "modell": {
            if (arg === "") {
                modelMenu.visible = true;
                backend.refreshModels();
                break;
            }
            if (["auto", "automatiskt"].indexOf(plain(arg)) >= 0) {
                backend.setModel("");
                toast.show("Modell: Automatiskt");
                break;
            }
            const w = plain(arg);
            const items = JSON.parse(backend.modelChoices).filter(i => i.name !== "");
            const hit = items.find(i => plain(i.name) === w || plain(i.id) === w)
                     || items.find(i => plain(i.name).indexOf(w) >= 0 || plain(i.id).indexOf(w) >= 0);
            if (hit) {
                backend.setModel(hit.id);
                toast.show("Modell: " + hit.name);
            } else {
                toast.show("Hittade ingen modell som heter " + arg + " – skriv /modell för listan.");
            }
            break;
        }
        case "sök":
            if (arg !== "") {
                backend.setSearchNext(true);
                send(arg);
            } else {
                backend.setSearchNext(!backend.searchNext);
                toast.show(backend.searchNext ? "Nästa fråga söker på nätet." : "Sök på nätet är av.");
            }
            break;
        case "bifoga":
            openDialog.open();
            break;
        case "skärmbild": {
            const scope = { "skarm": "screen", "den": "screen", "bada": "all", "alla": "all", "omrade": "region", "valj": "region" }[plain(arg.split(/\s+/)[0])];
            if (arg === "" || !scope)
                shotMenu.visible = true;
            else
                backend.takeScreenshot(scope);
            break;
        }
        case "projekt": {
            if (arg === "") {
                backend.selectProject("");
                view = backend.hasKeys ? "chat" : "settings";
                toast.show("Utanför projekten.");
                break;
            }
            const w = plain(arg);
            const hit = win.projects.find(p => plain(p.name) === w) || win.projects.find(p => plain(p.name).indexOf(w) >= 0);
            if (hit) {
                backend.selectProject(hit.id);
                view = backend.hasKeys ? "chat" : "settings";
            } else {
                toast.show("Hittade inget projekt som heter " + arg + ".");
            }
            break;
        }
        case "lär":
            if (view === "learn") {
                view = "chat";
            } else {
                view = "learn";
                learnSetup = !course;
                if (course && !learnModuleId)
                    openModule(course.current);
            }
            break;
        case "minne":
            view = "settings";
            settings.jump(memCard);
            break;
        case "claude": {
            const index = latestAnswer();
            if (index < 0)
                toast.show("Det finns inget svar att skicka än.");
            else
                backend.sendClaude(index, ["fraga", "las", "ask"].indexOf(plain(arg)) >= 0 ? "ask" : "fix");
            break;
        }
        case "testa":
            backend.startTest(arg);
            break;
        case "planering":
            backend.startPlan();
            break;
        case "laga":
            if (backend.busy)
                toast.show("Vänta tills svaret är klart.");
            else
                backend.laga();
            break;
        case "pdf":
        case "word":
            saveLatest(c.name === "word");
            break;
        case "terminal":
            openTerminal("", arg);
            break;
        case "inställningar":
            view = "settings";
            break;
        case "hjälp":
            input.text = "/";  // the list shows every command
            input.cursorPosition = 1;
            break;
        }
        return true;
    }

    // /pdf and /word: the latest answer, like "Spara som…" under it
    function latestAnswer() {
        for (let i = chatModel.count - 1; i >= 0; i--) {
            const m = JSON.parse(chatModel.get(i).msg);
            if (m.role === "assistant" && !m.stopped)
                return i;
        }
        return -1;
    }

    function saveLatest(word) {
        const index = latestAnswer();
        if (index < 0) {
            toast.show("Det finns inget svar att spara än.");
            return;
        }
        pendingPdf = index;
        const name = backend.pdfName(index);
        savePdfDialog.selectedNameFilter.index = word ? 1 : 0;
        savePdfDialog.selectedFile = word ? name.replace(/\.pdf$/, ".docx") : name;
        savePdfDialog.open();
    }

    function reload() {
        chatModel.clear();
        for (const m of JSON.parse(backend.messages))
            chatModel.append({ "msg": JSON.stringify(m) });
    }

    ListModel { id: chatModel }

    Component.onCompleted: {
        backend.wantGlass(glassWanted);
        backend.setWindowVisible(visible);
        reload();
        history = JSON.parse(backend.inputHistory());
        if (!startQuick && !startHidden)
            showMaximized();  // starts maximized (1 Nov, the user's wish)
        backend.refreshModels();  // MODELLER shows them at once
        backend.refreshQuota();
    }

    // ── The boxes' data (1 Nov) ──
    readonly property var folders: JSON.parse(backend.folders)
    // MODELLER: [{header} | a model with inMemory and a short note], as the model menu lists them
    readonly property var modelRows: {
        const loaded = (localStatus.loaded || []).map(n => n.replace(/:latest$/, ""));
        const out = [];
        let last = null;
        for (const m of JSON.parse(backend.modelChoices)) {
            const group = m.group || "Allmänt";
            if (group !== last) {
                out.push({ header: group });
                last = group;
            }
            const local = m.group === "Lokal AI";
            const parts = (m.note || "").split(" · ");
            const short = !m.id ? "väljer åt dig" : local ? (parts[0].indexOf("GB") >= 0 ? parts[0] : "")
                        : parts[0];
            out.push({ id: m.id, name: m.name, note: m.note, inMemory: local && loaded.indexOf(m.name.replace(/:latest$/, "")) >= 0,
                       short: (m.tag && m.tag !== "BÄST" ? m.tag.toLowerCase() + " · " : "") + short });
        }
        return out;
    }
    readonly property var quotaServices: (JSON.parse(backend.quota).services || []).filter(s => (s.windows || []).length > 0 || s.error)
    Timer {  // the quota widget saves a new one every 5 minutes; the local models in memory change too
        interval: 60000
        repeat: true
        running: win.active
        onTriggered: {
            backend.refreshQuota();
            backend.refreshLocal();
        }
    }

    function openTab(v) {
        if (v === "terminal") {
            view = "terminal";
            if (!termLoader.active)
                termLoader.active = true;  // the page opens the first shell itself
            else if (termTabs.count === 0)
                terminals.request("", "");
            else
                termLoader.item.focusTerminal();
        } else if (v === "learn") {
            view = "learn";
            learnSetup = !course;
            if (course && !learnModuleId)
                openModule(course.current);
        } else {
            view = v;
        }
    }
    // TERMINAL (1 Nov): a new tab in a folder, with a command or a plain shell
    // TerminalView rolls the logo in (~2 s) while the page loads – every first load (the user 5 Dec: "starta direkt
    // när man startar terminal … det ser hela tiden ut som att något händer"); the text says what starts
    property string termIntro: "Startar terminalen …"
    // 16 Dec (the user: Claude Code's update always counted "at the next start"): behind the first loading box
    // Claude Code/Codex is updated before it starts (backend.prepareAi, once per program while Goblin AI runs);
    // termHold keeps the box up and the tab waits in termWaiting. Later tabs (no box) start at once.
    property bool termHold: false
    property var termWaiting: null
    function openTerminal(folder, command) {
        view = "terminal";
        const helper = !command ? "" : command === backend.aiCommand("codex") ? "codex"
                                     : command === backend.aiCommand("claude") ? "claude" : "";
        if (!termLoader.active) {
            termIntro = /codex/i.test(command || "") ? "Startar Codex …" : /claude/i.test(command || "") ? "Startar Claude Code …"
                                                                                                : "Startar terminalen …";
            if (helper && !termHold && backend.prepareAi(helper)) {
                termHold = true;
                terminals.hold(true);
                termWaiting = { "folder": folder || "", "command": command };
                termLoader.active = true;
                return;
            }
        }
        if (termHold) {   // another tab asked for while the box waits: after it
            termWaiting = { "folder": termWaiting.folder, "command": termWaiting.command, "next": termWaiting.next || [] };
            termWaiting.next.push({ "folder": folder || "", "command": command || "" });
            return;
        }
        terminals.request(folder || "", command || "");
        termLoader.active = true;
    }
    Connections {
        target: backend
        function onAiUpdateText(text) { win.termIntro = text; }
        function onAiUpdateDone() {
            const w = win.termWaiting;
            win.termWaiting = null;
            win.termHold = false;
            terminals.hold(false);
            if (!w)
                return;
            terminals.request(w.folder, w.command);
            for (const n of (w.next || []))
                terminals.request(n.folder, n.command);
        }
    }
    // INSTÄLLNINGAR at a section (the avatar in KAKAN → "kakan", Hantera … in MODELLER → "lokal")
    function openSettings(section) {
        view = "settings";
        settingsJump = "";
        settingsJump = section || "";
    }

    property int dailyPick: -1          // the button whose model list is open (-2 = the new one)
    property string dailyNewModel: ""   // the model for the one being added

    Connections {
        target: backend
        function onConversationChanged() {
            win.reload();
            win.view = "chat";
        }
        function onMessageAdded(json) {
            chatModel.append({ "msg": json });
            messagesView.positionViewAtEnd();
        }
        function onMessageUpdated(index, json) {
            chatModel.set(index, { "msg": json });
        }
        function onPendingQuestion(text) {
            input.text = text;
            win.view = "chat";
        }
        function onClaudeTerminal(folder, command) {  // Skicka till Claude (2 Nov): Claude Code in a TERMINAL tab
            win.openTerminal(folder, command);
        }
        function onScreenshotReady(path) {
            win.attachment = path;
            win.view = "chat";
            input.forceActiveFocus();
        }
        function onNotice(text) {
            toast.show(text);
        }
        function onShowQuietly() {  // under spel: shown, not raised over the game or focused (the KWin script places it)
            if (!win.visible && (!win.shownOnce || win.wasMaximized))
                win.showMaximized();
            else if (!win.visible)
                win.showNormal();
            win.shownOnce = true;
        }
        function onRaiseWindow() {
            if (!win.shownOnce || win.wasMaximized)
                win.showMaximized();  // started for the quick box only: the first time maximized too
            else
                win.showNormal();
            win.shownOnce = true;
            win.raise();
            win.requestActivate();
        }
        function onKeyTested(id, ok, message) {
            const r = Object.assign({}, win.keyResults);
            r[id] = message;
            win.keyResults = r;
        }
        function onLocalProgress(text, fraction) {
            win.localText = text;
            win.localFraction = fraction;
        }
        function onLocalDone(ok, message) {
            win.localText = message;
            win.localFraction = -1;
            win.localError = !ok;
        }
        function onImageProgress(text, fraction) {
            win.imageText = text;
            win.imageFraction = fraction;
        }
        function onImageDone(ok, message) {
            win.imageText = message;
            win.imageFraction = -1;
            win.imageError = !ok;
        }
        function onVoiceProgress(text, fraction) { win.voiceText = text; }
        function onVoiceDone(ok, message) { win.voiceText = message; win.voiceError = !ok; }
        function onQuickShow() { quick.open(); }
    }

    // Kakan's voice (goblincakes-voice, step 9 E): installed, running, what she learned
    readonly property var voiceStatus: JSON.parse(backend.voice || "{}")
    property string voiceText: ""
    property bool voiceError: false
    property bool voiceRemoving: false

    // Pictures on this computer (goblincakes-image): status, models
    readonly property var imageStatus: JSON.parse(backend.image || "{}")
    readonly property var helpers: JSON.parse(backend.helpers || "{}")  // Skicka vidare (2 Nov)
    // Kakans reserv (punkt 17, 7 Nov): {helper, program, on (true/false/null), fast, strong, ask, commands}
    readonly property var reserveInfo: JSON.parse(backend.reserve || "{}")
    property string imagePlace: ""
    property string imageText: ""
    property real imageFraction: -1
    property bool imageError: false
    property bool imageRemoving: false
    property var imageVariant: ({})  // model -> the size picked in the window

    property var keyResults: ({})
    // Local AI (Ollama): status, places and suggestions from goblincakes-ollama
    readonly property var local: JSON.parse(backend.local || "{}")
    readonly property var localStatus: local.status || {}
    property string localPlace: ""
    property string localText: ""
    property real localFraction: -1
    property bool localError: false
    property bool localMoving: false
    property bool localRemoving: false
    property var rolePick: ({})  // role -> the model picked in the window
    function gb(n) { return (Math.round(n * 10) / 10).toString().replace(".", ",") + " GB"; }

    // Learning mode (view "learn"): the course, the open module and the last run per task
    readonly property var learnState: JSON.parse(backend.learnState)
    readonly property var course: learnState.course
    property bool learnSetup: false        // choosing goal/tracks (also "Ändra mål")
    property var learnModule: null
    property string learnModuleId: ""
    property var learnRuns: ({})           // task id -> {ok, output, message}
    property string learnBusyText: ""
    property string testTask: ""           // "Jag kan redan det här": the task that is the test
    property string pickGoal: ""
    property var pickTracks: []
    property string pickLevel: "nybörjare"
    property string pickOrder: "local-only"
    function openModule(id) {
        learnModuleId = id;
        learnModule = id ? JSON.parse(backend.learnModule(id)) : null;
    }
    function reloadModule() { if (learnModuleId) openModule(learnModuleId); }
    Connections {
        target: backend
        function onLearnResult(taskId, json) {
            const r = Object.assign({}, win.learnRuns);
            r[taskId] = JSON.parse(json);
            win.learnRuns = r;
            if (r[taskId].ok && win.testTask === taskId)
                win.testTask = "";
            win.reloadModule();
        }
        function onLearnBusy(text) { win.learnBusyText = text; }
        function onLearnChanged() {
            if (win.course && !win.learnModuleId)
                win.openModule(win.course.current);
            else
                win.reloadModule();
        }
    }

    // Projects: the sidebar list, the chosen one and the one being edited (view "project")
    readonly property var projects: JSON.parse(backend.projects)
    readonly property var project: projects.find(p => p.id === backend.currentProject) || null
    property bool choosingTemplate: false
    property bool removingProject: false
    function editProject(change) {
        if (!win.project)
            return;
        const p = JSON.parse(JSON.stringify(win.project));
        change(p);
        backend.saveProject(JSON.stringify(p));
    }

    // The dialogs load KDE's style, which switches the whole program to native text – drawn small and
    // then zoomed (zoomRoot) that gives coloured, blurry letters. Back to Qt's own text right away.
    FileDialog {
        id: projectFileDialog
        title: "Fast fil i projektet"
        onVisibleChanged: backend.sharpText()
        onAccepted: {
            const path = backend.localPath(selectedFile.toString());
            win.editProject(p => { if (p.files.indexOf(path) < 0) p.files.push(path); });
        }
    }
    FolderDialog {
        id: addFolderDialog
        title: "Lägg till en projektmapp"
        onVisibleChanged: backend.sharpText()
        onAccepted: backend.addFolder(selectedFolder.toString())
    }
    FolderDialog {
        id: projectFolderDialog
        title: "Mapp för projektets filer"
        onVisibleChanged: backend.sharpText()
        onAccepted: {
            const path = backend.localPath(selectedFolder.toString());
            win.editProject(p => { p.folder = path; });
        }
    }

    FileDialog {
        id: openDialog
        title: "Bifoga en textfil, bild eller PDF"
        onVisibleChanged: backend.sharpText()
        onAccepted: win.attachment = selectedFile.toString()
    }

    FileDialog {
        id: avatarDialog
        title: "Välj en bild som avatar"
        onVisibleChanged: backend.sharpText()
        nameFilters: ["Bilder (*.png *.jpg *.jpeg *.webp *.gif *.bmp)"]
        onAccepted: backend.setAvatar(selectedFile.toString())
    }

    FileDialog {
        id: avatarThinkingDialog
        title: "Välj en bild som tänkande avatar"
        onVisibleChanged: backend.sharpText()
        nameFilters: ["Bilder (*.png *.jpg *.jpeg *.webp *.gif *.bmp)"]
        onAccepted: backend.setAvatarThinking(selectedFile.toString())
    }

    FileDialog {
        id: saveImageDialog
        title: "Spara bilden som"
        onVisibleChanged: backend.sharpText()
        fileMode: FileDialog.SaveFile
        nameFilters: ["Bilder (*.png *.jpg *.webp)"]
        onAccepted: if (win.pendingImage) backend.saveImageAs(win.pendingImage, selectedFile.toString())
    }

    property int pendingPdf: -1  // the answer being saved as a PDF
    FileDialog {
        id: savePdfDialog
        title: "Spara svaret som"
        onVisibleChanged: backend.sharpText()
        fileMode: FileDialog.SaveFile
        nameFilters: ["PDF (*.pdf)", "Word (*.docx)", "OpenDocument – LibreOffice (*.odt)", "Text (*.txt)", "Markdown (*.md)"]
        onAccepted: if (win.pendingPdf >= 0)
            backend.savePdf(win.pendingPdf, selectedFile.toString(),
                            selectedNameFilter.extensions.length ? selectedNameFilter.extensions[0] : "pdf")
    }

    FileDialog {
        id: saveDialog
        title: "Spara som"
        onVisibleChanged: backend.sharpText()
        fileMode: FileDialog.SaveFile
        onAccepted: if (win.pendingSave) backend.saveFileAs(win.pendingSave.index, win.pendingSave.seg, selectedFile.toString())
    }

    // ── Quick question (Meta+§): a small box like KDE's search – the window opens with the answer ──

    Window {
        id: quick
        title: "Goblin AI – snabbfråga"  // the KWin script goblincakes-windows places it by this title
        flags: Qt.FramelessWindowHint | Qt.WindowStaysOnTopHint
        width: 680 * uiScale
        height: quickBox.height * uiScale
        color: "#0B1018"
        property bool wasActive: false

        property bool picking: false  // the model list is open (Tab or a click on the model)
        property int pickIndex: 0
        onPickIndexChanged: {  // keep the highlighted one in view (rows are 34 px)
            const y = pickIndex * 34;
            if (y < quickPicks.contentY)
                quickPicks.contentY = y;
            else if (y + 34 > quickPicks.contentY + quickPicks.height)
                quickPicks.contentY = y + 34 - quickPicks.height;
        }
        readonly property var picks: JSON.parse(backend.modelChoices).filter(i => i.name !== "")

        function togglePicking() {
            picking = !picking;
            if (picking) {
                backend.refreshModels();
                pickIndex = Math.max(0, picks.findIndex(i => i.id === backend.model));
            }
            quickInput.forceActiveFocus();
        }
        function pick(i) {
            if (i >= 0 && i < picks.length)
                backend.setModel(picks[i].id);
            picking = false;
            quickInput.forceActiveFocus();
        }

        property var clip: ({})  // what was copied (backend.clipboard), sent along unless removed

        function open() {
            quickInput.text = "";
            quickNote.text = "";
            picking = false;
            histIndex = -1;
            clip = {};
            wasActive = false;
            quickRise.restart();   // Stil: Levande – the box comes in softly (still in Platt and under a game)
            show();
            raise();
            requestActivate();
            quickInput.forceActiveFocus();
        }
        // ↑/↓: the same history as the window (one line here – a question of several lines comes as one)
        property int histIndex: -1
        property string histDraft: ""
        function recall(step) {
            const h = win.history;
            if (!h.length)
                return;
            if (step < 0) {
                if (histIndex < 0) {
                    histDraft = quickInput.text;
                    histIndex = h.length - 1;
                } else if (histIndex > 0) {
                    histIndex--;
                }
                quickInput.text = h[histIndex].replace(/\s*\n\s*/g, " ");
            } else {
                if (histIndex < 0)
                    return;
                histIndex++;
                if (histIndex >= h.length) {
                    histIndex = -1;
                    quickInput.text = histDraft;
                } else {
                    quickInput.text = h[histIndex].replace(/\s*\n\s*/g, " ");
                }
            }
            quickInput.cursorPosition = quickInput.text.length;
        }
        function dismiss() {
            hide();
            if (!win.visible && !backend.busy)  // only started for the box
                Qt.quit();
        }
        function ask() {
            const text = quickInput.text.trim();
            if (text === "" && !clip.kind)
                return;
            if (!backend.quickSend(text, JSON.stringify(clip))) {
                quickNote.text = "Goblin AI svarar redan på något – vänta en stund.";
                return;
            }
            win.remember(text);
            histIndex = -1;
            hide();
            if (win.visible)
                win.view = "chat";
        }
        onActiveChanged: {
            if (active && !wasActive)  // the clipboard can only be read with the focus (Wayland)
                clip = JSON.parse(backend.clipboard());
            if (active)
                wasActive = true;
            else if (wasActive && visible)
                dismiss();
        }
        Component.onCompleted: if (startQuick) open()

        // Like the window's input (26 Oct): the words above, ❯ and the blinking block, ↑/↓ = earlier questions
        // Stil: Levande (5 Dec, the user: "den är helt oskinnad och inte fått levande") – the soft background and the
        // light from above as the other windows, a short fade and rise when it opens, the accent line on the chosen row
        Rectangle {
            id: quickBox
            readonly property bool living: typeof look !== "undefined" && !!look && look.living === true
            readonly property bool moving: typeof look !== "undefined" && !!look && look.motion === true
            width: quick.width / uiScale
            scale: uiScale  // 80 % like the window (goblin-ai main())
            transformOrigin: Item.TopLeft
            height: quickCol.height + 28
            // v2 (5 Dec, choice A): a tight tone as Dashboard v2's menu, no frame – a thin accent line on top instead
            color: win.v2 ? "#111923" : living ? "transparent" : "#0B1018"   // Levande: G.Backdrop's tone shows through
            border.width: win.v2 ? 0 : 2
            antialiasing: true   // a 1-unit border at 90–94 % is < 1 px: without this a side vanishes (22 Nov)
            border.color: accent.color
            G.Backdrop { visible: !win.v2 }
            G.Light {}
            Rectangle { visible: win.v2; width: parent.width; height: 2; color: accent.color }
            ParallelAnimation {
                id: quickRise
                running: false
                NumberAnimation { target: quickCol; property: "opacity"; from: quickBox.moving ? 0 : 1; to: 1; duration: 180; easing.type: Easing.OutCubic }
                NumberAnimation { target: quickCol; property: "y"; from: quickBox.moving ? 20 : 14; to: 14; duration: 220; easing.type: Easing.OutCubic }
            }

            Column {
                id: quickCol
                x: 18
                y: 14
                width: parent.width - 36
                spacing: 10

                Item {
                    width: parent.width
                    height: win.v2 ? 30 : quickModel.height
                    // v2: her picture and name before the model
                    Row {
                        id: quickWho
                        visible: win.v2
                        width: visible ? implicitWidth + 14 : 0
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 10
                        Avatar32 {}
                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: backend.aiName || "Goblin AI"
                            color: "#E6ECF5"
                            font.family: "IBM Plex Sans"
                            font.weight: Font.DemiBold
                            font.pixelSize: G.Type.body
                        }
                    }
                    TextAction {
                        id: quickModel
                        x: quickWho.width
                        anchors.verticalCenter: parent.verticalCenter
                        chip: win.v2
                        on: quick.picking
                        text: win.modelName(backend.model).toLowerCase() + " ▾"
                        onClicked: quick.togglePicking()
                    }
                    Text {
                        id: quickHelp
                        anchors { right: parent.right; left: quickModel.right; leftMargin: 22; verticalCenter: win.v2 ? parent.verticalCenter : undefined }
                        horizontalAlignment: Text.AlignRight
                        elide: Text.ElideLeft
                        text: quick.picking ? "↑↓ välj · enter använder · esc tillbaka"
                                            : "enter frågar · ↑ tidigare · tab modell · esc stänger"
                        color: "#5C6880"
                        font.family: "IBM Plex Mono"
                        font.pixelSize: G.Type.meta
                    }
                }

                Rectangle { visible: !win.v2; width: parent.width; height: 1; color: accent.color }

                Item {
                    width: parent.width
                    height: quickInput.height + (win.v2 ? 24 : 0)
                    Rectangle {   // v2: the field, as the window's input
                        visible: win.v2
                        anchors.fill: parent
                        color: Qt.rgba(0.9, 0.93, 0.96, 0.05)
                        Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 2; color: accent.color }
                    }
                    Text {
                        id: quickMark
                        x: win.v2 ? 14 : 0
                        anchors.verticalCenter: parent.verticalCenter
                        text: "❯"
                        color: accent.text
                        font: quickInput.font
                    }
                    TextInput {
                        id: quickInput
                        anchors { left: quickMark.right; leftMargin: 12; right: parent.right; rightMargin: win.v2 ? 14 : 0; verticalCenter: parent.verticalCenter }
                        clip: true
                        color: "#E6ECF5"
                        selectionColor: accent.color
                        selectedTextColor: accent.on
                        font.family: "IBM Plex Mono"
                        font.pixelSize: 18
                        cursorDelegate: BlockCaret { edit: quickInput }
                        Keys.onReturnPressed: quick.picking ? quick.pick(quick.pickIndex) : quick.ask()
                        Keys.onEnterPressed: quick.picking ? quick.pick(quick.pickIndex) : quick.ask()
                        Keys.onEscapePressed: quick.picking ? quick.picking = false : quick.dismiss()
                        Keys.onTabPressed: quick.togglePicking()
                        Keys.onUpPressed: quick.picking ? quick.pickIndex = Math.max(0, quick.pickIndex - 1) : quick.recall(-1)
                        Keys.onDownPressed: quick.picking ? quick.pickIndex = Math.min(quick.picks.length - 1, quick.pickIndex + 1) : quick.recall(1)
                        Text {
                            visible: quickInput.text === ""
                            text: "fråga " + (backend.aiName || "Goblin AI").toLowerCase() + "…"
                            color: "#5C6880"
                            font: quickInput.font
                        }
                    }
                }

                Rectangle { visible: !win.v2; width: parent.width; height: 1; color: accent.color }

                Text {
                    id: quickNote
                    visible: text !== ""
                    color: accent.errorBright
                    font.family: "IBM Plex Mono"
                    font.pixelSize: G.Type.meta
                }
                // What was copied: goes along with the question (× = not)
                Row {
                    visible: !!quick.clip.kind
                    width: parent.width
                    spacing: 10
                    Image {
                        visible: quick.clip.kind === "image"
                        anchors.verticalCenter: parent.verticalCenter
                        source: visible ? win.fileUrl(quick.clip.path) : ""
                        sourceSize.height: 48
                        height: 48
                        fillMode: Image.PreserveAspectFit
                    }
                    Text {
                        width: parent.width - 40 - (quick.clip.kind === "image" ? 100 : 0)
                        anchors.verticalCenter: parent.verticalCenter
                        elide: Text.ElideRight
                        maximumLineCount: 1
                        text: quick.clip.kind === "image" ? "📋  Bilden du kopierade följer med"
                              : "📋  Urklipp följer med: " + (quick.clip.text || "").replace(/\s+/g, " ")
                        color: "#8B98AD"
                        font.family: "IBM Plex Mono"
                        font.pixelSize: G.Type.small
                    }
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: "×"
                        color: clipX.containsMouse ? "#E6ECF5" : "#8B98AD"
                        font.pixelSize: 18
                        MouseArea {
                            id: clipX
                            anchors.fill: parent
                            anchors.margins: -6
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: { quick.clip = {}; quickInput.forceActiveFocus(); }
                        }
                    }
                }

                // The model list (Tab): ↑/↓ and Enter, or a click
                Flickable {
                    id: quickPicks
                    visible: quick.picking
                    width: parent.width
                    height: Math.min(contentHeight, 8 * 34)
                    contentHeight: quickPickCol.height
                    clip: true
                    boundsBehavior: Flickable.StopAtBounds
                    Column {
                        id: quickPickCol
                        width: parent.width
                        Text {
                            visible: backend.modelsLoading && quick.picks.length <= 1
                            text: "Hämtar modellerna…"
                            color: "#8B98AD"
                            font.family: "IBM Plex Sans"
                            font.pixelSize: G.Type.small
                        }
                        Repeater {
                            model: quick.picks
                            Item {
                                id: qp
                                required property var modelData
                                required property int index
                                readonly property bool chosen: modelData.id === backend.model
                                width: quickPickCol.width
                                height: 34
                                readonly property bool hot: quick.pickIndex === index || qpArea.containsMouse
                                // the colour only on the chosen row and the one under the mouse/arrows – no "transparent" ground:
                                // such rows cut holes through the box on the real screen (the user 6 Dec: the model list
                                // see-through over WoW; offscreen it looked right)
                                readonly property color ground: win.v2 ? (chosen ? accent.dim : Qt.rgba(0.9, 0.93, 0.96, 0.07)) : "#1A2438"
                                Rectangle {
                                    anchors.fill: parent
                                    visible: qp.chosen && win.v2 || qp.hot
                                    color: qp.ground
                                }
                                G.Light { hovered: !win.v2 && qp.hot }
                                // v2: the accent line on the left for the chosen one and the one under the mouse/arrows (as the tiles)
                                Rectangle { visible: qp.chosen || (win.v2 && qp.hot); width: 3; height: parent.height; color: accent.color }
                                Text {
                                    anchors { left: parent.left; leftMargin: 12; verticalCenter: parent.verticalCenter }
                                    text: qp.modelData.name + (qp.modelData.group ? "   " : "")
                                    color: qp.chosen ? accent.text : "#E6ECF5"
                                    font.family: "IBM Plex Sans"
                                    font.weight: qp.chosen ? Font.DemiBold : Font.Normal
                                    font.pixelSize: G.Type.body
                                    ModelTag {
                                        id: qpTag
                                        tag: qp.modelData.tag || ""
                                        anchors { left: parent.right; verticalCenter: parent.verticalCenter }
                                    }
                                    Text {
                                        anchors { left: qpTag.visible ? qpTag.right : parent.right; leftMargin: qpTag.visible ? 8 : 0; baseline: parent.baseline }
                                        text: qp.modelData.group ? qp.modelData.group + " · " + qp.modelData.note : ""
                                        color: "#8B98AD"
                                        font.family: "IBM Plex Sans"
                                        font.pixelSize: G.Type.small
                                    }
                                }
                                MouseArea {
                                    id: qpArea
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: quick.pick(qp.index)
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    // The text follows the window (5 Nov, the user tried 90 → 100 %, then chose 94 % at the start size or smaller and
    // 104 % maximized – the maximized size it had before), evenly between – width and height count half each.
    // (1 Nov–5 Nov it followed the screen only: 104 % always, which felt bigger the smaller the window was.)
    Item {
        id: zoomRoot
        readonly property real startW: 1320 * uiScale * win.screenFactor
        readonly property real startH: 860 * uiScale * win.screenFactor
        readonly property real fullW: Math.max(startW + 1, Screen.desktopAvailableWidth)
        readonly property real fullH: Math.max(startH + 1, Screen.desktopAvailableHeight)
        readonly property real grown: (Math.max(0, Math.min(1, (win.width - startW) / (fullW - startW)))
                                       + Math.max(0, Math.min(1, (win.height - startH) / (fullH - startH)))) / 2
        // uiScale 0.8 = no QT_SCALE_FACTOR of the user's own (goblin-ai main()); with one, relative to it
        readonly property real zoom: (0.94 + 0.10 * grown) * uiScale / 0.8 * win.screenFactor   // 94 % → 104 % (the user's second try) × the screen
        width: win.width / zoom
        height: win.height / zoom
        scale: zoom
        transformOrigin: Item.TopLeft

        // v2 chosen while the window was open: "Starta om för glaset" (G.V2Restart, 6 Dec)
        G.V2Restart { wanted: win.glassWanted && backend.glassRestart; extra: "Öppna terminaler stängs."; atTop: true
                      onRestart: backend.restartForGlass() }

        DropArea {
            anchors.fill: parent
            onDropped: drop => {
                if (drop.hasUrls && drop.urls.length > 0) {
                    win.attachment = drop.urls[0].toString();
                    win.view = "chat";
                }
            }
        }

        // ── Pieces ───────────────────────────────────────────────

        // Mouse wheel: each notch moves the list a fixed step at once (Flickable's own wheel
        // handling only gives it a small push that slows down – sluggish on a real computer)
        component FastWheel: G.FastWheel {}   // shared (qml/Goblin, P16)
        // The signal (18 Nov): a terminal tab (and TERMINAL above) where Claude Code is done or asks – a dot in the
        // accent that breathes in Levande (still in Platt and under spel)
        component WaitDot: Rectangle {
            id: waitDot
            width: 8
            height: 8
            radius: 4
            color: accent.color
            SequentialAnimation on opacity {
                running: waitDot.visible && typeof look !== "undefined" && !!look && look.motion === true
                loops: Animation.Infinite
                onRunningChanged: if (!running) waitDot.opacity = 1
                NumberAnimation { to: 0.35; duration: 700; easing.type: Easing.InOutSine }
                NumberAnimation { to: 1; duration: 700; easing.type: Easing.InOutSine }
            }
        }

        // Two lessons maybe about the same thing (28 Oct, the user's idea): the AI found them, the user chooses –
        // the new one, the old one, or both (different things). Under a ♥/👎 answer and in Lärdomar.
        component SimilarBox: Column {
            id: simBox
            property string newId
            property var olds: []
            spacing: 8
            visible: olds.length > 0
            Repeater {
                model: simBox.olds
                Column {
                    id: simOld
                    required property var modelData
                    width: simBox.width
                    spacing: 6
                    Text {
                        width: parent.width
                        wrapMode: Text.WordWrap
                        text: "Liknar en äldre lärdom" + (simOld.modelData.added ? " (" + simOld.modelData.added + ")" : "") + ": "
                              + (simOld.modelData.kind === "avoid" ? "👎 " : simOld.modelData.kind === "solution" ? "🔧 " : "♥ ") + simOld.modelData.lesson
                        color: "#E6ECF5"
                        font.family: "IBM Plex Sans"
                        font.pixelSize: G.Type.small
                    }
                    Text {
                        width: parent.width
                        elide: Text.ElideRight
                        text: "Frågan då: " + simOld.modelData.question
                        color: "#5C6880"
                        font.family: "IBM Plex Sans"
                        font.pixelSize: G.Type.small
                    }
                    Flow {
                        width: parent.width
                        spacing: 8
                        FlatButton { small: true; text: "Behåll nya"; onClicked: backend.resolveSimilar(simBox.newId, simOld.modelData.id, "new") }
                        FlatButton { small: true; text: "Behåll gamla"; onClicked: backend.resolveSimilar(simBox.newId, simOld.modelData.id, "old") }
                        FlatButton { small: true; text: "Behåll båda – olika saker"; onClicked: backend.resolveSimilar(simBox.newId, simOld.modelData.id, "both") }
                    }
                }
            }
        }

        component FlatButton: G.FlatButton {   // shared (qml/Goblin); danger = STOPP, filled red
            v2: win.v2   // every button in v2 without a frame (the user 12 Dec: all of them at once – recipe rule 8)
            dangerFill: true
            minWidth: 120; padding: 40; normalHeight: 40; fontSize: 14
            smallMinWidth: 70; smallPadding: 24; smallHeight: 30; smallFontSize: 13
        }

        // The inputs' cursor (26 Oct): a blinking block in the accent, the letter under it in accent.on – like a terminal
        component BlockCaret: Rectangle {
            id: caret
            required property Item edit
            property bool lit: true
            width: caretMetrics.advanceWidth("M")
            color: accent.color
            visible: edit.activeFocus && lit
            FontMetrics { id: caretMetrics; font: caret.edit.font }
            Text {
                text: caret.edit.text.length >= 0 ? caret.edit.getText(caret.edit.cursorPosition, caret.edit.cursorPosition + 1).trim() : ""
                color: accent.on
                font: caret.edit.font
            }
            Timer {
                id: blink
                interval: 530
                repeat: true
                running: caret.edit.activeFocus
                onTriggered: caret.lit = !caret.lit
            }
            Connections {
                target: caret.edit
                function onCursorPositionChanged() { caret.lit = true; blink.restart(); }
                function onTextChanged() { caret.lit = true; blink.restart(); }
            }
        }

        // A button as a word (the input, 26 Oct): dim, white under the pointer, accent when on
        component TextAction: Text {
            id: act
            property bool on: false
            property bool danger: false
            property bool enabledState: true
            property bool chip: false   // Goblin AI v2: a small flat button (the input's tools) instead of an underlined word
            signal clicked()
            color: danger ? accent.errorBright
                 : on ? (chip ? "#E6ECF5" : accent.text)
                 : actArea.containsMouse && enabledState ? "#E6ECF5" : chip ? "#C3CCDA" : "#8B98AD"
            opacity: enabledState ? 1 : 0.4
            font.family: chip ? "IBM Plex Sans" : "IBM Plex Mono"
            font.pixelSize: G.Type.small
            font.underline: !chip && actArea.containsMouse && enabledState
            leftPadding: chip ? 12 : 0
            rightPadding: chip ? 12 : 0
            // one height for every chip: ▾ comes from another font with other measures and made two of them taller
            // (the user 5 Dec: "olika stora")
            height: chip ? 30 : implicitHeight
            verticalAlignment: Text.AlignVCenter
            Rectangle {
                visible: act.chip
                z: -1
                anchors.fill: parent
                color: act.on ? accent.dim : actArea.containsMouse && act.enabledState ? Qt.rgba(0.9, 0.93, 0.96, 0.09) : Qt.rgba(0.9, 0.93, 0.96, 0.04)
                border.width: 1
                antialiasing: true
                border.color: act.on ? accent.color : act.danger ? accent.errorBright : Qt.rgba(0.9, 0.93, 0.96, 0.08)
                Behavior on color { enabled: typeof look !== "undefined" && !!look && look.motion === true; ColorAnimation { duration: 120 } }
            }
            MouseArea {
                id: actArea
                anchors.fill: parent
                anchors.margins: -4
                hoverEnabled: true
                cursorShape: act.enabledState ? Qt.PointingHandCursor : Qt.ArrowCursor
                onClicked: if (act.enabledState) act.clicked()
            }
        }

        // Goblin AI v2: her picture small beside her answers (the thinking one while she works) – square, no frame
        component Avatar32: Item {
            property bool thinking: false
            readonly property string picture: thinking && backend.avatarThinking !== "" ? backend.avatarThinking : backend.avatar
            width: 30
            height: 30
            Image {
                anchors.fill: parent
                anchors.margins: parent.picture !== "" ? 0 : 4
                source: parent.picture !== "" ? parent.picture : logoUrl
                sourceSize: Qt.size(96, 96)
                fillMode: parent.picture !== "" ? Image.PreserveAspectCrop : Image.PreserveAspectFit
                smooth: true
                mipmap: true
                asynchronous: true
            }
        }

        component Label: Text {
            color: "#8B98AD"
            font.family: "Chakra Petch"
            font.weight: Font.DemiBold
            font.pixelSize: G.Type.label
            font.letterSpacing: 2
        }

        // Code shown in a dark box (commands, files, other code)
        component CodeBox: Rectangle {
            id: box
            property string code
            property int maxHeight: 280
            width: parent ? parent.width : 400
            height: Math.min(codeText.implicitHeight + 24, maxHeight)
            color: win.fill("#07090D")
            border.width: 1
            antialiasing: true   // a 1-unit border at 90–94 % is < 1 px: without this a side vanishes (22 Nov)
            border.color: "#1A2438"
            clip: true
            Flickable {
                id: codeFlick
                FastWheel { flick: codeFlick }
                anchors.fill: parent
                anchors.margins: 12
                contentHeight: codeText.implicitHeight
                boundsBehavior: Flickable.StopAtBounds
                TextEdit {
                    id: codeText
                    width: parent.width
                    text: box.code
                    readOnly: true
                    selectByMouse: true
                    wrapMode: TextEdit.WrapAnywhere
                    color: "#E6ECF5"
                    selectionColor: accent.color
                    font.family: "IBM Plex Mono"
                    font.pixelSize: G.Type.small
                }
            }
        }

        // ── The boxes (1 Nov, the user's wish): KAKAN, PROJEKT, KOMMANDON, MODELLER ─────────
        // Left of the big box on a lying screen, a row above it on a standing one (win.portrait).

        // A box: a header in small capitals with a mark in the accent and a note to the right, the content under it
        component Panel: G.Frame {   // the shared frame (qml/Goblin) with a heading – granskning #22
            id: panel
            property string title
            property string mark
            property string note
            property bool noteLink: false
            signal noteClicked()
            default property alias content: panelBody.data
            color: win.v2 ? "transparent" : "#0E1420"
            border.width: win.v2 ? 0 : 1
            clip: true
            Item {
                id: panelHead
                anchors { left: parent.left; right: parent.right; top: parent.top }
                height: 36
                // ▣ ◈ ◉ are drawn, not typed: IBM Plex Mono lacks them, and the fallback font's other measures put the
                // glyph a bit high or low in the heading (2 Dec, the user: "sitter lite avigt"). Other marks ("/") stay text.
                Item {
                    id: panelMark
                    readonly property bool drawn: ["▣", "◈", "◉"].indexOf(panel.mark) >= 0
                    readonly property real side: Math.round(G.Type.label * 0.85)
                    anchors { left: parent.left; leftMargin: 12; verticalCenter: parent.verticalCenter }
                    width: drawn ? side : panelMarkText.implicitWidth
                    height: drawn ? side : panelMarkText.implicitHeight
                    Text {
                        id: panelMarkText
                        visible: !panelMark.drawn
                        text: panel.mark
                        color: accent.text
                        font.family: "IBM Plex Mono"
                        font.pixelSize: G.Type.label
                    }
                    Item {   // ▣ ◉: a frame with a filled middle; ◈ the same turned 45°
                        visible: panelMark.drawn
                        anchors.centerIn: parent
                        width: panel.mark === "◈" ? Math.round(panelMark.side * 0.75) : panelMark.side
                        height: width
                        rotation: panel.mark === "◈" ? 45 : 0
                        antialiasing: true
                        Rectangle {
                            anchors.fill: parent
                            color: "transparent"
                            border.width: 1.5
                            border.color: accent.text
                            radius: panel.mark === "◉" ? width / 2 : 0
                            antialiasing: true
                        }
                        Rectangle {
                            anchors.centerIn: parent
                            width: Math.round(parent.width * 0.42)
                            height: width
                            color: accent.text
                            radius: panel.mark === "◉" ? width / 2 : 0
                            antialiasing: true
                        }
                    }
                }
                Text {
                    anchors { left: panelMark.right; leftMargin: 8; right: panelNote.left; rightMargin: 8; verticalCenter: parent.verticalCenter }
                    text: panel.title
                    elide: Text.ElideRight
                    color: "#E6ECF5"
                    font.family: "Chakra Petch"
                    font.weight: Font.DemiBold
                    font.pixelSize: G.Type.label
                    font.letterSpacing: 2
                }
                Text {
                    id: panelNote
                    anchors { right: parent.right; rightMargin: 12; verticalCenter: parent.verticalCenter }
                    text: panel.note
                    color: panel.noteLink ? (panelNoteArea.containsMouse ? "#E6ECF5" : accent.text) : "#8B98AD"
                    font.family: "IBM Plex Mono"
                    font.pixelSize: G.Type.meta
                    MouseArea {
                        id: panelNoteArea
                        anchors { fill: parent; margins: -6 }
                        enabled: panel.noteLink
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: panel.noteClicked()
                    }
                }
                Rectangle {
                    anchors { left: parent.left; right: parent.right; bottom: parent.bottom; margins: 1 }
                    height: 1
                    antialiasing: true   // a 1-unit line at 90–94 % is < 1 px – without this it can vanish (22 Nov)
                    color: "#1A2438"
                }
            }
            Item {
                id: panelBody
                anchors { left: parent.left; right: parent.right; top: panelHead.bottom; bottom: parent.bottom; margins: 1 }
            }
        }

        // A group's name in a box (MAPPAR, LOKAL AI …)
        component GroupLabel: Text {
            leftPadding: 12
            topPadding: 10
            bottomPadding: 4
            color: "#8B98AD"
            font.family: "Chakra Petch"
            font.weight: Font.DemiBold
            font.pixelSize: G.Type.meta
            font.letterSpacing: 2
        }

        // One line in a box: a small square (accent when chosen), the name, a note to the right
        // v2: a settings card has no frame – an accent border (a key in, installed) becomes a line on the left, as the tiles
        component V2Edge: Rectangle {
            visible: win.v2 && !!parent && Qt.colorEqual(parent.border.color, accent.color)
            // reading a border the box never had makes a "transparent" box a hole (Qt 6.11, as qml/Goblin/Light.qml)
            function noHole() {
                if (parent && parent.border !== undefined && parent.border.width === 1 && Qt.colorEqual(parent.border.color, "#000000"))
                    parent.border.width = 0;
            }
            Component.onCompleted: noHole()
            onParentChanged: noHole()
            width: 3
            height: parent ? parent.height : 0
            color: accent.color
        }
        // v2: a popup (the folder menu, /-list, model menu …) has no frame – a thin accent line on top instead (5 Dec)
        // v2 on the glass: a popup shows the glass under it, as the menu at the left, a little darker (the user 5 Dec:
        // "har inte glass look. Den kan följa samma mörka som ytterramen har med accenten kvar i top") – first in it
        // real glass: no picture to show under a popup – its own tight tone (win.solid) as it is (the user 6 Dec, a)
        component V2PopGlass: G.V2PopGlass { glass: glassBg; on: win.glassOn && !backend.realGlass; tone: win.softColor; zoom: zoomRoot.zoom }
        component V2PopTop: G.V2PopTop { visible: win.v2 }
        component PanelRow: Rectangle {
            id: prow
            property string text
            property string note
            property string tag          // in the accent before the note (I MINNET)
            property bool chosen: false
            property bool dim: false     // "+ Öppna mapp …"
            property bool showMark: !dim && !win.v2   // v2: no squares
            property bool gear: false    // ⚙ on hover (a Kakan project's settings)
            property int indent: 0       // INSTÄLLNINGAR's sections under their group
            property bool strong: false  // INSTÄLLNINGAR's groups
            property bool draggable: false   // MAPPAR: drag a row up or down to sort (2 Dec, the user's wish)
            property bool dragging: false
            property int dropEdge: 0     // where a dragged row would land: -1 = above this one, 1 = below, 0 = not here
            signal clicked()
            signal gearClicked()
            signal dragMoved(real y)     // y in the row's parent
            signal dropped()
            width: parent ? parent.width : 200
            height: 30
            color: chosen ? (win.v2 ? accent.dim : "#12203A")
                   : prowArea.containsMouse || prowGearArea.containsMouse ? (win.v2 ? Qt.rgba(0.9, 0.93, 0.96, 0.06) : "#111A2A") : "transparent"
            opacity: dragging ? 0.45 : 1
            Rectangle {   // v2: under the mouse the accent line on the left (the user 5 Dec: "hover ska vara på vänster sida")
                visible: win.v2 && !prow.chosen && (prowArea.containsMouse || prowGearArea.containsMouse)
                width: 3
                height: parent.height
                color: accent.color
            }
            Rectangle {   // v2: the line on the right, as the menu's chosen row
                visible: prow.chosen
                x: win.v2 ? parent.width - width : 0
                width: win.v2 ? 3 : 2
                height: parent.height
                color: accent.color
            }
            Rectangle {   // the drop line
                visible: prow.dropEdge !== 0
                y: prow.dropEdge < 0 ? 0 : parent.height - height
                width: parent.width
                height: 2
                color: accent.color
            }
            Rectangle {
                visible: prow.showMark
                x: 13
                anchors.verticalCenter: parent.verticalCenter
                width: 6
                height: 6
                color: prow.chosen ? accent.color : "#33415A"
            }
            Text {
                anchors { left: parent.left; leftMargin: (prow.showMark ? 28 : 12) + prow.indent; right: prowNote.left; rightMargin: 8; verticalCenter: parent.verticalCenter }
                text: prow.text
                elide: Text.ElideRight
                color: prow.dim ? (prowArea.containsMouse ? accent.text : "#8B98AD") : "#E6ECF5"
                font.family: "IBM Plex Sans"
                font.weight: prow.strong ? Font.DemiBold : Font.Normal
                font.pixelSize: prow.strong ? G.Type.body : G.Type.small
            }
            Text {
                id: prowNote
                anchors { right: parent.right; rightMargin: 12; verticalCenter: parent.verticalCenter }
                visible: !prowGear.visible && text !== ""
                textFormat: Text.StyledText
                text: (prow.tag ? "<font color=\"" + accent.text + "\">" + prow.tag + "</font>  " : "") + prow.note
                color: "#8B98AD"
                font.family: "IBM Plex Mono"
                font.pixelSize: G.Type.meta
            }
            MouseArea {
                id: prowArea
                property real pressY: 0
                anchors.fill: parent
                hoverEnabled: true
                preventStealing: prow.draggable   // the list's Flickable would take the drag (the wheel still scrolls)
                cursorShape: prow.dragging ? Qt.ClosedHandCursor : Qt.PointingHandCursor
                onPressed: mouse => pressY = mouse.y
                onPositionChanged: mouse => {
                    if (!prow.draggable || !pressed)
                        return;
                    if (!prow.dragging && Math.abs(mouse.y - pressY) > 6)
                        prow.dragging = true;
                    if (prow.dragging)
                        prow.dragMoved(mapToItem(prow.parent, mouse.x, mouse.y).y);
                }
                onReleased: if (prow.dragging) prow.dropped()
                onCanceled: if (prow.dragging) prow.dropped()
                onClicked: if (!prow.dragging) prow.clicked()
                onPressedChanged: if (!pressed) Qt.callLater(() => prow.dragging = false)
            }
            Text {
                id: prowGear
                anchors { right: parent.right; rightMargin: 12; verticalCenter: parent.verticalCenter }
                visible: prow.gear && (prowArea.containsMouse || prowGearArea.containsMouse)
                text: "⚙"
                color: prowGearArea.containsMouse ? "#E6ECF5" : "#8B98AD"
                font.pixelSize: G.Type.small
                MouseArea {
                    id: prowGearArea
                    anchors { fill: parent; margins: -6 }
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: prow.gearClicked()
                }
            }
        }

        Item {
            id: sidePanel
            visible: !win.v2   // v2: V2Side's menu (KOMMANDON, MODELLER and PROJEKT move to the middle as pages)
            x: win.gap
            y: win.gap
            width: win.portrait ? zoomRoot.width - 2 * win.gap : win.sideWidth
            height: win.portrait ? win.rowHeight : zoomRoot.height - 2 * win.gap
            readonly property real restDown: height - kakanBox.height - 3 * win.gap     // lying: under KAKAN
            readonly property real restAcross: width - kakanBox.width - 3 * win.gap    // standing: right of KAKAN

            // ── KAKAN: the avatar (the thinking one while she works), her name, model, memory, what she does ──
            Panel {
                id: kakanBox
                readonly property bool thinking: backend.busy
                readonly property int memoryCount: JSON.parse(backend.memory).length
                readonly property int lessonCount: JSON.parse(backend.lessons).length
                x: 0
                y: 0
                width: win.portrait ? 210 : parent.width
                height: win.portrait ? parent.height : 150
                title: (backend.aiName || "Goblin AI").toUpperCase()
                mark: "◉"
                note: thinking ? "tänker…" : "redo"

                Rectangle {
                    G.Light {}
                    id: kakanAvatar
                    readonly property string picture: kakanBox.thinking && backend.avatarThinking !== "" ? backend.avatarThinking : backend.avatar
                    x: win.portrait ? (parent.width - width) / 2 : 12
                    y: win.portrait ? 14 : (parent.height - height) / 2
                    width: win.portrait ? 120 : 92
                    height: width
                    color: "#12203A"
                    border.width: 1
                    antialiasing: true   // a 1-unit border at 90–94 % is < 1 px: without this a side vanishes (22 Nov)
                    border.color: kakanBox.thinking ? accent.color : "#1E2A40"
                    // While she works the frame pulses in the accent
                    SequentialAnimation on border.color {
                        running: kakanBox.thinking
                        loops: Animation.Infinite
                        ColorAnimation { to: "#1E2A40"; duration: 700 }
                        ColorAnimation { to: accent.color; duration: 700 }
                    }
                    Image {
                        anchors { fill: parent; margins: kakanAvatar.picture !== "" ? 1 : 14 }
                        source: kakanAvatar.picture !== "" ? kakanAvatar.picture : logoUrl
                        sourceSize: Qt.size(256, 256)
                        fillMode: kakanAvatar.picture !== "" ? Image.PreserveAspectCrop : Image.PreserveAspectFit
                        cache: false
                        asynchronous: true
                    }
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: win.openSettings("kakan")
                    }
                }
                Column {
                    x: win.portrait ? 12 : kakanAvatar.x + kakanAvatar.width + 14
                    y: win.portrait ? kakanAvatar.y + kakanAvatar.height + 12 : (parent.height - height) / 2
                    width: parent.width - x - 12
                    spacing: 4
                    Text {
                        width: parent.width
                        horizontalAlignment: win.portrait ? Text.AlignHCenter : Text.AlignLeft
                        elide: Text.ElideRight
                        text: (backend.aiName || "Goblin AI").toUpperCase()
                        color: "#E6ECF5"
                        font.family: "Chakra Petch"
                        font.weight: Font.Bold
                        font.pixelSize: 18
                        font.letterSpacing: 3
                    }
                    Repeater {
                        id: kakanLines
                        // a count, not the lines themselves: the rows stay (and fade over, Stil: Levande) when a line changes
                        readonly property var lines: [win.modelName(backend.model) + (backend.memoryUse !== "" ? " · " + backend.memoryUse : ""),
                                "minne " + kakanBox.memoryCount + " · lärdomar " + kakanBox.lessonCount,
                                kakanBox.thinking ? (backend.status || "tänker …") : "redo"]
                        model: 3
                        G.FadeText {
                            required property int index
                            width: parent.width
                            horizontalAlignment: win.portrait ? Text.AlignHCenter : Text.AlignLeft
                            elide: Text.ElideRight
                            value: kakanLines.lines[index]
                            color: index === 2 && kakanBox.thinking ? accent.text : "#8B98AD"
                            font.family: "IBM Plex Mono"
                            font.pixelSize: G.Type.meta
                        }
                    }
                    // Which code runs (448e525 had it under the name; the new layout lost it, 1 Nov)
                    Text {
                        visible: text !== ""
                        width: parent.width
                        horizontalAlignment: win.portrait ? Text.AlignHCenter : Text.AlignLeft
                        elide: Text.ElideRight
                        text: backend.version
                        color: "#5C6880"
                        font.family: "IBM Plex Mono"
                        font.pixelSize: G.Type.meta
                    }
                }
            }

            // ── PROJEKT: own folders (VS Code or Claude Code in the terminal) and Kakan's projects ──
            Panel {
                id: projBox
                x: win.portrait ? kakanBox.width + win.gap : 0
                y: win.portrait ? 0 : kakanBox.height + win.gap
                width: win.portrait ? sidePanel.restAcross * 0.3 : parent.width
                height: win.portrait ? parent.height : sidePanel.restDown * 0.4
                title: "PROJEKT"
                mark: "▣"
                note: "" + (win.folders.length + win.projects.length)

                Flickable {
                    id: projFlick
                    FastWheel { flick: projFlick }
                    anchors.fill: parent
                    contentHeight: projBoxCol.height + 6
                    clip: true
                    boundsBehavior: Flickable.StopAtBounds
                    Column {
                        id: projBoxCol
                        width: projFlick.width
                        GroupLabel { text: "MAPPAR" }
                        Repeater {
                            id: folderRep
                            property int dragFrom: -1
                            property int dragTo: -1
                            model: win.folders
                            PanelRow {
                                id: folderRow
                                required property var modelData
                                required property int index
                                text: modelData.name
                                note: modelData.exists ? "" : "finns inte"
                                chosen: folderMenu.visible && folderMenu.folder.path === modelData.path
                                draggable: win.folders.length > 1
                                dropEdge: folderRep.dragFrom < 0 || folderRep.dragTo !== index || folderRep.dragTo === folderRep.dragFrom ? 0
                                        : folderRep.dragTo < folderRep.dragFrom ? -1 : 1
                                onClicked: folderMenu.openAt(folderRow, modelData)
                                onDragMoved: y => {
                                    const first = folderRep.itemAt(0);
                                    folderRep.dragFrom = index;
                                    folderRep.dragTo = Math.max(0, Math.min(folderRep.count - 1, Math.floor((y - first.y) / height)));
                                }
                                onDropped: {
                                    if (folderRep.dragFrom >= 0 && folderRep.dragTo >= 0 && folderRep.dragTo !== folderRep.dragFrom)
                                        backend.moveFolder(folderRep.dragFrom, folderRep.dragTo);
                                    folderRep.dragFrom = folderRep.dragTo = -1;
                                }
                            }
                        }
                        PanelRow {
                            dim: true
                            text: "+ Öppna mapp …"
                            onClicked: addFolderDialog.open()
                        }
                        GroupLabel { text: (backend.aiName || "Goblin AI").toUpperCase() }
                        PanelRow {
                            text: "Inget projekt"
                            note: "vanlig"
                            chosen: backend.currentProject === ""
                            onClicked: {
                                backend.selectProject("");
                                win.view = backend.hasKeys ? "chat" : "settings";
                            }
                        }
                        Repeater {
                            id: projRep
                            property int dragFrom: -1
                            property int dragTo: -1
                            model: win.projects
                            PanelRow {
                                required property var modelData
                                required property int index
                                readonly property bool active: modelData.id === backend.currentProject
                                text: modelData.name
                                note: modelData.order === "local-only" ? "lokalt" : (modelData.files || []).length ? modelData.files.length + " filer" : ""
                                chosen: active
                                gear: true
                                draggable: win.projects.length > 1   // sorted like MAPPAR (2 Dec); "Inget projekt" stays first
                                dropEdge: projRep.dragFrom < 0 || projRep.dragTo !== index || projRep.dragTo === projRep.dragFrom ? 0
                                        : projRep.dragTo < projRep.dragFrom ? -1 : 1
                                onDragMoved: y => {
                                    const first = projRep.itemAt(0);
                                    projRep.dragFrom = index;
                                    projRep.dragTo = Math.max(0, Math.min(projRep.count - 1, Math.floor((y - first.y) / height)));
                                }
                                onDropped: {
                                    if (projRep.dragFrom >= 0 && projRep.dragTo >= 0 && projRep.dragTo !== projRep.dragFrom)
                                        backend.moveProject(win.projects[projRep.dragFrom].id, win.projects[projRep.dragTo].id);
                                    projRep.dragFrom = projRep.dragTo = -1;
                                }
                                onClicked: {
                                    backend.selectProject(active ? "" : modelData.id);
                                    win.view = backend.hasKeys ? "chat" : "settings";
                                }
                                onGearClicked: {
                                    if (!active)
                                        backend.selectProject(modelData.id);
                                    win.removingProject = false;
                                    win.view = "project";
                                }
                            }
                        }
                        PanelRow {
                            dim: true
                            text: win.choosingTemplate ? "× Avbryt" : "+ Nytt projekt"
                            onClicked: win.choosingTemplate = !win.choosingTemplate
                        }
                        Flow {
                            visible: win.choosingTemplate
                            x: 12
                            width: parent.width - 24
                            height: visible ? implicitHeight + 8 : 0
                            spacing: 6
                            Repeater {
                                model: JSON.parse(backend.templates)
                                FlatButton {
                                    required property var modelData
                                    small: true
                                    text: modelData.name
                                    onClicked: {
                                        win.choosingTemplate = false;
                                        backend.createProject(modelData.id);
                                        win.view = "project";
                                    }
                                }
                            }
                        }
                    }
                }
            }

            // ── KOMMANDON: the /commands – a click runs it, or writes it in the input when it needs more ──
            Panel {
                id: cmdBox
                x: win.portrait ? projBox.x + projBox.width + win.gap : 0
                y: win.portrait ? 0 : projBox.y + projBox.height + win.gap
                width: win.portrait ? sidePanel.restAcross * 0.3 : parent.width
                height: win.portrait ? parent.height : sidePanel.restDown * 0.22
                title: "KOMMANDON"
                mark: "/"
                note: "skriv /"

                ListView {
                    id: cmdBoxList
                    FastWheel { flick: cmdBoxList }
                    anchors { fill: parent; topMargin: 4; bottomMargin: 4 }
                    clip: true
                    boundsBehavior: Flickable.StopAtBounds
                    model: win.commands
                    delegate: Rectangle {
                        id: cmdBoxRow
                        required property var modelData
                        width: cmdBoxList.width
                        height: 26
                        color: cmdBoxArea.containsMouse ? "#111A2A" : "transparent"
                        Text {
                            id: cmdBoxName
                            x: 12
                            anchors.verticalCenter: parent.verticalCenter
                            text: "/" + cmdBoxRow.modelData.name
                            color: accent.text
                            font.family: "IBM Plex Mono"
                            font.pixelSize: G.Type.meta
                        }
                        Text {
                            anchors { left: cmdBoxName.right; leftMargin: 8; right: parent.right; rightMargin: 12; verticalCenter: parent.verticalCenter }
                            text: cmdBoxRow.modelData.note
                            elide: Text.ElideRight
                            color: "#8B98AD"
                            font.family: "IBM Plex Sans"
                            font.pixelSize: G.Type.meta
                        }
                        MouseArea {
                            id: cmdBoxArea
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: win.useCommand(cmdBoxRow.modelData)
                        }
                    }
                }
            }

            // ── MODELLER: who answers (click = choose), the local ones in memory (the quota: KVOT by the tabs) ──
            Panel {
                id: modelBox
                x: win.portrait ? cmdBox.x + cmdBox.width + win.gap : 0
                y: win.portrait ? 0 : cmdBox.y + cmdBox.height + win.gap
                width: win.portrait ? sidePanel.restAcross * 0.4 : parent.width
                height: win.portrait ? parent.height : sidePanel.restDown * 0.38
                title: "MODELLER"
                mark: "◈"
                note: "Hantera …"
                noteLink: true
                onNoteClicked: win.openSettings("lokal")

                Flickable {
                    id: modelFlick
                    FastWheel { flick: modelFlick }
                    anchors.fill: parent
                    contentHeight: modelCol.height + 8
                    clip: true
                    boundsBehavior: Flickable.StopAtBounds
                    Column {
                        id: modelCol
                        width: modelFlick.width
                        Repeater {
                            model: win.modelRows
                            Item {
                                id: modelItem
                                required property var modelData
                                width: modelCol.width
                                height: modelData.header !== undefined ? modelHead.height : modelRow.height
                                GroupLabel {
                                    id: modelHead
                                    visible: modelItem.modelData.header !== undefined
                                    text: (modelItem.modelData.header || "").toUpperCase()
                                }
                                PanelRow {
                                    id: modelRow
                                    visible: modelItem.modelData.header === undefined
                                    readonly property var m: modelItem.modelData
                                    text: m.name || m.note || ""
                                    dim: !m.name
                                    showMark: !!m.name
                                    tag: m.inMemory ? "I MINNET" : ""
                                    note: m.name ? m.short || "" : ""
                                    chosen: !!m.name && backend.model === m.id
                                    onClicked: if (m.name) backend.setModel(m.id)
                                }
                            }
                        }
                        Text {
                            visible: win.modelRows.length <= 2
                            x: 12
                            width: parent.width - 24
                            topPadding: 6
                            wrapMode: Text.WordWrap
                            text: backend.modelsLoading ? "Hämtar modellerna …" : "Lägg till en tjänst eller lokal AI under Inställningar."
                            color: "#8B98AD"
                            font.family: "IBM Plex Sans"
                            font.pixelSize: G.Type.small
                        }
                    }
                }
            }
        }

        // ── The big box: the tabs SVAR · CHATTAR · LÄR DIG KODA · INSTÄLLNINGAR, the view under them ──
        Rectangle {
            G.Light { visible: !win.v2 && typeof look !== "undefined" && !!look && look.living === true }
            id: mainBox
            // v2: straight against the menu and the top bar, no gap or light line (the user 5 Dec: the frame round
            // it – the glass in the gap and the light inside – "en ram jag inte är nöjd med")
            x: win.v2 ? win.v2SideW : win.portrait ? win.gap : sidePanel.x + sidePanel.width + win.gap
            y: win.v2 ? win.v2TopH : win.portrait ? sidePanel.y + sidePanel.height + win.gap : win.gap
            width: zoomRoot.width - x - (win.v2 ? 0 : win.gap)
            height: zoomRoot.height - y - (win.v2 ? 0 : win.gap)
            // v2: no frame
            color: win.glassOn ? "transparent" : "#0B1018"   // v2 on the glass: lighter than the menu, as Dashboard v2's middle
            border.width: win.v2 ? 0 : 1
            antialiasing: true   // a 1-unit border at 90–94 % is < 1 px: without this a side vanishes (22 Nov)
            border.color: win.line("#1E2A40")

            Item {
                id: tabBar
                visible: !win.v2   // v2: the menu and the top bar instead
                anchors { left: parent.left; right: parent.right; top: parent.top; margins: 1 }
                height: 44
                // The tabs scroll sideways when they don't fit beside "+ Ny chatt" (hid behind it in a small window,
                // 22 Nov – as G.TabBar in the other windows): the wheel, a drag or the arrows
                readonly property bool overflow: tabRow.width > width - tabActions.width - 20
                readonly property bool moreLeft: overflow && tabFlick.contentX > 1
                readonly property bool moreRight: overflow && tabFlick.contentX < tabRow.width - tabFlick.width - 1
                // From where the tabs are going, not mid-slide; one notch ≈ one tab (as G.TabBar, 24 Nov)
                property real goalX: 0
                function nudge(dx) {
                    const from = tabSlide.running ? goalX : tabFlick.contentX;
                    goalX = Math.max(0, Math.min(Math.max(0, tabRow.width - tabFlick.width), from + dx));
                    tabFlick.contentX = goalX;
                }
                onOverflowChanged: if (!overflow) tabFlick.contentX = 0
                Flickable {
                    id: tabFlick
                    anchors { left: parent.left; top: parent.top; bottom: parent.bottom; right: tabActions.left
                              leftMargin: tabBar.moreLeft ? 28 : 0; rightMargin: tabBar.overflow ? 36 : 8 }
                    contentWidth: tabRow.width
                    contentHeight: height
                    clip: tabBar.overflow
                    interactive: tabBar.overflow
                    flickableDirection: Flickable.HorizontalFlick
                    boundsBehavior: Flickable.StopAtBounds
                    Behavior on contentX { enabled: !tabFlick.dragging; NumberAnimation { id: tabSlide; duration: 160; easing.type: Easing.OutCubic } }
                Row {
                    id: tabRow
                    height: parent.height
                    Repeater {
                        model: [{ v: "chat", label: "SVAR", mark: "◆" }, { v: "chats", label: "CHATTAR", mark: "≡" },
                                { v: "learn", label: "LÄR DIG KODA", mark: "</>" }]
                               .concat(hasWeb ? [{ v: "terminal", label: "TERMINAL", mark: ">_" }] : [])
                               .concat([{ v: "settings", label: "INSTÄLLNINGAR", mark: "⚙" }])
                        Item {
                            id: tab
                            required property var modelData
                            readonly property bool on: win.view === modelData.v
                            // the chosen tab scrolled into view when the tabs don't fit
                            onOnChanged: if (on && tabBar.overflow) Qt.callLater(() => {
                                if (x < tabFlick.contentX) tabBar.nudge(x - tabFlick.contentX);
                                else if (x + width > tabFlick.contentX + tabFlick.width) tabBar.nudge(x + width - tabFlick.contentX - tabFlick.width);
                            })
                            width: tabContent.width + 32
                            height: tabRow.height
                            Row {
                                id: tabContent
                                anchors.centerIn: parent
                                spacing: 8
                                WaitDot {
                                    anchors.verticalCenter: parent.verticalCenter
                                    visible: tab.modelData.v === "terminal" && zoomRoot.termWaiting > 0 && !tab.on
                                }
                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: tab.modelData.mark
                                    color: tab.on ? accent.text : "#8B98AD"
                                    font.family: "IBM Plex Mono"
                                    font.pixelSize: G.Type.label
                                }
                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: tab.modelData.label
                                    color: tab.on || tabArea.containsMouse ? "#E6ECF5" : "#8B98AD"
                                    font.family: "Chakra Petch"
                                    font.weight: Font.DemiBold
                                    font.pixelSize: G.Type.label
                                    font.letterSpacing: 2
                                }
                            }
                            Rectangle {
                                visible: tab.on
                                anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
                                height: 2
                                color: accent.color
                            }
                            MouseArea {
                                id: tabArea
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: win.openTab(tab.modelData.v)
                            }
                        }
                    }
                    // KVOT (1 Nov, the user): the subscriptions' quota in its own box instead of under MODELLER
                    Item {
                        id: quotaTab
                        visible: win.quotaServices.length > 0
                        width: quotaTabContent.width + 32
                        height: tabRow.height
                        Row {
                            id: quotaTabContent
                            anchors.centerIn: parent
                            spacing: 8
                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                text: "%"
                                color: quotaBox.visible ? accent.text : "#8B98AD"
                                font.family: "IBM Plex Mono"
                                font.pixelSize: G.Type.label
                            }
                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                text: "KVOT"
                                color: quotaBox.visible || quotaTabArea.containsMouse ? "#E6ECF5" : "#8B98AD"
                                font.family: "Chakra Petch"
                                font.weight: Font.DemiBold
                                font.pixelSize: G.Type.label
                                font.letterSpacing: 2
                            }
                        }
                        MouseArea {
                            id: quotaTabArea
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: { if (!quotaBox.visible) backend.refreshQuotaNow(); quotaBox.visible = !quotaBox.visible; }
                        }
                    }
                }
                }
                WheelHandler {
                    target: tabFlick
                    enabled: tabBar.overflow
                    acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
                    onWheel: event => {
                        const pad = event.device && event.device.type === PointerDevice.TouchPad;
                        const d = pad && (event.pixelDelta.x !== 0 || event.pixelDelta.y !== 0)
                                ? (event.pixelDelta.x !== 0 ? event.pixelDelta.x : event.pixelDelta.y)
                                : (event.angleDelta.x !== 0 ? event.angleDelta.x : event.angleDelta.y) / 120 * 150;
                        tabBar.nudge(-d);
                    }
                }
                Repeater {
                    model: ["left", "right"]
                    Item {
                        id: tabArrow
                        required property string modelData
                        readonly property bool isLeft: modelData === "left"
                        visible: isLeft ? tabBar.moreLeft : tabBar.moreRight
                        x: isLeft ? 0 : tabFlick.x + tabFlick.width
                        width: 28
                        height: tabBar.height - 2
                        Text {
                            anchors.centerIn: parent
                            text: tabArrow.isLeft ? "‹" : "›"
                            color: tabArrowArea.containsMouse ? "#E6ECF5" : "#8B98AD"
                            font.family: "IBM Plex Sans"
                            font.pixelSize: 20
                        }
                        MouseArea {
                            id: tabArrowArea
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: tabBar.nudge((tabArrow.isLeft ? -1 : 1) * Math.max(100, tabFlick.width * 0.6))
                        }
                    }
                }
                Row {
                    id: tabActions
                    anchors { right: parent.right; rightMargin: 12; verticalCenter: parent.verticalCenter }
                    spacing: 14
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        visible: tabBar.width - tabRow.width > 420
                        textFormat: Text.StyledText
                        text: "svarar nu: <font color=\"" + accent.text + "\">" + win.modelName(backend.model) + "</font>"
                        color: "#8B98AD"
                        font.family: "IBM Plex Mono"
                        font.pixelSize: G.Type.meta
                    }
                    FlatButton {
                        anchors.verticalCenter: parent.verticalCenter
                        small: true
                        primary: true
                        text: "+  Ny chatt"
                        enabledState: !backend.busy
                        onClicked: { backend.newConversation(); win.view = backend.hasKeys ? "chat" : "settings"; }
                    }
                }
                Rectangle {
                    anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
                    height: 1
                    antialiasing: true   // a 1-unit line at 90–94 % is < 1 px – without this it can vanish (22 Nov)
                    color: "#1A2438"
                }
            }
        }
        // Where the views (SVAR, CHATTAR, LÄR DIG KODA, INSTÄLLNINGAR, a project) are drawn
        Item {
            id: viewArea
            x: mainBox.x + (win.v2 ? 0 : 1)
            y: mainBox.y + (win.v2 ? 0 : 1 + tabBar.height)
            width: mainBox.width - (win.v2 ? 0 : 2)
            height: mainBox.height - (win.v2 ? 0 : 2 + tabBar.height)
        }

        // ── Goblin AI v2 (5 Dec): the menu at the left (V2Side.qml) and the top bar ──
        V2Side {
            visible: win.v2
            win: win
            width: win.v2SideW
            height: zoomRoot.height
            color: win.softColor
            compact: win.portrait
            termWaiting: zoomRoot.termWaiting
        }
        Rectangle {
            id: v2Top
            visible: win.v2
            // KVOT: the first subscription with a window (5 h) – the ring as Dashboard v2's. Not read just now (21 Dec,
            // Anthropic's 429): its last number stays, dimmed, for a day – not ChatGPT's 0 % in its place
            readonly property var quotaService: win.quotaServices.find(q => (q.windows || []).length > 0
                                                                       && (!q.error || (q.stale || 0) > Date.now() / 1000 - 86400)) || null
            readonly property real quotaPct: quotaService ? quotaService.windows[0].percent : 0
            readonly property var titles: ({ "chat": "Svar", "chats": "Historia", "learn": "Lär dig koda", "terminal": "Terminal",
                                             "commands": "Kommandon", "models": "Modeller", "settings": "Inställningar",
                                             "projects": "Projekt", "project": "Projekt" })
            x: win.v2SideW
            width: zoomRoot.width - x
            height: win.v2TopH
            color: win.softColor
            Row {
                anchors { left: parent.left; leftMargin: 24; right: v2Actions.left; rightMargin: 24; verticalCenter: parent.verticalCenter }
                spacing: 14
                Text {
                    id: v2Title
                    anchors.verticalCenter: parent.verticalCenter
                    text: v2Top.titles[win.view] || ""
                    color: "#E6ECF5"
                    font.family: "Chakra Petch"
                    font.weight: Font.DemiBold
                    font.pixelSize: 20
                }
                // which project the chat belongs to, or the project whose settings show
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    visible: text !== ""
                    width: Math.min(implicitWidth, parent.width - v2Title.width - 14)
                    elide: Text.ElideRight
                    text: (win.view === "chat" || win.view === "project") && win.project ? win.project.name : ""
                    color: accent.text
                    font.family: "IBM Plex Sans"
                    font.pixelSize: G.Type.small
                }
            }
            Row {
                id: v2Actions
                anchors { right: parent.right; rightMargin: 16; verticalCenter: parent.verticalCenter }
                spacing: 14
                Item {
                    anchors.verticalCenter: parent.verticalCenter
                    visible: !!v2Top.quotaService
                    width: v2Quota.implicitWidth
                    height: v2Quota.implicitHeight
                    Row {
                        id: v2Quota
                        spacing: 10
                        G.Ring {
                            side: 38
                            opacity: v2Top.quotaService && v2Top.quotaService.stale ? 0.5 : 1
                            value: v2Top.quotaPct / 100
                            text: Math.round(v2Top.quotaPct) + "%"
                            color: v2Top.quotaPct >= 90 ? "#F06B6B" : v2Top.quotaPct >= 75 ? "#F0B232" : accent.color
                        }
                        Column {
                            anchors.verticalCenter: parent.verticalCenter
                            Text { text: "Kvot"; color: "#E6ECF5"; font.family: "IBM Plex Sans"; font.pixelSize: G.Type.small }
                            Text {
                                text: v2Top.quotaService ? v2Top.quotaService.name + " · " + v2Top.quotaService.windows[0].label
                                                           + (v2Top.quotaService.stale ? " · från " + quotaBox.clock(v2Top.quotaService.stale) : "") : ""
                                color: "#8B98AD"
                                font.family: "IBM Plex Sans"
                                font.pixelSize: G.Type.meta
                            }
                        }
                    }
                    MouseArea {   // KVOT's box with every window
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: { if (!quotaBox.visible) backend.refreshQuotaNow(); quotaBox.visible = !quotaBox.visible; }
                    }
                }
                Item { width: 6; height: 1 }
                // Stäng chatten (the user 5 Dec): the chat stays in Historia, an empty one comes
                V2Button {   // the v2 look: no frame (the user 5 Dec)
                    anchors.verticalCenter: parent.verticalCenter
                    visible: win.view === "chat" && chatModel.count > 0
                    text: "Stäng chatten"
                    enabledState: !backend.busy
                    onClicked: {
                        backend.newConversation();
                        toast.show("Chatten finns kvar i Historia");
                    }
                }
                V2Button {
                    anchors.verticalCenter: parent.verticalCenter
                    primary: true
                    text: "+  Ny chatt"
                    enabledState: !backend.busy
                    onClicked: { backend.newConversation(); win.view = backend.hasKeys ? "chat" : "settings"; }
                }
            }
        }

        // ── TERMINAL (1 Nov, the user): shells in tabs – xterm.js in TerminalView.qml, the shells in ptyterm.py ──
        ListModel { id: termTabs }  // {sid, title, waiting}
        property int termCurrent: 0
        // The signal (18 Nov): a tab whose Claude Code/Codex is done or asks while the user looks elsewhere gets a dot
        // (TERMINAL above too), and the taskbar flashes when Goblin AI isn't in front (the page reads the screen)
        property int termWaiting: 0
        onTermCurrentChanged: {
            termSeen();
            filesLoad();
        }
        function termSeen() {
            if (!win.active || !terminalView.visible)
                return;
            for (let i = 0; i < termTabs.count; i++)
                if (termTabs.get(i).sid === zoomRoot.termCurrent && termTabs.get(i).waiting)
                    termTabs.setProperty(i, "waiting", false);
            termCount();
        }
        function termCount() {
            let n = 0;
            for (let i = 0; i < termTabs.count; i++)
                if (termTabs.get(i).waiting)
                    n++;
            zoomRoot.termWaiting = n;
        }
        Connections {
            target: win
            function onActiveChanged() { zoomRoot.termSeen(); }
        }
        // FILER beside the terminal (18 Nov): the folder of the tab shown, read when FILER opens or the tab changes
        property bool filesOpen: false
        function filesLoad() {
            if (zoomRoot.filesOpen && filesPane)
                filesPane.load(terminals.folderOf(zoomRoot.termCurrent));
        }
        onFilesOpenChanged: filesLoad()
        Connections {
            target: terminals
            function onOpened(sid, folder, command) {
                const name = folder.replace(/\/+$/, "").split("/").pop() || "/";
                termTabs.append({ sid: sid, folder: name, title: (command.indexOf("claude") >= 0 ? "claude · " : "") + name, waiting: false });
                zoomRoot.termCurrent = sid;
                if (termLoader.item)
                    termLoader.item.focusWeb();
            }
            function onTitled(sid, title) {
                for (let i = 0; i < termTabs.count; i++)
                    if (termTabs.get(i).sid === sid && title) {
                        // Fedora's bash: user@host:~/folder → ~/folder; a program's own title ("✳ Claude Code")
                        // gets the folder in front – several Claude Code tabs looked the same (1 Nov)
                        const path = title.match(/^[^@\s]+@[^:\s]+:\s*(.*)$/);
                        termTabs.setProperty(i, "title", path ? path[1] : termTabs.get(i).folder + " · " + title.replace(/Claude Code/, "claude"));
                    }
            }
            function onWantsYou(sid) {
                const seen = win.active && terminalView.visible && zoomRoot.termCurrent === sid;
                if (!seen)
                    for (let i = 0; i < termTabs.count; i++)
                        if (termTabs.get(i).sid === sid)
                            termTabs.setProperty(i, "waiting", true);
                zoomRoot.termCount();
                if (!win.active)
                    win.alert(0);   // the taskbar flashes until Goblin AI is in front (no sound, nothing pops up)
            }
            function onExited(sid) {
                let at = -1;
                for (let i = 0; i < termTabs.count; i++)
                    if (termTabs.get(i).sid === sid)
                        at = i;
                if (at < 0)
                    return;
                termTabs.remove(at);
                zoomRoot.termCount();
                if (zoomRoot.termCurrent === sid && termTabs.count > 0) {
                    zoomRoot.termCurrent = termTabs.get(Math.min(at, termTabs.count - 1)).sid;
                    termLoader.item.show(zoomRoot.termCurrent);
                }
            }
        }
        Item {
            id: terminalView
            visible: win.view === "terminal"
            anchors.fill: viewArea
            onVisibleChanged: {
                if (visible && termLoader.item)
                    termLoader.item.focusTerminal();
                zoomRoot.termSeen();
            }

            Item {
                id: termStrip
                anchors { left: parent.left; right: parent.right; top: parent.top }
                height: 34
                Row {
                    id: termRow
                    x: 8
                    height: parent.height
                    Repeater {
                        model: termTabs
                        Item {
                            id: termTab
                            required property int sid
                            required property string title
                            required property bool waiting
                            readonly property bool on: zoomRoot.termCurrent === sid
                            width: Math.min(220 + (waiting ? 14 : 0), termTabText.implicitWidth + 44 + (waiting ? 14 : 0))
                            height: termRow.height
                            Rectangle {
                                anchors.fill: parent
                                anchors.topMargin: 6
                                color: termTab.on ? (win.v2 ? accent.dim : "#12203A") : termTabArea.containsMouse ? win.fill("#0E1420") : "transparent"   // v2: the chosen as the menu's
                            }
                            WaitDot {
                                id: termDot
                                visible: termTab.waiting
                                anchors { left: parent.left; leftMargin: 12; verticalCenter: parent.verticalCenter; verticalCenterOffset: 3 }
                            }
                            Text {
                                id: termTabText
                                anchors { left: parent.left; leftMargin: termTab.waiting ? 26 : 12; right: termClose.left; rightMargin: 6; verticalCenter: parent.verticalCenter; verticalCenterOffset: 3 }
                                elide: Text.ElideLeft
                                text: termTab.title
                                color: termTab.on ? "#E6ECF5" : "#8B98AD"
                                font.family: "IBM Plex Mono"
                                font.pixelSize: G.Type.meta
                            }
                            MouseArea {
                                id: termTabArea
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: { zoomRoot.termCurrent = termTab.sid; termLoader.item.show(termTab.sid); }
                            }
                            Text {
                                id: termClose
                                anchors { right: parent.right; rightMargin: 10; verticalCenter: parent.verticalCenter; verticalCenterOffset: 3 }
                                text: "✕"
                                color: termCloseArea.containsMouse ? accent.errorBright : "#5C6880"
                                font.pixelSize: 10
                                MouseArea {
                                    id: termCloseArea
                                    anchors { fill: parent; margins: -6 }
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: terminals.close(termTab.sid)
                                }
                            }
                            Rectangle {
                                visible: termTab.on
                                anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
                                height: 2
                                color: accent.color
                            }
                        }
                    }
                    Item {
                        width: 36
                        height: termRow.height
                        Text {
                            anchors.centerIn: parent
                            anchors.verticalCenterOffset: 3
                            text: "+"
                            color: termPlus.containsMouse ? accent.text : "#8B98AD"
                            font.family: "IBM Plex Mono"
                            font.pixelSize: G.Type.body
                        }
                        MouseArea {
                            id: termPlus
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: terminals.requestNear(zoomRoot.termCurrent)  // in the current tab's folder
                        }
                    }
                }
                // KARTA: the CLAUDE CODE map beside the terminal shown or hidden (13 Nov, remembered – claudefeed.py)
                Item {
                    id: mapToggle
                    anchors { right: parent.right; top: parent.top; bottom: parent.bottom }
                    width: mapToggleText.implicitWidth + 28
                    Rectangle {
                        anchors.fill: parent
                        anchors.topMargin: 6
                        color: mapToggle.on ? (win.v2 ? accent.dim : "#12203A") : mapToggleArea.containsMouse ? win.fill("#0E1420") : "transparent"
                    }
                    Text {
                        id: mapToggleText
                        anchors { centerIn: parent; verticalCenterOffset: 3 }
                        text: "KARTA"
                        color: mapToggle.on ? "#E6ECF5" : mapToggleArea.containsMouse ? accent.text : "#8B98AD"
                        font.family: "IBM Plex Sans"
                        font.weight: Font.DemiBold
                        font.pixelSize: G.Type.meta
                        font.letterSpacing: 1
                    }
                    Rectangle {
                        visible: mapToggle.on
                        anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
                        height: 2
                        color: accent.color
                    }
                    readonly property bool on: claudeFeed.pane && !zoomRoot.filesOpen
                    MouseArea {
                        id: mapToggleArea
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {   // from FILER: the map (remembered); otherwise on/off as before
                            if (zoomRoot.filesOpen) {
                                zoomRoot.filesOpen = false;
                                claudeFeed.pane = true;
                            } else {
                                claudeFeed.pane = !claudeFeed.pane;
                            }
                        }
                    }
                }
                // FILER (18 Nov): the folder's files in the same place – not remembered, the map's choice stays
                Item {
                    id: filesToggle
                    anchors { right: mapToggle.left; top: parent.top; bottom: parent.bottom }
                    width: filesToggleText.implicitWidth + 28
                    Rectangle {
                        anchors.fill: parent
                        anchors.topMargin: 6
                        color: zoomRoot.filesOpen ? (win.v2 ? accent.dim : "#12203A") : filesToggleArea.containsMouse ? win.fill("#0E1420") : "transparent"
                    }
                    Text {
                        id: filesToggleText
                        anchors { centerIn: parent; verticalCenterOffset: 3 }
                        text: "FILER"
                        color: zoomRoot.filesOpen ? "#E6ECF5" : filesToggleArea.containsMouse ? accent.text : "#8B98AD"
                        font.family: "IBM Plex Sans"
                        font.weight: Font.DemiBold
                        font.pixelSize: G.Type.meta
                        font.letterSpacing: 1
                    }
                    Rectangle {
                        visible: zoomRoot.filesOpen
                        anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
                        height: 2
                        color: accent.color
                    }
                    MouseArea {
                        id: filesToggleArea
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: zoomRoot.filesOpen = !zoomRoot.filesOpen
                    }
                }
                Text {
                    anchors { right: filesToggle.left; rightMargin: 14; verticalCenter: parent.verticalCenter; verticalCenterOffset: 3 }
                    visible: parent.width - termRow.width - mapToggle.width - filesToggle.width > 420
                    text: "ctrl+shift+c/v kopiera/klistra · högerklick · ctrl+shift+t/w ny/stäng"
                    color: "#5C6880"
                    font.family: "IBM Plex Mono"
                    font.pixelSize: G.Type.meta
                }
                Rectangle {
                    visible: !win.v2   // v2: no lines round the terminal (the user 5 Dec: "en ram i terminalen")
                    anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
                    height: 1
                    antialiasing: true   // a 1-unit line at 90–94 % is < 1 px – without this it can vanish (22 Nov)
                    color: "#1A2438"
                }
            }
            Loader {
                id: termLoader
                active: false
                anchors { left: parent.left; right: claudePane.visible ? claudePane.left : parent.right; top: termStrip.bottom; bottom: parent.bottom }
                source: "TerminalView.qml"
            }
            // ── The CLAUDE CODE map beside the terminal (13 Nov): the session in the current tab's folder first ──
            Rectangle {
                id: claudePane
                visible: (claudeFeed.pane || zoomRoot.filesOpen) && parent.width >= 700   // a narrow window: the terminal gets the room
                anchors { right: parent.right; top: termStrip.bottom; bottom: parent.bottom }
                // a file open in FILER: half the tab (the terminal keeps the rest)
                width: zoomRoot.filesOpen && filesPane.fileOpen ? Math.max(420, Math.round(parent.width * 0.5))
                       : Math.min(420, Math.max(320, parent.width * 0.3))
                color: win.fill("#0B1018")
                Rectangle { visible: !win.v2; width: 1; height: parent.height; color: "#1A2438" }
                readonly property bool wanted: claudeFeed.pane && !zoomRoot.filesOpen && terminalView.visible && win.visible && terminalView.width >= 700
                onWantedChanged: claudeFeed.active = wanted
                Component.onCompleted: claudeFeed.active = wanted
                Timer {   // which folder Claude Code runs in, in the tab shown
                    interval: 2000
                    running: claudeFeed.active
                    repeat: true
                    triggeredOnStart: true
                    onTriggered: claudeFeed.folder = terminals.claudeFolder(zoomRoot.termCurrent)
                }
                FilesPane {
                    id: filesPane
                    visible: zoomRoot.filesOpen
                    anchors { fill: parent; leftMargin: 1 }
                }
                G.ClaudeMap {
                    visible: !zoomRoot.filesOpen
                    flat: win.v2
                    anchors { fill: parent; leftMargin: 15; rightMargin: 14; topMargin: 12; bottomMargin: 8 }
                    info: {
                        try {
                            return JSON.parse(claudeFeed.state);
                        } catch (e) {
                            return ({});
                        }
                    }
                    rowsMax: 14
                    onPicked: id => claudeFeed.pick(id)
                }
            }
            Column {
                visible: termTabs.count === 0 && termLoader.status === Loader.Ready && termLoader.item.showTerm   // not under the logo's intro
                anchors.centerIn: parent
                spacing: 14
                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: "Inga terminaler öppna"
                    color: "#8B98AD"
                    font.family: "IBM Plex Sans"
                    font.pixelSize: G.Type.small
                }
                FlatButton {
                    anchors.horizontalCenter: parent.horizontalCenter
                    primary: true
                    text: "+  Ny terminal"
                    onClicked: win.openTerminal("", "")
                }
            }
            Text {
                visible: termLoader.status === Loader.Error
                anchors.centerIn: parent
                text: "Terminalen gick inte att starta (QtWebEngine saknas?)"
                color: "#8B98AD"
                font.family: "IBM Plex Sans"
                font.pixelSize: G.Type.small
            }
        }

        // ── CHATTAR: the chats (of the chosen project), a search, + Ny chatt ──
        // v2: KOMMANDON (V2Commands.qml) – the /commands and your own buttons as tiles
        V2Commands {
            visible: win.v2 && win.view === "commands"
            anchors.fill: viewArea
            win: win
        }
        // v2: MODELLER (V2Models.qml) – who answers, as tiles per group
        V2Models {
            visible: win.v2 && win.view === "models"
            anchors.fill: viewArea
            win: win
        }
        // v2: PROJEKT (V2Projects.qml) – the folders and Kakan's projects as tiles ("Hantera projekt …")
        V2Projects {
            visible: win.v2 && win.view === "projects"
            anchors.fill: viewArea
            win: win
        }
        // v2: HISTORIA (V2History.qml) – every project's chats, grouped
        V2History {
            visible: win.v2 && win.view === "chats"
            anchors.fill: viewArea
            win: win
        }
        Item {
            id: chatsView
            visible: win.view === "chats" && !win.v2
            anchors.fill: viewArea
            property string query: ""
            // [{header} | {chat}], newest first, under I DAG / I GÅR / TIDIGARE
            readonly property var rows: {
                const q = query.trim().toLowerCase();
                const day = new Date();
                day.setHours(0, 0, 0, 0);
                const today = day.getTime() / 1000, yesterday = today - 86400;
                const out = [];
                let last = "";
                for (const c of JSON.parse(backend.conversations)) {
                    if (q && c.title.toLowerCase().indexOf(q) < 0)
                        continue;
                    const t = c.time || 0;
                    const group = t >= today ? "I DAG" : t >= yesterday ? "I GÅR" : "TIDIGARE";
                    if (group !== last) {
                        out.push({ header: group });
                        last = group;
                    }
                    const d = new Date(t * 1000);
                    out.push({ id: c.id, title: c.title,
                               when: t >= yesterday ? Qt.formatTime(d, "hh:mm") : Qt.formatDate(d, "d MMM") });
                }
                return out;
            }

            Row {
                id: chatsTop
                x: 24
                y: 20
                spacing: 12
                FlatButton {
                    primary: true
                    text: "+  Ny chatt"
                    enabledState: !backend.busy
                    onClicked: { backend.newConversation(); win.view = backend.hasKeys ? "chat" : "settings"; }
                }
                Rectangle {
                    width: Math.min(420, chatsView.width - 220)
                    height: 40
                    color: win.fill("#07090D")
                    border.width: 1
                    antialiasing: true   // a 1-unit border at 90–94 % is < 1 px: without this a side vanishes (22 Nov)
                    border.color: chatsSearch.activeFocus ? accent.color : "#1E2A40"
                    TextInput {
                        id: chatsSearch
                        anchors { fill: parent; leftMargin: 12; rightMargin: 12 }
                        verticalAlignment: TextInput.AlignVCenter
                        color: "#E6ECF5"
                        selectionColor: accent.color
                        selectedTextColor: accent.on
                        font.family: "IBM Plex Mono"
                        font.pixelSize: G.Type.small
                        clip: true
                        onTextChanged: chatsView.query = text
                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            visible: chatsSearch.text === ""
                            text: "Sök i chattarna …"
                            color: "#5C6880"
                            font: chatsSearch.font
                        }
                    }
                }
            }
            Label {
                id: chatsLabel
                x: 24
                anchors { top: chatsTop.bottom; topMargin: 18 }
                text: win.project ? "CHATTAR I " + win.project.name.toUpperCase() : "CHATTAR UTANFÖR PROJEKT"
            }
            ListView {
                id: chatsList
                FastWheel { flick: chatsList }
                anchors { left: parent.left; right: parent.right; top: chatsLabel.bottom; bottom: parent.bottom; leftMargin: 24; rightMargin: 24; topMargin: 4; bottomMargin: 12 }
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                model: chatsView.rows
                delegate: Item {
                    id: chatRow
                    required property var modelData
                    readonly property bool active: modelData.id === backend.conversationId
                    width: chatsList.width
                    height: modelData.header !== undefined ? 34 : 40
                    GroupLabel {
                        visible: chatRow.modelData.header !== undefined
                        anchors.bottom: parent.bottom
                        leftPadding: 2
                        text: chatRow.modelData.header || ""
                    }
                    Rectangle {
                        visible: chatRow.modelData.header === undefined
                        anchors.fill: parent
                        color: chatRow.active ? "#12203A" : chatArea2.containsMouse || chatDelArea.containsMouse ? "#111A2A" : "transparent"
                        Rectangle {
                            visible: chatRow.active
                            width: 2
                            height: parent.height
                            color: accent.color
                        }
                        Rectangle {
                            anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
                            height: 1
                            antialiasing: true   // a 1-unit line at 90–94 % is < 1 px – without this it can vanish (22 Nov)
                            color: "#1A2438"
                        }
                        Text {
                            anchors { left: parent.left; leftMargin: 14; right: chatWhen.left; rightMargin: 12; verticalCenter: parent.verticalCenter }
                            // older names were cut at 80 characters without a mark (12 Dec): show the "…"
                            text: (t => t.length === 80 ? t + "…" : t)(chatRow.modelData.title || "")
                            elide: Text.ElideRight
                            color: "#E6ECF5"
                            font.family: "IBM Plex Sans"
                            font.weight: chatRow.active ? Font.DemiBold : Font.Normal
                            font.pixelSize: G.Type.body
                        }
                        Text {
                            id: chatWhen
                            anchors { right: chatDel.left; rightMargin: 14; verticalCenter: parent.verticalCenter }
                            text: chatRow.modelData.when || ""
                            color: "#8B98AD"
                            font.family: "IBM Plex Mono"
                            font.pixelSize: G.Type.meta
                        }
                        MouseArea {
                            id: chatArea2
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                backend.openConversation(chatRow.modelData.id);
                                win.view = "chat";
                            }
                        }
                        Text {
                            id: chatDel
                            anchors { right: parent.right; rightMargin: 14; verticalCenter: parent.verticalCenter }
                            opacity: chatArea2.containsMouse || chatDelArea.containsMouse ? 1 : 0
                            text: "×"
                            color: chatDelArea.containsMouse ? "#E6ECF5" : "#8B98AD"
                            font.pixelSize: 18
                            MouseArea {
                                id: chatDelArea
                                anchors { fill: parent; margins: -6 }
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: backend.deleteConversation(chatRow.modelData.id)
                            }
                        }
                    }
                }
            }
            Text {
                anchors { top: chatsLabel.bottom; topMargin: 16; left: parent.left; leftMargin: 24 }
                visible: chatsView.rows.length === 0
                text: chatsView.query ? "Ingen chatt med de orden." : "Inga chattar än."
                color: "#8B98AD"
                font.family: "IBM Plex Sans"
                font.pixelSize: G.Type.small
            }
        }

        // ── Kakans reserv (punkt 17, 7 Nov): asked once when Claude Code / Codex is found logged in; Nej = never again ──
        MouseArea {  // the window behind it waits
            anchors.fill: parent
            z: 50
            visible: reserveBox.visible
        }
        Rectangle {
            id: reserveBox
            objectName: "reserveBox"
            visible: win.reserveInfo.ask === true
            z: 51
            anchors.centerIn: parent
            width: Math.min(560, parent.width - 40)
            height: reserveCol.height + 44
            color: win.solid("#0B1018")
            border.width: win.v2 ? 0 : 1   // v2: no frame – the accent line on top (V2PopTop), as the quick box
            antialiasing: true   // a 1-unit border at 90–94 % is < 1 px: without this a side vanishes (22 Nov)
            border.color: accent.color
            V2PopGlass {}
            V2PopTop {}
            Column {
                id: reserveCol
                x: 24
                y: 22
                width: parent.width - 48
                spacing: 14
                Text {
                    text: "Ska " + (win.reserveInfo.program || "") + " hjälpa " + win.ai + "?"
                    color: "#E6ECF5"
                    font.family: "Chakra Petch"
                    font.weight: Font.DemiBold
                    font.pixelSize: 20
                }
                Text {
                    width: parent.width
                    wrapMode: Text.WordWrap
                    text: (win.reserveInfo.program || "") + " är inloggat på datorn. " + win.ai + " kan använda det som reserv:\n\n"
                          + "•  När ett spel kör vilar lokala AI:n – då svarar " + (win.reserveInfo.fast || "") + " i stället.\n"
                          + "•  När " + win.ai + " fastnar kommer knappen \"Försök igen med " + (win.reserveInfo.fast || "") + "\" under svaret – du väljer själv.\n"
                          + "•  Kommer den inte vidare tar " + (win.reserveInfo.strong || "") + " över.\n\n"
                          + "Den använder " + win.aiGen + " verktyg och ändrar bara via korten, när du trycker Tillåt. "
                          + "Det drar av kvoten på ditt abonnemang – det syns i kvot-widgeten i toppfältet. "
                          + "Aldrig i ett Privat-projekt, aldrig bilder.\n\n"
                          + "Du kan ändra det när du vill i Inställningar → Skicka vidare."
                    color: "#8B98AD"
                    font.family: "IBM Plex Sans"
                    font.pixelSize: G.Type.small
                    lineHeight: 1.15
                }
                Row {
                    spacing: 10
                    FlatButton {
                        primary: true
                        text: "Ja, koppla in"
                        onClicked: backend.setReserve(true)
                    }
                    FlatButton {
                        text: "Nej, aldrig"
                        onClicked: backend.setReserve(false)
                    }
                }
            }
        }

        // ── A folder's menu (PROJEKT → MAPPAR): VS Code or Claude Code in the terminal ──
        MouseArea {  // a click beside it closes it
            anchors.fill: parent
            z: 40
            visible: folderMenu.visible
            onClicked: folderMenu.visible = false
        }
        Rectangle {
            id: folderMenu
            objectName: "folderMenu"
            property var folder: ({})
            property var pushInfo: ({ "ahead": 0 })   // Pusha (5 Dec): the commits not yet on GitHub
            function openAt(row, f) {
                folder = f;
                pushInfo = JSON.parse(backend.pushInfo(f.path || ""));
                const p = row.mapToItem(zoomRoot, row.width + 6, 0);
                x = Math.min(p.x, zoomRoot.width - width - 8);
                y = Math.min(p.y, zoomRoot.height - height - 8);
                visible = true;
            }
            function here(command) {
                visible = false;
                win.openTerminal(folder.path, command);
            }
            function run(how) {
                visible = false;
                const why = backend.openFolder(folder.path, how);
                toast.show(why || (how === "code" ? "VS Code öppnas i " : "Claude Code startar i ") + folder.name + " …");
            }
            visible: false
            z: 41
            width: 280
            height: folderMenuCol.height + 2
            color: win.solid("#0B1018")
            border.width: win.v2 ? 0 : 1   // v2: no frame – the accent line on top (V2PopTop), as the quick box
            antialiasing: true   // a 1-unit border at 90–94 % is < 1 px: without this a side vanishes (22 Nov)
            border.color: accent.color
            V2PopGlass {}
            V2PopTop {}
            Column {
                id: folderMenuCol
                x: 1
                y: 1
                width: parent.width - 2
                GroupLabel {
                    width: parent.width
                    bottomPadding: 8
                    elide: Text.ElideRight
                    text: (folderMenu.folder.name || "").toUpperCase()
                }
                Text {
                    width: parent.width
                    leftPadding: 12
                    rightPadding: 12
                    bottomPadding: 8
                    elide: Text.ElideMiddle
                    text: folderMenu.folder.path || ""
                    color: "#5C6880"
                    font.family: "IBM Plex Mono"
                    font.pixelSize: G.Type.meta
                }
                PanelRow { height: 36; text: "Öppna i VS Code"; note: "som vanligt"; onClicked: folderMenu.run("code") }
                PanelRow { visible: hasWeb; height: 36; text: "Claude Code här"; note: "i TERMINAL"; onClicked: folderMenu.here(backend.claudeCommand()) }
                PanelRow { height: 36; text: "Claude Code i eget fönster"; note: "Ghostty"; onClicked: folderMenu.run("terminal") }
                PanelRow { visible: hasWeb && backend.codex; height: 36; text: "Codex här"; note: "i TERMINAL"; onClicked: folderMenu.here(backend.aiCommand("codex")) }
                PanelRow { visible: backend.codex; height: 36; text: "Codex i eget fönster"; note: "Ghostty"; onClicked: folderMenu.run("codex") }
                // Pusha (5 Dec, the user: the quota ran out and the commits could not be pushed without Claude) – only
                // when something waits; the box below shows what and asks first
                PanelRow {
                    visible: (folderMenu.pushInfo.ahead || 0) > 0
                    height: 36
                    text: "Pusha (" + folderMenu.pushInfo.ahead + (folderMenu.pushInfo.ahead === 1 ? " commit)" : " commits)")
                    note: "till GitHub"
                    onClicked: {
                        folderMenu.visible = false;
                        pushBox.openFor(folderMenu.folder, folderMenu.pushInfo);
                    }
                }
                PanelRow {
                    height: 32
                    dim: true
                    text: "Ta bort från listan"
                    note: "mappen finns kvar"
                    onClicked: {
                        folderMenu.visible = false;
                        backend.removeFolder(folderMenu.folder.path);
                    }
                }
            }
        }

        // ── Pusha: the box that asks first (5 Dec) – the commits, the branch, Pusha/Avbryt; then the answer in plain
        // Swedish. gitpush.py does pull --rebase + push (never a commit, never --force; a clash is undone) ──
        MouseArea {
            anchors.fill: parent
            z: 42
            visible: pushBox.visible
            onClicked: if (!pushBox.busy) pushBox.visible = false
        }
        Rectangle {
            id: pushBox
            objectName: "pushBox"
            property var folder: ({})
            property var info: ({ "ahead": 0, "commits": [] })
            property bool busy: false
            property var result: null   // {ok, text} when done
            function openFor(f, i) {
                folder = f;
                info = i;
                busy = false;
                result = null;
                visible = true;
            }
            function start() {
                busy = true;
                backend.pushFolder(folder.path);
            }
            Connections {
                target: backend
                function onPushDone(path, json) {
                    if (path !== pushBox.folder.path)
                        return;
                    pushBox.busy = false;
                    pushBox.result = JSON.parse(json);
                }
            }
            visible: false
            z: 43
            anchors.centerIn: parent
            width: Math.min(520, parent.width - 40)
            height: pushCol.height + 44
            color: win.solid("#0B1018")
            border.width: win.v2 ? 0 : 1
            antialiasing: true
            border.color: accent.color
            V2PopGlass {}
            V2PopTop {}
            Column {
                id: pushCol
                x: 22
                y: 22
                width: parent.width - 44
                spacing: 12
                Text {
                    text: "PUSHA " + (pushBox.folder.name || "").toUpperCase()
                    width: parent.width
                    elide: Text.ElideRight
                    color: "#E6ECF5"
                    font.family: "Chakra Petch"
                    font.weight: Font.DemiBold
                    font.pixelSize: 16
                    font.letterSpacing: 1.5
                }
                Text {
                    visible: !pushBox.result
                    width: parent.width
                    wrapMode: Text.WordWrap
                    text: (pushBox.info.ahead === 1 ? "1 commit väntar" : pushBox.info.ahead + " commits väntar")
                          + " på grenen " + (pushBox.info.branch || "?") + " och skickas till " + (pushBox.info.upstream || "GitHub")
                          + ". Först hämtas det som är nytt på GitHub, sedan skickas dina."
                    color: "#8B98AD"
                    font.family: "IBM Plex Sans"
                    font.pixelSize: G.Type.small
                }
                Column {   // the commits, the newest first (as git log)
                    visible: !pushBox.result
                    width: parent.width
                    spacing: 4
                    Repeater {
                        model: (pushBox.info.commits || []).slice(0, 12)
                        Text {
                            required property var modelData
                            width: pushCol.width
                            elide: Text.ElideRight
                            text: "•  " + modelData
                            color: "#C9D3E3"
                            font.family: "IBM Plex Sans"
                            font.pixelSize: G.Type.small
                        }
                    }
                    Text {
                        visible: (pushBox.info.commits || []).length > 12
                        text: "… och " + ((pushBox.info.commits || []).length - 12) + " till"
                        color: "#5C6880"
                        font.family: "IBM Plex Sans"
                        font.pixelSize: G.Type.small
                    }
                }
                Text {
                    visible: !!pushBox.result || pushBox.busy
                    width: parent.width
                    wrapMode: Text.WordWrap
                    text: pushBox.busy ? "Pushar … (kan ta en halv minut)" : (pushBox.result ? pushBox.result.text : "")
                    color: pushBox.result && !pushBox.result.ok ? accent.errorBright : "#E6ECF5"
                    font.family: "IBM Plex Sans"
                    font.pixelSize: 14
                }
                Item { width: 1; height: 4 }
                Row {
                    spacing: 10
                    // Klassisk's buttons and v2's (no frame) – the same choices
                    FlatButton {
                        visible: !win.v2 && !pushBox.result
                        primary: true
                        enabledState: !pushBox.busy
                        text: "Pusha"
                        onClicked: pushBox.start()
                    }
                    FlatButton {
                        visible: !win.v2
                        enabledState: !pushBox.busy
                        text: pushBox.result ? "Stäng" : "Avbryt"
                        onClicked: pushBox.visible = false
                    }
                    V2Button {
                        visible: win.v2 && !pushBox.result
                        primary: true
                        enabledState: !pushBox.busy
                        text: "Pusha"
                        onClicked: pushBox.start()
                    }
                    V2Button {
                        visible: win.v2
                        enabledState: !pushBox.busy
                        text: pushBox.result ? "Stäng" : "Avbryt"
                        onClicked: pushBox.visible = false
                    }
                }
            }
        }


        // ── Chat ─────────────────────────────────────────────────

        Item {
            id: chatArea
            visible: win.view === "chat"
            anchors.fill: viewArea
            // The conversation and the input fill the width from the left edge (the user 22 Nov: the centred
            // column of 960 looked worse – docs/ux/norm.md 1, the exception for Goblin AI). side(m): the margin m.
            function side(m) { return m }

            // The teacher's chats (project "Lärläge"): back to the lesson
            FlatButton {
                z: 5
                visible: backend.currentProject === "learn"
                anchors { right: parent.right; rightMargin: 24; top: parent.top; topMargin: 16 }
                small: true
                text: "← Tillbaka till lektionen"
                onClicked: { win.view = "learn"; win.learnSetup = false; win.reloadModule(); }
            }

            // Empty: welcome + examples – above the (empty) chat list, which took the clicks (30 Oct). In its own
            // scrolling area above the input: in a small window it ran in under the input (22 Nov)
            Flickable {
                id: welcomeFlick
                FastWheel { flick: welcomeFlick }
                z: 2
                visible: chatModel.count === 0 && !backend.busy
                anchors { left: parent.left; right: parent.right; top: parent.top; bottom: ownButtons.top }
                contentHeight: Math.max(height, welcomeCol.height + 48)
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                Column {
                    id: welcomeCol
                    x: (welcomeFlick.width - width) / 2
                    y: Math.max(24, (welcomeFlick.height - height) / 2 - 30)
                    spacing: 18
                    width: Math.min(win.v2 ? 640 : 560, welcomeFlick.width - 80)

                    Image {
                        visible: !win.v2
                        anchors.horizontalCenter: parent.horizontalCenter
                        source: logoUrl
                        sourceSize.width: 72
                        sourceSize.height: 72
                    }
                    // v2: Kakan herself greets (her picture, as in the menu) – the logo when she has none
                    Image {
                        visible: win.v2
                        anchors.horizontalCenter: parent.horizontalCenter
                        width: backend.avatar !== "" ? 120 : 72
                        height: width
                        source: backend.avatar !== "" ? backend.avatar : logoUrl
                        sourceSize: Qt.size(256, 256)
                        fillMode: Image.PreserveAspectCrop
                        smooth: true
                        mipmap: true
                        asynchronous: true
                    }
                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        width: Math.min(implicitWidth, parent.width)
                        horizontalAlignment: Text.AlignHCenter
                        wrapMode: Text.WordWrap
                        text: win.v2 ? (win.project ? win.project.name : "Hej! Vad kan jag hjälpa dig med?")
                                     : win.project ? win.project.name.toUpperCase() : "VAD KAN JAG HJÄLPA DIG MED?"
                        color: "#E6ECF5"
                        font.family: "Chakra Petch"
                        font.weight: win.v2 ? Font.DemiBold : Font.Bold
                        font.pixelSize: win.v2 ? 30 : 24
                        font.letterSpacing: win.v2 ? 0 : 3
                    }
                    Text {
                        width: parent.width
                        horizontalAlignment: Text.AlignHCenter
                        wrapMode: Text.WordWrap
                        text: win.project
                              ? "Ny chatt i projektet" + (win.project.files.length ? " – " + win.project.files.length + " fasta filer följer med" : "")
                                + ({ "local-only": " · bara lokal AI", "local-first": " · lokal AI först", "cloud-first": " · molnet först",
                                     "cloud-only": " · bara molnet" }[win.project.order] || "") + "."
                              : "Fråga vad du vill, be om hjälp med datorn, eller bifoga en textfil som ska rättas. Kommandon körs bara när du trycker Kör."
                        color: "#8B98AD"
                        font.family: "IBM Plex Sans"
                        font.pixelSize: G.Type.body   // running text (norm 3)
                    }
                    Flow {
                        width: parent.width
                        visible: !win.project && !win.v2
                        spacing: 10
                        Repeater {
                            model: win.examples
                            FlatButton {
                                required property string modelData
                                small: true
                                text: modelData
                                // A try at once (the user: "tryck på dom för att testa funktionen"); the file one picks the file first
                                onClicked: {
                                    if (modelData.indexOf("fil") >= 0) {
                                        input.text = modelData;
                                        input.forceActiveFocus();
                                        openDialog.open();
                                    } else {
                                        win.send(modelData);
                                    }
                                }
                            }
                        }
                    }
                    // v2: the examples as tiles, two by two – the same press as the buttons above
                    Grid {
                        id: exampleGrid
                        visible: !win.project && win.v2
                        width: parent.width
                        columns: 2
                        spacing: 10
                        topPadding: 6
                        Repeater {
                            model: win.v2 ? win.examples : []
                            Rectangle {
                                id: exTile
                                required property string modelData
                                width: (exampleGrid.width - 10) / 2
                                height: 64
                                color: exArea.containsMouse ? Qt.rgba(0.9, 0.93, 0.96, 0.09) : Qt.rgba(0.9, 0.93, 0.96, 0.045)
                                Behavior on color { enabled: typeof look !== "undefined" && !!look && look.motion === true; ColorAnimation { duration: 140 } }
                                G.Light { hovered: exArea.containsMouse }
                                Text {
                                    anchors { left: parent.left; leftMargin: 16; right: exArrow.left; rightMargin: 8; verticalCenter: parent.verticalCenter }
                                    wrapMode: Text.WordWrap
                                    maximumLineCount: 2
                                    elide: Text.ElideRight
                                    text: exTile.modelData
                                    color: "#E6ECF5"
                                    font.family: "IBM Plex Sans"
                                    font.pixelSize: G.Type.small
                                }
                                Text {
                                    id: exArrow
                                    anchors { right: parent.right; rightMargin: 14; verticalCenter: parent.verticalCenter }
                                    text: "→"
                                    color: exArea.containsMouse ? accent.text : "#5C6880"
                                    font.family: "IBM Plex Sans"
                                    font.pixelSize: G.Type.body
                                }
                                MouseArea {
                                    id: exArea
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        if (exTile.modelData.indexOf("fil") >= 0) {
                                            input.text = exTile.modelData;
                                            input.forceActiveFocus();
                                            openDialog.open();
                                        } else {
                                            win.send(exTile.modelData);
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }

            ListView {
                id: messagesView
                FastWheel { flick: messagesView }
                anchors { left: parent.left; right: parent.right; top: parent.top; bottom: ownButtons.top }
                anchors.leftMargin: chatArea.side(40)
                anchors.rightMargin: chatArea.side(40)
                topMargin: 32
                bottomMargin: 24
                spacing: 22
                clip: true
                model: chatModel
                boundsBehavior: Flickable.StopAtBounds
                onCountChanged: Qt.callLater(positionViewAtEnd)
                // Follow the steps as they grow while at the bottom; working again (Tillåt on a card) follows again –
                // after Tillåt the view stayed at the card (2 Nov, the user)
                property bool follow: true
                onContentYChanged: follow = originY + contentHeight + bottomMargin - height - contentY < 80
                onContentHeightChanged: if (follow) Qt.callLater(positionViewAtEnd)
                Connections {
                    target: backend
                    function onBusyChanged() {
                        if (backend.busy) {
                            messagesView.follow = true;
                            Qt.callLater(messagesView.positionViewAtEnd);
                        }
                    }
                }

                // While the AI works: "KAKAN tänker …" with the steps, a stripe in the accent like an answer's
                // (the thinking avatar is in the KAKAN box since 1 Nov)
                footer: Item {
                    width: messagesView.width
                    height: backend.busy ? workCol.height + 24 : 0
                    visible: backend.busy
                    Rectangle {
                        visible: !win.v2
                        x: 0
                        y: 12
                        width: 2
                        height: workCol.height
                        color: accent.color
                    }
                    // v2: her thinking picture beside it instead of the stripe
                    Avatar32 { visible: win.v2; y: 8; thinking: true }
                    Column {
                        id: workCol
                        x: win.v2 ? 44 : 16
                        y: 12
                        width: Math.min(860, messagesView.width) - x
                        spacing: 8
                        Row {
                            spacing: 10
                            Text {
                                text: win.v2 ? (backend.aiName || "Goblin AI") : (backend.aiName || "Goblin AI").toUpperCase()
                                color: accent.text
                                font.family: "Chakra Petch"
                                font.weight: Font.DemiBold
                                font.pixelSize: win.v2 ? G.Type.body : G.Type.label
                                font.letterSpacing: win.v2 ? 0 : 2
                            }
                            G.FadeText {   // Stil: Levande – fades over to what she does next
                                value: backend.status || "tänker …"
                                color: "#8B98AD"
                                font.family: "IBM Plex Mono"
                                font.pixelSize: G.Type.label
                            }
                        }
                        StepList {
                            width: parent.width
                            steps: JSON.parse(backend.steps)
                            visible: steps.length > 0
                        }
                        // Steg 4 (30 Nov): her words as the local AI writes them – the finished answer (cards,
                        // sources) replaces it; code blocks wait for it (goblinai.live_shown)
                        Text {
                            id: liveAnswer
                            width: Math.min(860, parent.width)
                            visible: backend.liveText !== ""
                            height: visible ? implicitHeight : 0
                            text: backend.liveText + (liveCursor.on ? " ▍" : "  ")
                            textFormat: Text.MarkdownText
                            wrapMode: Text.Wrap
                            color: "#E6ECF5"
                            font.family: "IBM Plex Sans"
                            font.pixelSize: G.Type.body
                            Timer {
                                id: liveCursor
                                property bool on: true
                                interval: 530
                                repeat: true
                                running: liveAnswer.visible
                                onTriggered: on = !on
                            }
                        }
                        Rectangle {
                            width: 160
                            height: 3
                            color: "#12203A"
                            clip: true
                            Rectangle {
                                width: 48
                                height: parent.height
                                color: accent.color
                                SequentialAnimation on x {
                                    running: backend.busy
                                    loops: Animation.Infinite
                                    NumberAnimation { from: -48; to: 160; duration: 1100; easing.type: Easing.InOutQuad }
                                }
                            }
                        }
                    }
                }

                delegate: Item {
                    id: msgItem
                    required property string msg
                    required property int index
                    readonly property var m: JSON.parse(msg)
                    readonly property real maxWidth: Math.min(876, messagesView.width) - inset
                    // Who answered: Claude Code (Fråga Claude) by its name, otherwise the AI's own name
                    readonly property string who: m.role === "user" ? "DU" : m.role === "error" ? "FEL"
                                                  : /^Claude .*läste/.test(m.service || "") ? "CLAUDE"
                                                  : (backend.aiName || "Goblin AI").toUpperCase()
                    // Goblin AI v2 (5 Dec): a chat – her answers at the left beside her picture, your questions at the
                    // right in a bubble in a faint accent; the names in ordinary letters
                    readonly property bool mine: win.v2 && m.role === "user"
                    readonly property bool showActions: !win.v2 || msgHover.hovered
                    HoverHandler { id: msgHover }
                    readonly property real inset: win.v2 && !mine ? 44 : 16
                    readonly property string whoV2: m.role === "user" ? "Du" : m.role === "error" ? "Fel"
                                                    : /^Claude .*läste/.test(m.service || "") ? "Claude" : (backend.aiName || "Goblin AI")

                    width: messagesView.width
                    height: metaRow.height + 6 + (m.role === "user" ? userBox.height : m.role === "error" ? errorText.height
                                                  : m.role === "ack" ? ackText.height : answer.height)

                    Avatar32 {
                        visible: win.v2 && (msgItem.m.role === "assistant" || msgItem.m.role === "ack") && msgItem.who !== "CLAUDE"
                        y: -4
                        opacity: msgItem.m.role === "ack" ? 0.6 : 1
                    }
                    // A log, like the sketch (1 Nov): a thin stripe (the accent for answers), then who · time · model
                    Rectangle {
                        visible: !win.v2
                        width: 2
                        height: parent.height
                        color: msgItem.m.role === "assistant" || msgItem.m.role === "ack" ? accent.color
                               : msgItem.m.role === "error" ? accent.errorBright : "#1E2A40"
                        opacity: msgItem.m.role === "ack" ? 0.5 : 1
                    }
                    Row {
                        id: metaRow
                        x: msgItem.mine ? msgItem.width - width : msgItem.inset
                        height: 20
                        spacing: 10
                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: win.v2 ? msgItem.whoV2 : msgItem.who
                            color: msgItem.m.role === "assistant" || msgItem.m.role === "ack" ? accent.text
                                   : msgItem.m.role === "error" ? accent.errorBright : win.v2 ? "#8B98AD" : "#E6ECF5"
                            font.family: "Chakra Petch"
                            font.weight: Font.DemiBold
                            font.pixelSize: win.v2 ? G.Type.small : G.Type.label
                            font.letterSpacing: win.v2 ? 0 : 2
                        }
                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            visible: !!msgItem.m.time
                            text: msgItem.m.time || ""
                            color: "#8B98AD"
                            font.family: "IBM Plex Mono"
                            font.pixelSize: G.Type.meta
                        }
                        Rectangle {
                            anchors.verticalCenter: parent.verticalCenter
                            visible: msgItem.m.role === "assistant" && !!msgItem.m.service
                            width: Math.min(serviceTag.implicitWidth + 14, msgItem.maxWidth - 160)
                            height: 18
                            color: "transparent"
                            border.width: 1
                            antialiasing: true   // a 1-unit border at 90–94 % is < 1 px: without this a side vanishes (22 Nov)
                            border.color: accent.color
                            Text {
                                id: serviceTag
                                anchors { fill: parent; leftMargin: 7; rightMargin: 7 }
                                verticalAlignment: Text.AlignVCenter
                                elide: Text.ElideRight
                                text: msgItem.m.service || ""
                                color: accent.text
                                font.family: "IBM Plex Mono"
                                font.pixelSize: G.Type.meta
                            }
                        }
                    }

                    // The user's question, dim, like a line typed in a terminal (26 Oct)
                    Item {
                        id: userBox
                        visible: msgItem.m.role === "user"
                        // v2: a bubble at the right as wide as the words (at most 70 %), padded
                        readonly property real natural: Math.max(userMeasure.implicitWidth, msgItem.m.images && msgItem.m.images.length ? 360 : 0,
                                                                 msgItem.m.file !== "" ? 240 : 0, msgItem.m.picture ? 120 : 0)
                        x: msgItem.mine ? msgItem.width - width : 16
                        y: metaRow.height + 6
                        width: msgItem.mine ? Math.min(msgItem.maxWidth * 0.7, natural + 32) : msgItem.maxWidth
                        height: userCol.height + (msgItem.mine ? 22 : 0)
                        Text {   // the words' own width, unwrapped (the longest line) – the bubble's width without a loop
                            id: userMeasure
                            visible: false
                            text: msgItem.mine ? msgItem.m.text : ""
                            font.family: "IBM Plex Sans"
                            font.pixelSize: G.Type.body
                        }
                        Rectangle {
                            visible: msgItem.mine
                            anchors.fill: parent
                            color: Qt.rgba(accent.color.r, accent.color.g, accent.color.b, 0.16)
                            Rectangle { anchors.right: parent.right; width: 2; height: parent.height; color: accent.color; opacity: 0.7 }
                        }
                        Column {
                            id: userCol
                            x: msgItem.mine ? 16 : 0
                            y: msgItem.mine ? 11 : 0
                            width: parent.width - 2 * x
                            spacing: 8
                            Text {
                                visible: !!msgItem.m.picture
                                text: "SKAPA BILD"
                                color: accent.text
                                font.family: "Chakra Petch"
                                font.weight: Font.DemiBold
                                font.pixelSize: G.Type.meta
                                font.letterSpacing: 2
                            }
                            TextEdit {
                                id: userWords
                                width: msgItem.mine ? userCol.width : Math.min(implicitWidth, userCol.width)
                                visible: msgItem.m.text !== ""
                                text: msgItem.m.text
                                readOnly: true
                                selectByMouse: true
                                wrapMode: TextEdit.Wrap
                                color: msgItem.mine ? "#E6ECF5" : "#B8C2D3"
                                selectionColor: accent.color
                                font.family: msgItem.mine ? "IBM Plex Sans" : "IBM Plex Mono"
                                font.pixelSize: G.Type.body
                            }
                            Flow {
                                visible: !!msgItem.m.images && msgItem.m.images.length > 0
                                width: userCol.width
                                spacing: 8
                                Repeater {
                                    model: msgItem.m.images || []
                                    Image {
                                        required property string modelData
                                        source: win.fileUrl(modelData)
                                        sourceSize.width: 360
                                        width: Math.min(360, userCol.width)
                                        fillMode: Image.PreserveAspectFit
                                        asynchronous: true
                                        MouseArea {
                                            anchors.fill: parent
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: Qt.openUrlExternally(win.fileUrl(parent.modelData))
                                        }
                                    }
                                }
                            }
                            Text {
                                visible: msgItem.m.file !== ""
                                text: "📎  " + msgItem.m.file
                                color: "#8B98AD"
                                font.family: "IBM Plex Mono"
                                font.pixelSize: G.Type.small
                            }
                        }
                    }

                    // Steg 3b (30 Nov): her one sentence before the work – small, dim, no buttons (the user's choice a)
                    TextEdit {
                        id: ackText
                        visible: msgItem.m.role === "ack"
                        x: msgItem.inset
                        y: metaRow.height + 6
                        width: msgItem.maxWidth
                        height: visible ? implicitHeight : 0
                        text: msgItem.m.role === "ack" ? msgItem.m.text : ""
                        readOnly: true
                        selectByMouse: true
                        wrapMode: TextEdit.Wrap
                        color: "#8B98AD"
                        selectionColor: accent.color
                        font.family: "IBM Plex Sans"
                        font.italic: true
                        font.pixelSize: G.Type.small
                    }

                    Text {
                        id: errorText
                        visible: msgItem.m.role === "error"
                        x: msgItem.inset
                        y: metaRow.height + 6
                        width: msgItem.maxWidth
                        text: msgItem.m.text + "\n\nKolla nätverket, eller lägg till fler tjänster under Inställningar."
                        wrapMode: Text.WordWrap
                        color: "#E8A0A4"
                        font.family: "IBM Plex Sans"
                        font.pixelSize: G.Type.body
                    }

                    // The answer: text, command cards, new file versions, code
                    Column {
                        id: answer
                        visible: msgItem.m.role === "assistant"
                        x: msgItem.inset
                        y: metaRow.height + 6
                        width: msgItem.maxWidth
                        spacing: 14

                        // "▸ 4 steg · 12,3 s": what was done, folded out on a click
                        Column {
                            id: stepsBox
                            property bool open: false
                            readonly property var steps: msgItem.m.steps || []
                            visible: steps.length > 0
                            width: parent.width
                            spacing: 6
                            Text {
                                text: (stepsBox.open ? "▾ " : "▸ ") + stepsBox.steps.length + " steg · "
                                      + stepsBox.steps.reduce((a, s) => a + (s.secs || 0), 0).toLocaleString(Qt.locale("sv_SE"), "f", 1) + " s"
                                color: stepsArea.containsMouse ? "#E6ECF5" : "#8B98AD"
                                font.family: "IBM Plex Sans"
                                font.pixelSize: G.Type.small
                                MouseArea {
                                    id: stepsArea
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: stepsBox.open = !stepsBox.open
                                }
                            }
                            StepList {
                                visible: stepsBox.open
                                width: parent.width
                                steps: stepsBox.steps
                            }
                        }

                        Repeater {
                            model: msgItem.m.role === "assistant" ? msgItem.m.segments : []

                            Item {
                                id: segItem
                                required property var modelData
                                required property int index
                                readonly property var s: modelData
                                function calendarHead(c) {  // what was done, by agenda.py
                                    if (c.state === "undone")
                                        return "ÅNGRAT"
                                    if (c.action === "delete")
                                        return c.what ? "PÅMINNELSE BORTTAGEN" : "BORTTAGET UR KALENDERN"
                                    if (c.action === "move")
                                        return c.what ? "PÅMINNELSE FLYTTAD" : "FLYTTAT I KALENDERN"
                                    return c.what ? "PÅMINNELSE" : c.state === "saved" || c.state === "failed" ? "INLAGT I KALENDERN" : "LÄGGA IN I KALENDERN?"
                                }
                                property bool showCode: false  // command cards: the plain text first, the code behind "Visa koden" (31 Oct)
                                width: answer.width
                                height: s.type === "text" ? mdText.height : card.height

                                TextEdit {
                                    id: mdText
                                    visible: segItem.s.type === "text"
                                    width: parent.width
                                    text: segItem.s.type === "text" ? segItem.s.text : ""
                                    textFormat: TextEdit.MarkdownText
                                    readOnly: true
                                    selectByMouse: true
                                    wrapMode: TextEdit.Wrap
                                    color: "#E6ECF5"
                                    selectionColor: accent.color
                                    font.family: "IBM Plex Sans"
                                    font.pixelSize: G.Type.body
                                    // web → browser, folder → file manager, goblin-show: → the file selected in its folder
                                    onLinkActivated: link => link.startsWith("goblin-show:")
                                                     ? backend.showInFolder(decodeURIComponent(link.slice(12)))
                                                     : Qt.openUrlExternally(link)
                                    HoverHandler { cursorShape: mdText.hoveredLink ? Qt.PointingHandCursor : Qt.IBeamCursor }
                                }

                                Rectangle {
                                    id: card
                                    visible: segItem.s.type !== "text"
                                    width: parent.width
                                    height: segItem.s.type === "text" ? 0 : cardCol.height + 32
                                    color: win.fill("#0E1420")
                                    border.width: 1
                                    antialiasing: true   // a 1-unit border at 90–94 % is < 1 px: without this a side vanishes (22 Nov)
                                    border.color: segItem.s.type === "blocked" ? accent.error
                                        : segItem.s.state === "running" ? accent.color : "#1E2A40"

                                    Column {
                                        id: cardCol
                                        x: 16
                                        y: 16
                                        width: parent.width - 32
                                        spacing: 12

                                        Label {
                                            // Three levels (25 Oct): reads = runs at once, changes = Tillåt, can't be undone = stopped
                                            text: (segItem.s.total ? segItem.s.num + " AV " + segItem.s.total + "  ·  " : "")
                                                + (segItem.s.type === "command" ? (segItem.s.terminal === "direct" ? "ÖPPNAS I TERMINALEN" : segItem.s.level === "read" ? "KOMMANDO – LÄSER" + (segItem.s.auto ? " · KÖRDES DIREKT" : "")
                                                                                  : segItem.s.level === "change" ? "KOMMANDO – ÄNDRAR NÅGOT, BEHÖVER DITT OK" : "KOMMANDO")
                                                : segItem.s.type === "blocked" ? "STOPPAT – GÅR INTE ATT ÅNGRA"
                                                : segItem.s.type === "image" ? (segItem.s.report ? "RAPPORT" : "BILD")
                                                : segItem.s.type === "shot" ? "SKÄRMBILD"
                                                : segItem.s.type === "memory" ? "MINNE"
                                                : segItem.s.type === "solved" ? "KÄND LÖSNING"
                                                : segItem.s.type === "knowledge" ? (segItem.s.update ? "LÄGGA TILL I KUNSKAPSMINNET?" : "SPARA I KUNSKAPSMINNET?")
                                                : segItem.s.type === "calendar" ? segItem.calendarHead(segItem.s)
                                                : segItem.s.type === "forget" ? "MINNE – GLÖMT"
                                                : segItem.s.type === "file" ? "NY VERSION AV " + segItem.s.name.toUpperCase()
                                                : (segItem.s.lang ? segItem.s.lang.toUpperCase() : "TEXT"))
                                            color: segItem.s.type === "blocked" ? "#E8A0A4" : "#8B98AD"
                                        }

                                        // The card in three parts (the user, 7 Nov): what is wrong and what it becomes are
                                        // Kakan's words (marked so), what changes is Goblin AI's – read from the command itself
                                        Column {
                                            visible: segItem.s.type === "command" && !!segItem.s.wrong
                                            width: parent.width
                                            spacing: 2
                                            Text {
                                                text: "DET HÄR ÄR FEL  ·  enligt " + win.ai
                                                color: "#5C6880"
                                                font.family: "IBM Plex Sans"
                                                font.pixelSize: G.Type.meta
                                                font.letterSpacing: 1
                                            }
                                            Text {
                                                width: parent.width
                                                wrapMode: Text.WordWrap
                                                textFormat: Text.PlainText
                                                text: segItem.s.wrong || ""
                                                color: "#C9D3E2"
                                                font.family: "IBM Plex Sans"
                                                font.pixelSize: G.Type.small
                                            }
                                        }
                                        Text {
                                            visible: segItem.s.type === "command" && !!segItem.s.explain && (!!segItem.s.wrong || !!segItem.s.result)
                                            text: "DET HÄR ÄNDRAS  ·  enligt kommandot"
                                            color: "#5C6880"
                                            font.family: "IBM Plex Sans"
                                            font.pixelSize: G.Type.meta
                                            font.letterSpacing: 1
                                        }
                                        // What the command does in plain Swedish (explain.py); the code only when asked for
                                        Text {
                                            visible: segItem.s.type === "command" && !!segItem.s.explain
                                            width: parent.width
                                            wrapMode: Text.WordWrap
                                            textFormat: Text.PlainText
                                            text: segItem.s.explain || ""
                                            color: "#E6ECF5"
                                            font.family: "IBM Plex Sans"
                                            font.pixelSize: G.Type.body
                                            lineHeight: 1.15
                                        }
                                        FlatButton {
                                            visible: segItem.s.type === "command" && !!segItem.s.explain && segItem.s.state !== "new"
                                            small: true
                                            text: segItem.showCode ? "Dölj koden" : (segItem.s.diff ? "Visa ändringen" : "Visa koden")
                                            onClicked: segItem.showCode = !segItem.showCode
                                        }
                                        // byt_text: before/after – red goes, green comes, grey stays
                                        Rectangle {
                                            visible: segItem.s.type === "command" && !!segItem.s.diff && (segItem.showCode || segItem.s.state === "new")
                                            width: parent.width
                                            height: Math.min(diffCol.implicitHeight + 24, 320)
                                            color: win.fill("#07090D")
                                            border.width: 1
                                            antialiasing: true   // a 1-unit border at 90–94 % is < 1 px: without this a side vanishes (22 Nov)
                                            border.color: "#1A2438"
                                            clip: true
                                            Flickable {
                                                id: diffFlick
                                                FastWheel { flick: diffFlick }
                                                anchors.fill: parent
                                                anchors.margins: 12
                                                contentHeight: diffCol.implicitHeight
                                                boundsBehavior: Flickable.StopAtBounds
                                                Column {
                                                    id: diffCol
                                                    width: parent.width
                                                    spacing: 0
                                                    Text {
                                                        text: segItem.s.diffFile || ""
                                                        color: "#8B98AD"
                                                        font.family: "IBM Plex Sans"
                                                        font.pixelSize: G.Type.small
                                                        bottomPadding: 6
                                                    }
                                                    Repeater {
                                                        model: segItem.showCode || segItem.s.state === "new" ? (segItem.s.diff || []) : []
                                                        Rectangle {
                                                            required property var modelData
                                                            width: diffCol.width
                                                            height: diffLine.implicitHeight + 2
                                                            color: modelData[0] === "-" ? "#2A1418" : modelData[0] === "+" ? "#12261A" : "transparent"
                                                            Text {
                                                                id: diffLine
                                                                x: 6
                                                                y: 1
                                                                width: parent.width - 12
                                                                wrapMode: Text.WrapAnywhere
                                                                textFormat: Text.PlainText
                                                                text: (modelData[0] === " " ? "  " : modelData[0] + " ") + modelData[1]
                                                                color: modelData[0] === "-" ? "#E8A0A4" : modelData[0] === "+" ? "#A6E3B8" : "#8B98AD"
                                                                font.family: "IBM Plex Mono"
                                                                font.pixelSize: G.Type.small
                                                            }
                                                        }
                                                    }
                                                }
                                            }
                                        }

                                        Column {
                                            visible: segItem.s.type === "command" && !!segItem.s.result
                                            width: parent.width
                                            spacing: 2
                                            Text {
                                                text: "SÅ HÄR SKA DET BLI  ·  enligt " + win.ai
                                                color: "#5C6880"
                                                font.family: "IBM Plex Sans"
                                                font.pixelSize: G.Type.meta
                                                font.letterSpacing: 1
                                            }
                                            Text {
                                                width: parent.width
                                                wrapMode: Text.WordWrap
                                                textFormat: Text.PlainText
                                                text: segItem.s.result || ""
                                                color: "#C9D3E2"
                                                font.family: "IBM Plex Sans"
                                                font.pixelSize: G.Type.small
                                            }
                                        }
                                        CodeBox {
                                            visible: ["image", "shot", "memory", "forget", "blocked", "solved", "knowledge", "calendar"].indexOf(segItem.s.type) < 0
                                                     && (segItem.s.type !== "command" || !segItem.s.explain || (segItem.showCode && !segItem.s.diff))
                                            code: segItem.s.code || ""
                                            maxHeight: segItem.s.type === "file" ? 320 : 220
                                        }

                                        // A picture: drawn at once (this computer, Cloudflare or a paid service), shown here
                                        Column {
                                            visible: segItem.s.type === "image"
                                            width: parent.width
                                            spacing: 10
                                            Text {
                                                width: parent.width
                                                wrapMode: Text.WordWrap
                                                maximumLineCount: 3
                                                elide: Text.ElideRight
                                                text: segItem.s.prompt || ""
                                                color: "#8B98AD"
                                                font.family: "IBM Plex Sans"
                                                font.italic: true
                                                font.pixelSize: G.Type.small
                                            }
                                            Column {
                                                visible: ["new", "waiting", "running"].indexOf(segItem.s.state) >= 0
                                                width: parent.width
                                                spacing: 8
                                                Text {
                                                    text: segItem.s.progress || "Ritar bilden…"
                                                    color: "#E6ECF5"
                                                    font.family: "IBM Plex Sans"
                                                    font.pixelSize: G.Type.body
                                                }
                                                Rectangle {
                                                    width: Math.min(parent.width, 360)
                                                    height: 4
                                                    color: "#1A2438"
                                                    clip: true
                                                    Rectangle {
                                                        visible: (segItem.s.fraction || -1) >= 0
                                                        width: parent.width * Math.max(0, Math.min(1, segItem.s.fraction || 0))
                                                        G.Glide on width {}
                                                        height: parent.height
                                                        color: accent.color
                                                    }
                                                    Rectangle {
                                                        visible: (segItem.s.fraction || -1) < 0
                                                        width: 60
                                                        height: parent.height
                                                        color: accent.color
                                                        SequentialAnimation on x {
                                                            running: segItem.s.type === "image" && (segItem.s.fraction || -1) < 0
                                                            loops: Animation.Infinite
                                                            NumberAnimation { from: -60; to: 360; duration: 1300; easing.type: Easing.InOutQuad }
                                                        }
                                                    }
                                                }
                                            }
                                            Image {
                                                id: picture
                                                visible: segItem.s.state === "done" && !!segItem.s.path
                                                source: visible ? "file://" + encodeURI(segItem.s.path) : ""
                                                sourceSize.width: 1120
                                                asynchronous: true
                                                fillMode: Image.PreserveAspectFit
                                                width: Math.min(parent.width, 560)
                                                height: visible && implicitWidth > 0 ? width * implicitHeight / implicitWidth : 0
                                                MouseArea {
                                                    anchors.fill: parent
                                                    cursorShape: Qt.PointingHandCursor
                                                    onClicked: backend.openImage(segItem.s.path)
                                                }
                                            }
                                            Text {
                                                visible: segItem.s.state === "done"
                                                text: (segItem.s.service || "") + "  ·  " + (segItem.s.path || "").split("/").pop()
                                                width: parent.width
                                                elide: Text.ElideMiddle
                                                color: "#5C6880"
                                                font.family: "IBM Plex Sans"
                                                font.pixelSize: G.Type.small
                                            }
                                            Flow {
                                                visible: segItem.s.state === "done"
                                                width: parent.width
                                                spacing: 10
                                                FlatButton { small: true; primary: true; text: "Öppna"; onClicked: backend.openImage(segItem.s.path) }
                                                FlatButton { small: true; text: "Visa i mappen"; onClicked: backend.showImageInFolder(segItem.s.path) }
                                                FlatButton {
                                                    small: true
                                                    text: "Spara som…"
                                                    onClicked: { win.pendingImage = segItem.s.path; saveImageDialog.open(); }
                                                }
                                                FlatButton { small: true; text: "Kopiera bilden"; onClicked: backend.copyImage(segItem.s.path) }
                                                FlatButton {
                                                    visible: !segItem.s.report && backend.canEdit && !/^\s*(stil|style)\s*:/i.test(segItem.s.prompt || "")
                                                    small: true
                                                    text: "Ändra den här"
                                                    onClicked: { win.pictureMode = true; win.editPicture = segItem.s.path; input.forceActiveFocus(); }
                                                }
                                                FlatButton { visible: !segItem.s.report; small: true; text: "Gör en till"; onClicked: backend.anotherImage(msgItem.index, segItem.index) }
                                                FlatButton { visible: !segItem.s.report; small: true; text: "Använd som avatar"; onClicked: backend.setAvatar(segItem.s.path) }
                                                FlatButton { visible: !segItem.s.report; small: true; text: "Som tänkande avatar"; onClicked: backend.setAvatarThinking(segItem.s.path) }
                                                FlatButton { visible: !segItem.s.report && !segItem.s.edit && backend.chatgpt; small: true; text: "Gör om i ChatGPT"; onClicked: backend.imageChatGPT(msgItem.index, segItem.index) }
                                            }
                                            Text {
                                                visible: segItem.s.state === "error"
                                                width: parent.width
                                                wrapMode: Text.WordWrap
                                                text: segItem.s.error || ""
                                                color: accent.errorBright
                                                font.family: "IBM Plex Sans"
                                                font.pixelSize: G.Type.small
                                            }
                                            Row {
                                                visible: segItem.s.state === "error"
                                                spacing: 10
                                                FlatButton { small: true; primary: true; text: "Försök igen"; onClicked: backend.retryImage(msgItem.index, segItem.index) }
                                                FlatButton { small: true; text: "Inställningar"; onClicked: win.openSettings("bilder") }
                                            }
                                        }

                                        // The memory: saved at once, can be undone
                                        Text {
                                            visible: segItem.s.type === "memory" || segItem.s.type === "forget"
                                            width: parent.width
                                            wrapMode: Text.WordWrap
                                            textFormat: Text.PlainText
                                            text: {
                                                const done = segItem.s.done || [];
                                                if (segItem.s.state === "undone")
                                                    return "Ångrat.";
                                                if (done.length === 0)
                                                    return segItem.s.type === "memory" ? "Fanns redan i minnet." : "Hittade inget sådant i minnet.";
                                                return (segItem.s.type === "memory" ? "Kommer ihåg:\n" : "Glömde:\n")
                                                       + done.map(t => "• " + t).join("\n");
                                            }
                                            color: "#C9D3E3"
                                            font.family: "IBM Plex Sans"
                                            font.pixelSize: G.Type.body
                                        }
                                        FlatButton {
                                            visible: (segItem.s.type === "memory" || segItem.s.type === "forget")
                                                     && segItem.s.state === "saved" && (segItem.s.done || []).length > 0
                                            small: true
                                            text: "Ångra"
                                            onClicked: backend.undoMemory(msgItem.index, segItem.index)
                                        }

                                        // The calendar and the reminders (agenda.py; 22 Dec: done at once, the user's decision): what was
                                        // put in, taken away or moved, with Ångra. Lägg in / Nej only when she was unsure
                                        Text {
                                            visible: segItem.s.type === "calendar"
                                            width: parent.width
                                            wrapMode: Text.WordWrap
                                            textFormat: Text.PlainText
                                            text: segItem.s.type === "calendar" ? (segItem.s.title || "") : ""
                                            color: "#E6ECF5"
                                            font.family: "IBM Plex Sans"
                                            font.weight: Font.DemiBold
                                            font.pixelSize: G.Type.body
                                        }
                                        Text {
                                            visible: segItem.s.type === "calendar"
                                            width: parent.width
                                            wrapMode: Text.WordWrap
                                            textFormat: Text.PlainText
                                            text: segItem.s.type === "calendar"
                                                  ? (segItem.s.when || "") + (segItem.s.what || segItem.s.action === "delete" ? "" : "\n") + (segItem.s.what || segItem.s.action === "delete" ? "" : segItem.s.before
                                                     ? "Påminnelse " + (segItem.s.before % 1440 === 0 ? (segItem.s.before / 1440) + (segItem.s.before === 1440 ? " dag" : " dagar")
                                                                       : segItem.s.before % 60 === 0 ? (segItem.s.before / 60) + " h" : segItem.s.before + " min") + " innan"
                                                     : "Ingen påminnelse")
                                                  : ""
                                            color: "#C9D3E3"
                                            font.family: "IBM Plex Sans"
                                            font.pixelSize: G.Type.body
                                        }
                                        Text {
                                            width: parent.width
                                            wrapMode: Text.WordWrap
                                            visible: segItem.s.type === "calendar" && text !== ""
                                            text: segItem.s.state === "saved" ? (segItem.s.said || "")
                                                  : segItem.s.state === "failed" ? (segItem.s.error || "Det gick inte att ångra.")
                                                  : segItem.s.state === "denied" ? "Inte inlagt."
                                                  : segItem.s.state === "undone" ? (segItem.s.said || "Borttaget ur kalendern.")
                                                  : segItem.s.state === "error" ? (segItem.s.error || "Det gick inte.")
                                                  : "Kolla att det stämmer. Inget läggs in förrän du trycker Lägg in."
                                            color: segItem.s.state === "error" || segItem.s.state === "failed" ? accent.errorBright : "#8B98AD"
                                            font.family: "IBM Plex Sans"
                                            font.pixelSize: G.Type.small
                                        }
                                        Row {
                                            visible: segItem.s.type === "calendar" && ["new", "error", "undone"].indexOf(segItem.s.state) >= 0
                                                     && (segItem.s.action || "add") === "add" && !segItem.s.what
                                            spacing: 10
                                            FlatButton {
                                                primary: true
                                                small: true
                                                text: "Lägg in"
                                                onClicked: backend.allowCalendar(msgItem.index, segItem.index)
                                            }
                                            FlatButton {
                                                small: true
                                                text: "Nej"
                                                onClicked: backend.denyCalendar(msgItem.index, segItem.index)
                                            }
                                        }
                                        FlatButton {
                                            visible: segItem.s.type === "calendar" && (segItem.s.state === "saved" || segItem.s.state === "denied")
                                            small: true
                                            text: "Ångra"
                                            onClicked: backend.undoCalendar(msgItem.index, segItem.index)
                                        }

                                        // Kakans kunskapsminne (18 Nov, the user: "hon ger källor, jag kollar, jag godkänner eller nekar"):
                                        // the subject, her facts and the page they come from – Tillåt saves, Nej is remembered
                                        Text {
                                            visible: segItem.s.type === "knowledge"
                                            width: parent.width
                                            wrapMode: Text.WordWrap
                                            textFormat: Text.PlainText
                                            text: segItem.s.type === "knowledge" ? (segItem.s.update ? "Läggs till under: " : "Ny rubrik: ") + (segItem.s.title || "") : ""
                                            color: "#E6ECF5"
                                            font.family: "IBM Plex Sans"
                                            font.weight: Font.DemiBold
                                            font.pixelSize: G.Type.body
                                        }
                                        Text {
                                            visible: segItem.s.type === "knowledge"
                                            width: parent.width
                                            wrapMode: Text.WordWrap
                                            textFormat: Text.PlainText
                                            text: segItem.s.type === "knowledge" ? (segItem.s.facts || "") : ""
                                            color: "#C9D3E3"
                                            font.family: "IBM Plex Sans"
                                            font.pixelSize: G.Type.body
                                        }
                                        Text {
                                            visible: segItem.s.type === "knowledge"
                                            width: parent.width
                                            wrapMode: Text.WrapAnywhere
                                            textFormat: Text.PlainText
                                            text: segItem.s.type === "knowledge" ? "Källa: " + (segItem.s.source ? segItem.s.source + " – " : "") + (segItem.s.url || "") : ""
                                            color: knowSrc.containsMouse ? accent.text : "#8B98AD"
                                            font.family: "IBM Plex Sans"
                                            font.pixelSize: G.Type.small
                                            font.underline: knowSrc.containsMouse
                                            MouseArea {
                                                id: knowSrc
                                                anchors.fill: parent
                                                hoverEnabled: true
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: if (segItem.s.url) Qt.openUrlExternally(segItem.s.url)
                                            }
                                        }
                                        Text {
                                            visible: segItem.s.type === "knowledge"
                                            width: parent.width
                                            wrapMode: Text.WordWrap
                                            text: segItem.s.state === "saved" ? "Sparat i kunskapsminnet – " + win.ai + " läser det vid frågor om ämnet (Inställningar → Kunskap)."
                                                  : segItem.s.state === "denied" ? "Nekat – inte sparat, och föreslås inte igen."
                                                  : segItem.s.state === "error" ? (segItem.s.error || "Gick inte att spara.")
                                                  : "Kolla att fakta stämmer med källan (klicka för att öppna den). Inget sparas förrän du trycker Tillåt."
                                            color: segItem.s.state === "error" ? accent.errorBright : "#8B98AD"
                                            font.family: "IBM Plex Sans"
                                            font.pixelSize: G.Type.small
                                        }
                                        Row {
                                            visible: segItem.s.type === "knowledge" && (segItem.s.state === "new" || segItem.s.state === "error")
                                            spacing: 10
                                            FlatButton {
                                                primary: true
                                                small: true
                                                text: "Tillåt"
                                                onClicked: backend.allowKnowledge(msgItem.index, segItem.index)
                                            }
                                            FlatButton {
                                                small: true
                                                text: "Nej"
                                                onClicked: backend.denyKnowledge(msgItem.index, segItem.index)
                                            }
                                        }
                                        FlatButton {
                                            visible: segItem.s.type === "knowledge" && (segItem.s.state === "saved" || segItem.s.state === "denied")
                                            small: true
                                            text: "Ångra"
                                            onClicked: backend.undoKnowledge(msgItem.index, segItem.index)
                                        }

                                        // A known solution (28 Oct, point 12): saved at once, can be undone; alike an older one → the choice
                                        Text {
                                            visible: segItem.s.type === "solved"
                                            width: parent.width
                                            wrapMode: Text.WordWrap
                                            textFormat: Text.PlainText
                                            text: segItem.s.state === "undone" ? "Ångrat."
                                                  : segItem.s.state === "merged" ? "Den äldre lösningen behölls."
                                                  : (segItem.s.action === "confirmed" ? "Bekräftade den kända lösningen – den har fungerat nu:\n"
                                                     : segItem.s.confirmed === false ? "Sparad som känd lösning (ej bekräftad – " + win.ai + " frågar om den hjälpte när den används):\n"
                                                     : "Sparad som känd lösning – känns igen nästa gång:\n")
                                                    + "Tecken: " + (segItem.s.question || segItem.s.problem || "") + "\n" + (segItem.s.lesson || "")
                                            color: "#C9D3E3"
                                            font.family: "IBM Plex Sans"
                                            font.pixelSize: G.Type.body
                                        }
                                        FlatButton {
                                            visible: segItem.s.type === "solved" && segItem.s.state === "saved"
                                            small: true
                                            text: "Ångra"
                                            onClicked: backend.undoMemory(msgItem.index, segItem.index)
                                        }
                                        SimilarBox {
                                            width: parent.width
                                            visible: segItem.s.type === "solved" && segItem.s.state === "saved" && (segItem.s.similar || []).length > 0
                                            newId: segItem.s.id || ""
                                            olds: segItem.s.type === "solved" ? (segItem.s.similar || []) : []
                                        }

                                        // The AI asks for a screenshot: nothing is taken until the user allows it
                                        Text {
                                            visible: segItem.s.type === "shot"
                                            width: parent.width
                                            wrapMode: Text.WordWrap
                                            text: segItem.s.state === "new"
                                                  ? "Goblin AI vill se din skärm. Bilden skickas till " + backend.shotTarget + "."
                                                  : segItem.s.state === "running" ? "Tar skärmbilden…"
                                                  : segItem.s.state === "skipped" ? "Ingen skärmbild togs."
                                                  : segItem.s.state === "error" ? (segItem.s.error || "Skärmbilden gick inte att ta.")
                                                  : "Skärmbilden är skickad."
                                            color: segItem.s.state === "error" ? accent.errorBright : "#C9D3E3"
                                            font.family: "IBM Plex Sans"
                                            font.pixelSize: G.Type.body
                                        }
                                        Row {
                                            visible: segItem.s.type === "shot" && (segItem.s.state === "new" || segItem.s.state === "error")
                                            spacing: 10
                                            FlatButton {
                                                primary: true
                                                small: true
                                                text: segItem.s.scope === "all" ? "Tillåt – båda skärmarna" : "Tillåt – den här skärmen"
                                                enabledState: !backend.busy && !backend.shooting
                                                onClicked: backend.allowShot(msgItem.index, segItem.index, segItem.s.scope === "all" ? "all" : "screen")
                                            }
                                            FlatButton {
                                                small: true
                                                text: segItem.s.scope === "all" ? "Bara den här skärmen" : "Båda skärmarna"
                                                enabledState: !backend.busy && !backend.shooting
                                                onClicked: backend.allowShot(msgItem.index, segItem.index, segItem.s.scope === "all" ? "screen" : "all")
                                            }
                                            FlatButton {
                                                small: true
                                                text: "Välj område"
                                                enabledState: !backend.busy && !backend.shooting
                                                onClicked: backend.allowShot(msgItem.index, segItem.index, "region")
                                            }
                                            FlatButton {
                                                small: true
                                                text: "Nej"
                                                onClicked: backend.skipShot(msgItem.index, segItem.index)
                                            }
                                        }

                                        // Stopped: something that can't be undone – not shown as something to copy, only why
                                        Text {
                                            visible: segItem.s.type === "blocked"
                                            width: parent.width
                                            wrapMode: Text.WordWrap
                                            text: (backend.aiName || "Goblin AI") + " föreslog något som " + (segItem.s.why || "inte går att ångra")
                                                  + ". Det körs inte – sådant gör du och Claude."
                                            color: "#E6ECF5"
                                            font.family: "IBM Plex Sans"
                                            font.pixelSize: G.Type.small
                                        }

                                        // Command: Tillåt / Nej (changes) or Kör / Hoppa över (reads, when not run at once), then the output
                                        Text {
                                            visible: segItem.s.type === "command" && segItem.s.state === "new" && !!segItem.s.note
                                            text: segItem.s.note || ""
                                            color: "#8B98AD"
                                            font.family: "IBM Plex Sans"
                                            font.pixelSize: G.Type.small
                                        }
                                        Row {
                                            visible: segItem.s.type === "command" && segItem.s.state === "new"
                                            spacing: 10
                                            FlatButton {
                                                primary: true
                                                small: true
                                                text: segItem.s.level === "change" ? "Tillåt" : "Kör"
                                                enabledState: !backend.busy
                                                onClicked: backend.runCommand(msgItem.index, segItem.index)
                                            }
                                            FlatButton {
                                                small: true
                                                text: segItem.s.level === "change" ? "Nej" : "Hoppa över"
                                                onClicked: backend.skipCommand(msgItem.index, segItem.index)
                                            }
                                            FlatButton {
                                                visible: !!segItem.s.explain && !segItem.s.diff  // a change is shown on the card already
                                                small: true
                                                text: segItem.showCode ? "Dölj koden" : (segItem.s.diff ? "Visa ändringen" : "Visa koden")
                                                onClicked: segItem.showCode = !segItem.showCode
                                            }
                                        }
                                        // While it runs: the seconds tick and a bar slides – a quiet command (a 60 s measurement)
                                        // looked like nothing happened (13 Nov)
                                        Column {
                                            visible: segItem.s.type === "command" && segItem.s.state === "running"
                                            width: parent.width
                                            spacing: 8
                                            property real now: Date.now() / 1000
                                            Timer {
                                                interval: 1000
                                                repeat: true
                                                running: parent.visible
                                                onTriggered: parent.now = Date.now() / 1000
                                            }
                                            readonly property bool open: segItem.s.terminal === "direct"  // btop, Moonbyte: open, not on its way
                                            Text {
                                                width: parent.width
                                                wrapMode: Text.WordWrap
                                                text: parent.open ? "Öppet i ett terminalfönster"
                                                    : (segItem.s.terminal ? "Kör i ett terminalfönster – svara där… " : "Kör… ")
                                                      + (segItem.s.started ? Math.max(0, Math.floor(parent.now - segItem.s.started)) + " s" : "")
                                                color: "#E6ECF5"
                                                font.family: "IBM Plex Sans"
                                                font.pixelSize: G.Type.body
                                            }
                                            Rectangle {
                                                visible: !parent.open
                                                width: Math.min(parent.width, 360)
                                                height: 4
                                                color: "#1A2438"
                                                clip: true
                                                Rectangle {
                                                    width: 60
                                                    height: parent.height
                                                    color: accent.color
                                                    SequentialAnimation on x {
                                                        running: segItem.s.type === "command" && segItem.s.state === "running"
                                                        loops: Animation.Infinite
                                                        NumberAnimation { from: -60; to: 360; duration: 1300; easing.type: Easing.InOutQuad }
                                                    }
                                                }
                                            }
                                            FlatButton {
                                                small: true
                                                text: parent.open ? "Stäng av" : "Stoppa"
                                                onClicked: backend.stopCommand(msgItem.index, segItem.index)
                                            }
                                        }
                                        Text {
                                            visible: segItem.s.type === "command" && segItem.s.state !== "new" && segItem.s.state !== "running"
                                            text: segItem.s.state === "stopped" ? (segItem.s.terminal === "direct" ? "Avstängt" : "Stoppat")
                                                : segItem.s.terminal === "direct" && !segItem.s.failed ? "Stängt"
                                                : segItem.s.failed ? "Gick inte"
                                                : segItem.s.state === "skipped" ? (segItem.s.level === "change" ? "Inte tillåtet" : "Hoppades över")
                                                : "Klart" + (segItem.s.code_result !== undefined && segItem.s.code_result !== null && segItem.s.code_result !== 0 ? " (fel " + segItem.s.code_result + ")" : "")
                                                  + (segItem.s.level === "change" ? "  ·  ångra under Inställningar → Körda kommandon" : "")
                                            color: "#8B98AD"
                                            font.family: "IBM Plex Sans"
                                            font.pixelSize: G.Type.small
                                        }
                                        // A program the card installed: start it from here (it's in the app menu too)
                                        Row {
                                            visible: segItem.s.type === "command" && segItem.s.state === "done" && !!segItem.s.launch
                                            spacing: 10
                                            Repeater {
                                                model: segItem.s.launch || []
                                                FlatButton {
                                                    required property var modelData
                                                    primary: true
                                                    small: true
                                                    text: ((segItem.s.launched || []).indexOf(modelData.id) >= 0 ? "Startar " : "Starta ") + modelData.name
                                                    onClicked: backend.launchApp(msgItem.index, segItem.index, modelData.id)
                                                }
                                            }
                                            Text {
                                                anchors.verticalCenter: parent.verticalCenter
                                                text: "Finns nu också i appmenyn"
                                                color: "#8B98AD"
                                                font.family: "IBM Plex Sans"
                                                font.pixelSize: G.Type.small
                                            }
                                        }
                                        CodeBox {
                                            visible: segItem.s.type === "command" && (segItem.s.output || "") !== ""
                                            code: segItem.s.output || ""
                                            maxHeight: 220
                                        }

                                        // New version of a file: save over it / save as / copy
                                        Row {
                                            visible: segItem.s.type === "file"
                                            spacing: 10
                                            FlatButton {
                                                visible: !!segItem.s.canOverwrite
                                                primary: true
                                                small: true
                                                text: "Spara i " + (segItem.s.name || "filen")
                                                onClicked: backend.saveFile(msgItem.index, segItem.index)
                                            }
                                            FlatButton {
                                                visible: !!(win.project && win.project.folder)
                                                primary: !segItem.s.canOverwrite
                                                small: true
                                                text: "Spara i " + (win.project ? win.project.folder.split("/").pop() : "")
                                                onClicked: backend.saveToProject(msgItem.index, segItem.index)
                                            }
                                            FlatButton {
                                                small: true
                                                text: "Spara som…"
                                                onClicked: {
                                                    win.pendingSave = { "index": msgItem.index, "seg": segItem.index };
                                                    saveDialog.open();
                                                }
                                            }
                                            FlatButton {
                                                small: true
                                                text: "Kopiera"
                                                onClicked: backend.copy(segItem.s.code)
                                            }
                                        }
                                        Text {
                                            width: parent.width
                                            wrapMode: Text.WrapAnywhere
                                            visible: segItem.s.type === "file" && segItem.s.state === "saved"
                                            text: "Sparad i " + (segItem.s.savedTo || "") + (segItem.s.canOverwrite ? " (den gamla finns kvar som .bak)" : "")
                                            color: "#8B98AD"
                                            font.family: "IBM Plex Sans"
                                            font.pixelSize: G.Type.small
                                        }

                                        FlatButton {
                                            visible: segItem.s.type === "code"
                                            small: true
                                            text: "Kopiera"
                                            onClicked: backend.copy(segItem.s.code)
                                        }
                                    }
                                }
                            }
                        }

                        // The receipt + klart-kontroll (punkt 23, 30 Oct): what was really read, run and changed for the
                        // question (counted from the tools and cards, not from her words), and whether "klart" holds
                        Column {
                            id: receiptBox
                            property bool open: false
                            readonly property var r: msgItem.m.receipt || null
                            visible: !!r
                            width: parent.width
                            spacing: 6
                            Rectangle {
                                width: parent.width
                                height: 1
                                antialiasing: true   // a 1-unit line at 90–94 % is < 1 px – without this it can vanish (22 Nov)
                                color: "#1E2A40"
                            }
                            Text {
                                text: receiptBox.r ? (receiptBox.open ? "▾ " : "▸ ") + "Kvitto: " + receiptBox.r.line : ""
                                color: receiptArea.containsMouse ? "#E6ECF5" : "#8B98AD"
                                font.family: "IBM Plex Sans"
                                font.pixelSize: G.Type.small
                                MouseArea {
                                    id: receiptArea
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: receiptBox.open = !receiptBox.open
                                }
                            }
                            Repeater {
                                // What went wrong always shows (the user 31 Oct: the receipt's ✗ rows say more than her
                                // answer); the ✓ rows behind the click
                                model: !receiptBox.r ? [] : receiptBox.open ? receiptBox.r.items
                                       : receiptBox.r.items.filter(i => !i.ok)
                                Row {
                                    id: receiptRow
                                    required property var modelData
                                    spacing: 8
                                    width: receiptBox.width
                                    Text {
                                        width: 14
                                        text: receiptRow.modelData.ok ? "✓" : "✗"
                                        color: receiptRow.modelData.ok ? "#8B98AD" : accent.errorBright
                                        font.family: "IBM Plex Mono"
                                        font.pixelSize: G.Type.meta
                                    }
                                    Text {
                                        width: receiptBox.width - 22
                                        text: receiptRow.modelData.text
                                        color: "#8B98AD"
                                        wrapMode: Text.Wrap
                                        maximumLineCount: 2
                                        elide: Text.ElideRight
                                        font.family: "IBM Plex Sans"
                                        font.pixelSize: G.Type.meta
                                    }
                                }
                            }
                            Text {
                                visible: !!(receiptBox.r && receiptBox.r.verdict)
                                width: parent.width
                                wrapMode: Text.Wrap
                                text: receiptBox.r ? ({ ok: "✓ ", warn: "! ", no: "✗ " })[receiptBox.r.state] + receiptBox.r.verdict : ""
                                color: !receiptBox.r ? "#8B98AD" : receiptBox.r.state === "ok" ? accent.text
                                       : receiptBox.r.state === "no" ? accent.errorBright : "#E6ECF5"
                                font.family: "IBM Plex Sans"
                                font.weight: Font.DemiBold
                                font.pixelSize: G.Type.small
                            }
                        }

                        Flow {
                            visible: !msgItem.m.stopped  // STOPP: nothing to copy, save or ♥
                            // v2: only while the mouse is over the answer (the user 5 Dec: "det blir snyggt") – the room stays
                            opacity: msgItem.showActions ? 1 : 0
                            enabled: msgItem.showActions
                            Behavior on opacity { enabled: typeof look !== "undefined" && !!look && look.motion === true; NumberAnimation { duration: 140 } }
                            width: parent.width  // wraps when the window is narrow (Skicka till Claude made it long)
                            spacing: 14
                            Text {
                                text: "Kopiera svaret"
                                color: copyArea.containsMouse ? "#E6ECF5" : "#5C6880"
                                font.family: "IBM Plex Sans"
                                font.pixelSize: G.Type.small
                                MouseArea {
                                    id: copyArea
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: backend.copyAnswer(msgItem.index)
                                }
                            }
                            Text {
                                text: "Spara som…"
                                color: pdfArea.containsMouse ? "#E6ECF5" : "#5C6880"
                                font.family: "IBM Plex Sans"
                                font.pixelSize: G.Type.small
                                MouseArea {
                                    id: pdfArea
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        win.pendingPdf = msgItem.index;
                                        savePdfDialog.selectedFile = backend.pdfName(msgItem.index);
                                        savePdfDialog.open();
                                    }
                                }
                            }
                            Text {
                                visible: backend.chatgpt
                                text: "Skicka till ChatGPT"
                                color: chatgptArea.containsMouse ? "#E6ECF5" : "#5C6880"
                                font.family: "IBM Plex Sans"
                                font.pixelSize: G.Type.small
                                MouseArea {
                                    id: chatgptArea
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: backend.askChatGPT(msgItem.index)
                                }
                            }
                            // Skicka till Claude (point 14, 28 Oct): the chat as a report → Claude Code in a terminal;
                            // Fråga Claude = read-only, the answer comes back here. Both cost Claude quota.
                            Text {
                                visible: backend.claude
                                text: "Skicka till " + backend.helperName
                                color: claudeArea.containsMouse ? "#E6ECF5" : "#5C6880"
                                font.family: "IBM Plex Sans"
                                font.pixelSize: G.Type.small
                                MouseArea {
                                    id: claudeArea
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: backend.sendClaude(msgItem.index, "fix")
                                }
                            }
                            Text {
                                visible: backend.helperAsk
                                text: "Fråga " + backend.helperName
                                color: claudeAskArea.containsMouse ? "#E6ECF5" : "#5C6880"
                                font.family: "IBM Plex Sans"
                                font.pixelSize: G.Type.small
                                MouseArea {
                                    id: claudeAskArea
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: backend.sendClaude(msgItem.index, "ask")
                                }
                            }
                            // Laga (punkt 24, 7 Nov): under her report on one of the user's own add-ons/scripts = /laga
                            Text {
                                visible: msgItem.m.canLaga === true
                                text: "Laga"
                                color: lagaArea.containsMouse ? "#E6ECF5" : accent.text
                                font.family: "IBM Plex Sans"
                                font.pixelSize: G.Type.small
                                MouseArea {
                                    id: lagaArea
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: backend.busy ? toast.show("Vänta tills svaret är klart.") : backend.laga()
                                }
                            }
                            // Kakans reserv (punkt 17): she got stuck – the user decides whether Claude/ChatGPT tries
                            Text {
                                visible: (msgItem.m.canReserve || "") !== "" && win.reserveInfo.on === true
                                text: "Försök igen med " + (msgItem.m.reserveName || "")
                                color: reserveArea.containsMouse ? "#E6ECF5" : accent.text
                                font.family: "IBM Plex Sans"
                                font.pixelSize: G.Type.small
                                MouseArea {
                                    id: reserveArea
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: backend.busy ? toast.show("Vänta tills svaret är klart.")
                                                            : backend.retryReserve(msgItem.index, msgItem.m.canReserve)
                                }
                            }
                            Text {
                                text: "Spara som bild"
                                color: reportArea.containsMouse ? "#E6ECF5" : "#5C6880"
                                font.family: "IBM Plex Sans"
                                font.pixelSize: G.Type.small
                                MouseArea {
                                    id: reportArea
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: backend.saveReport(msgItem.index)
                                }
                            }
                            // ♥ (21 Oct): a good answer – the AI saves how it did it and does the same next time
                            Text {
                                id: heartText
                                visible: !msgItem.m.thumb
                                property string state_: msgItem.m.heart || ""
                                // The text keeps its width on hover: the row wraps (Flow), and a longer text jumped to
                                // the next line, away from the mouse, and back – flickering (30 Oct). The hint floats above.
                                text: state_ === "busy" ? "♥ Sparar…" : state_ !== "" ? "♥ Sparat" : "♥"
                                color: state_ !== "" && state_ !== "busy" ? accent.errorBright
                                       : heartArea.containsMouse ? "#E6ECF5" : "#5C6880"
                                font.family: "IBM Plex Sans"
                                font.pixelSize: G.Type.small
                                HoverHint {
                                    shown: heartArea.containsMouse && heartText.state_ !== "busy"
                                    text: heartText.state_ !== "" ? "Ångra" : "Bra svar – gör likadant nästa gång"
                                }
                                MouseArea {
                                    id: heartArea
                                    anchors.fill: parent
                                    anchors.margins: -4
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: backend.heart(msgItem.index)
                                }
                            }
                            // 👎 (21 Oct): a bad answer – the AI saves what to avoid (the user may say why)
                            Text {
                                visible: !msgItem.m.heart || !!msgItem.m.thumb
                                property string state_: msgItem.m.thumb ? msgItem.m.heart || "" : ""
                                text: state_ === "busy" ? "👎 Sparar…" : state_ !== "" ? "👎 Sparat" : "👎"
                                color: state_ !== "" && state_ !== "busy" ? "#F0883E"
                                       : thumbArea.containsMouse ? "#E6ECF5" : "#5C6880"
                                font.family: "IBM Plex Sans"
                                font.pixelSize: G.Type.small
                                HoverHint {
                                    shown: thumbArea.containsMouse && parent.state_ !== "busy"
                                    text: parent.state_ !== "" ? "Ångra" : "Dåligt svar – gör inte så här igen"
                                }
                                MouseArea {
                                    id: thumbArea
                                    anchors.fill: parent
                                    anchors.margins: -4
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        if (msgItem.m.thumb) {
                                            if (msgItem.m.heart !== "busy")
                                                backend.undoLesson(msgItem.index);
                                        } else {
                                            whyRow.visible = !whyRow.visible;
                                            if (whyRow.visible)
                                                whyInput.forceActiveFocus();
                                        }
                                    }
                                }
                            }
                        }
                        // 👎 – what was wrong (optional), then the AI writes the lesson
                        Row {
                            id: whyRow
                            visible: false
                            spacing: 10
                            Rectangle {
                                width: Math.min(460, answer.width - 220)
                                height: 30
                                color: win.fill("#07090D")
                                border.width: 1
                                antialiasing: true   // a 1-unit border at 90–94 % is < 1 px: without this a side vanishes (22 Nov)
                                border.color: whyInput.activeFocus ? accent.color : "#1E2A40"
                                TextInput {
                                    id: whyInput
                                    anchors { fill: parent; leftMargin: 10; rightMargin: 10 }
                                    verticalAlignment: TextInput.AlignVCenter
                                    clip: true
                                    maximumLength: 400
                                    color: "#E6ECF5"
                                    font.family: "IBM Plex Sans"
                                    font.pixelSize: G.Type.small
                                    onAccepted: { backend.thumbDown(msgItem.index, text); text = ""; whyRow.visible = false; }
                                    Keys.onEscapePressed: whyRow.visible = false
                                    Text {
                                        visible: whyInput.text === ""
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: "Vad var fel? (går att hoppa över)"
                                        color: "#5C6880"
                                        font.family: "IBM Plex Sans"
                                        font.pixelSize: G.Type.small
                                    }
                                }
                            }
                            FlatButton {
                                small: true
                                primary: true
                                text: "Spara"
                                onClicked: { backend.thumbDown(msgItem.index, whyInput.text); whyInput.text = ""; whyRow.visible = false; }
                            }
                            FlatButton {
                                small: true
                                text: "Avbryt"
                                onClicked: { whyInput.text = ""; whyRow.visible = false; }
                            }
                        }
                        // Quick buttons (21 Oct): the answer again – shorter, more formal, corrected or in English
                        Row {
                            spacing: 14
                            visible: !!msgItem.m.text && !backend.busy
                            opacity: msgItem.showActions ? 1 : 0   // v2: as the row above
                            enabled: msgItem.showActions
                            Behavior on opacity { enabled: typeof look !== "undefined" && !!look && look.motion === true; NumberAnimation { duration: 140 } }
                            Repeater {
                                model: [["kortare", "Gör kortare"], ["formell", "Mer formell"],
                                        ["stavning", "Rätta stavningen"], ["engelska", "Översätt till engelska"]]
                                Text {
                                    required property var modelData
                                    text: "↻ " + modelData[1]
                                    color: rwArea.containsMouse ? "#E6ECF5" : "#5C6880"
                                    font.family: "IBM Plex Sans"
                                    font.pixelSize: G.Type.small
                                    MouseArea {
                                        id: rwArea
                                        anchors.fill: parent
                                        anchors.margins: -3
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: backend.rewrite(msgItem.index, parent.modelData[0])
                                    }
                                }
                            }
                        }
                        Text {
                            visible: !!msgItem.m.lesson
                            width: parent.width
                            wrapMode: Text.WordWrap
                            text: (msgItem.m.thumb ? "👎 Undvik: " : "♥ Lärdom: ") + (msgItem.m.lesson || "")
                                  + "   (ändra eller ta bort under Inställningar → Lärdomar)"
                            color: "#8B98AD"
                            font.family: "IBM Plex Sans"
                            font.pixelSize: G.Type.small
                        }
                        SimilarBox {
                            width: parent.width
                            newId: msgItem.m.heart || ""
                            olds: msgItem.m.similar || []
                        }
                    }
                }
            }

            // ── Own buttons (20 Oct): a saved instruction with its own model, Inställningar → Egna knappar ──
            // As words like the rest of the input (26 Oct); also /<namn>
            Flow {
                id: ownButtons
                anchors { left: parent.left; right: parent.right; bottom: inputBar.top; leftMargin: chatArea.side(24); rightMargin: chatArea.side(24); bottomMargin: items.length ? (win.v2 ? 24 : 12) : (win.v2 ? 12 : 0) }
                property var items: JSON.parse(backend.daily)
                height: items.length ? implicitHeight : 0
                spacing: win.v2 ? 8 : 22
                Repeater {
                    model: ownButtons.items
                    TextAction {
                        required property var modelData
                        required property int index
                        chip: win.v2
                        text: (win.v2 ? "" : "▸ ") + modelData.name.toLowerCase()
                        enabledState: !backend.busy
                        onClicked: backend.runButton(index)
                    }
                }
            }

            // ── Input, like a terminal (26 Oct, the user's wish: like Claude Code) ──
            // The buttons are words above the line, ❯ and a blinking block, ↑/↓, Ctrl+R, /commands.
            Item {
                id: inputBar
                anchors { left: parent.left; right: parent.right; bottom: parent.bottom; leftMargin: chatArea.side(24); rightMargin: chatArea.side(24); bottomMargin: 24 }
                height: inputCol.height
                // v2: the input in a field of the menu's tone (never darker), an accent line at the top while you write
                Rectangle {
                    visible: win.v2
                    anchors { fill: parent; leftMargin: -14; rightMargin: -14; topMargin: -12; bottomMargin: -12 }
                    color: win.glassOn ? win.softColor : "#0E1420"
                    Rectangle {
                        width: parent.width
                        height: 2
                        color: accent.color
                        opacity: input.activeFocus || win.pictureMode ? 1 : 0
                        Behavior on opacity { enabled: typeof look !== "undefined" && !!look && look.motion === true; NumberAnimation { duration: 160 } }
                    }
                }

                Column {
                    id: inputCol
                    width: parent.width
                    spacing: 10

                    Item {
                        width: parent.width
                        height: tools.height

                        Flow {   // onto a second line in a small window instead of past the edge (22 Nov)
                            id: tools
                            width: parent.width
                            spacing: win.v2 ? 8 : 22
                            TextAction {
                                chip: win.v2
                                visible: !win.pictureMode && backend.canSearch
                                on: backend.searchNext
                                text: backend.searchNext ? "sök på nätet ✓" : "sök på nätet"
                                onClicked: { backend.setSearchNext(!backend.searchNext); input.forceActiveFocus(); }
                            }
                            TextAction {
                                chip: win.v2
                                id: modelButton
                                visible: !win.pictureMode
                                on: modelMenu.visible
                                text: win.modelName(backend.model).toLowerCase() + " ▾"
                                onClicked: {
                                    modelMenu.visible = !modelMenu.visible;
                                    if (modelMenu.visible)
                                        backend.refreshModels();
                                }
                            }
                            TextAction {
                                chip: win.v2
                                id: shotButton
                                visible: !win.pictureMode
                                on: shotMenu.visible
                                text: backend.shooting ? "tar bilden…" : "skärmbild ▾"
                                enabledState: !backend.shooting
                                onClicked: shotMenu.visible = !shotMenu.visible
                            }
                            TextAction {
                                chip: win.v2
                                visible: !win.pictureMode
                                text: "bifoga fil"
                                onClicked: openDialog.open()
                            }
                            TextAction {
                                chip: win.v2
                                visible: backend.canDraw || backend.chatgpt
                                on: win.pictureMode
                                text: win.pictureMode ? "fråga i stället" : "skapa bild"
                                onClicked: { win.pictureMode = !win.pictureMode; input.forceActiveFocus(); }
                            }
                            TextAction {
                                chip: win.v2
                                visible: win.pictureMode && backend.chatgpt && backend.canDraw && win.editPicture === ""
                                text: "rita i chatgpt"
                                enabledState: input.text.trim() !== ""
                                onClicked: win.sendChatGPT()
                            }
                        }

                        // Right: STOPP while the AI works (the work loop, 25 Oct – it stops after the step it is on), else the keys
                        TextAction {
                            anchors.right: parent.right
                            visible: !win.pictureMode && backend.stoppable
                            chip: win.v2
                            danger: true
                            text: "■ stopp (esc)"
                            onClicked: backend.stop()
                        }
                        Text {
                            anchors.right: parent.right
                            // gives way when the tools need the room (they drew on top of each other in a small window)
                            visible: (win.pictureMode || !backend.stoppable) && tools.childrenRect.height < 30
                                     && tools.childrenRect.width + 24 + implicitWidth <= parent.width
                            text: win.historySearch ? "↑↓ välj · enter tar · ctrl+r äldre · esc avbryter"
                                : win.pictureMode ? (win.editPicture !== "" ? "enter ändrar" : backend.canDraw ? "enter ritar" : "enter öppnar chatgpt") + " · shift+enter ny rad"
                                : "/ kommandon · ↑ tidigare · ctrl+r sök"
                            color: "#5C6880"
                            font.family: "IBM Plex Mono"
                            font.pixelSize: G.Type.meta
                        }
                    }

                    Rectangle {
                        width: parent.width
                        height: win.v2 ? 0 : 1   // v2: the field's own tone instead of the lines
                        visible: !win.v2
                        antialiasing: true   // a 1-unit line at 90–94 % is < 1 px – without this it can vanish (22 Nov)
                        color: input.activeFocus || win.pictureMode ? accent.color : "#1E2A40"
                    }

                    Row {   // Ändra den här: which picture the words change
                        visible: win.editPicture !== ""
                        spacing: 8
                        Image {
                            anchors.verticalCenter: parent.verticalCenter
                            source: win.editPicture !== "" ? "file://" + encodeURI(win.editPicture) : ""
                            sourceSize.height: 56
                            height: 56
                            fillMode: Image.PreserveAspectFit
                            asynchronous: true
                        }
                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            width: Math.min(implicitWidth, win.width * 0.4)
                            elide: Text.ElideMiddle
                            textFormat: Text.PlainText
                            text: "Ändrar: " + win.editPicture.split("/").pop()
                            color: "#E6ECF5"
                            font.family: "IBM Plex Mono"
                            font.pixelSize: G.Type.small
                        }
                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: "×"
                            color: "#8B98AD"
                            font.pixelSize: G.Type.body
                            MouseArea {
                                anchors.fill: parent
                                anchors.margins: -6
                                cursorShape: Qt.PointingHandCursor
                                onClicked: win.pictureMode = false
                            }
                        }
                    }

                    Row {
                        visible: win.attachment !== ""
                        spacing: 8
                        Image {
                            visible: win.isImage(win.attachment)
                            anchors.verticalCenter: parent.verticalCenter
                            source: visible ? win.fileUrl(win.attachment) : ""
                            sourceSize.height: 56
                            height: 56
                            fillMode: Image.PreserveAspectFit
                            asynchronous: true
                            cache: false
                        }
                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: win.isImage(win.attachment)
                                  ? (win.attachment.indexOf("/goblincakes/ai/bilder/") >= 0 ? "Skärmbild" : backend.fileName(win.attachment))
                                    + " – skickas som bild"
                                  : "📎  " + (win.attachment !== "" ? backend.fileName(win.attachment) : "")
                            color: "#E6ECF5"
                            font.family: "IBM Plex Mono"
                            font.pixelSize: G.Type.small
                        }
                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: "×"
                            color: "#8B98AD"
                            font.pixelSize: G.Type.body
                            MouseArea {
                                anchors.fill: parent
                                anchors.margins: -6
                                cursorShape: Qt.PointingHandCursor
                                onClicked: win.attachment = ""
                            }
                        }
                    }

                    Item {
                        width: parent.width
                        height: inputFlick.height

                        Text {
                            id: promptMark
                            text: win.historySearch ? "sök ❯" : win.pictureMode ? "bild ❯" : "❯"
                            color: accent.text
                            font: input.font
                        }

                        Flickable {
                            id: inputFlick
                            FastWheel { flick: inputFlick }
                            anchors { left: promptMark.right; leftMargin: 10; right: parent.right }
                            height: Math.min(Math.max(input.implicitHeight, 24), 160)
                            contentHeight: input.implicitHeight
                            clip: true
                            boundsBehavior: Flickable.StopAtBounds

                            TextEdit {
                                id: input
                                width: parent.width
                                focus: true
                                wrapMode: TextEdit.Wrap
                                color: "#E6ECF5"
                                selectionColor: accent.color
                                selectedTextColor: accent.on
                                font.family: "IBM Plex Mono"
                                font.pixelSize: G.Type.body
                                Keys.onPressed: event => win.inputKey(event)
                                onTextChanged: {
                                    win.popupIndex = 0;
                                    win.popupClosed = false;
                                    if (!win.modelsAsked && text.startsWith("/modell ")) {
                                        win.modelsAsked = true;
                                        backend.refreshModels();
                                    }
                                }
                                // The line follows the block when the text is longer than the box
                                onCursorRectangleChanged: {
                                    if (cursorRectangle.y < inputFlick.contentY)
                                        inputFlick.contentY = cursorRectangle.y;
                                    else if (cursorRectangle.y + cursorRectangle.height > inputFlick.contentY + inputFlick.height)
                                        inputFlick.contentY = cursorRectangle.y + cursorRectangle.height - inputFlick.height;
                                }

                                cursorDelegate: BlockCaret { edit: input }

                                Text {
                                    visible: input.text === ""
                                    text: win.historySearch ? "sök i det du skrivit tidigare…"
                                        : win.editPicture !== "" ? "vad ska ändras? t.ex. gör det till natt"
                                        : win.pictureMode ? "beskriv bilden – t.ex. en goblin som skjuter pilbåge i solnedgången, målning"
                                        : backend.aiName ? "skriv till " + backend.aiName + "…" : "skriv din fråga…"
                                    color: "#5C6880"
                                    font: input.font
                                }
                            }
                        }
                    }

                    Rectangle {
                        width: parent.width
                        height: win.v2 ? 0 : 1   // v2: the field's own tone instead of the lines
                        visible: !win.v2
                        antialiasing: true   // a 1-unit line at 90–94 % is < 1 px – without this it can vanish (22 Nov)
                        color: input.activeFocus || win.pictureMode ? accent.color : "#1E2A40"
                    }
                }
            }

            // ── The list above the input: /commands, their choices, Ctrl+R ──
            Rectangle {
                G.Light {}
                id: cmdPopup
                visible: win.popupItems.length > 0 && input.activeFocus
                z: 20
                width: Math.min(640, inputBar.width)
                height: Math.min(win.popupItems.length * 30, 360) + 2
                anchors { bottom: inputBar.top; bottomMargin: 6 }
                x: inputBar.x
                color: win.solid("#0B1018")
                border.width: win.v2 ? 0 : 1   // v2: no frame – the accent line on top (V2PopTop), as the quick box
                antialiasing: true   // a 1-unit border at 90–94 % is < 1 px: without this a side vanishes (22 Nov)
                border.color: "#2A3852"
                V2PopGlass {}
                V2PopTop {}

                ListView {
                    id: cmdList
                    FastWheel { flick: cmdList }
                    anchors { fill: parent; margins: 1 }
                    clip: true
                    boundsBehavior: Flickable.StopAtBounds
                    model: win.popupItems
                    currentIndex: Math.min(win.popupIndex, count - 1)
                    onCurrentIndexChanged: positionViewAtIndex(currentIndex, ListView.Contain)
                    onModelChanged: Qt.callLater(() => positionViewAtIndex(Math.max(0, currentIndex), ListView.Contain))
                    delegate: Rectangle {
                        id: cmdRow
                        required property var modelData
                        required property int index
                        readonly property bool chosen: index === cmdList.currentIndex
                        width: cmdList.width
                        height: 30
                        color: chosen ? "#1A2438" : cmdArea.containsMouse ? "#121B2B" : "transparent"
                        Rectangle {
                            visible: cmdRow.chosen
                            width: 3
                            height: parent.height
                            color: accent.color
                        }
                        Text {
                            id: cmdLabel
                            anchors { left: parent.left; leftMargin: 14; verticalCenter: parent.verticalCenter }
                            width: cmdRow.modelData.note ? 200 : cmdRow.width - 28
                            elide: Text.ElideRight
                            text: cmdRow.modelData.label
                            color: cmdRow.chosen ? accent.text : "#E6ECF5"
                            font.family: "IBM Plex Mono"
                            font.pixelSize: G.Type.small
                        }
                        Text {
                            anchors { left: cmdLabel.right; leftMargin: 12; right: parent.right; rightMargin: 14; verticalCenter: parent.verticalCenter }
                            elide: Text.ElideRight
                            text: cmdRow.modelData.note
                            color: "#8B98AD"
                            font.family: "IBM Plex Sans"
                            font.pixelSize: G.Type.meta
                        }
                        MouseArea {
                            id: cmdArea
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: win.takePopup(cmdRow.modelData, true)
                        }
                    }
                }
            }
            // ── The screenshot menu (the button by Skicka) ──
            MouseArea {
                anchors.fill: parent
                visible: shotMenu.visible
                z: 19
                onClicked: shotMenu.visible = false
            }
            Rectangle {
                G.Light {}
                id: shotMenu
                visible: false
                z: 20
                width: 240
                height: shotMenuCol.height + 2
                anchors { bottom: inputBar.top; bottomMargin: 6 }
                x: Math.max(24, Math.min(inputBar.x + shotButton.x, chatArea.width - width - 24))
                color: win.solid("#0B1018")
                border.width: win.v2 ? 0 : 1   // v2: no frame – the accent line on top (V2PopTop), as the quick box
                antialiasing: true   // a 1-unit border at 90–94 % is < 1 px: without this a side vanishes (22 Nov)
                border.color: "#2A3852"
                V2PopGlass {}
                V2PopTop {}
                Column {
                    id: shotMenuCol
                    x: 1
                    y: 1
                    width: parent.width - 2
                    Repeater {
                        model: [
                            { scope: "screen", name: "Den här skärmen", note: "skärmen där muspekaren är" },
                            { scope: "all", name: "Båda skärmarna", note: "allt på en gång" },
                            { scope: "region", name: "Välj ett område", note: "dra en ruta – Esc avbryter" }
                        ]
                        Rectangle {
                            id: shotItem
                            required property var modelData
                            width: shotMenuCol.width
                            height: 44
                            color: shotArea.containsMouse ? "#1A2438" : "transparent"
                            Column {
                                anchors { left: parent.left; leftMargin: 14; verticalCenter: parent.verticalCenter }
                                spacing: 2
                                Text {
                                    text: shotItem.modelData.name
                                    color: "#E6ECF5"
                                    font.family: "IBM Plex Sans"
                                    font.pixelSize: G.Type.small
                                }
                                Text {
                                    text: shotItem.modelData.note
                                    color: "#8B98AD"
                                    font.family: "IBM Plex Sans"
                                    font.pixelSize: G.Type.small
                                }
                            }
                            MouseArea {
                                id: shotArea
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    shotMenu.visible = false;
                                    backend.takeScreenshot(shotItem.modelData.scope);
                                }
                            }
                        }
                    }
                }
            }

            // ── The model menu (the button by Skicka), like switching model in Claude Code ──
            MouseArea {  // a click beside the menu closes it
                anchors.fill: parent
                visible: modelMenu.visible
                z: 19
                onClicked: modelMenu.visible = false
            }
            Rectangle {
                G.Light {}
                id: modelMenu
                visible: false
                z: 20
                property var items: JSON.parse(backend.modelChoices)
                width: 380
                height: Math.min(modelList.contentHeight + 2, chatArea.height - inputBar.height - 80)
                anchors { bottom: inputBar.top; bottomMargin: 6 }
                x: Math.max(24, Math.min(inputBar.x + modelButton.x, chatArea.width - width - 24))
                color: win.solid("#0B1018")
                border.width: win.v2 ? 0 : 1   // v2: no frame – the accent line on top (V2PopTop), as the quick box
                antialiasing: true   // a 1-unit border at 90–94 % is < 1 px: without this a side vanishes (22 Nov)
                border.color: "#2A3852"
                V2PopGlass {}
                V2PopTop {}
                Keys.onEscapePressed: visible = false

                ListView {
                    id: modelList
                    FastWheel { flick: modelList }
                    anchors { fill: parent; margins: 1 }
                    clip: true
                    boundsBehavior: Flickable.StopAtBounds
                    model: modelMenu.items
                    header: Text {
                        width: modelList.width
                        visible: backend.modelsLoading
                        height: visible ? 30 : 0
                        leftPadding: 14
                        topPadding: 8
                        text: "Hämtar modellerna…"
                        color: "#8B98AD"
                        font.family: "IBM Plex Sans"
                        font.pixelSize: G.Type.small
                    }
                    delegate: Column {
                        id: row
                        required property var modelData
                        required property int index
                        readonly property bool firstInGroup: index === 0 || modelMenu.items[index - 1].group !== modelData.group
                        readonly property bool chosen: modelData.name !== "" && modelData.id === backend.model
                        width: modelList.width

                        Label {
                            visible: row.modelData.group !== "" && row.firstInGroup
                            text: row.modelData.group.toUpperCase()
                            leftPadding: 14
                            topPadding: 12
                            bottomPadding: 4
                            font.pixelSize: G.Type.meta
                        }
                        Rectangle {
                            width: parent.width
                            height: row.modelData.name !== "" ? 44 : 28
                            color: pickArea.containsMouse && row.modelData.name !== "" ? "#1A2438" : "transparent"
                            Rectangle {  // the chosen one: an accent line, like the tabs
                                visible: row.chosen
                                width: 3
                                height: parent.height
                                color: accent.color
                            }
                            Column {
                                anchors { left: parent.left; leftMargin: 14; right: parent.right; rightMargin: 30; verticalCenter: parent.verticalCenter }
                                spacing: 2
                                Row {
                                    visible: row.modelData.name !== ""
                                    spacing: 8
                                    Text {
                                        width: Math.min(implicitWidth, modelList.width - 44 - (rowTag.visible ? rowTag.width + 8 : 0))
                                        elide: Text.ElideRight
                                        text: row.modelData.name
                                        color: row.chosen ? accent.text : "#E6ECF5"
                                        font.family: "IBM Plex Sans"
                                        font.weight: row.chosen ? Font.DemiBold : Font.Normal
                                        font.pixelSize: G.Type.body
                                    }
                                    ModelTag { id: rowTag; tag: row.modelData.tag || ""; anchors.verticalCenter: parent.verticalCenter }
                                }
                                Text {
                                    width: parent.width
                                    elide: Text.ElideRight
                                    text: row.modelData.note
                                    color: "#8B98AD"
                                    font.family: "IBM Plex Sans"
                                    font.pixelSize: G.Type.small
                                }
                            }
                            Text {
                                visible: row.chosen
                                anchors { right: parent.right; rightMargin: 12; verticalCenter: parent.verticalCenter }
                                text: "✓"
                                color: accent.text
                                font.pixelSize: G.Type.body
                            }
                            MouseArea {
                                id: pickArea
                                anchors.fill: parent
                                hoverEnabled: true
                                enabled: row.modelData.name !== ""
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    backend.setModel(row.modelData.id);
                                    modelMenu.visible = false;
                                    input.forceActiveFocus();
                                }
                            }
                        }
                    }
                }
            }
        }

        // ── Learning mode: "Lär dig koda" (view "learn") ────────

        component Pick: Rectangle {
            G.Light { hovered: pickArea.containsMouse }
            id: pick
            property string title
            property string sub
            property string badge
            property bool chosen: false
            signal picked()
            width: 290
            height: pickCol.implicitHeight + 22
            color: chosen ? "#12203A" : pickArea.containsMouse ? "#111A2A" : win.fill("#0E1420")
            border.width: chosen ? 2 : 1
            antialiasing: true   // a 1-unit border at 90–94 % is < 1 px: without this a side vanishes (22 Nov)
            border.color: chosen ? accent.color : "#1E2A40"
            Column {
                id: pickCol
                x: 12
                y: 11
                width: parent.width - 24
                spacing: 4
                Row {
                    spacing: 8
                    Text {
                        width: Math.min(implicitWidth, pickCol.width - (pick.badge !== "" ? 60 : 0))
                        elide: Text.ElideRight
                        text: pick.title
                        color: "#E6ECF5"
                        font.family: "IBM Plex Sans"
                        font.weight: Font.DemiBold
                        font.pixelSize: G.Type.body
                    }
                    Text {
                        visible: pick.badge !== ""
                        text: pick.badge
                        color: "#D29922"
                        font.family: "IBM Plex Sans"
                        font.pixelSize: G.Type.meta
                        anchors.verticalCenter: parent.verticalCenter
                    }
                }
                Text {
                    width: parent.width
                    wrapMode: Text.WordWrap
                    text: pick.sub
                    color: "#8B98AD"
                    font.family: "IBM Plex Sans"
                    font.pixelSize: G.Type.small
                }
            }
            MouseArea {
                id: pickArea
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: pick.picked()
            }
        }

        Item {
            id: learnView
            visible: win.view === "learn"
            anchors.fill: viewArea

            // ── Choosing: goal, tracks, own goal, level, the teacher ──
            Flickable {
                id: setupFlick
                FastWheel { flick: setupFlick }
                visible: win.learnSetup || !win.course
                anchors.fill: parent
                contentHeight: setupCol.height + 80
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                Column {
                    id: setupCol
                    x: 48
                    y: 40
                    width: Math.min(900, setupFlick.width - 96)
                    spacing: 14
                    Text {
                        text: "LÄR DIG KODA"
                        color: "#E6ECF5"
                        font.family: "Chakra Petch"
                        font.weight: Font.Bold
                        font.pixelSize: 28
                        font.letterSpacing: 4
                    }
                    Text {
                        width: parent.width
                        wrapMode: Text.WordWrap
                        text: "Välj vad du vill kunna – ett färdigt mål, några spår eller ditt eget mål med egna ord. Du skriver koden själv; den körs på en avskild övningsdator och kontrolleras automatiskt. Läraren (Goblin AI) förklarar, ger ledtrådar och granskar – men gör inte jobbet åt dig."
                        color: "#8B98AD"
                        font.family: "IBM Plex Sans"
                        font.pixelSize: G.Type.body
                    }
                    Label { text: "VAD VILL DU KUNNA?" }
                    Flow {
                        width: parent.width
                        spacing: 10
                        Repeater {
                            model: win.learnState.goals
                            Pick {
                                required property var modelData
                                title: modelData.name
                                sub: modelData.desc
                                chosen: win.pickGoal === modelData.id
                                onPicked: win.pickGoal = chosen ? "" : modelData.id
                            }
                        }
                    }
                    Label { text: "ELLER VÄLJ SPÅR (FLERA GÅR BRA)" }
                    Flow {
                        width: parent.width
                        spacing: 10
                        Repeater {
                            model: win.learnState.tracks
                            Pick {
                                required property var modelData
                                title: modelData.name
                                sub: modelData.desc
                                badge: modelData.status === "ai" ? "AI-läge" : ""
                                chosen: win.pickTracks.indexOf(modelData.id) >= 0
                                onPicked: win.pickTracks = chosen ? win.pickTracks.filter(t => t !== modelData.id)
                                                                  : win.pickTracks.concat([modelData.id])
                            }
                        }
                    }
                    Text {
                        width: parent.width
                        wrapMode: Text.WordWrap
                        text: "AI-läge = lektionerna är inte skrivna än: läraren lär ut fritt, utan färdiga uppgifter och kontroller."
                        color: "#8B98AD"
                        font.family: "IBM Plex Sans"
                        font.pixelSize: G.Type.small
                    }
                    Label { text: "ELLER BESKRIV DITT MÅL" }
                    Rectangle {
                        width: parent.width
                        height: 38
                        color: win.fill("#07090D")
                        border.width: 1
                        antialiasing: true   // a 1-unit border at 90–94 % is < 1 px: without this a side vanishes (22 Nov)
                        border.color: ownGoal.activeFocus ? accent.color : "#1E2A40"
                        TextInput {
                            id: ownGoal
                            anchors { fill: parent; leftMargin: 12; rightMargin: 12 }
                            verticalAlignment: TextInput.AlignVCenter
                            clip: true
                            color: "#E6ECF5"
                            font.family: "IBM Plex Sans"
                            font.pixelSize: G.Type.small
                            Text {
                                visible: ownGoal.text === ""
                                anchors.verticalCenter: parent.verticalCenter
                                text: "T.ex. \"en hemsida där guilden kan anmäla sig till raider\""
                                color: "#5C6880"
                                font.family: "IBM Plex Sans"
                                font.pixelSize: G.Type.small
                            }
                        }
                    }
                    Label { text: "HUR MYCKET KAN DU REDAN?" }
                    Row {
                        spacing: 8
                        Repeater {
                            model: [{ "id": "nybörjare", "name": "Nybörjare" }, { "id": "lite", "name": "Kan lite" }, { "id": "van", "name": "Van" }]
                            FlatButton {
                                required property var modelData
                                small: true
                                primary: win.pickLevel === modelData.id
                                text: modelData.name
                                onClicked: win.pickLevel = modelData.id
                            }
                        }
                    }
                    Text {
                        width: parent.width
                        wrapMode: Text.WordWrap
                        text: "Van = korta sammanfattningar och de svårare uppgifterna. I varje moment kan du också testa dig direkt (\"Jag kan redan det här\") och hoppa över det du kan."
                        color: "#8B98AD"
                        font.family: "IBM Plex Sans"
                        font.pixelSize: G.Type.small
                    }
                    Label { text: "LÄRAREN" }
                    Row {
                        spacing: 8
                        Repeater {
                            model: [{ "id": "local-only", "name": "Bara lokalt" }, { "id": "local-first", "name": "Lokalt först" },
                                    { "id": "cloud-first", "name": "Molnet först" }]
                            FlatButton {
                                required property var modelData
                                small: true
                                primary: win.pickOrder === modelData.id
                                text: modelData.name
                                onClicked: win.pickOrder = modelData.id
                            }
                        }
                    }
                    Text {
                        width: parent.width
                        wrapMode: Text.WordWrap
                        text: win.pickOrder === "local-only"
                              ? "Bara lokalt: frågor och kod lämnar aldrig datorn" + (win.localStatus.installed ? "." : " – kräver lokal AI (Inställningar → Lokal AI).")
                              : "Svårare frågor kan gå till molntjänsterna (Claude m.fl.) – din kod skickas då dit."
                        color: !win.localStatus.installed && win.pickOrder === "local-only" ? accent.errorBright : "#8B98AD"
                        font.family: "IBM Plex Sans"
                        font.pixelSize: G.Type.small
                    }
                    Row {
                        spacing: 10
                        FlatButton {
                            primary: true
                            enabledState: win.learnBusyText === "" && (win.pickGoal !== "" || win.pickTracks.length > 0 || ownGoal.text.trim() !== "")
                            text: win.learnBusyText || "Skapa läroplan"
                            onClicked: {
                                win.learnModuleId = "";
                                backend.startCourse(win.pickGoal, JSON.stringify(win.pickTracks), win.pickLevel, ownGoal.text, win.pickOrder);
                                win.learnSetup = false;
                            }
                        }
                        FlatButton {
                            visible: !!win.course
                            text: "Avbryt"
                            onClicked: win.learnSetup = false
                        }
                    }
                }
            }

            // ── The course: the plan on the left, the lesson and tasks on the right ──
            Item {
                visible: !win.learnSetup && !!win.course
                anchors.fill: parent

                Rectangle {
                    id: planPane
                    anchors { left: parent.left; top: parent.top; bottom: parent.bottom }
                    width: 290
                    color: win.fill("#0B1018")
                    Rectangle { visible: !win.v2; anchors { right: parent.right; top: parent.top; bottom: parent.bottom } width: 1; color: "#1E2A40" }

                    Column {
                        id: planHead
                        x: 20
                        y: 24
                        width: parent.width - 40
                        spacing: 8
                        Text {
                            width: parent.width
                            wrapMode: Text.WordWrap
                            text: win.course ? win.course.goal : ""
                            color: "#E6ECF5"
                            font.family: "Chakra Petch"
                            font.weight: win.v2 ? Font.DemiBold : Font.Bold
                            font.pixelSize: win.v2 ? 20 : 17
                        }
                        Text {
                            text: win.course ? win.course.done + " av " + win.course.plan.length + " moment klara · " + win.course.level : ""
                            color: "#8B98AD"
                            font.family: "IBM Plex Sans"
                            font.pixelSize: G.Type.label
                        }
                        Rectangle {
                            width: parent.width
                            height: win.v2 ? 6 : 4
                            color: win.v2 ? Qt.rgba(0.9, 0.93, 0.96, 0.08) : "#1A2438"
                            Rectangle {
                                width: win.course && win.course.plan.length ? parent.width * win.course.done / win.course.plan.length : 0
                                height: parent.height
                                color: accent.color
                                G.Glide on width {}
                            }
                        }
                        FlatButton {
                            small: true
                            text: "Ändra mål"
                            onClicked: {
                                win.pickTracks = win.course ? win.course.tracks : [];
                                win.pickLevel = win.course ? win.course.level : "nybörjare";
                                win.pickOrder = win.course ? win.course.order : "local-only";
                                win.learnSetup = true;
                            }
                        }
                    }
                    ListView {
                        id: planList
                        FastWheel { flick: planList }
                        anchors { left: parent.left; right: parent.right; top: planHead.bottom; topMargin: 14; bottom: parent.bottom; bottomMargin: 12 }
                        clip: true
                        boundsBehavior: Flickable.StopAtBounds
                        model: win.course ? win.course.review.map(r => Object.assign({ "review": true }, r))
                                            .concat(win.course.plan) : []
                        delegate: Rectangle {
                            id: planItem
                            required property var modelData
                            required property int index
                            readonly property var prev: index > 0 ? planList.model[index - 1] : null
                            readonly property bool newTrack: !modelData.review && (!prev || prev.review || prev.track !== modelData.track)
                            readonly property bool active: !modelData.review && modelData.id === win.learnModuleId
                            width: planList.width
                            height: 34 + (newTrack ? 26 : 0)
                            color: "transparent"
                            Text {
                                visible: planItem.newTrack
                                x: 20
                                y: 8
                                text: ((win.learnState.tracks.find(t => t.id === planItem.modelData.track) || {}).name || "").toUpperCase()
                                color: "#5C6880"
                                font.family: "Chakra Petch"
                                font.weight: Font.DemiBold
                                font.pixelSize: G.Type.meta
                                font.letterSpacing: 2
                            }
                            Rectangle {
                                anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
                                height: 34
                                // v2: as the menu – the open one in accent.dim with the accent line at the right
                                color: win.v2 ? (planItem.active ? accent.dim : planArea.containsMouse ? Qt.rgba(0.9, 0.93, 0.96, 0.06) : "transparent")
                                              : planArea.containsMouse || planItem.active ? "#121B2B" : "transparent"
                                Behavior on color { enabled: win.v2 && typeof look !== "undefined" && !!look && look.motion === true; ColorAnimation { duration: 140 } }
                                Rectangle { visible: planItem.active; x: win.v2 ? parent.width - width : 0; width: win.v2 ? 3 : 2; height: parent.height; color: accent.color }
                                Text {
                                    anchors { left: parent.left; leftMargin: 20; right: parent.right; rightMargin: 12; verticalCenter: parent.verticalCenter }
                                    elide: Text.ElideRight
                                    text: planItem.modelData.review ? "↻  Repetera: " + planItem.modelData.title
                                        : (planItem.modelData.done ? "✓  " : planItem.modelData.id === win.course.current ? "●  " : "○  ")
                                          + planItem.modelData.title + (planItem.modelData.locked ? "  🔒" : "")
                                    color: planItem.modelData.done ? "#8B98AD" : "#E6ECF5"
                                    font.family: "IBM Plex Sans"
                                    font.pixelSize: G.Type.small
                                }
                                MouseArea {
                                    id: planArea
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: win.openModule(planItem.modelData.review ? planItem.modelData.module : planItem.modelData.id)
                                }
                            }
                        }
                    }
                }

                Flickable {
                    id: lessonFlick
                    FastWheel { flick: lessonFlick }
                    anchors { left: planPane.right; right: parent.right; top: parent.top; bottom: parent.bottom }
                    contentHeight: lessonCol.height + 80
                    clip: true
                    boundsBehavior: Flickable.StopAtBounds
                    Column {
                        id: lessonCol
                        x: 40
                        y: 32
                        width: Math.min(860, lessonFlick.width - 80)
                        spacing: 14

                        Text {
                            visible: !!win.course && win.course.aiTracks.length > 0
                            width: parent.width
                            wrapMode: Text.WordWrap
                            text: "AI-läge för " + (win.course ? win.course.aiTracks.map(id => (win.learnState.tracks.find(t => t.id === id) || {}).name).join(", ") : "")
                                  + ": lektionerna är inte skrivna än – fråga läraren, så lär den ut fritt."
                            color: "#D29922"
                            font.family: "IBM Plex Sans"
                            font.pixelSize: G.Type.small
                        }
                        Text {
                            visible: !win.learnModule || !win.learnModule.id
                            text: win.course && win.course.plan.length ? "Välj ett moment till vänster." : "Det här målet har inga färdiga lektioner än – fråga läraren."
                            color: "#8B98AD"
                            font.family: "IBM Plex Sans"
                            font.pixelSize: G.Type.body
                        }
                        Row {
                            visible: !!(win.learnModule && win.learnModule.id)
                            spacing: 12
                            Text {
                                text: win.learnModule ? win.learnModule.title : ""
                                color: "#E6ECF5"
                                font.family: "Chakra Petch"
                                font.weight: win.v2 ? Font.DemiBold : Font.Bold
                                font.pixelSize: win.v2 ? 30 : 24
                            }
                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                visible: !!(win.learnModule && win.learnModule.done)
                                text: "Klar ✓"
                                color: "#3FB950"
                                font.family: "IBM Plex Sans"
                                font.pixelSize: G.Type.label
                            }
                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                visible: !!(win.learnModule && win.learnModule.locked)
                                text: "Säkerhetsmoment – kan inte hoppas över"
                                color: "#D29922"
                                font.family: "IBM Plex Sans"
                                font.pixelSize: G.Type.small
                            }
                        }
                        Text {
                            visible: !!(win.learnModule && win.learnModule.id)
                            width: parent.width
                            wrapMode: Text.WordWrap
                            textFormat: Text.MarkdownText
                            text: win.learnModule ? win.learnModule.lesson : ""
                            color: "#E6ECF5"
                            font.family: "IBM Plex Sans"
                            font.pixelSize: G.Type.body
                            lineHeight: 1.2
                            onLinkActivated: link => Qt.openUrlExternally(link)
                        }
                        FlatButton {
                            visible: !!(win.learnModule && win.learnModule.id && !win.learnModule.done && !win.learnModule.locked) && win.testTask === ""
                            small: true
                            text: "Jag kan redan det här – testa mig"
                            onClicked: win.testTask = backend.learnTestTask(win.learnModule.id)
                        }

                        Repeater {
                            model: win.learnModule && win.learnModule.tasks
                                   ? (win.testTask ? win.learnModule.tasks.filter(t => t.id === win.testTask) : win.learnModule.tasks) : []
                            Rectangle {
                                G.Light {}
                                id: taskCard
                                required property var modelData
                                readonly property var run: win.learnRuns[modelData.id] || null
                                width: lessonCol.width
                                height: taskCol.height + 32
                                color: win.fill("#0E1420")
                                border.width: win.v2 ? 0 : 1
                                antialiasing: true   // a 1-unit border at 90–94 % is < 1 px: without this a side vanishes (22 Nov)
                                border.color: modelData.done ? "#3FB950" : win.testTask === modelData.id ? "#D29922" : "#1E2A40"
                                // v2: no frame – done (green) or a test (yellow) as a line at the left
                                Rectangle {
                                    visible: win.v2 && (taskCard.modelData.done || win.testTask === taskCard.modelData.id)
                                    width: 3
                                    height: parent.height
                                    color: taskCard.modelData.done ? "#3FB950" : "#D29922"
                                }
                                Column {
                                    id: taskCol
                                    x: 18
                                    y: 16
                                    width: parent.width - 36
                                    spacing: 10
                                    Text {
                                        text: (win.testTask === taskCard.modelData.id ? "PROV · " : "") + taskCard.modelData.title
                                              + (taskCard.modelData.done ? "  ✓" : "")
                                        color: taskCard.modelData.done ? "#3FB950" : "#E6ECF5"
                                        font.family: "IBM Plex Sans"
                                        font.weight: Font.DemiBold
                                        font.pixelSize: G.Type.body
                                    }
                                    Text {
                                        width: parent.width
                                        wrapMode: Text.WordWrap
                                        text: taskCard.modelData.prompt
                                        color: "#E6ECF5"
                                        font.family: "IBM Plex Sans"
                                        font.pixelSize: G.Type.body
                                    }
                                    Rectangle {
                                        width: parent.width
                                        height: Math.max(140, Math.min(360, editor.contentHeight + 24))
                                        color: win.fill("#07090D")
                                        border.width: win.v2 ? 0 : 1
                                        antialiasing: true   // a 1-unit border at 90–94 % is < 1 px: without this a side vanishes (22 Nov)
                                        border.color: editor.activeFocus ? accent.color : "#1E2A40"
                                        Rectangle {   // v2: the accent line at the top while you write (as the chat's input)
                                            visible: win.v2
                                            width: parent.width
                                            height: 2
                                            color: accent.color
                                            opacity: editor.activeFocus ? 1 : 0
                                            Behavior on opacity { enabled: typeof look !== "undefined" && !!look && look.motion === true; NumberAnimation { duration: 160 } }
                                        }
                                        Text {
                                            anchors { right: parent.right; top: parent.top; margins: 6 }
                                            text: taskCard.modelData.file
                                            color: "#5C6880"
                                            font.family: "IBM Plex Mono"
                                            font.pixelSize: G.Type.meta
                                        }
                                        Flickable {
                                            id: editFlick
                                            anchors { fill: parent; margins: 12 }
                                            contentHeight: editor.contentHeight
                                            clip: true
                                            FastWheel { flick: editFlick }
                                            TextEdit {
                                                id: editor
                                                width: editFlick.width
                                                text: taskCard.modelData.code
                                                wrapMode: TextEdit.NoWrap
                                                selectByMouse: true
                                                color: "#E6ECF5"
                                                selectionColor: accent.color
                                                font.family: "IBM Plex Mono"
                                                font.pixelSize: G.Type.small
                                                tabStopDistance: 4 * fontMetrics.averageCharacterWidth
                                                FontMetrics { id: fontMetrics; font.family: "IBM Plex Mono"; font.pixelSize: 13 }
                                                Keys.onTabPressed: event => { insert(cursorPosition, taskCard.modelData.file.endsWith(".gd") ? "\t" : "  "); event.accepted = true; }
                                                onActiveFocusChanged: if (!activeFocus) backend.learnDraft(taskCard.modelData.id, text)
                                            }
                                        }
                                    }
                                    Flow {
                                        width: parent.width
                                        spacing: 8
                                        FlatButton {
                                            small: true
                                            primary: true
                                            enabledState: win.learnBusyText === ""
                                            text: win.learnBusyText !== "" ? "Kör…" : "Kör och kontrollera"
                                            onClicked: backend.runTask(taskCard.modelData.id, editor.text, win.testTask === taskCard.modelData.id)
                                        }
                                        FlatButton {
                                            visible: taskCard.modelData.html
                                            small: true
                                            text: "Förhandsvisa"
                                            onClicked: backend.previewHtml(editor.text)
                                        }
                                        FlatButton {
                                            visible: win.testTask !== taskCard.modelData.id && taskCard.modelData.hintsShown < taskCard.modelData.hintCount
                                            small: true
                                            text: "Ledtråd (" + (taskCard.modelData.hintCount - taskCard.modelData.hintsShown) + " kvar)"
                                            onClicked: { backend.learnDraft(taskCard.modelData.id, editor.text); backend.learnHint(taskCard.modelData.id); }
                                        }
                                        FlatButton {
                                            visible: win.testTask !== taskCard.modelData.id && taskCard.modelData.solution === ""
                                            small: true
                                            text: "Visa lösningen"
                                            onClicked: { backend.learnDraft(taskCard.modelData.id, editor.text); backend.learnSolution(taskCard.modelData.id); }
                                        }
                                        FlatButton {
                                            visible: !!taskCard.run && !taskCard.run.ok
                                            small: true
                                            text: "Förklara felet"
                                            onClicked: { backend.askTutor(taskCard.modelData.id, editor.text, taskCard.run.output + "\n" + taskCard.run.message, ""); win.view = "chat"; }
                                        }
                                        FlatButton {
                                            small: true
                                            text: "Fråga läraren"
                                            onClicked: { backend.askTutor(taskCard.modelData.id, editor.text, taskCard.run ? taskCard.run.output : "", ""); win.view = "chat"; }
                                        }
                                        FlatButton {
                                            visible: win.testTask === taskCard.modelData.id
                                            small: true
                                            text: "Avbryt provet"
                                            onClicked: win.testTask = ""
                                        }
                                    }
                                    Text {
                                        visible: win.learnBusyText !== "" && win.learnBusyText !== "Kör…"
                                        width: parent.width
                                        wrapMode: Text.WordWrap
                                        text: win.learnBusyText
                                        color: "#8B98AD"
                                        font.family: "IBM Plex Sans"
                                        font.pixelSize: G.Type.small
                                    }
                                    Text {
                                        visible: !!taskCard.run
                                        width: parent.width
                                        wrapMode: Text.WordWrap
                                        text: taskCard.run ? (taskCard.run.ok ? "✓ " : "✗ ") + taskCard.run.message : ""
                                        color: taskCard.run && taskCard.run.ok ? "#3FB950" : accent.errorBright
                                        font.family: "IBM Plex Sans"
                                        font.weight: Font.Medium
                                        font.pixelSize: G.Type.body
                                    }
                                    CodeBox {
                                        visible: !!taskCard.run && (taskCard.run.output || "") !== ""
                                        code: taskCard.run ? taskCard.run.output : ""
                                        maxHeight: 200
                                    }
                                    Repeater {
                                        model: taskCard.modelData.hints
                                        Text {
                                            required property string modelData
                                            required property int index
                                            width: taskCol.width
                                            wrapMode: Text.WordWrap
                                            text: "Ledtråd " + (index + 1) + ": " + modelData
                                            color: "#D29922"
                                            font.family: "IBM Plex Sans"
                                            font.pixelSize: G.Type.small
                                        }
                                    }
                                    Text {
                                        visible: taskCard.modelData.solution !== ""
                                        text: "LÖSNINGEN (prova att skriva den själv efteråt – den här uppgiften kommer tillbaka som repetition)"
                                        width: parent.width
                                        wrapMode: Text.WordWrap
                                        color: "#8B98AD"
                                        font.family: "IBM Plex Sans"
                                        font.pixelSize: G.Type.small
                                    }
                                    CodeBox {
                                        visible: taskCard.modelData.solution !== ""
                                        code: taskCard.modelData.solution
                                        maxHeight: 260
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }

        // ── A project's settings (view "project") ───────────────

        Flickable {
            id: projectView
            FastWheel { flick: projectView }
            visible: win.view === "project" && !!win.project
            anchors.fill: viewArea
            contentHeight: projCol.height + 80
            clip: true
            boundsBehavior: Flickable.StopAtBounds

            Column {
                id: projCol
                x: 48
                y: 40
                width: Math.min(820, projectView.width - 96)
                spacing: 14

                Text {
                    text: "PROJEKT"
                    color: "#E6ECF5"
                    font.family: "Chakra Petch"
                    font.weight: Font.Bold
                    font.pixelSize: 28
                    font.letterSpacing: 4
                }
                Text {
                    width: parent.width
                    wrapMode: Text.WordWrap
                    text: "Allt här gäller bara chattarna i projektet. Ändringar sparas direkt."
                    color: "#8B98AD"
                    font.family: "IBM Plex Sans"
                    font.pixelSize: G.Type.body
                }

                Label { text: "NAMN" }
                Rectangle {
                    width: 360
                    height: 36
                    color: win.fill("#07090D")
                    border.width: 1
                    antialiasing: true   // a 1-unit border at 90–94 % is < 1 px: without this a side vanishes (22 Nov)
                    border.color: projName.activeFocus ? accent.color : "#1E2A40"
                    TextInput {
                        id: projName
                        anchors { fill: parent; leftMargin: 12; rightMargin: 12 }
                        verticalAlignment: TextInput.AlignVCenter
                        clip: true
                        text: win.project ? win.project.name : ""
                        color: "#E6ECF5"
                        font.family: "IBM Plex Sans"
                        font.pixelSize: G.Type.body
                        onEditingFinished: if (text.trim() && win.project && text.trim() !== win.project.name)
                            win.editProject(p => { p.name = text.trim(); })
                    }
                }

                Label { text: "INSTRUKTIONER" }
                Text {
                    width: parent.width
                    wrapMode: Text.WordWrap
                    text: "Det AI:n alltid ska veta i projektet, t.ex. \"WoW Retail, aktuellt API, Lua\" eller \"Ianseo med PHP 8.3 och MariaDB\"."
                    color: "#8B98AD"
                    font.family: "IBM Plex Sans"
                    font.pixelSize: G.Type.small
                }
                Rectangle {
                    width: parent.width
                    height: 140
                    color: win.fill("#07090D")
                    border.width: 1
                    antialiasing: true   // a 1-unit border at 90–94 % is < 1 px: without this a side vanishes (22 Nov)
                    border.color: projInstr.activeFocus ? accent.color : "#1E2A40"
                    Flickable {
                        id: instrFlick
                        anchors { fill: parent; margins: 10 }
                        contentHeight: projInstr.contentHeight
                        clip: true
                        FastWheel { flick: instrFlick }
                        TextEdit {
                            id: projInstr
                            width: instrFlick.width
                            text: win.project ? win.project.instructions : ""
                            wrapMode: TextEdit.Wrap
                            selectByMouse: true
                            color: "#E6ECF5"
                            selectionColor: accent.color
                            font.family: "IBM Plex Sans"
                            font.pixelSize: G.Type.body
                            onActiveFocusChanged: if (!activeFocus && win.project && text !== win.project.instructions)
                                win.editProject(p => { p.instructions = text; })
                        }
                    }
                }

                Label { text: "VAR FÅR DET KÖRAS?" }
                Flow {
                    width: parent.width
                    spacing: 8
                    Repeater {
                        model: [{ "id": "inherit", "name": "Som i Inställningar" }, { "id": "local-first", "name": "Lokalt först" },
                                { "id": "cloud-first", "name": "Molnet först" }, { "id": "local-only", "name": "Bara lokalt" },
                                { "id": "cloud-only", "name": "Bara molnet" }]
                        FlatButton {
                            required property var modelData
                            small: true
                            primary: !!win.project && win.project.order === modelData.id
                            text: modelData.name
                            onClicked: win.editProject(p => { p.order = modelData.id; })
                        }
                    }
                }
                Text {
                    width: parent.width
                    wrapMode: Text.WordWrap
                    visible: !!win.project && win.project.order === "local-only"
                    text: win.localStatus.installed ? "Bara lokalt: inget i projektet lämnar datorn – inte heller nätsökningar."
                                                    : "Bara lokalt kräver lokal AI – installera den under Inställningar → Lokal AI."
                    color: win.localStatus.installed ? "#8B98AD" : accent.errorBright
                    font.family: "IBM Plex Sans"
                    font.pixelSize: G.Type.small
                }

                Label { text: "LOKALA MODELLER"; visible: (win.localStatus.models || []).length > 0 }
                Repeater {
                    model: (win.localStatus.models || []).length > 0 ? [{ "id": "vardag", "name": "Vardag" }, { "id": "kod", "name": "Kod" },
                                                                        { "id": "bild", "name": "Bilder" }] : []
                    Flow {
                        id: roleFlow
                        required property var modelData
                        width: projCol.width
                        spacing: 6
                        Text {
                            width: 90
                            height: 30
                            verticalAlignment: Text.AlignVCenter
                            text: roleFlow.modelData.name
                            color: "#E6ECF5"
                            font.family: "IBM Plex Sans"
                            font.pixelSize: G.Type.small
                        }
                        FlatButton {
                            small: true
                            primary: !!win.project && !win.project.models[roleFlow.modelData.id]
                            text: "Som i Inställningar"
                            onClicked: win.editProject(p => { delete p.models[roleFlow.modelData.id]; })
                        }
                        Repeater {
                            model: win.localStatus.models || []
                            FlatButton {
                                required property var modelData
                                small: true
                                primary: !!win.project && win.project.models[roleFlow.modelData.id] === modelData.name
                                text: modelData.name
                                onClicked: win.editProject(p => { p.models[roleFlow.modelData.id] = modelData.name; })
                            }
                        }
                    }
                }

                Label { text: "FASTA FILER" }
                Text {
                    width: parent.width
                    wrapMode: Text.WordWrap
                    text: "Följer med varje fråga i projektet (textfiler: kod, anteckningar, dokumentation). Läses om varje gång, så ändringar syns direkt."
                    color: "#8B98AD"
                    font.family: "IBM Plex Sans"
                    font.pixelSize: G.Type.small
                }
                Repeater {
                    model: win.project ? win.project.files : []
                    Row {
                        required property string modelData
                        spacing: 10
                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            width: projCol.width - 60
                            elide: Text.ElideMiddle
                            text: modelData
                            color: "#E6ECF5"
                            font.family: "IBM Plex Mono"
                            font.pixelSize: G.Type.small
                        }
                        FlatButton {
                            small: true
                            text: "×"
                            onClicked: win.editProject(p => { p.files = p.files.filter(f => f !== modelData); })
                        }
                    }
                }
                FlatButton {
                    small: true
                    text: "Lägg till fil…"
                    onClicked: projectFileDialog.open()
                }

                Label { text: "SÖKA PÅ NÄTET" }
                Row {
                    spacing: 8
                    FlatButton {
                        small: true
                        primary: !!win.project && win.project.search
                        text: "På"
                        onClicked: win.editProject(p => { p.search = true; })
                    }
                    FlatButton {
                        small: true
                        primary: !!win.project && !win.project.search
                        text: "Av"
                        onClicked: win.editProject(p => { p.search = false; })
                    }
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: "Kräver en Tavily-nyckel (Inställningar). Gäller aldrig Bara lokalt."
                        color: "#8B98AD"
                        font.family: "IBM Plex Sans"
                        font.pixelSize: G.Type.small
                    }
                }

                Label { text: "MAPP FÖR SPARADE FILER" }
                Row {
                    spacing: 10
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: win.project && win.project.folder ? win.project.folder : "Ingen – filkorten frågar var de ska sparas"
                        color: win.project && win.project.folder ? "#E6ECF5" : "#8B98AD"
                        font.family: win.project && win.project.folder ? "IBM Plex Mono" : "IBM Plex Sans"
                        font.pixelSize: G.Type.small
                    }
                    FlatButton {
                        small: true
                        text: "Välj mapp…"
                        onClicked: projectFolderDialog.open()
                    }
                    FlatButton {
                        small: true
                        visible: !!win.project && win.project.folder !== ""
                        text: "Ingen"
                        onClicked: win.editProject(p => { p.folder = ""; })
                    }
                }

                Item { width: 1; height: 10 }
                Flow {
                    width: parent.width
                    spacing: 10
                    FlatButton {
                        primary: true
                        text: "Till chatten"
                        onClicked: win.view = backend.hasKeys ? "chat" : "settings"
                    }
                    FlatButton {
                        text: "Ta bort projektet …"
                        onClicked: win.removingProject = !win.removingProject
                    }
                    FlatButton {
                        visible: win.removingProject
                        text: "Ta bort, behåll chattarna"
                        onClicked: { win.removingProject = false; backend.deleteProject(win.project.id, false); win.view = "chat"; }
                    }
                    FlatButton {
                        visible: win.removingProject
                        text: "Ta bort med chattarna"
                        onClicked: { win.removingProject = false; backend.deleteProject(win.project.id, true); win.view = "chat"; }
                    }
                }
            }
        }

        // ── Settings: AI services and keys ───────────────────────

        // INSTÄLLNINGAR's menu (1 Nov): the sections; a click shows it, the one on screen is marked
        Rectangle {
            id: settingsNav
            visible: win.view === "settings"
            x: viewArea.x
            y: viewArea.y
            width: viewArea.width > 900 ? 210 : 0
            height: viewArea.height
            color: "transparent"
            clip: true
            Rectangle {
                visible: !win.v2   // v2: no line beside the groups (the user 5 Dec: "ett strek i inställningar")
                anchors { right: parent.right; top: parent.top; bottom: parent.bottom }
                width: 1
                antialiasing: true   // a 1-unit line at 90–94 % is < 1 px – without this it can vanish (22 Nov)
                color: "#1A2438"
            }
            // the groups; under the one shown its sections (a click jumps there)
            Column {
                y: 14
                width: parent.width - 1
                Repeater {
                    model: settings.groups
                    Column {
                        id: navGroup
                        required property var modelData
                        readonly property bool open: win.settingsGroup === modelData.id
                        width: parent.width
                        PanelRow {
                            height: 38
                            showMark: false
                            strong: true
                            text: navGroup.modelData.name
                            chosen: navGroup.open
                            onClicked: settings.showGroup(navGroup.modelData.id)
                        }
                        Repeater {
                            model: navGroup.open ? settings.shown : []
                            PanelRow {
                                required property var modelData
                                height: 30
                                showMark: false
                                indent: 14
                                text: modelData.name
                                dim: settings.current !== modelData.item
                                onClicked: settings.jump(modelData.item)
                            }
                        }
                        Item { width: 1; height: navGroup.open ? 8 : 0 }
                    }
                }
            }
            Text {
                anchors { left: parent.left; leftMargin: 12; right: parent.right; rightMargin: 12; bottom: parent.bottom; bottomMargin: 12 }
                visible: text !== "" && !win.v2   // v2: the version line is under the menu already
                text: backend.version
                elide: Text.ElideRight
                color: "#5C6880"
                font.family: "IBM Plex Mono"
                font.pixelSize: G.Type.meta
            }
        }

        Flickable {
            id: settings
            FastWheel { flick: settings }
            visible: win.view === "settings"
            anchors { fill: viewArea; leftMargin: settingsNav.width }
            // Show a section (the menu, KAKAN's avatar, MODELLER's Hantera …); a folded card opens
            function jump(item) {
                const sec = sections.find(x => x.item === item);
                if (sec)
                    win.settingsGroup = sec.group;
                if (item.open !== undefined)
                    item.open = true;
                jumpTimer.item = item;
                jumpTimer.restart();   // after the Column has laid out the group
            }
            Timer {
                id: jumpTimer
                property Item item
                interval: 30
                onTriggered: if (item) settings.contentY = Math.max(0, Math.min(item.y + settingsCol.y - 20, settings.contentHeight - settings.height))
            }
            readonly property var groups: [
                { id: "kakan", name: backend.aiName || "Kakan" }, { id: "minne", name: "Minne" },
                { id: "verktyg", name: "Verktyg" }, { id: "tjanster", name: "AI-tjänster" }]
            // in the order on the page (a group's own order)
            readonly property var sections: [
                { name: "AI-tjänster och nycklar", item: setKeys, group: "tjanster" },
                { name: "Namn", item: setName, key: "kakan", group: "kakan" }, { name: "Avatar", item: setAvatar, group: "kakan" },
                { name: "Minne", item: memCard, group: "minne" }, { name: "Lärdomar", item: lessonCard, group: "minne" },
                { name: "Kunskap", item: knowCard, key: "kunskap", group: "minne" },
                { name: "Egna verktyg", item: ownToolsCard, key: "verktyg", group: "verktyg" },
                { name: "Verktyg (MCP)", item: mcpCard, group: "verktyg" }, { name: "Egna knappar", item: dailyCard, group: "verktyg" },
                { name: "Körda kommandon", item: cmdLogCard, group: "verktyg" },
                { name: "Lokal AI", item: setLocal, key: "lokal", group: "tjanster" },
                { name: "Skapa bilder", item: setImage, key: "bilder", group: "tjanster" },
                { name: "Skicka vidare", item: setHelper, key: "skicka", group: "tjanster" },
                { name: "Röst", item: setVoice, key: "rost", group: "kakan" }]
            readonly property var shown: sections.filter(x => x.group === win.settingsGroup)
                                                 .sort((a, b) => a.item.y - b.item.y)
            function showGroup(g) {
                win.settingsGroup = g;
                contentY = 0;
            }
            readonly property var current: {   // the section on screen (of the group shown)
                let c = null;
                for (const x of shown)
                    if (x.item.y + settingsCol.y <= contentY + 80)
                        c = x.item;
                return c;
            }
            Connections {
                target: win
                function onSettingsJumpChanged() {
                    const s = settings.sections.find(x => x.key === win.settingsJump);
                    if (s)
                        settings.jump(s.item);
                }
            }
            contentHeight: settingsCol.height + 80
            clip: true
            boundsBehavior: Flickable.StopAtBounds

            Column {
                id: settingsCol
                x: 48
                y: 40
                width: Math.min(820, settings.width - 96)
                spacing: 16

                Text {
                    visible: !win.v2   // v2: the top bar says it
                    text: "INSTÄLLNINGAR"
                    color: "#E6ECF5"
                    font.family: "Chakra Petch"
                    font.weight: Font.Bold
                    font.pixelSize: 28
                    font.letterSpacing: 4
                }
                // A narrow window has no menu on the left: the groups as buttons here
                Flow {
                    visible: settingsNav.width === 0
                    width: parent.width
                    spacing: 8
                    Repeater {
                        model: settings.groups
                        FlatButton {
                            required property var modelData
                            small: true
                            primary: win.settingsGroup === modelData.id
                            text: modelData.name
                            onClicked: settings.showGroup(modelData.id)
                        }
                    }
                }
                Text {
                    visible: win.settingsGroup === "tjanster"
                    width: parent.width
                    wrapMode: Text.WordWrap
                    text: "Här lägger du in dina egna nycklar. En räcker, men med fler kan Goblin AI byta när en tjänst har slut på frågor. Du skapar nyckeln själv hos tjänsten, och det är deras villkor och priser som gäller. OpenRouter har gratismodeller. För Gemini kan Google kräva betalkonto inom EES, som i Sverige. Tjänsterna märkta betald (Claude, OpenAI, DeepSeek, Grok, Perplexity, Mistral) kostar per fråga och används före de andra. Tjänsterna används i den här ordningen."
                    color: "#8B98AD"
                    font.family: "IBM Plex Sans"
                    font.pixelSize: G.Type.body
                }
                Text {
                    visible: win.settingsGroup === "tjanster"
                    width: parent.width
                    wrapMode: Text.WordWrap
                    text: "Obs: utan betalkonto får tjänsterna ofta använda frågorna för att förbättra sina AI:er. Skriv inga lösenord eller annat hemligt."
                    color: "#E6ECF5"
                    font.family: "IBM Plex Sans"
                    font.pixelSize: G.Type.small
                }

                // Where the services and their keys begin (INSTÄLLNINGAR → AI-tjänster)
                Item { id: setKeys; visible: win.settingsGroup === "tjanster"; width: 1; height: 1 }
                Repeater {
                    model: JSON.parse(backend.providers)

                    Rectangle {
                        G.Light {}
                        id: prov
                        required property var modelData
                        visible: win.settingsGroup === "tjanster"
                        width: settingsCol.width
                        height: provCol.height + 36
                        color: win.fill("#0E1420")
                        border.width: win.v2 ? 0 : 1   // v2: no frame (the user 5 Dec) – V2Edge shows the accent
                        antialiasing: true   // a 1-unit border at 90–94 % is < 1 px: without this a side vanishes (22 Nov)
                        border.color: modelData.hasKey ? accent.color : "#1E2A40"
                        V2Edge {}

                        Column {
                            id: provCol
                            x: 20
                            y: 18
                            width: parent.width - 40
                            spacing: 10

                            Row {
                                spacing: 12
                                Text {
                                    text: prov.modelData.name
                                    color: "#E6ECF5"
                                    font.family: "IBM Plex Sans"
                                    font.weight: Font.DemiBold
                                    font.pixelSize: G.Type.body
                                }
                                Text {
                                    text: prov.modelData.hasKey ? "Inställd" : "Inte inställd"
                                    color: prov.modelData.hasKey ? accent.text : "#8B98AD"
                                    font.family: "IBM Plex Sans"
                                    font.pixelSize: G.Type.small
                                }
                            }
                            Text {
                                width: parent.width
                                wrapMode: Text.WordWrap
                                text: prov.modelData.how
                                color: "#8B98AD"
                                font.family: "IBM Plex Sans"
                                font.pixelSize: G.Type.small
                            }
                            Row {
                                spacing: 10
                                FlatButton {
                                    small: true
                                    text: "Hämta nyckel"
                                    onClicked: backend.openKeyPage(prov.modelData.id)
                                }
                                Rectangle {
                                    width: 300
                                    height: 30
                                    color: win.fill("#07090D")
                                    border.width: 1
                                    antialiasing: true   // a 1-unit border at 90–94 % is < 1 px: without this a side vanishes (22 Nov)
                                    border.color: keyInput.activeFocus ? accent.color : "#1E2A40"
                                    TextInput {
                                        id: keyInput
                                        anchors { fill: parent; leftMargin: 10; rightMargin: 10 }
                                        verticalAlignment: TextInput.AlignVCenter
                                        echoMode: TextInput.Password
                                        clip: true
                                        color: "#E6ECF5"
                                        font.family: "IBM Plex Mono"
                                        font.pixelSize: G.Type.small
                                        onAccepted: backend.setKey(prov.modelData.id, text)
                                        Text {
                                            visible: keyInput.text === ""
                                            anchors.verticalCenter: parent.verticalCenter
                                            text: "Klistra in nyckeln här"
                                            color: "#5C6880"
                                            font.family: "IBM Plex Sans"
                                            font.pixelSize: G.Type.small
                                        }
                                    }
                                }
                                FlatButton {
                                    small: true
                                    primary: true
                                    text: "Spara"
                                    enabledState: keyInput.text !== ""
                                    onClicked: { backend.setKey(prov.modelData.id, keyInput.text); keyInput.text = ""; }
                                }
                                FlatButton {
                                    visible: prov.modelData.hasKey
                                    small: true
                                    text: "Ta bort"
                                    onClicked: backend.removeKey(prov.modelData.id)
                                }
                            }
                            Text {
                                visible: text !== ""
                                text: win.keyResults[prov.modelData.id] || ""
                                color: "#E6ECF5"
                                font.family: "IBM Plex Sans"
                                font.pixelSize: G.Type.small
                            }
                        }
                    }
                }

                // ── The AI's own name (16 Oct) ──
                Rectangle {
                    G.Light {}
                    id: setName
                    visible: win.settingsGroup === "kakan"
                    width: settingsCol.width
                    height: nameCol.height + 36
                    color: win.fill("#0E1420")
                    border.width: win.v2 ? 0 : 1   // v2: no frame (the user 5 Dec) – V2Edge shows the accent
                    antialiasing: true   // a 1-unit border at 90–94 % is < 1 px: without this a side vanishes (22 Nov)
                    border.color: win.line("#1E2A40")
                    V2Edge {}

                    Column {
                        id: nameCol
                        x: 20
                        y: 18
                        width: parent.width - 40
                        spacing: 12
                        Text {
                            text: "Namn"
                            color: "#E6ECF5"
                            font.family: "IBM Plex Sans"
                            font.weight: Font.DemiBold
                            font.pixelSize: G.Type.body
                        }
                        Text {
                            width: parent.width
                            wrapMode: Text.WordWrap
                            text: backend.aiName
                                  ? "Din AI heter " + backend.aiName + (backend.aiGender ? " (" + backend.aiGender + ")" : "") + " – i alla chattar och i snabbrutan (Meta+§), både lokalt och i molnet."
                                  : "Ge din AI ett eget namn, så kallar den sig det i alla chattar."
                            color: "#8B98AD"
                            font.family: "IBM Plex Sans"
                            font.pixelSize: G.Type.small
                        }
                        Row {
                            spacing: 10
                            Rectangle {
                                width: 240
                                height: 30
                                color: win.fill("#07090D")
                                border.width: 1
                                antialiasing: true   // a 1-unit border at 90–94 % is < 1 px: without this a side vanishes (22 Nov)
                                border.color: nameInput.activeFocus ? accent.color : "#1E2A40"
                                TextInput {
                                    id: nameInput
                                    anchors { fill: parent; leftMargin: 10; rightMargin: 10 }
                                    verticalAlignment: TextInput.AlignVCenter
                                    clip: true
                                    maximumLength: 30
                                    color: "#E6ECF5"
                                    font.family: "IBM Plex Sans"
                                    font.pixelSize: G.Type.small
                                    onAccepted: { backend.setAiName(text); text = ""; }
                                    Text {
                                        visible: nameInput.text === ""
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: backend.aiName || "Goblin AI"
                                        color: "#5C6880"
                                        font.family: "IBM Plex Sans"
                                        font.pixelSize: G.Type.small
                                    }
                                }
                            }
                            FlatButton {
                                small: true
                                primary: true
                                text: "Spara"
                                enabledState: nameInput.text.trim() !== ""
                                onClicked: { backend.setAiName(nameInput.text); nameInput.text = ""; }
                            }
                            FlatButton {
                                visible: backend.aiName !== ""
                                small: true
                                text: "Heta Goblin AI igen"
                                onClicked: backend.setAiName("")
                            }
                        }
                        // Gender (20 Oct, the user's wish – cosmetic: how the AI speaks of and draws itself)
                        Row {
                            spacing: 10
                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                width: 60
                                text: "Är en"
                                color: "#8B98AD"
                                font.family: "IBM Plex Sans"
                                font.pixelSize: G.Type.small
                            }
                            Repeater {
                                model: [["hon", "Hon"], ["han", "Han"], ["hen", "Hen"], ["", "Inget valt"]]
                                FlatButton {
                                    required property var modelData
                                    small: true
                                    primary: backend.aiGender === modelData[0]
                                    text: modelData[1]
                                    onClicked: backend.setAiGender(modelData[0])
                                }
                            }
                        }
                    }
                }

                // ── The AI's avatar (20 Oct): own picture or one it draws ──
                Rectangle {
                    G.Light {}
                    id: setAvatar
                    visible: win.settingsGroup === "kakan"
                    width: settingsCol.width
                    height: avatarCol.height + 36
                    color: win.fill("#0E1420")
                    border.width: win.v2 ? 0 : 1   // v2: no frame (the user 5 Dec) – V2Edge shows the accent
                    antialiasing: true   // a 1-unit border at 90–94 % is < 1 px: without this a side vanishes (22 Nov)
                    border.color: win.line("#1E2A40")
                    V2Edge {}

                    Column {
                        id: avatarCol
                        x: 20
                        y: 18
                        width: parent.width - 40
                        spacing: 12
                        Text {
                            text: "Avatar"
                            color: "#E6ECF5"
                            font.family: "IBM Plex Sans"
                            font.weight: Font.DemiBold
                            font.pixelSize: G.Type.body
                        }
                        Row {
                            width: parent.width
                            spacing: 16
                            Rectangle {
                                width: 72
                                height: 72
                                color: win.fill("#07090D")
                                border.width: 1
                                antialiasing: true   // a 1-unit border at 90–94 % is < 1 px: without this a side vanishes (22 Nov)
                                border.color: win.line("#1E2A40")
                                Image {
                                    visible: backend.avatar !== ""
                                    anchors { fill: parent; margins: 1 }
                                    source: backend.avatar
                                    sourceSize: Qt.size(140, 140)
                                    fillMode: Image.PreserveAspectCrop
                                    cache: false
                                }
                                Text {
                                    visible: backend.avatar === ""
                                    anchors.centerIn: parent
                                    text: "?"
                                    color: "#5C6880"
                                    font.family: "Chakra Petch"
                                    font.pixelSize: 28
                                }
                            }
                            Text {
                                width: parent.width - 88
                                anchors.verticalCenter: parent.verticalCenter
                                wrapMode: Text.WordWrap
                                text: (backend.avatar
                                       ? "Visas vid varje svar från " + (backend.aiName || "Goblin AI") + ". "
                                       : "Ge " + (backend.aiName || "Goblin AI") + " en bild som visas vid varje svar. ")
                                      + "Välj en egen bild, eller beskriv hur avataren ska se ut så ritar "
                                      + (backend.aiName || "Goblin AI") + " den – tryck sedan \"Använd som avatar\" under bilden."
                                color: "#8B98AD"
                                font.family: "IBM Plex Sans"
                                font.pixelSize: G.Type.small
                            }
                        }
                        Row {
                            spacing: 10
                            Rectangle {
                                width: 320
                                height: 30
                                color: win.fill("#07090D")
                                border.width: 1
                                antialiasing: true   // a 1-unit border at 90–94 % is < 1 px: without this a side vanishes (22 Nov)
                                border.color: avatarInput.activeFocus ? accent.color : "#1E2A40"
                                TextInput {
                                    id: avatarInput
                                    anchors { fill: parent; leftMargin: 10; rightMargin: 10 }
                                    verticalAlignment: TextInput.AlignVCenter
                                    clip: true
                                    color: "#E6ECF5"
                                    font.family: "IBM Plex Sans"
                                    font.pixelSize: G.Type.small
                                    onAccepted: avatarDraw.clicked()
                                    Text {
                                        visible: avatarInput.text === ""
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: "T.ex. en goblin som bakar cupcakes"
                                        color: "#5C6880"
                                        font.family: "IBM Plex Sans"
                                        font.pixelSize: G.Type.small
                                    }
                                }
                            }
                            FlatButton {
                                id: avatarDraw
                                small: true
                                primary: true
                                text: "Rita den"
                                enabledState: avatarInput.text.trim() !== "" && !backend.busy
                                onClicked: {
                                    if (!enabledState)
                                        return;
                                    backend.askNew("Rita en avatar åt dig själv: " + avatarInput.text.trim());
                                    avatarInput.text = "";
                                    win.view = "chat";
                                }
                            }
                            FlatButton { small: true; text: "Välj bild…"; onClicked: avatarDialog.open() }
                            FlatButton {
                                visible: backend.avatar !== ""
                                small: true
                                text: "Ta bort"
                                onClicked: backend.removeAvatar()
                            }
                        }

                        // The thinking avatar (24 Oct): shown while the AI works, instead of "tänker…"
                        Row {
                            width: parent.width
                            spacing: 16
                            Rectangle {
                                width: 72
                                height: 72
                                color: win.fill("#07090D")
                                border.width: 1
                                antialiasing: true   // a 1-unit border at 90–94 % is < 1 px: without this a side vanishes (22 Nov)
                                border.color: win.line("#1E2A40")
                                Image {
                                    visible: backend.avatarThinking !== ""
                                    anchors { fill: parent; margins: 1 }
                                    source: backend.avatarThinking
                                    sourceSize: Qt.size(140, 140)
                                    fillMode: Image.PreserveAspectCrop
                                    cache: false
                                }
                                Text {
                                    visible: backend.avatarThinking === ""
                                    anchors.centerIn: parent
                                    text: "?"
                                    color: "#5C6880"
                                    font.family: "Chakra Petch"
                                    font.pixelSize: 28
                                }
                            }
                            Column {
                                width: parent.width - 88
                                anchors.verticalCenter: parent.verticalCenter
                                spacing: 10
                                Text {
                                    width: parent.width
                                    wrapMode: Text.WordWrap
                                    text: "Tänkande avatar – visas medan " + (backend.aiName || "Goblin AI")
                                          + " arbetar, i stället för texten om vad " + (backend.aiName || "Goblin AI") + " gör."
                                    color: "#8B98AD"
                                    font.family: "IBM Plex Sans"
                                    font.pixelSize: G.Type.small
                                }
                                Row {
                                    spacing: 10
                                    FlatButton {
                                        small: true
                                        primary: true
                                        text: "Rita den"
                                        enabledState: !backend.busy
                                        onClicked: {
                                            if (!enabledState)
                                                return;
                                            backend.askNew(backend.thinkingAvatarAsk());
                                            win.view = "chat";
                                        }
                                    }
                                    FlatButton { small: true; text: "Välj bild…"; onClicked: avatarThinkingDialog.open() }
                                    FlatButton {
                                        visible: backend.avatarThinking !== ""
                                        small: true
                                        text: "Ta bort"
                                        onClicked: backend.removeAvatarThinking()
                                    }
                                }
                            }
                        }
                    }
                }

                // ── The memory (16 Oct): what the AI always knows ──
                Rectangle {
                    G.Light {}
                    id: memCard
                    visible: win.settingsGroup === "minne"
                    property bool open: false
                    width: settingsCol.width
                    height: memCol.height + 36
                    color: win.fill("#0E1420")
                    border.width: win.v2 ? 0 : 1   // v2: no frame (the user 5 Dec) – V2Edge shows the accent
                    antialiasing: true   // a 1-unit border at 90–94 % is < 1 px: without this a side vanishes (22 Nov)
                    border.color: win.line("#1E2A40")
                    V2Edge {}
                    property var items: JSON.parse(backend.memory)

                    Column {
                        id: memCol
                        x: 20
                        y: 18
                        width: parent.width - 40
                        spacing: 10
                        // Folded by default (25 Oct, the user: AI-tjänster got long) – the title opens it
                        Text {
                            width: parent.width
                            text: (memCard.open ? "▾  " : "▸  ") + "Minne" + (memCard.items.length ? "   (" + memCard.items.length + ")" : "")
                            color: "#E6ECF5"
                            font.family: "IBM Plex Sans"
                            font.weight: Font.DemiBold
                            font.pixelSize: G.Type.body
                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: memCard.open = !memCard.open
                            }
                        }
                        Column {
                            visible: memCard.open
                            width: parent.width
                            spacing: 10
                            Text {
                                width: parent.width
                                wrapMode: Text.WordWrap
                                text: "Saker " + (backend.aiName || "Goblin AI") + " alltid vet, i alla chattar. Säg \"kom ihåg att …\" eller \"glöm att …\" i en chatt, eller skriv här. "
                                      + "Minnet skickas med varje fråga – även till tjänster på nätet när de används, så skriv inget hemligt."
                                color: "#8B98AD"
                                font.family: "IBM Plex Sans"
                                font.pixelSize: G.Type.small
                            }
                            Repeater {
                                model: memCard.items
                                Row {
                                    id: memRow
                                    required property var modelData
                                    required property int index
                                    width: memCol.width
                                    spacing: 10
                                    Text {
                                        width: parent.width - 30
                                        wrapMode: Text.WordWrap
                                        text: "• " + memRow.modelData.text
                                        color: "#E6ECF5"
                                        font.family: "IBM Plex Sans"
                                        font.pixelSize: G.Type.small
                                    }
                                    Text {
                                        text: "×"
                                        color: memX.containsMouse ? accent.errorBright : "#8B98AD"
                                        font.pixelSize: 18
                                        MouseArea {
                                            id: memX
                                            anchors.fill: parent
                                            anchors.margins: -6
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: backend.removeMemory(memRow.index)
                                        }
                                    }
                                }
                            }
                            Row {
                                spacing: 10
                                Rectangle {
                                    width: Math.min(460, memCol.width - 110)
                                    height: 30
                                    color: win.fill("#07090D")
                                    border.width: 1
                                    antialiasing: true   // a 1-unit border at 90–94 % is < 1 px: without this a side vanishes (22 Nov)
                                    border.color: memInput.activeFocus ? accent.color : "#1E2A40"
                                    TextInput {
                                        id: memInput
                                        anchors { fill: parent; leftMargin: 10; rightMargin: 10 }
                                        verticalAlignment: TextInput.AlignVCenter
                                        clip: true
                                        maximumLength: 300
                                        color: "#E6ECF5"
                                        font.family: "IBM Plex Sans"
                                        font.pixelSize: G.Type.small
                                        onAccepted: if (text.trim() !== "") { backend.addMemory(text); text = ""; }
                                        Text {
                                            visible: memInput.text === ""
                                            anchors.verticalCenter: parent.verticalCenter
                                            text: "T.ex. Spelar WoW som Goblin på Stormscale (EU)"
                                            color: "#5C6880"
                                            font.family: "IBM Plex Sans"
                                            font.pixelSize: G.Type.small
                                        }
                                    }
                                }
                                FlatButton {
                                    small: true
                                    primary: true
                                    text: "Lägg till"
                                    enabledState: memInput.text.trim() !== ""
                                    onClicked: { backend.addMemory(memInput.text); memInput.text = ""; }
                                }
                            }
                        }
                    }
                }

                // ── The lessons (21 Oct): what the ♥ under good answers saved ──
                Rectangle {
                    G.Light {}
                    id: lessonCard
                    visible: win.settingsGroup === "minne"
                    property bool open: false
                    width: settingsCol.width
                    height: heartCol.height + 36
                    color: win.fill("#0E1420")
                    border.width: win.v2 ? 0 : 1   // v2: no frame (the user 5 Dec) – V2Edge shows the accent
                    antialiasing: true   // a 1-unit border at 90–94 % is < 1 px: without this a side vanishes (22 Nov)
                    border.color: win.line("#1E2A40")
                    V2Edge {}
                    property var items: JSON.parse(backend.lessons)
                    property var categories: JSON.parse(backend.lessonCategories)
                    property string openCat: ""  // the category shown (28 Oct: one at a time, the list grows fast)
                    property string choosing: ""  // the lesson whose category choice is open
                    // The clicked category's row stays where it was when the open one above it closes (28 Oct,
                    // the user: the window jumped far down)
                    property string keepCat: ""
                    property real keepY: 0
                    Timer { id: keepTimer; interval: 400; onTriggered: lessonCard.keepCat = "" }
                    function inCat(c) { return items.filter(i => i.category === c); }

                    Column {
                        id: heartCol
                        x: 20
                        y: 18
                        width: parent.width - 40
                        spacing: 10
                        // Folded by default (25 Oct, the user: AI-tjänster got long) – the title opens it
                        Text {
                            width: parent.width
                            text: (lessonCard.open ? "▾  " : "▸  ") + "Lärdomar och lösningar  ♥ 🔧" + (lessonCard.items.length ? "   (" + lessonCard.items.length + ")" : "")
                            color: "#E6ECF5"
                            font.family: "IBM Plex Sans"
                            font.weight: Font.DemiBold
                            font.pixelSize: G.Type.body
                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: lessonCard.open = !lessonCard.open
                            }
                        }
                        Column {
                            visible: lessonCard.open
                            width: parent.width
                            spacing: 10
                            Text {
                                width: parent.width
                                wrapMode: Text.WordWrap
                                text: "Tryck ♥ under ett bra svar, så skriver " + (backend.aiName || "Goblin AI") + " en kort lärdom om hur det gick till – 👎 under ett dåligt, så skrivs vad som ska undvikas. "
                                      + "Vid en liknande fråga följer de 2–3 lärdomar som passar bäst med. Ett hjärta på ett svar som var fel lär in felet – "
                                      + "ändra eller ta bort sådana här. Klicka på en lärdom för att ändra den. Liknar en ny lärdom en äldre får du välja vilken som ska vara kvar. "
                                      + "🔧 = kända lösningar: problem som lösts (sparas när du sagt att det fungerar, eller av Claude) – de följer med när samma tecken kommer igen."
                                color: "#8B98AD"
                                font.family: "IBM Plex Sans"
                                font.pixelSize: G.Type.small
                            }
                            Row {
                                visible: lessonCard.items.length > 1
                                spacing: 12
                                FlatButton {
                                    small: true
                                    text: backend.similarBusy ? "Letar…" : "Hitta liknande"
                                    enabledState: !backend.similarBusy
                                    onClicked: if (!backend.similarBusy) backend.findSimilar()
                                }
                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: {
                                        const n = lessonCard.items.filter(i => i.similarItems.length > 0).length;
                                        return n ? n + " lärdomar liknar en äldre – välj under dem (▸ öppna kategorin)"
                                                 : "går igenom alla och visar lärdomar som kanske är samma sak";
                                    }
                                    color: "#8B98AD"
                                    font.family: "IBM Plex Sans"
                                    font.pixelSize: G.Type.small
                                }
                            }
                            Text {
                                visible: lessonCard.items.length === 0
                                text: "Inga lärdomar än."
                                color: "#5C6880"
                                font.family: "IBM Plex Sans"
                                font.pixelSize: G.Type.small
                            }
                            // One row per category with lessons – only the opened one shows them
                            Repeater {
                                model: lessonCard.categories.filter(c => lessonCard.inCat(c.id).length > 0)
                                Column {
                                    id: catRow
                                    required property var modelData
                                    width: heartCol.width
                                    spacing: 10
                                    onYChanged: if (lessonCard.keepCat === modelData.id) {
                                        settings.contentY = Math.max(0, settings.contentY + y - lessonCard.keepY);
                                        lessonCard.keepY = y;
                                    }
                                    Text {
                                        text: (lessonCard.openCat === catRow.modelData.id ? "▾  " : "▸  ") + catRow.modelData.name
                                              + "   (" + lessonCard.inCat(catRow.modelData.id).length + ")"
                                              + (lessonCard.inCat(catRow.modelData.id).some(i => i.similarItems.length > 0) ? "   · att välja" : "")
                                        color: catHead.containsMouse ? accent.text : "#E6ECF5"
                                        font.family: "IBM Plex Sans"
                                        font.weight: Font.DemiBold
                                        font.pixelSize: G.Type.body
                                        MouseArea {
                                            id: catHead
                                            anchors.fill: parent
                                            anchors.margins: -4
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: {
                                                lessonCard.keepCat = catRow.modelData.id;
                                                lessonCard.keepY = catRow.y;
                                                keepTimer.restart();
                                                lessonCard.openCat = lessonCard.openCat === catRow.modelData.id ? "" : catRow.modelData.id;
                                            }
                                        }
                                    }
                                    Column {
                                        visible: lessonCard.openCat === catRow.modelData.id
                                        width: parent.width
                                        spacing: 10
                                        leftPadding: 16
                                        Repeater {
                                            model: lessonCard.inCat(catRow.modelData.id)
                                            Column {
                                                id: lessonRow
                                                required property var modelData
                                                width: heartCol.width - 16
                                                spacing: 4
                                                Text {
                                                    width: parent.width - 30
                                                    elide: Text.ElideRight
                                                    text: (lessonRow.modelData.kind === "avoid" ? "👎 Undvik  ·  Frågan: "
                                                       : lessonRow.modelData.kind === "solution"
                                                         ? "🔧 Lösning" + (lessonRow.modelData.confirmed ? "" : " (ej bekräftad)")
                                                           + (lessonRow.modelData.source === "claude" ? " från Claude" : lessonRow.modelData.source === "claude-fix" ? " från Claude Code" : "")
                                                           + "  ·  Tecken: "
                                                         : "♥  ·  Frågan: ") + lessonRow.modelData.question + "  ·  " + lessonRow.modelData.added
                                                      + (lessonRow.modelData.used ? "  ·  använd " + lessonRow.modelData.used + " ggr" : "")
                                                    color: "#5C6880"
                                                    font.family: "IBM Plex Sans"
                                                    font.pixelSize: G.Type.small
                                                }
                                                // Byt kategori: the choices open under the line
                                                Text {
                                                    text: lessonCard.choosing === lessonRow.modelData.id ? "▾ Byt kategori" : "▸ Byt kategori"
                                                    color: catSwitch.containsMouse ? accent.text : "#5C6880"
                                                    font.family: "IBM Plex Sans"
                                                    font.pixelSize: G.Type.small
                                                    MouseArea {
                                                        id: catSwitch
                                                        anchors.fill: parent
                                                        hoverEnabled: true
                                                        cursorShape: Qt.PointingHandCursor
                                                        onClicked: lessonCard.choosing = lessonCard.choosing === lessonRow.modelData.id ? "" : lessonRow.modelData.id
                                                    }
                                                }
                                                Flow {
                                                    visible: lessonCard.choosing === lessonRow.modelData.id
                                                    width: parent.width - 30
                                                    spacing: 6
                                                    Repeater {
                                                        model: lessonCard.categories
                                                        Rectangle {
                                                            G.Light { hovered: catChoiceArea.containsMouse }
                                                            id: catChoice
                                                            required property var modelData
                                                            property bool current: modelData.id === lessonRow.modelData.category
                                                            width: catChoiceText.implicitWidth + 16
                                                            height: 24
                                                            color: current ? accent.color : (catChoiceArea.containsMouse ? "#12203A" : "transparent")
                                                            border.width: 1
                                                            antialiasing: true   // a 1-unit border at 90–94 % is < 1 px: without this a side vanishes (22 Nov)
                                                            border.color: current ? accent.color : "#1E2A40"
                                                            Text {
                                                                id: catChoiceText
                                                                anchors.centerIn: parent
                                                                text: catChoice.modelData.name
                                                                color: catChoice.current ? accent.on : "#E6ECF5"
                                                                font.family: "IBM Plex Sans"
                                                                font.pixelSize: G.Type.small
                                                            }
                                                            MouseArea {
                                                                id: catChoiceArea
                                                                anchors.fill: parent
                                                                hoverEnabled: true
                                                                cursorShape: Qt.PointingHandCursor
                                                                onClicked: {
                                                                    lessonCard.choosing = "";
                                                                    backend.setLessonCategory(lessonRow.modelData.id, catChoice.modelData.id);
                                                                }
                                                            }
                                                        }
                                                    }
                                                }
                                                Row {
                                                    width: parent.width
                                                    spacing: 10
                                                    Rectangle {
                                                        width: parent.width - 30
                                                        height: lessonEdit.contentHeight + 12
                                                        color: lessonEdit.activeFocus ? win.fill("#07090D") : "transparent"
                                                        border.width: lessonEdit.activeFocus ? 1 : 0
                                                        antialiasing: true   // a 1-unit border at 90–94 % is < 1 px: without this a side vanishes (22 Nov)
                                                        border.color: accent.color
                                                        TextEdit {
                                                            id: lessonEdit
                                                            anchors { fill: parent; margins: 6 }
                                                            text: lessonRow.modelData.lesson
                                                            wrapMode: TextEdit.WordWrap
                                                            selectByMouse: true
                                                            color: "#E6ECF5"
                                                            font.family: "IBM Plex Sans"
                                                            font.pixelSize: G.Type.small
                                                            Keys.onReturnPressed: event => { focus = false; event.accepted = true; }
                                                            onActiveFocusChanged: if (!activeFocus && text.trim() !== "" && text !== lessonRow.modelData.lesson)
                                                                                      backend.editLesson(lessonRow.modelData.id, text)
                                                        }
                                                    }
                                                    Text {
                                                        text: "×"
                                                        color: lessonX.containsMouse ? accent.errorBright : "#8B98AD"
                                                        font.pixelSize: 18
                                                        MouseArea {
                                                            id: lessonX
                                                            anchors.fill: parent
                                                            anchors.margins: -6
                                                            hoverEnabled: true
                                                            cursorShape: Qt.PointingHandCursor
                                                            onClicked: backend.removeLesson(lessonRow.modelData.id)
                                                        }
                                                    }
                                                }
                                                SimilarBox {
                                                    width: parent.width - 30
                                                    newId: lessonRow.modelData.id
                                                    olds: lessonRow.modelData.similarItems
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }

                // ── Kunskap (18 Nov): Kakans kunskapsminne – what she found and the user allowed; read, open, remove ──
                Rectangle {
                    G.Light {}
                    id: knowCard
                    visible: win.settingsGroup === "minne"
                    property bool open: false
                    width: settingsCol.width
                    height: knowCol.height + 36
                    color: win.fill("#0E1420")
                    border.width: win.v2 ? 0 : 1   // v2: no frame (the user 5 Dec) – V2Edge shows the accent
                    antialiasing: true   // a 1-unit border at 90–94 % is < 1 px: without this a side vanishes (22 Nov)
                    border.color: win.line("#1E2A40")
                    V2Edge {}
                    property var items: JSON.parse(backend.knowledge)
                    property var denied: JSON.parse(backend.knowledgeDenied)
                    property string shown: ""     // the subject opened
                    property string asking: ""    // the subject whose × waits for "Ta bort"
                    property bool deniedOpen: false

                    Column {
                        id: knowCol
                        x: 20
                        y: 18
                        width: parent.width - 40
                        spacing: 10
                        Text {
                            width: parent.width
                            text: (knowCard.open ? "▾  " : "▸  ") + "Kunskapsminne" + (knowCard.items.length ? "   (" + knowCard.items.length + ")" : "")
                            color: "#E6ECF5"
                            font.family: "IBM Plex Sans"
                            font.weight: Font.DemiBold
                            font.pixelSize: G.Type.body
                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: knowCard.open = !knowCard.open
                            }
                        }
                        Column {
                            visible: knowCard.open
                            width: parent.width
                            spacing: 10
                            Text {
                                width: parent.width
                                wrapMode: Text.WordWrap
                                text: "Fakta " + win.ai + " hittat på nätet och i Wikipedia och som du godkänt (Tillåt på kortet under svaret). "
                                      + "Vid en fråga om samma ämne läser hon här först – står svaret här söker hon inte igen, utom när frågan gäller något som kan ha ändrats. "
                                      + "Nekade förslag föreslås inte igen. Delas av alla chattar."
                                color: "#8B98AD"
                                font.family: "IBM Plex Sans"
                                font.pixelSize: G.Type.small
                            }
                            FlatButton {
                                small: true
                                text: "Öppna filen"
                                onClicked: backend.openKnowledgeFile()
                            }
                            Text {
                                visible: knowCard.items.length === 0
                                text: "Inget sparat än."
                                color: "#5C6880"
                                font.family: "IBM Plex Sans"
                                font.pixelSize: G.Type.small
                            }
                            Repeater {
                                model: knowCard.items
                                Column {
                                    id: knowRow
                                    required property var modelData
                                    width: knowCol.width
                                    spacing: 6
                                    Row {
                                        width: parent.width
                                        spacing: 10
                                        Text {
                                            width: parent.width - 30
                                            elide: Text.ElideRight
                                            text: (knowCard.shown === knowRow.modelData.title ? "▾  " : "▸  ") + knowRow.modelData.title
                                                  + "   ·  " + knowRow.modelData.entries.length + (knowRow.modelData.entries.length === 1 ? " sparning" : " sparningar")
                                                  + (knowRow.modelData.updated ? "  ·  " + knowRow.modelData.updated : "")
                                            color: knowHead.containsMouse ? accent.text : "#E6ECF5"
                                            font.family: "IBM Plex Sans"
                                            font.pixelSize: G.Type.small
                                            MouseArea {
                                                id: knowHead
                                                anchors.fill: parent
                                                hoverEnabled: true
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: knowCard.shown = knowCard.shown === knowRow.modelData.title ? "" : knowRow.modelData.title
                                            }
                                        }
                                        Text {
                                            text: "×"
                                            color: knowX.containsMouse ? accent.errorBright : "#8B98AD"
                                            font.pixelSize: 18
                                            MouseArea {
                                                id: knowX
                                                anchors.fill: parent
                                                anchors.margins: -6
                                                hoverEnabled: true
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: knowCard.asking = knowCard.asking === knowRow.modelData.title ? "" : knowRow.modelData.title
                                            }
                                        }
                                    }
                                    Row {
                                        visible: knowCard.asking === knowRow.modelData.title
                                        spacing: 10
                                        leftPadding: 16
                                        Text {
                                            anchors.verticalCenter: parent.verticalCenter
                                            text: "Ta bort hela ämnet?"
                                            color: "#C9D3E3"
                                            font.family: "IBM Plex Sans"
                                            font.pixelSize: G.Type.small
                                        }
                                        FlatButton {
                                            small: true
                                            text: "Ta bort"
                                            onClicked: { backend.removeKnowledge(knowRow.modelData.title); knowCard.asking = ""; }
                                        }
                                        FlatButton {
                                            small: true
                                            text: "Avbryt"
                                            onClicked: knowCard.asking = ""
                                        }
                                    }
                                    Column {
                                        visible: knowCard.shown === knowRow.modelData.title
                                        width: parent.width
                                        spacing: 8
                                        leftPadding: 16
                                        Repeater {
                                            model: knowCard.shown === knowRow.modelData.title ? knowRow.modelData.entries : []
                                            Column {
                                                id: entryRow
                                                required property var modelData
                                                width: knowCol.width - 16
                                                spacing: 2
                                                Text {
                                                    width: parent.width
                                                    wrapMode: Text.WordWrap
                                                    textFormat: Text.PlainText
                                                    text: entryRow.modelData.facts
                                                    color: "#C9D3E3"
                                                    font.family: "IBM Plex Sans"
                                                    font.pixelSize: G.Type.small
                                                }
                                                Text {
                                                    width: parent.width
                                                    wrapMode: Text.WrapAnywhere
                                                    textFormat: Text.PlainText
                                                    text: entryRow.modelData.url
                                                          ? (entryRow.modelData.date + "  ·  " + (entryRow.modelData.source && entryRow.modelData.source !== entryRow.modelData.url ? entryRow.modelData.source + " – " : "") + entryRow.modelData.url)
                                                          : "Skrivet för hand"
                                                    color: entrySrc.containsMouse ? accent.text : "#5C6880"
                                                    font.family: "IBM Plex Sans"
                                                    font.pixelSize: G.Type.small
                                                    font.underline: entrySrc.containsMouse && !!entryRow.modelData.url
                                                    MouseArea {
                                                        id: entrySrc
                                                        anchors.fill: parent
                                                        hoverEnabled: true
                                                        cursorShape: entryRow.modelData.url ? Qt.PointingHandCursor : Qt.ArrowCursor
                                                        onClicked: if (entryRow.modelData.url) Qt.openUrlExternally(entryRow.modelData.url)
                                                    }
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                            // What the user said Nej to: not offered again – remove a line to let her offer it again
                            Text {
                                visible: knowCard.denied.length > 0
                                text: (knowCard.deniedOpen ? "▾  " : "▸  ") + "Nekade förslag   (" + knowCard.denied.length + ")"
                                color: knowDen.containsMouse ? accent.text : "#8B98AD"
                                font.family: "IBM Plex Sans"
                                font.weight: Font.DemiBold
                                font.pixelSize: G.Type.small
                                MouseArea {
                                    id: knowDen
                                    anchors.fill: parent
                                    anchors.margins: -4
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: knowCard.deniedOpen = !knowCard.deniedOpen
                                }
                            }
                            Column {
                                visible: knowCard.deniedOpen && knowCard.denied.length > 0
                                width: parent.width
                                spacing: 6
                                leftPadding: 16
                                Repeater {
                                    model: knowCard.deniedOpen ? knowCard.denied : []
                                    Row {
                                        id: denRow
                                        required property var modelData
                                        width: knowCol.width - 16
                                        spacing: 10
                                        Text {
                                            width: parent.width - 30
                                            elide: Text.ElideRight
                                            text: denRow.modelData.title + "  ·  " + denRow.modelData.date + "  ·  " + denRow.modelData.url
                                            color: "#5C6880"
                                            font.family: "IBM Plex Sans"
                                            font.pixelSize: G.Type.small
                                        }
                                        Text {
                                            text: "×"
                                            color: denX.containsMouse ? accent.errorBright : "#8B98AD"
                                            font.pixelSize: G.Type.body
                                            MouseArea {
                                                id: denX
                                                anchors.fill: parent
                                                anchors.margins: -6
                                                hoverEnabled: true
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: backend.undenyKnowledge(denRow.modelData.title, denRow.modelData.url)
                                            }
                                        }
                                    }
                                }
                                FlatButton {
                                    small: true
                                    text: "Rensa listan"
                                    onClicked: backend.clearKnowledgeDenied()
                                }
                            }
                        }
                    }
                }

                // ── Egna verktyg (1 Nov, the user): Kakan's own tools without a /command, what they do ──
                Rectangle {
                    G.Light {}
                    id: ownToolsCard
                    visible: win.settingsGroup === "verktyg"
                    property bool open: false
                    readonly property var items: JSON.parse(backend.ownTools)
                    width: settingsCol.width
                    height: ownToolsCol.height + 36
                    color: win.fill("#0E1420")
                    border.width: win.v2 ? 0 : 1   // v2: no frame (the user 5 Dec) – V2Edge shows the accent
                    antialiasing: true   // a 1-unit border at 90–94 % is < 1 px: without this a side vanishes (22 Nov)
                    border.color: win.line("#1E2A40")
                    V2Edge {}

                    Column {
                        id: ownToolsCol
                        x: 20
                        y: 18
                        width: parent.width - 40
                        spacing: 10
                        Text {
                            width: parent.width
                            text: (ownToolsCard.open ? "▾  " : "▸  ") + "Egna verktyg   (" + ownToolsCard.items.length + ")"
                            color: "#E6ECF5"
                            font.family: "IBM Plex Sans"
                            font.weight: Font.DemiBold
                            font.pixelSize: G.Type.body
                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: ownToolsCard.open = !ownToolsCard.open
                            }
                        }
                        Column {
                            visible: ownToolsCard.open
                            width: parent.width
                            spacing: 12
                            Text {
                                width: parent.width
                                wrapMode: Text.WordWrap
                                text: (backend.aiName || "Goblin AI") + " använder dem själv när frågan behöver det. Verktygen som har ett eget /kommando (t.ex. /wiki, /wcl, /sök) står under KOMMANDON."
                                color: "#8B98AD"
                                font.family: "IBM Plex Sans"
                                font.pixelSize: G.Type.small
                            }
                            Repeater {
                                model: ownToolsCard.items
                                Column {
                                    id: ownToolRow
                                    required property var modelData
                                    width: ownToolsCol.width
                                    spacing: 2
                                    Text {
                                        text: ownToolRow.modelData.name
                                        color: accent.text
                                        font.family: "IBM Plex Sans"
                                        font.weight: Font.DemiBold
                                        font.pixelSize: G.Type.body
                                    }
                                    Text {
                                        width: parent.width
                                        wrapMode: Text.WordWrap
                                        text: ownToolRow.modelData.text
                                        color: "#8B98AD"
                                        font.family: "IBM Plex Sans"
                                        font.pixelSize: G.Type.small
                                    }
                                }
                            }
                        }
                    }
                }

                // ── MCP-servrar (punkt 8, 28 Oct): ready-made tools from outside, in podman containers ──
                Rectangle {
                    G.Light {}
                    id: mcpCard
                    visible: win.settingsGroup === "verktyg"
                    property bool open: false
                    property var items: JSON.parse(backend.mcpServers)
                    readonly property bool hasGithub: items.some(function (x) { return x.server === "github"; })
                    readonly property bool hasBrowser: items.some(function (x) { return x.server === "webblasare"; })
                    width: settingsCol.width
                    height: mcpCol.height + 36
                    color: win.fill("#0E1420")
                    border.width: win.v2 ? 0 : 1   // v2: no frame (the user 5 Dec) – V2Edge shows the accent
                    antialiasing: true   // a 1-unit border at 90–94 % is < 1 px: without this a side vanishes (22 Nov)
                    border.color: win.line("#1E2A40")
                    V2Edge {}

                    Column {
                        id: mcpCol
                        x: 20
                        y: 18
                        width: parent.width - 40
                        spacing: 10
                        Text {
                            width: parent.width
                            text: (mcpCard.open ? "▾  " : "▸  ") + "MCP-servrar" + (mcpCard.items.length ? "   (" + mcpCard.items.length + ")" : "")
                            color: "#E6ECF5"
                            font.family: "IBM Plex Sans"
                            font.weight: Font.DemiBold
                            font.pixelSize: G.Type.body
                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: mcpCard.open = !mcpCard.open
                            }
                        }
                        Column {
                            visible: mcpCard.open
                            width: parent.width
                            spacing: 10
                            Text {
                                width: parent.width
                                wrapMode: Text.WordWrap
                                text: "Färdiga verktyg utifrån som " + (backend.aiName || "Goblin AI") + " kan använda. Servrarna körs i podman-containrar, startar när de behövs och stängs efter 5 minuter eller när ett spel startar. "
                                      + "Verktyg som bara läser körs direkt, de som ändrar något ger ett Tillåt-kort. Slå bara på de verktyg du behöver – varje verktyg tar plats i den lokala AI:ns minne."
                                color: "#8B98AD"
                                font.family: "IBM Plex Sans"
                                font.pixelSize: G.Type.small
                            }
                            Text {
                                visible: backend.mcpBusy
                                text: "Startar servern och hämtar verktygen …"
                                color: accent.text
                                font.family: "IBM Plex Sans"
                                font.pixelSize: G.Type.small
                            }
                            Repeater {
                                model: mcpCard.items
                                Column {
                                    id: mcpRow
                                    required property var modelData
                                    readonly property var s: modelData
                                    width: mcpCol.width
                                    spacing: 6
                                    Row {
                                        spacing: 10
                                        Item {
                                            width: mcpOnRow.width
                                            height: 30
                                            Row {
                                                id: mcpOnRow
                                                spacing: 10
                                                anchors.verticalCenter: parent.verticalCenter
                                                Rectangle {
                                                    width: 18
                                                    height: 18
                                                    anchors.verticalCenter: parent.verticalCenter
                                                    color: !mcpRow.s.off ? accent.color : "transparent"
                                                    border.width: 1
                                                    antialiasing: true   // a 1-unit border at 90–94 % is < 1 px: without this a side vanishes (22 Nov)
                                                    border.color: !mcpRow.s.off ? accent.color : "#5C6880"
                                                    Text {
                                                        anchors.centerIn: parent
                                                        visible: !mcpRow.s.off
                                                        text: "✓"
                                                        color: accent.on
                                                        font.pixelSize: G.Type.small
                                                    }
                                                }
                                                Text {
                                                    text: mcpRow.s.title
                                                    color: "#E6ECF5"
                                                    font.family: "IBM Plex Sans"
                                                    font.weight: Font.DemiBold
                                                    font.pixelSize: G.Type.body
                                                    anchors.verticalCenter: parent.verticalCenter
                                                }
                                            }
                                            MouseArea {
                                                anchors.fill: parent
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: backend.setMcpOff(mcpRow.s.server, !mcpRow.s.off)
                                            }
                                        }
                                        FlatButton {
                                            small: true
                                            text: "Uppdatera"
                                            enabledState: !backend.mcpBusy
                                            onClicked: backend.refreshMcp(mcpRow.s.server)
                                        }
                                        FlatButton {
                                            small: true
                                            text: "Ta bort"
                                            onClicked: backend.removeMcp(mcpRow.s.server)
                                        }
                                    }
                                    Text {
                                        width: parent.width
                                        elide: Text.ElideRight
                                        text: mcpRow.s.where + (mcpRow.s.when ? "  ·  verktygen hämtade " + mcpRow.s.when : mcpRow.s.error ? "  ·  gick inte: " + mcpRow.s.error : "  ·  verktygen hämtas vid nästa fråga")
                                        color: "#5C6880"
                                        font.family: "IBM Plex Mono"
                                        font.pixelSize: G.Type.meta
                                    }
                                    Repeater {
                                        model: mcpRow.s.tools
                                        Item {
                                            id: mcpTool
                                            required property var modelData
                                            width: mcpRow.width
                                            height: mcpToolRow.height
                                            Row {
                                                id: mcpToolRow
                                                x: 28
                                                spacing: 10
                                                width: parent.width - 28
                                                Rectangle {
                                                    width: 16
                                                    height: 16
                                                    y: 2
                                                    color: mcpTool.modelData.on ? accent.color : "transparent"
                                                    border.width: 1
                                                    antialiasing: true   // a 1-unit border at 90–94 % is < 1 px: without this a side vanishes (22 Nov)
                                                    border.color: mcpTool.modelData.on ? accent.color : "#5C6880"
                                                    Text {
                                                        anchors.centerIn: parent
                                                        visible: mcpTool.modelData.on
                                                        text: "✓"
                                                        color: accent.on
                                                        font.pixelSize: G.Type.meta
                                                    }
                                                }
                                                Text {
                                                    width: parent.width - 26
                                                    elide: Text.ElideRight
                                                    text: mcpTool.modelData.name + (mcpTool.modelData.readonly ? "" : "  (Tillåt)") + "  –  " + mcpTool.modelData.description
                                                    color: mcpTool.modelData.on ? "#E6ECF5" : "#8B98AD"
                                                    font.family: "IBM Plex Sans"
                                                    font.pixelSize: G.Type.small
                                                }
                                            }
                                            MouseArea {
                                                anchors.fill: parent
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: backend.setMcpTool(mcpRow.s.server, mcpTool.modelData.name, !mcpTool.modelData.on)
                                            }
                                        }
                                    }
                                }
                            }
                            Text {
                                visible: !mcpCard.hasGithub
                                width: parent.width
                                wrapMode: Text.WordWrap
                                text: "GitHub (GitHubs officiella server, bara läsning): byggen, commits, filer och issues i dina repon. Skapa en token med bara läsrätt (Fine-grained: Contents, Issues, Actions, Metadata – Read-only) och klistra in den."
                                color: "#8B98AD"
                                font.family: "IBM Plex Sans"
                                font.pixelSize: G.Type.small
                            }
                            Row {
                                visible: !mcpCard.hasGithub
                                spacing: 10
                                FlatButton {
                                    small: true
                                    text: "Skapa token"
                                    onClicked: Qt.openUrlExternally("https://github.com/settings/personal-access-tokens/new")
                                }
                                Rectangle {
                                    width: 300
                                    height: 30
                                    color: win.fill("#07090D")
                                    border.width: 1
                                    antialiasing: true   // a 1-unit border at 90–94 % is < 1 px: without this a side vanishes (22 Nov)
                                    border.color: githubInput.activeFocus ? accent.color : "#1E2A40"
                                    TextInput {
                                        id: githubInput
                                        anchors { fill: parent; leftMargin: 10; rightMargin: 10 }
                                        verticalAlignment: TextInput.AlignVCenter
                                        echoMode: TextInput.Password
                                        clip: true
                                        color: "#E6ECF5"
                                        font.family: "IBM Plex Mono"
                                        font.pixelSize: G.Type.small
                                        onAccepted: { backend.addGithub(text); text = ""; }
                                        Text {
                                            visible: githubInput.text === ""
                                            anchors.verticalCenter: parent.verticalCenter
                                            text: "Klistra in GitHub-token här"
                                            color: "#5C6880"
                                            font.family: "IBM Plex Sans"
                                            font.pixelSize: G.Type.small
                                        }
                                    }
                                }
                                FlatButton {
                                    small: true
                                    primary: true
                                    text: "Lägg till GitHub"
                                    enabledState: githubInput.text !== "" && !backend.mcpBusy
                                    onClicked: { backend.addGithub(githubInput.text); githubInput.text = ""; }
                                }
                            }
                            Text {
                                visible: !mcpCard.hasBrowser
                                width: parent.width
                                wrapMode: Text.WordWrap
                                text: "Webbläsaren (Microsofts Playwright-server): en egen webbläsare i en container, utan dina inloggningar – " + win.ai + " kan öppna sidor, klicka och fylla i. Öppna och läsa går direkt, klicka och skriva kräver Tillåt. Hämtar ca 1 GB första gången."
                                color: "#8B98AD"
                                font.family: "IBM Plex Sans"
                                font.pixelSize: G.Type.small
                            }
                            FlatButton {
                                visible: !mcpCard.hasBrowser
                                small: true
                                primary: true
                                text: backend.mcpBusy ? "Hämtar …" : "Lägg till webbläsaren"
                                enabledState: !backend.mcpBusy
                                onClicked: backend.addPlaywright()
                            }
                            Text {
                                width: parent.width
                                wrapMode: Text.WordWrap
                                text: "Annan server: klistra in raden ur serverns README (\"namn\": {\"command\": \"docker\", …} – docker blir podman) och tryck Lägg till, eller skriv in den i mcp.json. Den går att använda direkt. Ta bara servrar från kända avsändare."
                                color: "#8B98AD"
                                font.family: "IBM Plex Sans"
                                font.pixelSize: G.Type.small
                            }
                            Rectangle {
                                width: parent.width
                                height: Math.max(60, mcpPaste.contentHeight + 16)
                                color: win.fill("#07090D")
                                border.width: 1
                                antialiasing: true   // a 1-unit border at 90–94 % is < 1 px: without this a side vanishes (22 Nov)
                                border.color: mcpPaste.activeFocus ? accent.color : "#1E2A40"
                                TextEdit {
                                    id: mcpPaste
                                    anchors { fill: parent; margins: 8 }
                                    wrapMode: TextEdit.WrapAnywhere
                                    color: "#E6ECF5"
                                    selectByMouse: true
                                    font.family: "IBM Plex Mono"
                                    font.pixelSize: G.Type.meta
                                    Text {
                                        visible: mcpPaste.text === ""
                                        text: "\"namn\": { \"command\": \"podman\", \"args\": [\"run\", \"-i\", \"--rm\", \"…\"] }"
                                        color: "#5C6880"
                                        font: mcpPaste.font
                                    }
                                }
                            }
                            Row {
                                spacing: 10
                                FlatButton {
                                    small: true
                                    primary: true
                                    text: "Lägg till"
                                    enabledState: mcpPaste.text.trim() !== "" && !backend.mcpBusy
                                    onClicked: { backend.addMcpText(mcpPaste.text); mcpPaste.text = ""; }
                                }
                                FlatButton {
                                    small: true
                                    text: "Öppna mcp.json"
                                    onClicked: backend.openMcpFile()
                                }
                            }
                        }
                    }
                }

                // ── Own buttons (20 Oct): above the input, a new chat with the instruction and its model ──
                Rectangle {
                    G.Light {}
                    id: dailyCard
                    visible: win.settingsGroup === "verktyg"
                    property bool open: false
                    width: settingsCol.width
                    height: dailyCol.height + 36
                    color: win.fill("#0E1420")
                    border.width: win.v2 ? 0 : 1   // v2: no frame (the user 5 Dec) – V2Edge shows the accent
                    antialiasing: true   // a 1-unit border at 90–94 % is < 1 px: without this a side vanishes (22 Nov)
                    border.color: win.line("#1E2A40")
                    V2Edge {}
                    property var items: JSON.parse(backend.daily)
                    readonly property var picks: JSON.parse(backend.modelChoices).filter(i => i.name !== "")

                    // The model list under an update (or under the field for a new one)
                    component DailyModels: Column {
                        property int target: -1
                        visible: win.dailyPick === target
                        width: parent.width
                        Text {
                            visible: backend.modelsLoading
                            text: "Hämtar modellerna…"
                            color: "#8B98AD"
                            font.family: "IBM Plex Sans"
                            font.pixelSize: G.Type.small
                        }
                        Flow {
                            width: parent.width
                            spacing: 6
                            Repeater {
                                model: dailyCard.picks
                                FlatButton {
                                    required property var modelData
                                    small: true
                                    primary: (target === -2 ? win.dailyNewModel : (dailyCard.items[target] || {}).model || "") === modelData.id
                                    text: modelData.name
                                    onClicked: {
                                        if (target === -2)
                                            win.dailyNewModel = modelData.id;
                                        else
                                            backend.setDailyModel(target, modelData.id);
                                        win.dailyPick = -1;
                                    }
                                }
                            }
                        }
                    }

                    Column {
                        id: dailyCol
                        x: 20
                        y: 18
                        width: parent.width - 40
                        spacing: 10
                        // Folded by default (25 Oct, the user: AI-tjänster got long) – the title opens it
                        Text {
                            width: parent.width
                            text: (dailyCard.open ? "▾  " : "▸  ") + "Egna knappar" + (dailyCard.items.length ? "   (" + dailyCard.items.length + ")" : "")
                            color: "#E6ECF5"
                            font.family: "IBM Plex Sans"
                            font.weight: Font.DemiBold
                            font.pixelSize: G.Type.body
                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: dailyCard.open = !dailyCard.open
                            }
                        }
                        Column {
                            visible: dailyCard.open
                            width: parent.width
                            spacing: 10
                            Text {
                                width: parent.width
                                wrapMode: Text.WordWrap
                                text: "Knapparna ligger ovanför rutan där du skriver. Ett tryck = en ny chatt där modellen du valt får instruktionen – "
                                      + "t.ex. Ducks: \"Senaste om Anaheim Ducks: ställning, senaste och nästa match\". Skriv länkar i instruktionen så läses de sidorna när du trycker. Alla modeller som kan använda verktyg kan söka på nätet (med Tavily-nyckel), även den lokala."
                                color: "#8B98AD"
                                font.family: "IBM Plex Sans"
                                font.pixelSize: G.Type.small
                            }
                            Repeater {
                                model: dailyCard.items
                                Column {
                                    id: dailyRow
                                    required property var modelData
                                    required property int index
                                    width: dailyCol.width
                                    spacing: 6
                                    Row {
                                        width: parent.width
                                        spacing: 10
                                        Text {
                                            width: parent.width - modelChip.width - 40
                                            anchors.verticalCenter: parent.verticalCenter
                                            wrapMode: Text.WordWrap
                                            text: "<b>" + dailyRow.modelData.name + "</b>  " + dailyRow.modelData.text
                                            textFormat: Text.StyledText
                                            color: "#E6ECF5"
                                            font.family: "IBM Plex Sans"
                                            font.pixelSize: G.Type.body
                                        }
                                        FlatButton {
                                            id: modelChip
                                            small: true
                                            text: win.modelName(dailyRow.modelData.model || "") + "  ▾"
                                            onClicked: {
                                                win.dailyPick = win.dailyPick === dailyRow.index ? -1 : dailyRow.index;
                                                backend.refreshModels();
                                            }
                                        }
                                        Text {
                                            anchors.verticalCenter: parent.verticalCenter
                                            text: "×"
                                            color: dailyX.containsMouse ? accent.errorBright : "#8B98AD"
                                            font.pixelSize: 18
                                            MouseArea {
                                                id: dailyX
                                                anchors.fill: parent
                                                anchors.margins: -6
                                                hoverEnabled: true
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: { win.dailyPick = -1; backend.removeDaily(dailyRow.index); }
                                            }
                                        }
                                    }
                                    DailyModels { target: dailyRow.index }
                                }
                            }
                            Row {
                                spacing: 10
                                Rectangle {
                                    width: 150
                                    height: 30
                                    color: win.fill("#07090D")
                                    border.width: 1
                                    antialiasing: true   // a 1-unit border at 90–94 % is < 1 px: without this a side vanishes (22 Nov)
                                    border.color: dailyName.activeFocus ? accent.color : "#1E2A40"
                                    TextInput {
                                        id: dailyName
                                        anchors { fill: parent; leftMargin: 10; rightMargin: 10 }
                                        verticalAlignment: TextInput.AlignVCenter
                                        clip: true
                                        maximumLength: 20
                                        color: "#E6ECF5"
                                        font.family: "IBM Plex Sans"
                                        font.pixelSize: G.Type.small
                                        KeyNavigation.tab: dailyInput
                                        Text {
                                            visible: dailyName.text === ""
                                            anchors.verticalCenter: parent.verticalCenter
                                            text: "Namn, t.ex. Ducks"
                                            color: "#5C6880"
                                            font.family: "IBM Plex Sans"
                                            font.pixelSize: G.Type.small
                                        }
                                    }
                                }
                                Rectangle {
                                    width: Math.min(420, dailyCol.width - 420)
                                    height: 30
                                    color: win.fill("#07090D")
                                    border.width: 1
                                    antialiasing: true   // a 1-unit border at 90–94 % is < 1 px: without this a side vanishes (22 Nov)
                                    border.color: dailyInput.activeFocus ? accent.color : "#1E2A40"
                                    TextInput {
                                        id: dailyInput
                                        anchors { fill: parent; leftMargin: 10; rightMargin: 10 }
                                        verticalAlignment: TextInput.AlignVCenter
                                        clip: true
                                        maximumLength: 300
                                        color: "#E6ECF5"
                                        font.family: "IBM Plex Sans"
                                        font.pixelSize: G.Type.small
                                        onAccepted: dailyAdd.clicked()
                                        Text {
                                            visible: dailyInput.text === ""
                                            anchors.verticalCenter: parent.verticalCenter
                                            text: "Instruktion, t.ex. Senaste om Anaheim Ducks"
                                            color: "#5C6880"
                                            font.family: "IBM Plex Sans"
                                            font.pixelSize: G.Type.small
                                        }
                                    }
                                }
                                FlatButton {
                                    small: true
                                    text: win.modelName(win.dailyNewModel) + "  ▾"
                                    onClicked: {
                                        win.dailyPick = win.dailyPick === -2 ? -1 : -2;
                                        backend.refreshModels();
                                    }
                                }
                                FlatButton {
                                    id: dailyAdd
                                    small: true
                                    primary: true
                                    text: "Lägg till"
                                    enabledState: dailyInput.text.trim() !== ""
                                    onClicked: {
                                        if (!enabledState)
                                            return;
                                        backend.addDaily(dailyName.text, dailyInput.text, win.dailyNewModel);
                                        dailyName.text = "";
                                        dailyInput.text = "";
                                        win.dailyNewModel = "";
                                        win.dailyPick = -1;
                                    }
                                }
                            }
                            DailyModels { target: -2 }
                        }
                    }
                }

                // ── Körda kommandon (25 Oct): everything run from the chat, with Ångra; reading commands at once on/off ──
                Rectangle {
                    G.Light {}
                    id: cmdLogCard
                    visible: win.settingsGroup === "verktyg"
                    property bool open: false
                    width: settingsCol.width
                    height: cmdLogCol.height + 36
                    color: win.fill("#0E1420")
                    border.width: win.v2 ? 0 : 1   // v2: no frame (the user 5 Dec) – V2Edge shows the accent
                    antialiasing: true   // a 1-unit border at 90–94 % is < 1 px: without this a side vanishes (22 Nov)
                    border.color: win.line("#1E2A40")
                    V2Edge {}
                    property var items: JSON.parse(backend.commandLog)
                    property var undoing: JSON.parse(backend.undoing)
                    property string asking: ""  // the entry whose Ångra waits for "Ångra nu"
                    property int shown: 10

                    Column {
                        id: cmdLogCol
                        x: 20
                        y: 18
                        width: parent.width - 40
                        spacing: 10
                        // Folded by default (25 Oct, the user: AI-tjänster got long) – the title opens it
                        Text {
                            width: parent.width
                            text: (cmdLogCard.open ? "▾  " : "▸  ") + "Körda kommandon" + (cmdLogCard.items.length ? "   (" + cmdLogCard.items.length + ")" : "")
                            color: "#E6ECF5"
                            font.family: "IBM Plex Sans"
                            font.weight: Font.DemiBold
                            font.pixelSize: G.Type.body
                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: cmdLogCard.open = !cmdLogCard.open
                            }
                        }
                        Column {
                            visible: cmdLogCard.open
                            width: parent.width
                            spacing: 10
                            Text {
                                width: parent.width
                                wrapMode: Text.WordWrap
                                text: "Kommandon som bara läser körs direkt. De som ändrar något körs först när du trycker Tillåt – före körningen sparas en kopia av filer som skrivs över "
                                      + "och gamla värden, så att de går att ångra här. Sådant som inte går att ångra (radera för gott, formatera diskar, byta system …) körs aldrig."
                                color: "#8B98AD"
                                font.family: "IBM Plex Sans"
                                font.pixelSize: G.Type.small
                            }
                            Item {
                                width: autorunRow.width
                                height: autorunRow.height
                                Row {
                                    id: autorunRow
                                    spacing: 10
                                    Rectangle {
                                        width: 18
                                        height: 18
                                        anchors.verticalCenter: parent.verticalCenter
                                        color: backend.autorun ? accent.color : "transparent"
                                        border.width: 1
                                        antialiasing: true   // a 1-unit border at 90–94 % is < 1 px: without this a side vanishes (22 Nov)
                                        border.color: backend.autorun ? accent.color : "#5C6880"
                                        Text {
                                            anchors.centerIn: parent
                                            visible: backend.autorun
                                            text: "✓"
                                            color: accent.on
                                            font.pixelSize: G.Type.small
                                        }
                                    }
                                    Text {
                                        text: "Kör kommandon som bara läser direkt (av = du trycker Kör på varje)"
                                        color: "#E6ECF5"
                                        font.family: "IBM Plex Sans"
                                        font.pixelSize: G.Type.body
                                        anchors.verticalCenter: parent.verticalCenter
                                    }
                                }
                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: backend.setAutorun(!backend.autorun)
                                }
                            }
                            Text {
                                visible: cmdLogCard.items.length === 0
                                text: "Inget kört än."
                                color: "#5C6880"
                                font.family: "IBM Plex Sans"
                                font.pixelSize: G.Type.small
                            }
                            Repeater {
                                model: cmdLogCard.items.slice(0, cmdLogCard.shown)
                                Column {
                                    id: logRow
                                    required property var modelData
                                    readonly property var e: modelData
                                    width: cmdLogCol.width
                                    spacing: 4
                                    Text {
                                        width: parent.width
                                        elide: Text.ElideRight
                                        text: logRow.e.t + "  ·  " + (logRow.e.by === "auto" ? "körde direkt (läser)" : logRow.e.by === "kakan" ? (backend.aiName || "Goblin AI") + " gjorde direkt" : logRow.e.by === "ångra" ? "ångring" : "du tillät")
                                              + "  ·  " + (logRow.e.exit === null || logRow.e.exit === undefined ? "i terminalen" : logRow.e.exit === 0 ? "klart" : "fel " + logRow.e.exit)
                                              + (logRow.e.undone ? "  ·  ångrat " + logRow.e.undone : "")
                                        color: logRow.e.exit && logRow.e.exit !== 0 ? "#E8A0A4" : "#5C6880"
                                        font.family: "IBM Plex Sans"
                                        font.pixelSize: G.Type.meta
                                    }
                                    Text {
                                        width: parent.width
                                        wrapMode: Text.WrapAnywhere
                                        maximumLineCount: 3
                                        elide: Text.ElideRight
                                        text: logRow.e.code
                                        color: "#E6ECF5"
                                        font.family: "IBM Plex Mono"
                                        font.pixelSize: G.Type.small
                                    }
                                    Text {
                                        visible: !!logRow.e.hint && !logRow.e.undone
                                        width: parent.width
                                        wrapMode: Text.WordWrap
                                        text: "Ångra: " + (logRow.e.hint || "")
                                        color: "#8B98AD"
                                        font.family: "IBM Plex Sans"
                                        font.pixelSize: G.Type.meta
                                    }
                                    // Ångra: shows what will run first, then "Ångra nu" runs it (that click is the Tillåt)
                                    Text {
                                        visible: cmdLogCard.asking === logRow.e.id
                                        width: parent.width
                                        wrapMode: Text.WrapAnywhere
                                        text: logRow.e.undo || ""
                                        color: "#8B98AD"
                                        font.family: "IBM Plex Mono"
                                        font.pixelSize: G.Type.meta
                                    }
                                    Row {
                                        visible: !!logRow.e.undo && !logRow.e.undone
                                        spacing: 10
                                        FlatButton {
                                            small: true
                                            primary: cmdLogCard.asking === logRow.e.id
                                            text: cmdLogCard.undoing.indexOf(logRow.e.id) >= 0 ? "Ångrar…"
                                                : cmdLogCard.asking === logRow.e.id ? "Ångra nu" : "Ångra"
                                            enabledState: cmdLogCard.undoing.indexOf(logRow.e.id) < 0
                                            onClicked: {
                                                if (cmdLogCard.asking === logRow.e.id) {
                                                    backend.undoCommand(logRow.e.id)
                                                    cmdLogCard.asking = ""
                                                } else {
                                                    cmdLogCard.asking = logRow.e.id
                                                }
                                            }
                                        }
                                        FlatButton {
                                            visible: cmdLogCard.asking === logRow.e.id
                                            small: true
                                            text: "Avbryt"
                                            onClicked: cmdLogCard.asking = ""
                                        }
                                    }
                                    Text {
                                        visible: !!logRow.e.undone && !!logRow.e.undo_out
                                        width: parent.width
                                        wrapMode: Text.WordWrap
                                        maximumLineCount: 3
                                        elide: Text.ElideRight
                                        text: logRow.e.undo_out || ""
                                        color: "#5C6880"
                                        font.family: "IBM Plex Mono"
                                        font.pixelSize: G.Type.meta
                                    }
                                }
                            }
                            FlatButton {
                                visible: cmdLogCard.items.length > cmdLogCard.shown
                                small: true
                                text: "Visa fler"
                                onClicked: cmdLogCard.shown += 20
                            }
                        }
                    }
                }

                // ── Local AI (15 Oct): Ollama on this computer ──
                Rectangle {
                    G.Light {}
                    id: setLocal
                    visible: win.settingsGroup === "tjanster"
                    width: settingsCol.width
                    height: localCol.height + 36
                    color: win.fill("#0E1420")
                    border.width: win.v2 ? 0 : 1   // v2: no frame (the user 5 Dec) – V2Edge shows the accent
                    antialiasing: true   // a 1-unit border at 90–94 % is < 1 px: without this a side vanishes (22 Nov)
                    border.color: win.localStatus.installed ? accent.color : "#1E2A40"
                    V2Edge {}

                    Column {
                        id: localCol
                        x: 20
                        y: 18
                        width: parent.width - 40
                        spacing: 12

                        Row {
                            spacing: 12
                            Text {
                                text: "Lokal AI (Ollama)"
                                color: "#E6ECF5"
                                font.family: "IBM Plex Sans"
                                font.weight: Font.DemiBold
                                font.pixelSize: G.Type.body
                            }
                            Text {
                                text: !win.local.status ? "Kollar…"
                                    : !win.localStatus.installed ? "Inte installerad"
                                    : win.localStatus.waiting ? "Väntar på disken"
                                    : win.localStatus.paused ? "Avstängd medan ett spel kör – frågor går till molnet"
                                    : (win.localStatus.running ? "Igång" : "Startar…") + " · Ollama " + win.localStatus.version
                                color: win.localStatus.installed ? accent.text : "#8B98AD"
                                font.family: "IBM Plex Sans"
                                font.pixelSize: G.Type.small
                            }
                        }
                        Text {
                            width: parent.width
                            wrapMode: Text.WordWrap
                            text: "AI som körs på din egen dator – gratis, utan nyckel och utan att något skickas iväg. "
                                  + "Snabbast med ett grafikkort med mycket minne. Modellen släpps ur grafikminnet när ett spel startar."
                            color: "#8B98AD"
                            font.family: "IBM Plex Sans"
                            font.pixelSize: G.Type.small
                        }
                        Text {
                            width: parent.width
                            wrapMode: Text.WordWrap
                            visible: !!win.local.recommend
                            text: {
                                const r = win.local.recommend || {};
                                const g = r.graphics || {};
                                return (g.vram ? "Din dator: " + (g.name || "grafikkort") + " med " + win.gb(g.vram) + " grafikminne"
                                               : "Din dator: " + win.gb(r.ram || 0) + " vanligt minne")
                                       + (r.note ? ". " + r.note : ".");
                            }
                            color: "#E6ECF5"
                            font.family: "IBM Plex Sans"
                            font.pixelSize: G.Type.small
                        }

                        // Where it goes: when installing or moving
                        Column {
                            visible: !win.localStatus.installed || win.localMoving
                            width: parent.width
                            spacing: 8
                            Label { text: win.localMoving ? "FLYTTA TILL" : "VAR SKA DEN LIGGA?" }
                            Text {
                                width: parent.width
                                wrapMode: Text.WordWrap
                                text: "Programmet tar ungefär 2 GB och varje modell 3–25 GB. Välj en disk med gott om plats – "
                                      + "en annan disk än systemets går bra (den måste vara inkopplad när du använder lokal AI)."
                                color: "#8B98AD"
                                font.family: "IBM Plex Sans"
                                font.pixelSize: G.Type.small
                            }
                            Repeater {
                                model: win.local.places || []
                                Rectangle {
                                    G.Light { hovered: placeArea.containsMouse }
                                    id: placeRow
                                    required property var modelData
                                    readonly property bool chosen: (win.localPlace || (win.local.places || [{}])[0].path) === modelData.path
                                    width: localCol.width
                                    height: 40
                                    color: chosen ? "#12203A" : placeArea.containsMouse ? "#111A2A" : "transparent"
                                    border.width: chosen ? 2 : 1
                                    antialiasing: true   // a 1-unit border at 90–94 % is < 1 px: without this a side vanishes (22 Nov)
                                    border.color: chosen ? accent.color : "#2A3852"
                                    opacity: modelData.writable ? 1 : 0.4
                                    Text {
                                        anchors { left: parent.left; leftMargin: 14; verticalCenter: parent.verticalCenter }
                                        text: placeRow.modelData.label + "  ·  " + win.gb(placeRow.modelData.free) + " ledigt"
                                              + (placeRow.modelData.slow ? "  ·  " + placeRow.modelData.fs + " – fungerar men långsammare" : "")
                                              + (placeRow.modelData.writable ? "" : "  ·  går inte att skriva till")
                                        color: "#E6ECF5"
                                        font.family: "IBM Plex Sans"
                                        font.pixelSize: G.Type.small
                                    }
                                    MouseArea {
                                        id: placeArea
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: if (placeRow.modelData.writable) win.localPlace = placeRow.modelData.path
                                    }
                                }
                            }
                            Row {
                                spacing: 10
                                FlatButton {
                                    primary: true
                                    enabledState: !backend.localBusy && !!win.local.places
                                    text: win.localMoving ? "Flytta hit" : "Installera lokal AI"
                                    onClicked: {
                                        const place = win.localPlace || (win.local.places || [{}])[0].path;
                                        win.localError = false;
                                        if (win.localMoving) { backend.moveLocal(place); win.localMoving = false; }
                                        else backend.installLocal(place);
                                    }
                                }
                                FlatButton {
                                    visible: win.localMoving
                                    text: "Avbryt"
                                    onClicked: win.localMoving = false
                                }
                            }
                        }

                        // Installed: the order, the models, the rest
                        Column {
                            visible: !!win.localStatus.installed && !win.localMoving
                            width: parent.width
                            spacing: 10
                            Label { text: "NÄR SKA DEN ANVÄNDAS?" }
                            Flow {
                                width: parent.width
                                spacing: 8
                                Repeater {
                                    model: [{ "id": "local-first", "name": "Lokalt först", "sub": "Molnet svarar bara om den lokala inte kan" },
                                            { "id": "cloud-first", "name": "Molnet först", "sub": "Den lokala svarar när molntjänsterna inte kan" },
                                            { "id": "local-only", "name": "Bara lokalt", "sub": "Inget lämnar datorn" },
                                            { "id": "cloud-only", "name": "Bara molnet", "sub": "Den lokala används inte" }]
                                    FlatButton {
                                        required property var modelData
                                        small: true
                                        primary: win.localStatus.order === modelData.id
                                        text: modelData.name
                                        onClicked: backend.setLocalOrder(modelData.id)
                                    }
                                }
                            }
                            Text {
                                width: parent.width
                                wrapMode: Text.WordWrap
                                text: ({ "local-first": "Lokalt först: din dator svarar, molntjänsterna bara om den inte kan.",
                                         "cloud-first": "Molnet först: molntjänsterna svarar, din dator när de inte kan.",
                                         "local-only": "Bara lokalt: inget lämnar datorn.",
                                         "cloud-only": "Bara molnet: den lokala AI:n används inte." })[win.localStatus.order] || ""
                                color: "#8B98AD"
                                font.family: "IBM Plex Sans"
                                font.pixelSize: G.Type.small
                            }

                            // 16 Dec (the user: "alltid gemma4:12b, jag väljer själv en annan för stunden"): every switch took the
                            // everyday model out of the graphics card – 10–30 s each way
                            Label { text: "BYTA MODELL AV SIG SJÄLV?" }
                            Flow {
                                width: parent.width
                                spacing: 8
                                Repeater {
                                    model: [{ "on": false, "name": "Alltid vardagsmodellen" }, { "on": true, "name": "Byt efter frågan" }]
                                    FlatButton {
                                        required property var modelData
                                        small: true
                                        primary: !!win.localStatus.auto === modelData.on
                                        text: modelData.name
                                        onClicked: backend.setLocalAuto(modelData.on)
                                    }
                                }
                            }
                            Text {
                                width: parent.width
                                wrapMode: Text.WordWrap
                                text: win.localStatus.auto
                                      ? "Byt efter frågan: kod går till kodmodellen och bilder till bildmodellen – varje byte laddar om grafikkortet (10–30 s)."
                                      : "Alltid vardagsmodellen (även för bilder, om den ser bilder). Vill du ha en annan: välj den under MODELLER – den gäller tills du byter tillbaka."
                                color: "#8B98AD"
                                font.family: "IBM Plex Sans"
                                font.pixelSize: G.Type.small
                            }

                            Label { text: "VAD VILL DU ANVÄNDA DEN TILL?" }
                            Text {
                                width: parent.width
                                wrapMode: Text.WordWrap
                                text: "Modellen märkt REKOMMENDERAS ryms i ditt grafikminne. Större svarar bättre men långsammare "
                                      + "(det som inte ryms läggs i vanliga minnet) – inget går sönder, så välj det du vill."
                                color: "#8B98AD"
                                font.family: "IBM Plex Sans"
                                font.pixelSize: G.Type.small
                            }
                            Repeater {
                                model: (win.local.recommend || {}).roles || []
                                Rectangle {
                                    G.Light {}
                                    id: roleRow
                                    required property var modelData
                                    readonly property var have: (win.localStatus.models || []).map(m => m.name.replace(/:latest$/, ""))
                                    readonly property string current: (win.localStatus.roles || {})[modelData.id] || ""
                                    // picked in the window, else the role's model, else the suggestion
                                    readonly property string picked: win.rolePick[modelData.id] || current || modelData.model
                                    readonly property bool pickedHave: have.indexOf(picked) >= 0
                                    width: localCol.width
                                    height: roleCol.height + 24
                                    color: win.v2 ? Qt.rgba(0.9, 0.93, 0.96, 0.04) : win.fill("#0B1018")   // v2: a lifted box, no frame
                                    border.width: win.v2 ? 0 : 1
                                    antialiasing: true   // a 1-unit border at 90–94 % is < 1 px: without this a side vanishes (22 Nov)
                                    border.color: current && have.indexOf(current) >= 0 ? accent.color : "#1E2A40"
                                    V2Edge {}
                                    Column {
                                        id: roleCol
                                        x: 14
                                        y: 12
                                        width: parent.width - 28
                                        spacing: 8
                                        Text {
                                            text: roleRow.modelData.name + (roleRow.current ? "  ·  använder " + roleRow.current : "")
                                            color: "#E6ECF5"
                                            font.family: "IBM Plex Sans"
                                            font.weight: Font.DemiBold
                                            font.pixelSize: G.Type.small
                                        }
                                        Text {
                                            width: parent.width
                                            wrapMode: Text.WordWrap
                                            text: roleRow.modelData.text
                                            color: "#8B98AD"
                                            font.family: "IBM Plex Sans"
                                            font.pixelSize: G.Type.small
                                        }
                                        Flow {
                                            width: parent.width
                                            spacing: 6
                                            Repeater {
                                                model: roleRow.modelData.options || []
                                                Rectangle {
                                                    G.Light { hovered: optionArea.containsMouse }
                                                    id: optionChip
                                                    required property var modelData
                                                    readonly property bool chosen: roleRow.picked === modelData.model
                                                    width: optionText.implicitWidth + 20
                                                    height: 30
                                                    color: chosen ? "#12203A" : optionArea.containsMouse ? "#111A2A" : "transparent"
                                                    border.width: chosen ? 2 : 1
                                                    antialiasing: true   // a 1-unit border at 90–94 % is < 1 px: without this a side vanishes (22 Nov)
                                                    border.color: chosen ? accent.color : "#2A3852"
                                                    Text {
                                                        id: optionText
                                                        anchors.centerIn: parent
                                                        text: optionChip.modelData.model
                                                              + (optionChip.modelData.size ? " · " + win.gb(optionChip.modelData.size) : "")
                                                              + (optionChip.modelData.recommended ? " · REKOMMENDERAS"
                                                                 : optionChip.modelData.slow ? " · långsammare" : "")
                                                              + (roleRow.have.indexOf(optionChip.modelData.model) >= 0 ? " ✓" : "")
                                                        color: optionChip.modelData.recommended ? accent.text : "#E6ECF5"
                                                        font.family: "IBM Plex Sans"
                                                        font.pixelSize: G.Type.small
                                                    }
                                                    MouseArea {
                                                        id: optionArea
                                                        anchors.fill: parent
                                                        hoverEnabled: true
                                                        cursorShape: Qt.PointingHandCursor
                                                        onClicked: {
                                                            const p = Object.assign({}, win.rolePick);
                                                            p[roleRow.modelData.id] = optionChip.modelData.model;
                                                            win.rolePick = p;
                                                        }
                                                    }
                                                }
                                            }
                                        }
                                        Text {
                                            width: parent.width
                                            wrapMode: Text.WordWrap
                                            text: ((roleRow.modelData.options || []).find(o => o.model === roleRow.picked) || {}).note || ""
                                            visible: text !== ""
                                            color: "#5C6880"
                                            font.family: "IBM Plex Sans"
                                            font.pixelSize: G.Type.small
                                        }
                                        FlatButton {
                                            small: true
                                            visible: roleRow.picked !== roleRow.current || !roleRow.pickedHave
                                            primary: true
                                            enabledState: !backend.localBusy
                                            text: (roleRow.pickedHave ? "Använd " : "Hämta ") + roleRow.picked
                                            onClicked: {
                                                win.localError = false;
                                                if (roleRow.pickedHave)
                                                    backend.setLocalRole(roleRow.modelData.id, roleRow.picked);
                                                else
                                                    backend.pullLocal(roleRow.picked, roleRow.modelData.id);
                                            }
                                        }
                                    }
                                }
                            }

                            Label { text: "HÄMTADE MODELLER"; visible: (win.localStatus.models || []).length > 0 }
                            Repeater {
                                model: win.localStatus.models || []
                                Row {
                                    required property var modelData
                                    spacing: 12
                                    Text {
                                        anchors.verticalCenter: parent.verticalCenter
                                        width: 320
                                        text: modelData.name + "  ·  " + win.gb(modelData.size)
                                              + ((win.localStatus.loaded || []).indexOf(modelData.name) >= 0 ? "  ·  i minnet" : "")
                                        color: "#E6ECF5"
                                        font.family: "IBM Plex Mono"
                                        font.pixelSize: G.Type.small
                                    }
                                    FlatButton {
                                        small: true
                                        text: "Ta bort"
                                        enabledState: !backend.localBusy
                                        onClicked: backend.removeLocalModel(modelData.name)
                                    }
                                }
                            }
                            Row {
                                spacing: 10
                                Rectangle {
                                    width: 300
                                    height: 30
                                    color: win.fill("#07090D")
                                    border.width: 1
                                    antialiasing: true   // a 1-unit border at 90–94 % is < 1 px: without this a side vanishes (22 Nov)
                                    border.color: otherModel.activeFocus ? accent.color : "#1E2A40"
                                    TextInput {
                                        id: otherModel
                                        anchors { fill: parent; leftMargin: 10; rightMargin: 10 }
                                        verticalAlignment: TextInput.AlignVCenter
                                        clip: true
                                        color: "#E6ECF5"
                                        font.family: "IBM Plex Mono"
                                        font.pixelSize: G.Type.small
                                        onAccepted: if (text.trim()) { backend.pullLocal(text, ""); text = ""; }
                                        Text {
                                            visible: otherModel.text === ""
                                            anchors.verticalCenter: parent.verticalCenter
                                            text: "Annan modell, t.ex. gpt-oss:20b"
                                            color: "#5C6880"
                                            font.family: "IBM Plex Sans"
                                            font.pixelSize: G.Type.small
                                        }
                                    }
                                }
                                FlatButton {
                                    small: true
                                    text: "Hämta"
                                    enabledState: otherModel.text.trim() !== "" && !backend.localBusy
                                    onClicked: { win.localError = false; backend.pullLocal(otherModel.text, ""); otherModel.text = ""; }
                                }
                            }

                            Flow {
                                width: parent.width
                                spacing: 8
                                FlatButton { small: true; text: "Uppdatera Ollama"; enabledState: !backend.localBusy; onClicked: backend.updateLocal() }
                                FlatButton { small: true; text: "Flytta …"; enabledState: !backend.localBusy; onClicked: { win.localPlace = ""; win.localMoving = true; } }
                                FlatButton { small: true; text: "Ta bort lokal AI …"; enabledState: !backend.localBusy; onClicked: win.localRemoving = !win.localRemoving }
                                FlatButton { small: true; visible: win.localRemoving; text: "Ta bort, behåll modellerna"; onClicked: { win.localRemoving = false; backend.uninstallLocal(false); } }
                                FlatButton { small: true; visible: win.localRemoving; text: "Ta bort allt"; onClicked: { win.localRemoving = false; backend.uninstallLocal(true); } }
                            }
                            Text {
                                width: parent.width
                                wrapMode: Text.WordWrap
                                text: "Plats: " + (win.localStatus.dir || "") + ". I terminalen finns kommandot ollama (t.ex. ollama run "
                                      + (((win.local.recommend || {}).roles || [{}])[0].model || "gemma4") + ")."
                                color: "#5C6880"
                                font.family: "IBM Plex Sans"
                                font.pixelSize: G.Type.small
                            }
                        }

                        // Progress and the last message
                        Rectangle {
                            visible: backend.localBusy && win.localFraction >= 0
                            width: parent.width
                            height: 4
                            color: "#1A2438"
                            Rectangle {
                                width: parent.width * Math.max(0, Math.min(1, win.localFraction))
                                G.Glide on width {}
                                height: parent.height
                                color: accent.color
                            }
                        }
                        Text {
                            visible: win.localText !== ""
                            width: parent.width
                            wrapMode: Text.WordWrap
                            text: win.localText
                            color: win.localError ? accent.errorBright : "#E6ECF5"
                            font.family: "IBM Plex Sans"
                            font.pixelSize: G.Type.small
                        }
                    }
                }

                // ── Pictures (16 Oct): drawn on this computer, else in the cloud ──
                Rectangle {
                    G.Light {}
                    id: setImage
                    visible: win.settingsGroup === "tjanster"
                    width: settingsCol.width
                    height: imageCol.height + 36
                    color: win.fill("#0E1420")
                    border.width: win.v2 ? 0 : 1   // v2: no frame (the user 5 Dec) – V2Edge shows the accent
                    antialiasing: true   // a 1-unit border at 90–94 % is < 1 px: without this a side vanishes (22 Nov)
                    border.color: win.imageStatus.installed ? accent.color : "#1E2A40"
                    V2Edge {}

                    Column {
                        id: imageCol
                        x: 20
                        y: 18
                        width: parent.width - 40
                        spacing: 12

                        Row {
                            spacing: 12
                            Text {
                                text: "Skapa bilder"
                                color: "#E6ECF5"
                                font.family: "IBM Plex Sans"
                                font.weight: Font.DemiBold
                                font.pixelSize: G.Type.body
                            }
                            Text {
                                text: win.imageStatus.installed === undefined ? "Kollar…"
                                    : !win.imageStatus.installed ? "Inte installerat på din dator"
                                    : win.imageStatus.waiting ? "Väntar på disken"
                                    : win.imageStatus.game ? "Ett spel kör – bilder ritas i molnet så länge"
                                    : win.imageStatus.model ? "Ritar på din dator" : "Ingen modell hämtad"
                                color: win.imageStatus.installed ? accent.text : "#8B98AD"
                                font.family: "IBM Plex Sans"
                                font.pixelSize: G.Type.small
                            }
                        }
                        Text {
                            width: parent.width
                            wrapMode: Text.WordWrap
                            text: "Be om en bild i chatten (\"gör en bild på …\") eller tryck på Skapa bild. Bilden ritas på din dator om "
                                  + "bildprogrammet är installerat – gratis och utan att något skickas iväg. Annars, eller medan ett spel kör: "
                                  + "Cloudflare (gratis, nyckel nedan), sedan Gemini (bara med Googles betalplan), OpenAI och Grok om du har nycklar. "
                                  + "Inget ligger kvar i grafikminnet mellan bilderna. Bilderna sparas i Bilder/Goblin AI (eller projektets mapp)."
                            color: "#8B98AD"
                            font.family: "IBM Plex Sans"
                            font.pixelSize: G.Type.small
                        }

                        Column {
                            visible: win.imageStatus.installed === false
                            width: parent.width
                            spacing: 8
                            Label { text: "VAR SKA DET LIGGA?" }
                            Text {
                                width: parent.width
                                wrapMode: Text.WordWrap
                                text: "Programmet tar 40 MB, en bildmodell 7–15 GB."
                                color: "#8B98AD"
                                font.family: "IBM Plex Sans"
                                font.pixelSize: G.Type.small
                            }
                            Repeater {
                                model: win.local.places || []
                                Rectangle {
                                    G.Light { hovered: imagePlaceArea.containsMouse }
                                    id: imagePlaceRow
                                    required property var modelData
                                    readonly property bool chosen: (win.imagePlace || (win.local.places || [{}])[0].path) === modelData.path
                                    width: imageCol.width
                                    height: 40
                                    color: chosen ? "#12203A" : imagePlaceArea.containsMouse ? "#111A2A" : "transparent"
                                    border.width: chosen ? 2 : 1
                                    antialiasing: true   // a 1-unit border at 90–94 % is < 1 px: without this a side vanishes (22 Nov)
                                    border.color: chosen ? accent.color : "#2A3852"
                                    opacity: modelData.writable ? 1 : 0.4
                                    Text {
                                        anchors { left: parent.left; leftMargin: 14; verticalCenter: parent.verticalCenter }
                                        text: imagePlaceRow.modelData.label + "  ·  " + win.gb(imagePlaceRow.modelData.free) + " ledigt"
                                        color: "#E6ECF5"
                                        font.family: "IBM Plex Sans"
                                        font.pixelSize: G.Type.small
                                    }
                                    MouseArea {
                                        id: imagePlaceArea
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: if (imagePlaceRow.modelData.writable) win.imagePlace = imagePlaceRow.modelData.path
                                    }
                                }
                            }
                            FlatButton {
                                primary: true
                                enabledState: !backend.imageBusy && !!win.local.places
                                text: "Installera bildprogrammet"
                                onClicked: {
                                    win.imageError = false;
                                    backend.installImage(win.imagePlace || (win.local.places || [{}])[0].path);
                                }
                            }
                        }

                        Column {
                            visible: !!win.imageStatus.installed
                            width: parent.width
                            spacing: 10
                            Label { text: "BILDMODELL" }
                            Text {
                                width: parent.width
                                wrapMode: Text.WordWrap
                                text: "Storleken märkt REKOMMENDERAS ryms i ditt grafikminne. Större ger bättre bilder men tar längre tid "
                                      + "på din dator (det som inte ryms läggs i vanliga minnet) – inget går sönder, så välj det du vill."
                                color: "#8B98AD"
                                font.family: "IBM Plex Sans"
                                font.pixelSize: G.Type.small
                            }
                            Repeater {
                                model: win.imageStatus.models || []
                                Rectangle {
                                    G.Light {}
                                    id: imageModelRow
                                    required property var modelData
                                    readonly property bool used: win.imageStatus.model === modelData.id
                                    // the size picked in the window, else the downloaded one, else the suggested one
                                    readonly property string picked: win.imageVariant[modelData.id] || modelData.file
                                    readonly property var pickedVariant: modelData.variants.find(v => v.file === picked) || modelData.variants[0]
                                    readonly property bool changing: modelData.ready && picked !== modelData.file
                                    width: imageCol.width
                                    height: imageModelCol.height + 24
                                    color: win.fill("#0B1018")
                                    border.width: used ? 2 : 1
                                    antialiasing: true   // a 1-unit border at 90–94 % is < 1 px: without this a side vanishes (22 Nov)
                                    border.color: used ? accent.color : modelData.ready ? "#2A3852" : "#1E2A40"
                                    Column {
                                        id: imageModelCol
                                        x: 14
                                        y: 12
                                        width: parent.width - 28
                                        spacing: 8
                                        Text {
                                            text: imageModelRow.modelData.name
                                                  + (imageModelRow.modelData.ready ? "  ·  hämtad" : "")
                                                  + (imageModelRow.used ? "  ·  används" : "")
                                            color: "#E6ECF5"
                                            font.family: "IBM Plex Sans"
                                            font.weight: Font.DemiBold
                                            font.pixelSize: G.Type.small
                                        }
                                        Text {
                                            width: parent.width
                                            wrapMode: Text.WordWrap
                                            text: imageModelRow.modelData.text
                                            color: "#8B98AD"
                                            font.family: "IBM Plex Sans"
                                            font.pixelSize: G.Type.small
                                        }
                                        Flow {
                                            width: parent.width
                                            spacing: 6
                                            Repeater {
                                                model: imageModelRow.modelData.variants
                                                Rectangle {
                                                    G.Light { hovered: variantArea.containsMouse }
                                                    id: variantChip
                                                    required property var modelData
                                                    readonly property bool chosen: imageModelRow.picked === modelData.file
                                                    width: variantText.implicitWidth + 20
                                                    height: 30
                                                    color: chosen ? "#12203A" : variantArea.containsMouse ? "#111A2A" : "transparent"
                                                    border.width: chosen ? 2 : 1
                                                    antialiasing: true   // a 1-unit border at 90–94 % is < 1 px: without this a side vanishes (22 Nov)
                                                    border.color: chosen ? accent.color : "#2A3852"
                                                    Text {
                                                        id: variantText
                                                        anchors.centerIn: parent
                                                        text: variantChip.modelData.name + " · " + win.gb(variantChip.modelData.size)
                                                              + (variantChip.modelData.recommended ? " · REKOMMENDERAS"
                                                                 : variantChip.modelData.slow ? " · långsammare" : "")
                                                              + (variantChip.modelData.file === imageModelRow.modelData.file && imageModelRow.modelData.ready ? " ✓" : "")
                                                        color: variantChip.modelData.recommended ? accent.text : "#E6ECF5"
                                                        font.family: "IBM Plex Sans"
                                                        font.pixelSize: G.Type.small
                                                    }
                                                    MouseArea {
                                                        id: variantArea
                                                        anchors.fill: parent
                                                        hoverEnabled: true
                                                        cursorShape: Qt.PointingHandCursor
                                                        onClicked: {
                                                            const v = Object.assign({}, win.imageVariant);
                                                            v[imageModelRow.modelData.id] = variantChip.modelData.file;
                                                            win.imageVariant = v;
                                                        }
                                                    }
                                                }
                                            }
                                        }
                                        Row {
                                            spacing: 8
                                            FlatButton {
                                                small: true
                                                visible: !imageModelRow.modelData.ready || imageModelRow.changing
                                                primary: true
                                                enabledState: !backend.imageBusy
                                                text: (imageModelRow.changing ? "Byt till " : "Hämta ") + imageModelRow.pickedVariant.name.toLowerCase()
                                                      + " (" + win.gb(imageModelRow.pickedVariant.size) + ")"
                                                onClicked: {
                                                    win.imageError = false;
                                                    backend.pullImage(imageModelRow.modelData.id, imageModelRow.picked);
                                                }
                                            }
                                            FlatButton {
                                                small: true
                                                visible: imageModelRow.modelData.ready && !imageModelRow.used
                                                text: "Använd"
                                                onClicked: backend.useImageModel(imageModelRow.modelData.id)
                                            }
                                            FlatButton {
                                                small: true
                                                visible: imageModelRow.modelData.ready
                                                enabledState: !backend.imageBusy
                                                text: "Ta bort"
                                                onClicked: backend.removeImageModel(imageModelRow.modelData.id)
                                            }
                                        }
                                    }
                                }
                            }
                            Flow {
                                width: parent.width
                                spacing: 8
                                FlatButton { small: true; text: "Uppdatera bildprogrammet"; enabledState: !backend.imageBusy; onClicked: backend.updateImage() }
                                FlatButton { small: true; text: "Ta bort bildprogrammet …"; enabledState: !backend.imageBusy; onClicked: win.imageRemoving = !win.imageRemoving }
                                FlatButton { small: true; visible: win.imageRemoving; text: "Ta bort, behåll modellerna"; onClicked: { win.imageRemoving = false; backend.uninstallImage(false); } }
                                FlatButton { small: true; visible: win.imageRemoving; text: "Ta bort allt"; onClicked: { win.imageRemoving = false; backend.uninstallImage(true); } }
                            }
                            Text {
                                width: parent.width
                                wrapMode: Text.WordWrap
                                text: "Plats: " + (win.imageStatus.dir || "") + " · stable-diffusion.cpp " + (win.imageStatus.version || "")
                                color: "#5C6880"
                                font.family: "IBM Plex Sans"
                                font.pixelSize: G.Type.small
                            }
                        }

                        Rectangle {
                            visible: backend.imageBusy && win.imageFraction >= 0
                            width: parent.width
                            height: 4
                            color: "#1A2438"
                            Rectangle {
                                width: parent.width * Math.max(0, Math.min(1, win.imageFraction))
                                G.Glide on width {}
                                height: parent.height
                                color: accent.color
                            }
                        }
                        Text {
                            visible: win.imageText !== ""
                            width: parent.width
                            wrapMode: Text.WordWrap
                            text: win.imageText
                            color: win.imageError ? accent.errorBright : "#E6ECF5"
                            font.family: "IBM Plex Sans"
                            font.pixelSize: G.Type.small
                        }
                    }
                }

                // ── Skicka vidare (2 Nov): who gets Kakan's reports – Claude Code, Codex or an own program ──
                Rectangle {
                    G.Light {}
                    id: setHelper
                    visible: win.settingsGroup === "tjanster"
                    width: settingsCol.width
                    height: helperCol.height + 36
                    color: win.fill("#0E1420")
                    border.width: win.v2 ? 0 : 1   // v2: no frame (the user 5 Dec) – V2Edge shows the accent
                    antialiasing: true   // a 1-unit border at 90–94 % is < 1 px: without this a side vanishes (22 Nov)
                    border.color: win.line("#1E2A40")
                    V2Edge {}

                    Column {
                        id: helperCol
                        x: 20
                        y: 18
                        width: parent.width - 40
                        spacing: 12
                        Text {
                            text: "Skicka vidare"
                            color: "#E6ECF5"
                            font.family: "IBM Plex Sans"
                            font.weight: Font.DemiBold
                            font.pixelSize: G.Type.body
                        }
                        Text {
                            width: parent.width
                            wrapMode: Text.WordWrap
                            text: "Det " + win.ai + " inte kan laga själv blir en rapport. Här väljer du vem som får den: knappen under svaren "
                                  + "startar programmet i TERMINAL med rapporten som uppgift. Skriv \"skicka till Claude\" eller "
                                  + "\"skicka till Codex\" i frågan så startar det av sig självt när rapporten är klar – det "
                                  + "använder kvoten på ditt abonnemang. Bara \"skicka\" sparar rapporten utan att starta något."
                            color: "#8B98AD"
                            font.family: "IBM Plex Sans"
                            font.pixelSize: G.Type.small
                        }
                        Flow {
                            width: parent.width
                            spacing: 10
                            Repeater {
                                model: (win.helpers.list || []).filter(h => h.id !== "egen")
                                Pick {
                                    required property var modelData
                                    title: modelData.name
                                    sub: modelData.installed ? (modelData.id === "claude" ? "Anthropic – Claude-abonnemanget"
                                                                                         : "OpenAI – ChatGPT-abonnemanget")
                                                             : "Inte installerat – GOBLINCAKES Config → Program"
                                    chosen: win.helpers.chosen === modelData.id
                                    onPicked: if (modelData.installed) backend.setHelper(modelData.id)
                                }
                            }
                        }
                        Label { visible: !!win.reserveInfo.helper; text: win.aiGen.toUpperCase() + " RESERV" }
                        Text {
                            visible: !!win.reserveInfo.helper
                            width: parent.width
                            wrapMode: Text.WordWrap
                            text: "När lokala AI:n vilar (ett spel kör) svarar " + (win.reserveInfo.fast || "") + " i " + (win.reserveInfo.program || "")
                                  + " åt " + win.ai + ", och när hon fastnar kan du trycka \"Försök igen med " + (win.reserveInfo.fast || "") + "\" under svaret. "
                                  + "Kommer den inte heller vidare tar " + (win.reserveInfo.strong || "") + " över. Den läser med " + win.aiGen + " verktyg och "
                                  + "ändrar bara via korten (Tillåt). Det drar av kvoten på ditt abonnemang – du ser det i kvot-widgeten i toppfältet. "
                                  + "Aldrig i ett Privat-projekt, aldrig bilder."
                            color: "#8B98AD"
                            font.family: "IBM Plex Sans"
                            font.pixelSize: G.Type.small
                        }
                        Flow {
                            visible: !!win.reserveInfo.helper
                            width: parent.width
                            spacing: 10
                            Pick {
                                title: "På"
                                sub: "under spel och när du trycker Försök igen"
                                chosen: win.reserveInfo.on === true
                                onPicked: backend.setReserve(true)
                            }
                            Pick {
                                title: "Av"
                                sub: "används aldrig"
                                chosen: win.reserveInfo.on !== true
                                onPicked: backend.setReserve(false)
                            }
                        }
                        Label { text: "ELLER ETT EGET PROGRAM" }
                        Text {
                            width: parent.width
                            wrapMode: Text.WordWrap
                            text: "Ett annat AI-program i terminalen: skriv kommandot – uppgiften läggs sist. Tomt = inget eget."
                            color: "#8B98AD"
                            font.family: "IBM Plex Sans"
                            font.pixelSize: G.Type.small
                        }
                        Row {
                            spacing: 10
                            Rectangle {
                                width: 320
                                height: 30
                                color: win.fill("#07090D")
                                border.width: win.helpers.chosen === "egen" ? 2 : 1
                                antialiasing: true   // a 1-unit border at 90–94 % is < 1 px: without this a side vanishes (22 Nov)
                                border.color: helperInput.activeFocus || win.helpers.chosen === "egen" ? accent.color : "#1E2A40"
                                TextInput {
                                    id: helperInput
                                    anchors { fill: parent; leftMargin: 10; rightMargin: 10 }
                                    verticalAlignment: TextInput.AlignVCenter
                                    clip: true
                                    color: "#E6ECF5"
                                    font.family: "IBM Plex Mono"
                                    font.pixelSize: G.Type.small
                                    text: win.helpers.command || ""
                                    onAccepted: backend.setHelperCommand(text)
                                    Text {
                                        visible: helperInput.text === ""
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: "t.ex. aider"
                                        color: "#5C6880"
                                        font.family: "IBM Plex Mono"
                                        font.pixelSize: G.Type.small
                                    }
                                }
                            }
                            FlatButton {
                                small: true
                                primary: true
                                text: "Spara"
                                onClicked: backend.setHelperCommand(helperInput.text)
                            }
                        }
                    }
                }

                // Kakan's voice (step 9 E, 5 Nov): hold the key and talk – install, try, what she has learned
                Rectangle {
                    G.Light {}
                    id: setVoice
                    visible: win.settingsGroup === "kakan"
                    width: settingsCol.width
                    height: voiceCol.height + 36
                    color: win.fill("#0E1420")
                    border.width: win.v2 ? 0 : 1   // v2: no frame (the user 5 Dec) – V2Edge shows the accent
                    antialiasing: true   // a 1-unit border at 90–94 % is < 1 px: without this a side vanishes (22 Nov)
                    border.color: win.voiceStatus.installed ? accent.color : "#1E2A40"
                    V2Edge {}
                    Component.onCompleted: backend.refreshVoice()

                    Column {
                        id: voiceCol
                        x: 20
                        y: 18
                        width: parent.width - 40
                        spacing: 12

                        Row {
                            spacing: 12
                            Text {
                                text: "Röst"
                                color: "#E6ECF5"
                                font.family: "IBM Plex Sans"
                                font.weight: Font.DemiBold
                                font.pixelSize: G.Type.body
                            }
                            Text {
                                text: win.voiceStatus.installed === undefined ? "Kollar…"
                                    : !win.voiceStatus.installed ? "Inte installerad"
                                    : win.voiceStatus.running ? "Igång – håll F8 och prata" : "Installerad men inte igång"
                                color: win.voiceStatus.installed ? accent.text : "#8B98AD"
                                font.family: "IBM Plex Sans"
                                font.pixelSize: G.Type.small
                            }
                        }
                        Text {
                            width: parent.width
                            wrapMode: Text.WordWrap
                            text: "Håll röstknappen (F8 – byt i Systeminställningar → Genvägar → goblincakes-voice) och prata, släpp när "
                                  + "du är klar. Enkla saker gör " + win.ai + " direkt: musik, volym, starta spel och program, klockan, "
                                  + "senaste pullen, \"det laggar\". Annat öppnar Goblin AI med frågan. Under spel läser " + win.ai
                                  + " inte upp något – svaret syns bara i rutan uppe till höger. Allt hörs och läses på din dator, "
                                  + "inget skickas iväg."
                            color: "#8B98AD"
                            font.family: "IBM Plex Sans"
                            font.pixelSize: G.Type.small
                        }
                        Flow {
                            width: parent.width
                            spacing: 8
                            FlatButton {
                                visible: win.voiceStatus.installed === false
                                primary: true
                                enabledState: !backend.voiceBusy
                                text: "Installera rösten (~1 GB)"
                                onClicked: { win.voiceError = false; backend.installVoice(); }
                            }
                            FlatButton {
                                visible: !!win.voiceStatus.installed
                                small: true
                                text: "Prova rösten"
                                onClicked: backend.tryVoice()
                            }
                            FlatButton {
                                visible: !!win.voiceStatus.installed
                                small: true
                                text: "Ta bort rösten …"
                                enabledState: !backend.voiceBusy
                                onClicked: win.voiceRemoving = !win.voiceRemoving
                            }
                        }
                        Row {
                            visible: win.voiceRemoving && !!win.voiceStatus.installed
                            spacing: 10
                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                text: "Tar bort taligenkänningen och rösterna (~1 GB). Det inlärda finns kvar."
                                color: "#E6ECF5"
                                font.family: "IBM Plex Sans"
                                font.pixelSize: G.Type.small
                            }
                            FlatButton {
                                small: true
                                text: "Ta bort"
                                enabledState: !backend.voiceBusy
                                onClicked: { win.voiceRemoving = false; win.voiceError = false; backend.uninstallVoice(); }
                            }
                        }

                        Label { text: "INLÄRDA NAMN"; visible: !!win.voiceStatus.installed }
                        Text {
                            visible: !!win.voiceStatus.installed
                            width: parent.width
                            wrapMode: Text.WordWrap
                            text: (win.voiceStatus.learned || []).length
                                  ? "Det " + win.ai + " har hört och vad du menade. Lärt när du sagt ja till \"Menade du …?\" "
                                    + "– säg nej direkt efter något fel, eller tryck Glöm här."
                                  : "Inget än. När du säger ja till \"Menade du …?\" kommer " + win.ai
                                    + " ihåg det hon hörde och spelar rätt direkt nästa gång."
                            color: "#8B98AD"
                            font.family: "IBM Plex Sans"
                            font.pixelSize: G.Type.small
                        }
                        Repeater {
                            model: win.voiceStatus.learned || []
                            Rectangle {
                                G.Light {}
                                id: learnedRow
                                required property var modelData
                                required property int index
                                width: voiceCol.width
                                height: 40
                                color: win.v2 ? Qt.rgba(0.9, 0.93, 0.96, 0.04) : win.fill("#0B1018")   // v2: a lifted box, no frame
                                border.width: win.v2 ? 0 : 1
                                antialiasing: true   // a 1-unit border at 90–94 % is < 1 px: without this a side vanishes (22 Nov)
                                border.color: win.line("#1E2A40")
                                V2Edge {}
                                Text {
                                    anchors { left: parent.left; leftMargin: 14; right: forgetBtn.left; rightMargin: 10
                                              verticalCenter: parent.verticalCenter }
                                    elide: Text.ElideRight
                                    text: "\u201D" + learnedRow.modelData.heard + "\u201D  =  " + learnedRow.modelData.name
                                          + (learnedRow.modelData.n > 1 ? "   · " + learnedRow.modelData.n + " gånger" : "")
                                    color: "#E6ECF5"
                                    font.family: "IBM Plex Sans"
                                    font.pixelSize: G.Type.small
                                }
                                FlatButton {
                                    id: forgetBtn
                                    anchors { right: parent.right; rightMargin: 8; verticalCenter: parent.verticalCenter }
                                    small: true
                                    text: "Glöm"
                                    onClicked: backend.forgetVoiceWord(learnedRow.index + 1)
                                }
                            }
                        }
                        Text {
                            visible: win.voiceText !== ""
                            width: parent.width
                            wrapMode: Text.WordWrap
                            text: win.voiceText
                            color: win.voiceError ? accent.errorBright : "#E6ECF5"
                            font.family: "IBM Plex Sans"
                            font.pixelSize: G.Type.small
                        }
                    }
                }

                FlatButton {
                    visible: backend.hasKeys && win.settingsGroup === "tjanster"
                    primary: true
                    text: "Till chatten"
                    onClicked: win.view = "chat"
                }
            }
        }


        // ── KVOT: the subscriptions (the top bar's quota widget), how much of 5 h and the week is used ──
        Rectangle {
            id: quotaBox
            visible: false
            anchors.fill: parent
            color: "#B007090D"
            onVisibleChanged: if (visible) quotaFocus.forceActiveFocus()
            MouseArea { anchors.fill: parent; onClicked: quotaBox.visible = false }
            function clock(t) {   // 18:26, or "mån 18:26" another day
                const d = new Date(t * 1000);
                return (d.toDateString() === new Date().toDateString() ? "" : ["sön", "mån", "tis", "ons", "tor", "fre", "lör"][d.getDay()] + " ")
                     + Qt.formatTime(d, "HH:mm");
            }
            function resetText(t) {
                if (!t) return "";
                const d = new Date(t * 1000), now = new Date();
                const hm = Qt.formatTime(d, "HH:mm");
                if (d.toDateString() === now.toDateString()) return "nollställs " + hm;
                return "nollställs " + ["sön", "mån", "tis", "ons", "tor", "fre", "lör"][d.getDay()] + " " + hm;
            }
            Rectangle {
                G.Light {}
                anchors.centerIn: parent
                width: 420
                height: quotaCol.height + 2
                color: win.solid("#0B1018")
                border.width: win.v2 ? 0 : 1   // v2: no frame – the accent line on top (V2PopTop), as the quick box
                antialiasing: true   // a 1-unit border at 90–94 % is < 1 px: without this a side vanishes (22 Nov)
                border.color: win.line("#1E2A40")
                V2PopGlass {}
                V2PopTop {}
                MouseArea { anchors.fill: parent }  // a click in the box doesn't close it
                Item {
                    id: quotaFocus
                    focus: true
                    Keys.onEscapePressed: quotaBox.visible = false
                }
                Column {
                    id: quotaCol
                    x: 1
                    y: 1
                    width: parent.width - 2
                    Item {
                        width: parent.width
                        height: 44
                        Text {
                            x: 20
                            anchors.verticalCenter: parent.verticalCenter
                            text: "ABONNEMANG · KVOT"
                            color: "#E6ECF5"
                            font.family: "Chakra Petch"
                            font.weight: Font.DemiBold
                            font.pixelSize: G.Type.label
                            font.letterSpacing: 2
                        }
                        Text {
                            anchors { right: parent.right; rightMargin: 16; verticalCenter: parent.verticalCenter }
                            text: "✕"
                            color: quotaClose.containsMouse ? "#E6ECF5" : "#8B98AD"
                            font.pixelSize: G.Type.body
                            MouseArea {
                                id: quotaClose
                                anchors { fill: parent; margins: -8 }
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: quotaBox.visible = false
                            }
                        }
                        Rectangle {
                            anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
                            height: 1
                            antialiasing: true   // a 1-unit line at 90–94 % is < 1 px – without this it can vanish (22 Nov)
                            color: "#1A2438"
                        }
                    }
                    Repeater {
                        model: win.quotaServices
                        Column {
                            id: quotaItem
                            required property var modelData
                            width: quotaCol.width
                            topPadding: 14
                            bottomPadding: 6
                            spacing: 8
                            Item {
                                width: parent.width
                                height: 20
                                Text {
                                    x: 20
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: quotaItem.modelData.name + (quotaItem.modelData.plan ? "  ·  " + quotaItem.modelData.plan : "")
                                    color: "#E6ECF5"
                                    font.family: "IBM Plex Sans"
                                    font.pixelSize: G.Type.small
                                }
                            }
                            Text {   // why there is no number, or (Claude) when an older one is from
                                readonly property bool old: !!quotaItem.modelData.stale && (quotaItem.modelData.windows || []).length > 0
                                x: 20
                                width: parent.width - 40
                                visible: text !== ""
                                wrapMode: Text.WordWrap
                                text: quotaItem.modelData.error
                                      ? quotaItem.modelData.error + (old ? " – siffrorna är från " + quotaBox.clock(quotaItem.modelData.stale) : "")
                                      : old ? "från " + quotaBox.clock(quotaItem.modelData.stale) + " – ny siffra när du använder Claude Code här" : ""
                                color: quotaItem.modelData.error && !quotaItem.modelData.state ? "#F0B232" : "#8B98AD"
                                font.family: "IBM Plex Sans"
                                font.pixelSize: G.Type.meta
                            }
                            FlatButton {   // 22 Dec: Claude's numbers from Claude Code's own status line (goblincakes-quota --connect)
                                x: 20
                                visible: quotaItem.modelData.state === "connect"
                                small: true
                                text: "Koppla Claude"
                                onClicked: backend.connectQuota()
                            }
                            Text {
                                x: 20
                                width: parent.width - 40
                                visible: quotaItem.modelData.state === "connect"
                                wrapMode: Text.WordWrap
                                text: "Lägger en rad med kvoten längst ner i Claude Code och läser siffran därifrån."
                                color: "#8B98AD"
                                font.family: "IBM Plex Sans"
                                font.pixelSize: G.Type.meta
                            }
                            Repeater {
                                model: quotaItem.modelData.windows || []
                                Column {
                                    id: quotaRow
                                    required property var modelData
                                    x: 20
                                    width: quotaItem.width - 40
                                    spacing: 4
                                    Item {
                                        width: parent.width
                                        height: 16
                                        Text {
                                            anchors.verticalCenter: parent.verticalCenter
                                            text: quotaRow.modelData.label.toLowerCase()
                                                  + (quotaRow.modelData.resets ? "  ·  " + quotaBox.resetText(quotaRow.modelData.resets) : "")
                                            color: "#8B98AD"
                                            font.family: "IBM Plex Mono"
                                            font.pixelSize: G.Type.meta
                                        }
                                        G.Count {   // Stil: Levande – counts to the new number
                                            anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                                            value: quotaRow.modelData.percent; suffix: "%"
                                            color: quotaRow.modelData.percent >= 90 ? accent.errorBright : "#E6ECF5"
                                            font.family: "IBM Plex Mono"
                                            font.pixelSize: G.Type.meta
                                        }
                                    }
                                    Rectangle {
                                        width: parent.width
                                        height: 4
                                        color: "#1E2A40"
                                        Rectangle {
                                            width: parent.width * Math.min(100, quotaRow.modelData.percent) / 100
                                            G.Glide on width {}
                                            height: parent.height
                                            color: quotaRow.modelData.percent >= 90 ? accent.errorBright : accent.color
                                        }
                                    }
                                }
                            }
                        }
                    }
                    Item { width: 1; height: 14 }
                }
            }
        }

        // ── Short messages at the bottom ─────────────────────────

        Rectangle {
            G.Light {}
            id: toast
            property string text
            function show(t) {
                text = t;
                opacity = 1;
                hideTimer.restart();
            }
            anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: 110 }
            width: toastText.implicitWidth + 32
            height: 38
            color: "#12203A"
            border.width: 1
            antialiasing: true   // a 1-unit border at 90–94 % is < 1 px: without this a side vanishes (22 Nov)
            border.color: "#2A3852"
            opacity: 0
            visible: opacity > 0
            Behavior on opacity { NumberAnimation { duration: 180 } }
            Text {
                id: toastText
                anchors.centerIn: parent
                text: toast.text
                color: "#E6ECF5"
                font.family: "IBM Plex Sans"
                font.pixelSize: G.Type.small
            }
            Timer {
                id: hideTimer
                interval: 3500
                onTriggered: toast.opacity = 0
            }
        }
    }
}
