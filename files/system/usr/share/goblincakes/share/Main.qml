// GoblinShare – files and messages to the computers and phones on the same network, in the style of
// GOBLINCAKES Config. Backend: /usr/bin/goblin-share ("backend"). Pieces (buttons, switches, scroll bar …)
// are copies of the ones in config/Main.qml – change both.
import QtQuick
import "../qml/Goblin" as G
import "../qml/Goblin/glass.js" as Glass
import QtQuick.Window

Window {
    G.Backdrop { visible: !win.glassOn }   // Stil: Levande – the soft background (qml/Goblin); the glass instead when it is on
    id: win

    // The layout is in units, drawn at G.Zoom's zoom (docs/ux/norm.md 2, 22 Nov – before: 0.9 and everything up
    // to 60 % bigger in a big window; now the page stays centred and the text grows a little, as in Config)
    G.Zoom { id: zoomer; win: win; startW: 1080; startH: 720 }
    G.V2Glass { id: glassBg; z: -0.5; on: win.glassOn; real: backend.realGlass; source: backend.glass }   // v2 in Levande: KWin's blur behind (real glass, 6 Dec), else the desktop's picture
    // v2 chosen while the window was open: "Starta om för glaset" (G.V2Restart, 6 Dec)
    G.V2Restart { wanted: win.glassWanted && backend.glassRestart; onRestart: backend.restartForGlass() }

    // GoblinShare v2 (5 Dec, docs/ux/v2-recept.md – the user: Klassisk stays the default, the tabs stay tabs): the
    // same pages without frames, V2's buttons, and in Stil: Levande the glass. Config → Utseende → GoblinShare v2.
    readonly property bool v2: backend.uiLook === "v2"
    readonly property bool glassWanted: v2 && typeof look !== "undefined" && !!look && look.living === true
    onGlassWantedChanged: backend.wantGlass(glassWanted)
    readonly property bool glassOn: glassWanted && (backend.realGlass || backend.glass !== "")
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
    // v2: a card is a faint light lift without a frame (as V2Tile: white 4.5 %, 9 % under the mouse), Klassisk as given
    // v2: a field (a name, a path) – a little of the menu's tone on the glass, a faint lift without it
    readonly property color fieldTone: glassOn ? Qt.rgba(0.043, 0.063, 0.094, win.glassA(0.3)) : Qt.rgba(0.9, 0.93, 0.96, 0.045)
    function tile(c, hot) { return v2 ? Qt.rgba(0.9, 0.93, 0.96, hot ? 0.09 : 0.045) : c; }
    width: zoomer.startWidth
    height: zoomer.startHeight
    minimumWidth: zoomer.px(760)
    minimumHeight: zoomer.px(540)
    visible: !chatOnly   // goblin-share --chat: only the chat window
    title: "GoblinShare"
    // real glass (6 Dec, as Goblin AI): see-through, KWin blurs what lies behind (backend.realGlass); else dark as before
    color: backend.realGlass ? "transparent" : "#07090D"
    onVisibleChanged: backend.setWindowVisible(visible)
    onScreenChanged: backend.screenMoved()
    Component.onCompleted: backend.wantGlass(glassWanted)

    readonly property var st: JSON.parse(backend.status)
    readonly property var staged: JSON.parse(backend.staged)
    readonly property var peers: st.peers || []
    readonly property var requests: st.requests || []
    readonly property var transfers: st.transfers || []
    readonly property var history: (st.history || []).filter(h => h.kind !== "text")   // messages: the chats
    readonly property var orders: st.orders || []   // orders to Kakan here (3 Nov)
    readonly property var chats: st.chats || {}     // per device: unread messages (the Text button)
    readonly property var ssh: st.ssh || {}         // the terminal (4 Nov): allowed here, paired, asks
    property var chatWindows: ({})
    function openChat(fp, alias) {
        let w = chatWindows[fp];
        if (!w) {
            w = chatComp.createObject(null, { fingerprint: fp, fallbackAlias: alias || "" });
            chatWindows[fp] = w;   // kept and hidden when closed, never destroyed mid-click
        }
        w.show();
    }
    Component { id: chatComp; ChatWindow {} }
    property string tab: "devices" // devices | history | settings
    property string note: ""
    property var textTo: null       // the device a message is being written to
    property bool ordering: false   // … or an order to its Kakan
    property var codeTo: null       // Terminal: the computer whose help code is being typed (4 Nov)
    property string codeWhy: ""     // … and why the last code didn't work
    readonly property var help: (st.ssh || {}).help || null   // Be om hjälp here: the code / who is in
    function mmss(n) { return Math.floor(n / 60) + ":" + ("0" + (n % 60)).slice(-2) }

    function size(n) { return backend.size(String(n || 0)) }
    function plural(n, one, many) { return n + " " + (n === 1 ? one : many) }
    function when(t) {
        const d = new Date(t * 1000), now = new Date();
        const hm = ("0" + d.getHours()).slice(-2) + ":" + ("0" + d.getMinutes()).slice(-2);
        if (d.toDateString() === now.toDateString()) return "i dag " + hm;
        const y = new Date(now.getTime() - 86400000);
        if (d.toDateString() === y.toDateString()) return "i går " + hm;
        return d.getDate() + "/" + (d.getMonth() + 1) + " " + hm;
    }
    function kindText(p) {
        if (p.goblincakes) return "GOBLINCAKES";
        const m = p.model || "";
        return (m ? m + " · " : "") + "LocalSend";
    }
    function stagedText() {
        if (!staged.length) return "";
        if (staged.length === 1) return staged[0].name;
        return plural(staged.length, "sak", "saker") + ": " + staged.slice(0, 3).map(s => s.name).join(", ")
               + (staged.length > 3 ? " …" : "");
    }

    Shortcut { sequence: "Esc"; onActivated: win.codeTo ? (win.codeTo = null) : win.textTo ? (win.textTo = null) : win.close() }
    function sendWritten() {
        if (win.ordering) backend.sendOrder(win.textTo.fingerprint, textEdit.text);
        else backend.sendText(win.textTo.fingerprint, textEdit.text);
        win.textTo = null;
    }
    Connections {
        target: backend
        function onMessage(text) { if (win.active) { win.note = text; noteTimer.restart(); } }
        function onChatRequested(fp) { win.openChat(fp, ""); }
        function onAskCode(fp, alias) { win.codeWhy = ""; win.codeTo = { "fingerprint": fp, "alias": alias }; codeField.text = ""; codeField.field.forceActiveFocus(); }
        function onCodeResult(fp, ok, why) { if (ok) win.codeTo = null; else if (win.codeTo) { win.codeWhy = why; codeField.text = ""; } }
    }
    Timer { id: noteTimer; interval: 6000; onTriggered: win.note = "" }

    // ── Pieces (same as GOBLINCAKES Config) ──────────────────

    component FastWheel: G.FastWheel {}   // shared (qml/Goblin, P16)

    component FlatField: G.FlatField { height: 40; fontSize: 14; v2: win.v2; v2Color: win.fieldTone }

    component FlatButton: G.FlatButton { minWidth: 96; padding: 32; normalHeight: 32; fontSize: 13; v2: win.v2 }   // shared (qml/Goblin) – 32 = the norm's compact button (granskning #19)

    component ToggleSwitch: G.ToggleSwitch {}

    component CheckSquare: G.CheckSquare { size: 18; v2: win.v2 }

    component FlatScrollBar: G.FlatScrollBar { margin: 4 }

    component SectionTitle: G.SectionTitle {}

    component Note: G.Note {}

    // v2: a box over the rest (the code, a message, the note) – the glass under it, a little darker, the accent line on
    // top, no frame (recipe rule 5); without the glass the tight tone (win.solid)
    component V2PopGlass: G.V2PopGlass { glass: glassBg; on: win.glassOn && !backend.realGlass; tone: win.softColor; zoom: zoomer.zoom }
    component V2PopTop: G.V2PopTop { visible: win.v2 }
    // v2: a card whose frame was the accent (it wants an answer) – the accent line at the left instead, as the tiles
    component V2Edge: Rectangle {
        property bool on: false
        visible: win.v2 && on
        anchors { left: parent.left; top: parent.top; bottom: parent.bottom }
        width: 3
        z: 2
        color: accent.color
    }

    // A computer or a phone, drawn flat (no font glyphs)
    component DeviceGlyph: Canvas {
        property string kind: "desktop"
        property color tone: "#8B98AD"
        width: 34
        height: 34
        onToneChanged: requestPaint()
        onKindChanged: requestPaint()
        onPaint: {
            const c = getContext("2d");
            c.reset();
            c.strokeStyle = tone;
            c.fillStyle = tone;
            c.lineWidth = 2.5;
            if (kind === "mobile") {
                c.strokeRect(10, 3, 14, 28);
                c.fillRect(15, 26, 4, 2);
            } else if (kind === "web") {
                c.beginPath();
                c.arc(17, 17, 13, 0, Math.PI * 2);
                c.moveTo(4, 17); c.lineTo(30, 17);
                c.moveTo(17, 4); c.bezierCurveTo(9, 10, 9, 24, 17, 30);
                c.moveTo(17, 4); c.bezierCurveTo(25, 10, 25, 24, 17, 30);
                c.stroke();
            } else {
                c.strokeRect(3, 5, 28, 19);
                c.fillRect(13, 26, 8, 2.5);
                c.fillRect(9, 29, 16, 2.5);
            }
        }
    }

    component ProgressLine: Rectangle {
        property real value: 0
        property color tone: accent.color
        height: 4
        color: "#1A2438"
        Rectangle {
            width: parent.width * Math.max(0, Math.min(1, parent.value))
            height: parent.height
            color: parent.tone
            Behavior on width { NumberAnimation { duration: 250 } }
        }
    }

    // The chat with one device (Text on its card, the notification's "Öppna chatten" – 3 Nov):
    // its own small window, messages from the service's chats.json (backend.chat), polled while open.
    component ChatWindow: Window {
        id: cw
        property string fingerprint
        property string fallbackAlias
        readonly property var st: JSON.parse(backend.status)
        readonly property var peer: (st.peers || []).find(p => p.fingerprint === fingerprint) || null
        readonly property string alias: peer ? peer.alias : (((st.chats || {})[fingerprint] || {}).alias || fallbackAlias || "Okänd")
        readonly property bool phone: !!peer && !peer.goblincakes
        readonly property color tone: peer && peer.goblincakes ? (peer.accent || accent.color) : "#8B98AD"
        property var messages: []
        property string raw: ""
        property string note: ""
        G.Zoom { id: cwZoom; win: cw; startW: 460; startH: 640 }
        G.V2Glass { id: cwGlass; on: win.glassOn; real: backend.realGlass; source: backend.glass }   // v2 in Levande: the glass, as the main window
        width: cwZoom.startWidth
        height: cwZoom.startHeight
        minimumWidth: cwZoom.px(360)
        minimumHeight: cwZoom.px(420)
        title: alias + " – GoblinShare"
        color: backend.realGlass ? "transparent" : "#07090D"   // real glass of its own, as the main window
        onVisibleChanged: if (visible) Qt.callLater(() => backend.glassFor(cw))

        function refresh() {
            const text = backend.chat(fingerprint, cw.visible && cw.active);
            if (text === raw) return;
            const atEnd = list.nearEnd() || !messages.length;
            const grew = JSON.parse(text);
            const mine = grew.length > messages.length && grew[grew.length - 1].dir === "out";
            const y = list.contentY;
            raw = text;
            messages = grew;   // a new model: the view resets and lays the bubbles out afterwards
            if (atEnd || mine) list.follow();
            else list.keepAt(y);
        }
        function show() {
            visible = true;
            raise();
            requestActivate();
            refresh();
            list.follow();
            input.forceActiveFocus();
        }
        function send() {
            const t = input.text;
            if (!t.trim()) return;
            backend.sendText(fingerprint, t);
            input.text = "";
            refresh();
        }
        function when(t) {
            const d = new Date(t * 1000), now = new Date();
            const hm = ("0" + d.getHours()).slice(-2) + ":" + ("0" + d.getMinutes()).slice(-2);
            if (d.toDateString() === now.toDateString()) return hm;
            const y = new Date(now.getTime() - 86400000);
            if (d.toDateString() === y.toDateString()) return "i går " + hm;
            return d.getDate() + "/" + (d.getMonth() + 1) + " " + hm;
        }
        // Plain text with clickable links (StyledText: only <a> and <br> from us)
        function linked(t, color) {
            const esc = t.replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;");
            const a = color ? '<a href="$1" style="color:' + color + '">$1</a>' : '<a href="$1">$1</a>';
            return esc.replace(/(https?:\/\/[^\s<]+[^\s<.,;:!?)"'])/g, a).replace(/\n/g, "<br>");
        }

        Timer { interval: 700; repeat: true; running: cw.visible; onTriggered: cw.refresh() }
        onActiveChanged: if (active) refresh()
        Timer { id: cwNoteTimer; interval: 3000; onTriggered: cw.note = "" }
        Connections {
            target: backend
            function onMessage(text) { if (cw.active) { cw.note = text; cwNoteTimer.restart(); } }
        }
        Shortcut { sequence: "Esc"; onActivated: cw.close() }

        Rectangle { // the device's colour
            id: strip
            anchors { left: parent.left; right: parent.right; top: parent.top }
            height: 4
            color: cw.tone
        }
        Item {
            id: cwHead
            anchors { left: parent.left; right: parent.right; top: strip.bottom }
            height: 76
            Row {
                anchors { left: parent.left; leftMargin: 20; verticalCenter: parent.verticalCenter }
                spacing: 12
                DeviceGlyph { anchors.verticalCenter: parent.verticalCenter; kind: cw.peer ? cw.peer.type : "desktop"; tone: cw.tone }
                Column {
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 3
                    Text {
                        width: cw.width - 20 - 34 - 12 - 150
                        text: cw.alias
                        color: "#E6ECF5"
                        font.family: "Chakra Petch"
                        font.weight: Font.DemiBold
                        font.pixelSize: 18
                        elide: Text.ElideRight
                    }
                    Text {
                        text: !cw.peer ? "Syns inte i nätverket just nu" : cw.phone ? "Telefon – kan bara ta emot" : "GOBLINCAKES"
                        color: !cw.peer ? "#5C6880" : cw.phone ? "#8B98AD" : cw.tone
                        font.family: "IBM Plex Sans"
                        font.pixelSize: G.Type.label
                    }
                }
            }
            FlatButton {
                anchors { right: parent.right; rightMargin: 20; verticalCenter: parent.verticalCenter }
                small: true
                danger: true
                visible: cw.messages.length > 0
                text: "Rensa chatten"
                onClicked: Qt.callLater(() => { backend.chatClear(cw.fingerprint); cw.refresh(); })
            }
            Rectangle { visible: !win.v2; anchors.left: parent.left; anchors.right: parent.right; anchors.bottom: parent.bottom; height: 1; color: "#1A2438" }
        }

        ListView {
            id: list
            anchors { left: parent.left; right: parent.right; top: cwHead.bottom; bottom: writeBox.top; bottomMargin: 12 }
            topMargin: 16
            bottomMargin: 4
            leftMargin: 16
            rightMargin: 20
            spacing: 10
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            model: cw.messages
            // New messages at the bottom (4 Nov, the user: they ended up below the view): the new
            // model resets the view and the bubbles' heights are known only once laid out, so for a
            // moment after a change the view goes to the end (or back where the user was reading).
            property real holdY: NaN
            function endY() { return Math.max(originY - topMargin, originY + contentHeight + bottomMargin - height); }
            function nearEnd() { return contentY >= endY() - 40; }
            function follow() { holdY = NaN; settleNow(); settle.restart(); }
            function keepAt(y) { holdY = y; contentY = y; settle.restart(); }
            function settleNow() {
                if (isNaN(holdY)) { positionViewAtEnd(); contentY = endY(); }   // the bubbles are made, then the exact end with the margin
                else contentY = holdY;
            }
            Timer { id: settle; interval: 400; onTriggered: list.settleNow() }
            onContentHeightChanged: if (settle.running) settleNow()
            onContentYChanged: if (settle.running && !isNaN(holdY) && contentY !== holdY) Qt.callLater(settleNow)
            FastWheel { flick: list }
            header: Note {
                visible: !cw.messages.length
                width: list.width - 36
                height: visible ? implicitHeight + 16 : 0
                horizontalAlignment: Text.AlignHCenter
                text: "Inga meddelanden än. Skriv nedan – Enter skickar, Shift+Enter ger ny rad."
            }
            delegate: Item {
                id: m
                required property var modelData
                readonly property bool out: modelData.dir === "out"
                readonly property bool failed: out && modelData.state !== "klart" && modelData.state !== "skickar"
                width: list.width - list.leftMargin - list.rightMargin
                height: bubble.height + stamp.height + 4
                Rectangle {
                    G.Light { hovered: !win.v2 && bubbleArea.containsMouse }
                    id: bubble
                    anchors { right: m.out ? parent.right : undefined; left: m.out ? undefined : parent.left }
                    width: Math.min(m.width * 0.8, body.implicitWidth + 28)
                    height: body.height + 20
                    color: m.out ? (m.failed ? "#3A1418" : accent.color) : win.tile("#0E1420", bubbleArea.containsMouse)
                    border.width: win.v2 || (m.out && !m.failed) ? 0 : 1
                    antialiasing: true   // a 1-unit border at 90–94 % is < 1 px: without this a side vanishes (22 Nov)
                    border.color: m.failed ? accent.error : bubbleArea.containsMouse ? "#2A3852" : "#1E2A40"
                    opacity: m.modelData.state === "skickar" ? 0.7 : 1
                    V2Edge { on: !m.out && bubbleArea.containsMouse }   // v2: under the mouse the accent line at the left
                    MouseArea { // click on the edge = copy all (the text itself: see below)
                        id: bubbleArea
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: backend.copyText(m.modelData.text)
                    }
                    Text { // only measures: the bubble's width as before (TextEdit has no unwrapped width)
                        id: measure
                        visible: false
                        width: Math.min(m.width * 0.8 - 28, implicitWidth)
                        text: body.text
                        textFormat: Text.StyledText
                        wrapMode: Text.Wrap
                        font: body.font
                    }
                    // The user (8 Nov): mark part of a message instead of copying all of it. Drag = select,
                    // the marked text is copied when the mouse stops (and Ctrl+C); a click = the whole message
                    // as before; links still open with a click.
                    TextEdit {
                        id: body
                        x: 14
                        y: 10
                        width: measure.width
                        text: cw.linked(m.modelData.text, m.out && !m.failed ? accent.on : accent.text)
                        textFormat: TextEdit.RichText
                        wrapMode: TextEdit.Wrap
                        readOnly: true
                        selectByMouse: true
                        persistentSelection: false
                        color: m.out && !m.failed ? accent.on : "#E6ECF5"
                        selectionColor: m.out && !m.failed ? "#0B1018" : accent.color
                        selectedTextColor: m.out && !m.failed ? "#E6ECF5" : accent.on
                        font.family: "IBM Plex Sans"
                        font.pixelSize: G.Type.body
                        onLinkActivated: link => Qt.openUrlExternally(link)
                        onSelectedTextChanged: if (selectedText !== "") copySel.restart()
                        Timer { id: copySel; interval: 350; onTriggered: if (body.selectedText !== "") backend.copyText(body.selectedText) }
                        TapHandler {
                            onTapped: if (body.selectedText === "" && body.hoveredLink === "") backend.copyText(m.modelData.text)
                        }
                        HoverHandler { cursorShape: body.hoveredLink !== "" ? Qt.PointingHandCursor : Qt.IBeamCursor }
                    }
                }
                Text {
                    id: stamp
                    anchors { top: bubble.bottom; topMargin: 4; right: m.out ? parent.right : undefined; left: m.out ? undefined : parent.left }
                    text: cw.when(m.modelData.t) + (!m.out ? "" : m.modelData.state === "skickar" ? " · skickar …"
                          : m.failed ? " · ✗ " + (m.modelData.why || "skickades inte") : " · ✓")
                    color: m.failed ? accent.errorBright : "#5C6880"
                    font.family: "IBM Plex Sans"
                    font.pixelSize: G.Type.meta
                }
            }
        }
        FlatScrollBar { flick: list }

        Rectangle {
            G.Light {}
            id: writeBox
            anchors { left: parent.left; right: parent.right; bottom: parent.bottom; margins: 16 }
            height: Math.min(140, Math.max(46, input.contentHeight + 24))
            color: win.v2 ? win.fieldTone : "#0B1018"
            border.width: win.v2 ? 0 : 1
            antialiasing: true   // a 1-unit border at 90–94 % is < 1 px: without this a side vanishes (22 Nov)
            border.color: input.activeFocus ? accent.color : "#2A3852"
            V2Edge { on: input.activeFocus }   // v2: writing = the accent line at the left, as the fields
            Flickable {
                id: inputFlick
                anchors { left: parent.left; leftMargin: 14; right: sendBtn.left; rightMargin: 10; top: parent.top; topMargin: 12; bottom: parent.bottom; bottomMargin: 12 }
                contentHeight: input.contentHeight
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                FastWheel { flick: inputFlick }
                TextEdit {
                    id: input
                    width: inputFlick.width
                    color: "#E6ECF5"
                    selectionColor: accent.color
                    font.family: "IBM Plex Sans"
                    font.pixelSize: G.Type.body
                    wrapMode: TextEdit.Wrap
                    selectByMouse: true
                    onCursorRectangleChanged: if (cursorRectangle.y + cursorRectangle.height > inputFlick.contentY + inputFlick.height)
                                                  inputFlick.contentY = cursorRectangle.y + cursorRectangle.height - inputFlick.height
                    Keys.onReturnPressed: e => {
                        if (e.modifiers & Qt.ShiftModifier) e.accepted = false;
                        else cw.send();
                    }
                    Keys.onEnterPressed: e => cw.send()
                }
                Text {
                    visible: !input.text && !input.activeFocus
                    text: cw.phone ? "Skriv till telefonen …" : "Skriv ett meddelande …"
                    color: "#5C6880"
                    font.family: "IBM Plex Sans"
                    font.pixelSize: G.Type.small
                }
            }
            FlatButton {
                id: sendBtn
                anchors { right: parent.right; rightMargin: 8; bottom: parent.bottom; bottomMargin: 8 }
                small: true
                primary: true
                text: "Skicka"
                enabledState: input.text.trim().length > 0
                onClicked: cw.send()
            }
        }

        Rectangle { // a short note (copied, errors)
            visible: cw.note !== ""
            anchors { horizontalCenter: parent.horizontalCenter; bottom: writeBox.top; bottomMargin: 14 }
            width: cwNote.implicitWidth + 32
            height: 34
            color: win.solid("#12203A")
            border.width: win.v2 ? 0 : 1
            antialiasing: true   // a 1-unit border at 90–94 % is < 1 px: without this a side vanishes (22 Nov)
            border.color: accent.color
            z: 3
            G.V2PopGlass { glass: cwGlass; on: win.glassOn && !backend.realGlass; tone: win.softColor; zoom: cwZoom.zoom }
            V2PopTop {}
            Text { id: cwNote; anchors.centerIn: parent; text: cw.note; color: "#E6ECF5"; font.family: "IBM Plex Sans"; font.pixelSize: 13 }
        }
    }

    // Everything below (G.Zoom scales the window's content)
    Item {
        id: stage
        anchors.fill: parent

        // ── Header (G.PageHeader: the buttons move under the title when narrow; norm 1) ──

        G.PageHeader {
            id: header
            anchors { left: parent.left; right: parent.right; top: parent.top }
            logo: iconUrl
            logoSize: 60
            topMargin: 26
            tabsGap: 15
            sideMargin: 48   // the norm's margin (40 until 22 Nov)
            title: "GOBLINSHARE"
            divider: !win.v2
            subtitle: !win.st.running ? (win.st.on || win.st.starting ? "Startar …" : "Avstängt – ingen på nätverket ser dig")
                    : win.st.error ? win.st.error
                    : win.st.paused ? "Pausad – inte på ett hemnät, ingen här ser dig"
                    : "Andra ser dig som " + win.st.alias + (win.st.addresses && win.st.addresses.length
                      ? " · " + win.st.addresses.join(", ") : " · inget nätverk")
            subtitleColor: win.st.error ? accent.errorBright : "#8B98AD"

            actions: Row {
                id: onRow
                spacing: 14
                FlatButton { // someone helps on this computer: a code to read out (4 Nov)
                    anchors.verticalCenter: parent.verticalCenter
                    visible: !!win.st.running && !win.help && !win.st.paused
                    text: win.st.sshBusy ? "Slår på …" : "Be om hjälp"
                    enabledState: !win.st.sshBusy
                    onClicked: { win.tab = "devices"; backend.helpStart(); }
                }
                FlatButton {
                    anchors.verticalCenter: parent.verticalCenter
                    visible: !!win.st.running && !win.st.paused
                    text: win.st.sweeping ? "Letar …" : "Leta igen"
                    enabledState: !win.st.sweeping
                    onClicked: backend.scan()
                }
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: "Synlig på nätverket"
                    color: "#8B98AD"
                    font.family: "IBM Plex Sans"
                    font.pixelSize: G.Type.small
                    leftPadding: 10
                }
                ToggleSwitch {
                    anchors.verticalCenter: parent.verticalCenter
                    on: !!win.st.running || !!win.st.on
                    onToggled: on ? backend.turnOff() : backend.turnOn()
                }
            }

            tabs: G.TabBar {
                width: parent.width
                gap: 32
                visible: !!win.st.running
                model: [{ "id": "devices", "label": "ENHETER" + (win.peers.length ? " (" + win.peers.length + ")" : "") },
                        { "id": "history", "label": "HISTORIK" },
                        { "id": "settings", "label": "INSTÄLLNINGAR" }]
                current: win.tab
                onSelected: id => win.tab = id
            }
        }

        // ── Off: what it is and the button ───────────────────────

        Column {
            visible: !win.st.running
            anchors { top: header.bottom; topMargin: 60; horizontalCenter: parent.horizontalCenter }
            width: Math.min(620, stage.width - 80)
            spacing: 18
            Text {
                text: "SKICKA FILER HEMMA"
                color: "#E6ECF5"
                font.family: "Chakra Petch"
                font.weight: Font.DemiBold
                font.pixelSize: 20
                font.letterSpacing: 2
            }
            Note {
                width: parent.width
                font.pixelSize: G.Type.tab
                text: "GoblinShare skickar filer, mappar och meddelanden direkt mellan datorerna i huset – utan konto, " +
                      "utan internet och krypterat. Andra GOBLINCAKES-datorer syns av sig själva. Telefoner (iPhone och " +
                      "Android) med den kostnadsfria appen LocalSend kan få filer härifrån.\n\n" +
                      "Bara andra GOBLINCAKES-datorer kan skicka hit – och inget tas emot utan att du säger ja " +
                      "(utom från datorer du själv litar på)."
            }
            FlatButton {
                primary: true
                text: win.st.on || win.st.starting ? "Startar …" : "Slå på GoblinShare"
                enabledState: !(win.st.on || win.st.starting)
                onClicked: backend.turnOn()
            }
            Note {
                visible: !!win.st.on && !win.st.running
                width: parent.width
                text: "Startar den inte? Kolla: journalctl --user -u goblincakes-share"
            }
        }

        // ── Devices ──────────────────────────────────────────────

        Flickable {
            id: devFlick
            visible: !!win.st.running && win.tab === "devices"
            anchors { top: header.bottom; left: parent.left; right: parent.right; bottom: parent.bottom }
            contentHeight: devCol.height + 60
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            FastWheel { flick: devFlick }

            Column {
                id: devCol
                x: G.Norm.pageX(devFlick.width, G.Norm.page)   // the centred page (norm 1)
                y: 28
                width: G.Norm.pageWidth(devFlick.width, G.Norm.page)
                spacing: 22

                // Not on a home network (a café, a hotel): paused until home again (22 Nov)
                Rectangle {
                    G.Light {}
                    visible: !!win.st.paused
                    width: parent.width
                    height: pausedText.implicitHeight + 40
                    color: win.tile("#0E1420", false)
                    border.width: win.v2 ? 0 : 1
                    antialiasing: true   // a 1-unit border at 90–94 % is < 1 px
                    border.color: accent.color
                    V2Edge { on: true }
                    Column {
                        id: pausedText
                        anchors { left: parent.left; leftMargin: 20; right: homeButton.left; rightMargin: 20; verticalCenter: parent.verticalCenter }
                        spacing: 6
                        Text {
                            text: "PAUSAD – INTE PÅ ETT HEMNÄT"
                            color: "#E6ECF5"
                            font.family: "Chakra Petch"
                            font.weight: Font.DemiBold
                            font.pixelSize: G.Type.body
                            font.letterSpacing: 1
                        }
                        Note {
                            width: parent.width
                            text: "Datorn är på ett nätverk som inte är hemma (till exempel ett kafé eller ett hotell). " +
                                  "Där syns GoblinShare inte och tar inte emot något – den startar av sig själv när du är hemma igen.\n" +
                                  "Är du hemma och har bytt router? Tryck på knappen."
                        }
                    }
                    FlatButton {
                        id: homeButton
                        anchors { right: parent.right; rightMargin: 16; verticalCenter: parent.verticalCenter }
                        text: "Det här är mitt hemnät"
                        onClicked: backend.homeHere()
                    }
                }

                // Files from Dolphin / goblin share skicka, waiting for a device
                Rectangle {
                    visible: win.staged.length > 0
                    width: parent.width
                    height: 64
                    color: accent.dim
                    border.width: win.v2 ? 0 : 1
                    antialiasing: true   // a 1-unit border at 90–94 % is < 1 px: without this a side vanishes (22 Nov)
                    border.color: accent.color
                    V2Edge { on: true }
                    Text {
                        anchors { left: parent.left; leftMargin: 20; right: stagedCancel.left; rightMargin: 20; verticalCenter: parent.verticalCenter }
                        text: "Att skicka – " + win.stagedText() + ". Klicka på den som ska få " + (win.staged.length === 1 ? "den." : "dem.")
                        color: "#E6ECF5"
                        font.family: "IBM Plex Sans"
                        font.pixelSize: G.Type.body
                        elide: Text.ElideRight
                    }
                    FlatButton {
                        id: stagedCancel
                        anchors { right: parent.right; rightMargin: 16; verticalCenter: parent.verticalCenter }
                        text: "Avbryt"
                        onClicked: backend.clearStaged()
                    }
                }

                // Orders to Kakan here: Starta when it suits (3 Nov)
                Column {
                    visible: win.orders.length > 0
                    width: parent.width
                    spacing: 10
                    SectionTitle { text: "BESTÄLLNINGAR" }
                    Repeater {
                        model: win.orders
                        Rectangle {
                            G.Light {}
                            id: ord
                            required property var modelData
                            readonly property bool busy: modelData.state === "pågår"
                            readonly property bool failed: modelData.state === "fel" || modelData.state === "ej skickad"
                            width: devCol.width
                            height: ordCol.height + 32
                            color: win.tile("#0E1420", false)
                            border.width: win.v2 ? 0 : 1
                            antialiasing: true   // a 1-unit border at 90–94 % is < 1 px: without this a side vanishes (22 Nov)
                            border.color: ord.modelData.state === "väntar" ? accent.color : "#1E2A40"
                            V2Edge { on: ord.modelData.state === "väntar" }
                            Column {
                                id: ordCol
                                anchors { left: parent.left; leftMargin: 22; right: ordButtons.left; rightMargin: 20; top: parent.top; topMargin: 16 }
                                spacing: 6
                                Text {
                                    text: "FRÅN " + ord.modelData.alias.toUpperCase() + "  ·  " + win.when(ord.modelData.t)
                                    color: accent.text
                                    font.family: "Chakra Petch"
                                    font.weight: Font.DemiBold
                                    font.pixelSize: G.Type.label
                                    font.letterSpacing: 1
                                }
                                Text {
                                    width: parent.width
                                    text: ord.modelData.text
                                    color: "#E6ECF5"
                                    font.family: "IBM Plex Sans"
                                    font.pixelSize: G.Type.tab
                                    wrapMode: Text.Wrap
                                    maximumLineCount: 4
                                    elide: Text.ElideRight
                                    textFormat: Text.PlainText
                                }
                                Note {
                                    width: parent.width
                                    text: ord.busy ? (ord.modelData.via === "chatgpt"
                                            ? "ChatGPT-appen är öppen med beställningen – tryck Enter där. Bilden skickas när den är klar."
                                            : "Goblin AI jobbar på den …")
                                        : ord.failed ? (ord.modelData.why || ord.modelData.state)
                                        : "Väntar – välj vem som gör den när det passar"
                                          + (win.st.chatgpt ? " (ChatGPT ritar bättre bilder)" : "")
                                    color: ord.failed ? accent.errorBright : "#8B98AD"
                                }
                            }
                            Row {
                                id: ordButtons
                                anchors { right: parent.right; rightMargin: 20; verticalCenter: parent.verticalCenter }
                                spacing: 10
                                FlatButton { visible: !ord.busy; text: "Ta bort"; onClicked: backend.forgetOrder(ord.modelData.id) }
                                FlatButton {
                                    visible: !ord.busy && ord.modelData.state === "ej skickad"
                                    primary: true
                                    text: "Skicka igen"
                                    onClicked: backend.startOrder(ord.modelData.id, "")
                                }
                                // Who does it (3 Nov, the user): the ChatGPT app for proper pictures, or Goblin AI here
                                FlatButton {
                                    visible: !ord.busy && ord.modelData.state !== "ej skickad" && !!win.st.chatgpt
                                    text: "ChatGPT"
                                    onClicked: backend.startOrder(ord.modelData.id, "chatgpt")
                                }
                                FlatButton {
                                    visible: !ord.busy && ord.modelData.state !== "ej skickad"
                                    primary: true
                                    text: "Goblin AI"
                                    onClicked: backend.startOrder(ord.modelData.id, "ai")
                                }
                            }
                        }
                    }
                }

                // Someone wants to send something
                Repeater {
                    model: win.requests
                    Rectangle {
                        id: req
                        required property var modelData
                        width: devCol.width
                        height: reqCol.height + 36
                        color: win.tile("#0E1420", false)
                        border.width: win.v2 ? 0 : 1
                        antialiasing: true   // a 1-unit border at 90–94 % is < 1 px: without this a side vanishes (22 Nov)
                        border.color: accent.color
                        V2Edge { on: true }
                        Column {
                            id: reqCol
                            anchors { left: parent.left; leftMargin: 22; right: reqButtons.left; rightMargin: 20; top: parent.top; topMargin: 18 }
                            spacing: 6
                            Text {
                                text: req.modelData.alias + " vill skicka " + (req.modelData.count === 1 ? req.modelData.files[0].name
                                      : win.plural(req.modelData.count, "fil", "filer")) + " (" + win.size(req.modelData.size) + ")"
                                color: "#E6ECF5"
                                font.family: "IBM Plex Sans"
                                font.weight: Font.Medium
                                font.pixelSize: G.Type.body
                                width: parent.width
                                elide: Text.ElideRight
                            }
                            Note {
                                width: parent.width
                                visible: req.modelData.count > 1
                                text: req.modelData.files.map(f => f.name).join(", ") + (req.modelData.count > req.modelData.files.length ? " …" : "")
                                maximumLineCount: 2
                                elide: Text.ElideRight
                            }
                            Note {
                                text: (req.modelData.model ? req.modelData.model + " · " : "") + "svara inom " + req.modelData.left + " s"
                                color: "#5C6880"
                            }
                        }
                        Row {
                            id: reqButtons
                            anchors { right: parent.right; rightMargin: 20; verticalCenter: parent.verticalCenter }
                            spacing: 10
                            FlatButton { text: "Neka"; onClicked: backend.answer(req.modelData.id, false) }
                            FlatButton { primary: true; text: "Ta emot"; onClicked: backend.answer(req.modelData.id, true) }
                        }
                    }
                }

                // Be om hjälp here: the code to read out, then who is in (4 Nov)
                Rectangle {
                    visible: !!win.help
                    width: devCol.width
                    height: helpCol.height + 40
                    color: win.tile("#0E1420", false)
                    border.width: win.v2 ? 0 : 1
                    antialiasing: true   // a 1-unit border at 90–94 % is < 1 px: without this a side vanishes (22 Nov)
                    border.color: accent.color
                    V2Edge { on: true }
                    Column {
                        id: helpCol
                        anchors { left: parent.left; leftMargin: 22; right: helpButtons.left; rightMargin: 20; top: parent.top; topMargin: 20 }
                        spacing: 8
                        SectionTitle { text: !win.help ? "" : win.help.state === "kod" ? "BE OM HJÄLP" : "HJÄLP PÅGÅR" }
                        Text {
                            visible: !!win.help && win.help.state === "kod"
                            text: win.help ? win.help.code.slice(0, 3) + " " + win.help.code.slice(3) : ""
                            color: accent.text
                            font.family: "Chakra Petch"
                            font.weight: Font.Bold
                            font.pixelSize: 44
                            font.letterSpacing: 6
                        }
                        Text {
                            width: parent.width
                            text: !win.help ? "" : win.help.state === "kod"
                                  ? "Läs upp koden för den som ska hjälpa dig. Hen trycker Terminal på din ruta i GoblinShare och skriver in den."
                                  : win.help.state === "ansluter" ? win.help.alias + " loggar in …"
                                  : win.help.alias + " är inne i din dator sedan " + win.when(win.help.since)
                            color: "#E6ECF5"
                            font.family: "IBM Plex Sans"
                            font.weight: Font.Medium
                            font.pixelSize: G.Type.body
                            wrapMode: Text.Wrap
                        }
                        Note {
                            width: parent.width
                            text: !win.help ? "" : win.help.state === "kod"
                                  ? "Koden gäller i " + win.mmss(win.help.left) + " och bara en gång. Utan den kommer ingen in."
                                  : "Hen kan köra kommandon i en terminal här tills hen stänger den – sedan behövs en ny kod. Avsluta = ut direkt."
                        }
                    }
                    Row {
                        id: helpButtons
                        anchors { right: parent.right; rightMargin: 20; verticalCenter: parent.verticalCenter }
                        FlatButton {
                            danger: !!win.help && win.help.state !== "kod"
                            text: !!win.help && win.help.state === "kod" ? "Avbryt" : "Avsluta"
                            onClicked: backend.helpStop()
                        }
                    }
                }

                // Sending and receiving right now (and just finished)
                Column {
                    visible: win.transfers.length > 0
                    width: parent.width
                    spacing: 10
                    SectionTitle { text: "PÅGÅR" }
                    Repeater {
                        model: win.transfers
                        Rectangle {
                            G.Light {}
                            id: tr
                            required property var modelData
                            readonly property bool active: modelData.state === "skickar" || modelData.state === "tar emot"
                                                           || modelData.state === "väntar på svar"
                            readonly property bool failed: modelData.state === "fel" || modelData.state === "nekad"
                                                           || modelData.state === "avbruten"
                            width: devCol.width
                            height: 66
                            color: win.tile("#0B1018", false)
                            border.width: win.v2 ? 0 : 1
                            antialiasing: true   // a 1-unit border at 90–94 % is < 1 px: without this a side vanishes (22 Nov)
                            border.color: "#1E2A40"
                            Column {
                                anchors { left: parent.left; leftMargin: 18; right: trButton.left; rightMargin: 18; verticalCenter: parent.verticalCenter }
                                spacing: 8
                                Row {
                                    width: parent.width
                                    spacing: 10
                                    Text {
                                        text: (tr.modelData.dir === "in" ? "Från " : "Till ") + tr.modelData.alias
                                        color: "#E6ECF5"
                                        font.family: "IBM Plex Sans"
                                        font.weight: Font.Medium
                                        font.pixelSize: G.Type.body
                                    }
                                    Text {
                                        width: parent.width - x - stateText.width - 20
                                        text: tr.modelData.count > 1 ? win.plural(tr.modelData.count, "fil", "filer") : tr.modelData.name
                                        color: "#8B98AD"
                                        font.family: "IBM Plex Sans"
                                        font.pixelSize: G.Type.body
                                        elide: Text.ElideMiddle
                                    }
                                    Text {
                                        id: stateText
                                        text: tr.modelData.why ? tr.modelData.why
                                            : tr.modelData.state === "väntar på svar" ? "väntar på att de tar emot …"
                                            : tr.active && tr.modelData.total ? win.size(tr.modelData.done) + " av " + win.size(tr.modelData.total)
                                            : tr.modelData.state
                                        color: tr.failed ? accent.errorBright : tr.modelData.state === "klart" ? "#3FB950" : "#8B98AD"
                                        font.family: "IBM Plex Sans"
                                        font.pixelSize: G.Type.small
                                    }
                                }
                                ProgressLine {
                                    width: parent.width
                                    value: tr.modelData.state === "klart" ? 1 : tr.modelData.total ? tr.modelData.done / tr.modelData.total : 0
                                    tone: tr.failed ? accent.error : tr.modelData.state === "klart" ? "#3FB950" : accent.color
                                }
                            }
                            FlatButton {
                                id: trButton
                                anchors { right: parent.right; rightMargin: 16; verticalCenter: parent.verticalCenter }
                                small: true
                                visible: tr.active || (tr.modelData.dir === "in" && tr.modelData.state === "klart")
                                text: tr.active ? "Avbryt" : "Öppna mappen"
                                danger: tr.active
                                onClicked: tr.active ? backend.cancel(tr.modelData.id) : backend.openPath(tr.modelData.folder)
                            }
                        }
                    }
                }

                SectionTitle { visible: !win.st.paused; text: win.staged.length ? "VEM SKA FÅ " + (win.staged.length === 1 ? "DEN" : "DEM") + "?" : "PÅ NÄTVERKET" }

                // No one found yet
                Rectangle {
                    G.Light {}
                    visible: win.peers.length === 0 && !win.st.paused
                    width: Math.min(parent.width, 760)   // a readable line, not the whole page (granskning #11, norm 1: löptext)
                    height: emptyCol.height + 48
                    color: win.tile("#0B1018", false)
                    border.width: win.v2 ? 0 : 1
                    antialiasing: true   // a 1-unit border at 90–94 % is < 1 px: without this a side vanishes (22 Nov)
                    border.color: "#1E2A40"
                    Column {
                        id: emptyCol
                        anchors { left: parent.left; right: parent.right; margins: 24; verticalCenter: parent.verticalCenter }
                        spacing: 10
                        Text {
                            text: win.st.sweeping ? "Letar efter enheter …" : "Inga enheter hittade än"
                            color: "#E6ECF5"
                            font.family: "IBM Plex Sans"
                            font.weight: Font.Medium
                            font.pixelSize: G.Type.body
                        }
                        Note {
                            width: parent.width
                            text: "Andra GOBLINCAKES-datorer syns när GoblinShare är påslaget där (Config → Program → System). " +
                                  "Telefoner: öppna appen LocalSend (App Store, Google Play) på samma wifi och tryck Leta igen – " +
                                  "de kan få filer härifrån. Gästnätverk i routern brukar stänga av att enheter ser varandra."
                        }
                    }
                }

                Flow {
                    width: parent.width
                    spacing: 16
                    Repeater {
                        model: win.peers
                        Rectangle {
                            G.Light { hovered: !win.v2 && cardArea.containsMouse }   // v2: the line at the left instead (recipe rule 3)
                            id: card
                            required property var modelData
                            readonly property color tone: modelData.goblincakes ? (modelData.accent || "#2F6FED") : "#8B98AD"
                            readonly property bool hot: cardArea.containsMouse || drop.containsDrag
                            width: modelData.goblincakes ? 310 : 236 // room for Beställ (3 Nov)
                            height: 186
                            color: win.v2 && (drop.containsDrag || (win.staged.length && cardArea.containsMouse)) ? accent.dim
                                 : win.tile(hot ? "#12203A" : "#0E1420", hot)
                            border.width: win.v2 ? 0 : drop.containsDrag || (win.staged.length && cardArea.containsMouse) ? 2 : 1
                            antialiasing: true   // a 1-unit border at 90–94 % is < 1 px: without this a side vanishes (22 Nov)
                            border.color: drop.containsDrag || (win.staged.length && cardArea.containsMouse) ? accent.color : "#1E2A40"

                            V2Edge { on: card.hot }   // v2: under the mouse or a drag – the accent line at the left
                            Rectangle { // the device's own accent colour (another GOBLINCAKES computer)
                                anchors { left: parent.left; right: parent.right; top: parent.top }
                                height: 4
                                color: card.modelData.goblincakes ? card.tone : "#1E2A40"
                            }
                            MouseArea {
                                id: cardArea
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: win.staged.length ? Qt.PointingHandCursor : Qt.ArrowCursor
                                onClicked: if (win.staged.length) backend.sendStaged(card.modelData.fingerprint)
                            }
                            DropArea {
                                id: drop
                                anchors.fill: parent
                                keys: ["text/uri-list"]
                                onDropped: d => {
                                    if (d.hasUrls) {
                                        backend.sendUrls(card.modelData.fingerprint, d.urls);
                                        d.acceptProposedAction();
                                    }
                                }
                            }
                            Column {
                                anchors { left: parent.left; right: parent.right; top: parent.top; margins: 18; topMargin: 22 }
                                spacing: 6
                                Row {
                                    spacing: 12
                                    DeviceGlyph { kind: card.modelData.type; tone: card.tone }
                                    Column {
                                        anchors.verticalCenter: parent.verticalCenter
                                        spacing: 2
                                        Text {
                                            width: 236 - 36 - 34 - 12
                                            text: card.modelData.alias
                                            color: "#E6ECF5"
                                            font.family: "Chakra Petch"
                                            font.weight: Font.DemiBold
                                            font.pixelSize: 17
                                            elide: Text.ElideRight
                                        }
                                        Text {
                                            width: 236 - 36 - 34 - 12
                                            text: win.kindText(card.modelData)
                                            color: card.modelData.goblincakes ? card.tone : "#8B98AD"
                                            font.family: "IBM Plex Sans"
                                            font.pixelSize: G.Type.label
                                            elide: Text.ElideRight
                                        }
                                    }
                                }
                                Text {
                                    topPadding: 4
                                    text: card.modelData.ip + (card.modelData.ago > 0 ? " · sedd för " + Math.round(card.modelData.ago / 60) + " min sedan" : "")
                                    color: "#5C6880"
                                    font.family: "IBM Plex Mono"
                                    font.pixelSize: G.Type.meta
                                }
                            }
                            // Drop / click hint, or the buttons
                            Text {
                                visible: drop.containsDrag || win.staged.length > 0
                                anchors { left: parent.left; leftMargin: 18; bottom: parent.bottom; bottomMargin: 54 }
                                text: drop.containsDrag ? "Släpp för att skicka" : "Klicka för att skicka hit"
                                color: accent.text
                                font.family: "IBM Plex Sans"
                                font.weight: Font.Medium
                                font.pixelSize: G.Type.small
                            }
                            Row {
                                visible: !win.staged.length && !drop.containsDrag
                                anchors { left: parent.left; leftMargin: 18; bottom: parent.bottom; bottomMargin: 50 }
                                spacing: 8
                                FlatButton { small: true; text: "Filer"; onClicked: backend.sendFiles(card.modelData.fingerprint) }
                                FlatButton { small: true; text: "Mapp"; onClicked: backend.sendFolder(card.modelData.fingerprint) }
                                FlatButton {
                                    id: textBtn
                                    readonly property int unread: (win.chats[card.modelData.fingerprint] || {}).unread || 0
                                    small: true
                                    text: "Text"
                                    onClicked: { const fp = card.modelData.fingerprint, alias = card.modelData.alias; Qt.callLater(() => win.openChat(fp, alias)); }
                                    Rectangle { // new messages
                                        visible: textBtn.unread > 0
                                        anchors { right: parent.right; rightMargin: -7; top: parent.top; topMargin: -7 }
                                        width: Math.max(18, unreadText.implicitWidth + 8)
                                        height: 18
                                        color: accent.color
                                        Text {
                                            id: unreadText
                                            anchors.centerIn: parent
                                            text: textBtn.unread > 99 ? "99+" : textBtn.unread
                                            color: accent.on
                                            font.family: "IBM Plex Sans"
                                            font.weight: Font.Bold
                                            font.pixelSize: G.Type.meta
                                        }
                                    }
                                }
                                FlatButton { // an order to the other computer's Kakan (only GOBLINCAKES)
                                    small: true
                                    visible: card.modelData.goblincakes
                                    text: "Beställ"
                                    onClicked: { win.ordering = true; win.textTo = card.modelData; textEdit.text = ""; textEdit.forceActiveFocus(); }
                                }
                            }
                            Row { // trusted: taken without asking (only GOBLINCAKES computers can send here)
                        visible: card.modelData.goblincakes
                                anchors { left: parent.left; leftMargin: 18; bottom: parent.bottom; bottomMargin: 16 }
                                spacing: 8
                                CheckSquare { anchors.verticalCenter: parent.verticalCenter; checked: card.modelData.trusted }
                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: "Ta emot utan att fråga"
                                    color: card.modelData.trusted ? "#E6ECF5" : "#8B98AD"
                                    font.family: "IBM Plex Sans"
                                    font.pixelSize: G.Type.small
                                }
                            }
                            MouseArea { // the trust row
                        visible: card.modelData.goblincakes
                                anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
                                height: 44
                                cursorShape: Qt.PointingHandCursor
                                onClicked: backend.trust(card.modelData.fingerprint, !card.modelData.trusted)
                            }
                            FlatButton { // a terminal there (ssh) – asks that computer the first time (4 Nov)
                                visible: card.modelData.goblincakes
                                anchors { right: parent.right; rightMargin: 14; bottom: parent.bottom; bottomMargin: 10 }
                                small: true
                                enabledState: card.modelData.sshState !== "väntar"
                                text: card.modelData.sshState === "väntar" ? "Ansluter …" : "Terminal"
                                onClicked: { const fp = card.modelData.fingerprint; Qt.callLater(() => backend.terminal(fp)); }
                            }
                        }
                    }
                }
                Note {
                    visible: win.peers.length > 0
                    width: parent.width
                    color: "#5C6880"
                    text: "Dra filer från Dolphin till en ruta, eller högerklicka på filer i Dolphin → Skicka med GoblinShare. " +
                          "Telefoner syns bara när LocalSend-appen är öppen, och kan bara ta emot – bara GOBLINCAKES-datorer kan skicka hit."
                }
            }
        }
        FlatScrollBar { flick: devFlick }

        // ── History ──────────────────────────────────────────────

        ListView {
            id: histList
            visible: !!win.st.running && win.tab === "history"
            x: G.Norm.pageX(stage.width, G.Norm.page)   // the centred page (norm 1)
            width: G.Norm.pageWidth(stage.width, G.Norm.page)
            anchors { top: header.bottom; topMargin: 24; bottom: parent.bottom; bottomMargin: 20 }
            model: win.history
            spacing: 8
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            FastWheel { flick: histList }
            header: Item {
                width: histList.width
                height: win.history.length ? 52 : 120
                Note {
                    visible: !win.history.length
                    anchors.verticalCenter: parent.verticalCenter
                    text: "Inget skickat eller mottaget än."
                    font.pixelSize: G.Type.body
                }
                Row {
                    visible: win.history.length > 0
                    anchors { right: parent.right; rightMargin: 12; top: parent.top }
                    spacing: 10
                    FlatButton { text: "Öppna mappen"; onClicked: backend.openPath(win.st.folder) }
                    FlatButton { text: "Rensa historiken"; danger: true; onClicked: backend.clearHistory() }
                }
            }
            delegate: Rectangle {
                G.Light {}
                id: h
                required property var modelData
                readonly property bool isText: modelData.kind === "text" || modelData.kind === "order"
                readonly property bool failed: modelData.state !== "klart"
                width: histList.width - 14
                height: hCol.height + 28
                color: win.tile("#0B1018", false)
                border.width: win.v2 ? 0 : 1
                antialiasing: true   // a 1-unit border at 90–94 % is < 1 px: without this a side vanishes (22 Nov)
                border.color: "#1E2A40"
                Column {
                    id: hCol
                    anchors { left: parent.left; leftMargin: 18; right: hButtons.left; rightMargin: 18; verticalCenter: parent.verticalCenter }
                    spacing: 6
                    Row {
                        spacing: 10
                        Text {
                            text: (h.modelData.dir === "in" ? "FRÅN " : "TILL ") + h.modelData.alias.toUpperCase()
                            color: h.modelData.dir === "in" ? accent.text : "#E6ECF5"
                            font.family: "Chakra Petch"
                            font.weight: Font.DemiBold
                            font.pixelSize: G.Type.label
                            font.letterSpacing: 1
                        }
                        Text {
                            text: win.when(h.modelData.t) + (h.modelData.kind === "order" ? " · beställning" : h.isText ? " · meddelande" : " · " + (h.modelData.count === 1 ? win.size(h.modelData.size)
                                  : win.plural(h.modelData.count, "fil", "filer") + ", " + win.size(h.modelData.size)))
                                  + (h.failed ? " · " + (h.modelData.why || h.modelData.state) : "")
                            color: h.failed ? accent.errorBright : "#5C6880"
                            font.family: "IBM Plex Sans"
                            font.pixelSize: G.Type.label
                        }
                    }
                    Text {
                        width: parent.width
                        text: h.isText ? h.modelData.text : (h.modelData.files || []).join(", ")
                        color: "#C9D3E3"
                        font.family: "IBM Plex Sans"
                        font.pixelSize: G.Type.small
                        wrapMode: Text.Wrap
                        maximumLineCount: h.isText ? 6 : 2
                        elide: Text.ElideRight
                        textFormat: Text.PlainText
                    }
                }
                Row {
                    id: hButtons
                    anchors { right: parent.right; rightMargin: 14; verticalCenter: parent.verticalCenter }
                    spacing: 8
                    FlatButton {
                        small: true
                        visible: h.isText
                        text: "Kopiera"
                        onClicked: backend.copyText(h.modelData.text)
                    }
                    FlatButton {
                        small: true
                        visible: !h.isText && h.modelData.dir === "in" && (h.modelData.paths || []).length > 0
                        text: h.modelData.count === 1 ? "Öppna" : "Visa"
                        onClicked: h.modelData.count === 1 ? backend.openPath(h.modelData.paths[0]) : backend.showFile(h.modelData.paths[0])
                    }
                    FlatButton {
                        small: true
                        text: "Ta bort"
                        onClicked: backend.forget(h.modelData.t)
                    }
                }
            }
        }
        FlatScrollBar { flick: histList }

        // ── Settings ─────────────────────────────────────────────

        Flickable {
            id: setFlick
            visible: !!win.st.running && win.tab === "settings"
            anchors { top: header.bottom; left: parent.left; right: parent.right; bottom: parent.bottom }
            contentHeight: setCol.height + 60
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            FastWheel { flick: setFlick }
            Column {
                id: setCol
                x: G.Norm.pageX(setFlick.width, G.Norm.page)   // the page's left edge, at most 760 wide
                y: 28
                width: Math.min(760, G.Norm.pageWidth(setFlick.width, G.Norm.page))
                spacing: 14

                SectionTitle { text: "DITT NAMN" }
                Note { width: parent.width; text: "Det här ser de andra – på sina GOBLINCAKES-datorer och i LocalSend-appen." }
                Row {
                    spacing: 10
                    FlatField {
                        id: aliasField
                        width: 320
                        hint: win.st.alias || ""
                        Component.onCompleted: text = win.st.aliasSet ? win.st.alias : ""
                        onAccepted: backend.setAlias(text)
                    }
                    FlatButton { text: "Spara"; primary: true; onClicked: { backend.setAlias(aliasField.text); win.note = "Namnet sparat"; noteTimer.restart(); } }
                }

                Item { width: 1; height: 14 }
                SectionTitle { text: "MOTTAGNA FILER" }
                Note { width: parent.width; text: "Hamnar här. Mappar kommer med sina undermappar; en fil med samma namn som en som redan finns får (2) efter namnet." }
                Row {
                    spacing: 10
                    Rectangle {
                        width: Math.min(460, setCol.width - 260)
                        height: 34
                        color: win.v2 ? win.fieldTone : "#07090D"
                        border.width: win.v2 ? 0 : 1
                        antialiasing: true   // a 1-unit border at 90–94 % is < 1 px: without this a side vanishes (22 Nov)
                        border.color: "#2A3852"
                        Text {
                            anchors { fill: parent; leftMargin: 12; rightMargin: 12 }
                            verticalAlignment: Text.AlignVCenter
                            text: win.st.folder || ""
                            color: "#C9D3E3"
                            font.family: "IBM Plex Mono"
                            font.pixelSize: G.Type.meta
                            elide: Text.ElideMiddle
                        }
                    }
                    FlatButton { text: "Välj …"; onClicked: backend.chooseFolder() }
                    FlatButton { visible: !!win.st.folderSet; text: "Standard"; onClicked: backend.resetFolder() }
                }

                Item { width: 1; height: 14 }
                SectionTitle { text: "BETRODDA ENHETER" }
                Note {
                    width: parent.width
                    text: "Från dem tas filer emot direkt, utan fråga. Kryssa i \"Ta emot utan att fråga\" på en enhet under Enheter."
                }
                Repeater {
                    model: win.peers.filter(p => p.trusted).concat(win.st.trustedAway || [])
                    Row {
                        id: trustRow
                        required property var modelData
                        spacing: 14
                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            width: 260
                            text: trustRow.modelData.alias + (trustRow.modelData.ip ? "" : "  (inte här nu)")
                            color: "#E6ECF5"
                            font.family: "IBM Plex Sans"
                            font.pixelSize: G.Type.body
                            elide: Text.ElideRight
                        }
                        FlatButton { small: true; text: "Sluta lita på"; onClicked: backend.trust(trustRow.modelData.fingerprint, false) }
                    }
                }

                Item { width: 1; height: 14 }
                SectionTitle { text: "HJÄLP VIA TERMINAL" }
                Row {
                    spacing: 14
                    ToggleSwitch {
                        anchors.verticalCenter: parent.verticalCenter
                        on: !!win.ssh.allowed
                        enabledState: !win.st.sshBusy
                        onToggled: backend.setSshAllowed(!win.ssh.allowed)
                    }
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: win.st.sshBusy ? "Ändrar … (skriv lösenordet)" : "Tillåt hjälp via terminal på den här datorn"
                        color: "#E6ECF5"
                        font.family: "IBM Plex Sans"
                        font.pixelSize: G.Type.body
                    }
                }
                Note {
                    width: parent.width
                    text: "När du behöver hjälp med datorn: tryck Be om hjälp (överst) och läs upp koden som visas. Den som hjälper " +
                          "dig trycker Terminal på din ruta och skriver in koden – sedan kan hen köra kommandon här så länge hens " +
                          "terminal är öppen. Varje gång behövs en ny kod; utan den kommer ingen in. Bara från hemnätverket, aldrig " +
                          "med lösenord och aldrig som administratör. Av = SSH stängs av igen."
                }
                Note {
                    visible: (win.ssh.paired || []).length > 0
                    width: parent.width
                    text: "Datorer du har hjälpt – medan din terminal till dem är öppen fungerar kommandot bredvid i vilken terminal " +
                          "som helst, också åt Claude Code:"
                }
                Repeater {
                    model: win.ssh.paired || []
                    Row {
                        id: pairRow
                        required property var modelData
                        spacing: 14
                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            width: 200
                            text: pairRow.modelData.alias + (pairRow.modelData.here ? "" : "  (inte här nu)")
                            color: "#E6ECF5"
                            font.family: "IBM Plex Sans"
                            font.pixelSize: G.Type.body
                            elide: Text.ElideRight
                        }
                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            width: 260
                            text: "ssh " + pairRow.modelData.host + " <kommando>"
                            color: accent.text
                            font.family: "IBM Plex Mono"
                            font.pixelSize: G.Type.small
                            elide: Text.ElideRight
                        }
                        FlatButton { small: true; text: "Glöm"; onClicked: backend.sshForget(pairRow.modelData.fingerprint) }
                    }
                }

                Item { width: 1; height: 14 }
                SectionTitle { text: "TELEFONER OCH ANDRA DATORER" }
                Note {
                    width: parent.width
                    text: "GoblinShare talar samma språk som LocalSend (gratis, öppen källkod): med LocalSend på telefonen (App Store, " +
                          "Google Play) syns den här när appen är öppen, och du kan skicka filer och text dit. Det som LocalSend " +
                          "försöker skicka hit nekas direkt – bara andra GOBLINCAKES-datorer med GoblinShare kan skicka till dig. " +
                          "Allt går direkt i hemnätverket, krypterat (HTTPS), aldrig via internet."
                }
                Note {
                    width: parent.width
                    color: "#5C6880"
                    font.family: "IBM Plex Mono"
                    font.pixelSize: G.Type.meta
                    text: "port " + win.st.port + " (TCP + UDP) · " + (win.st.protocol || "").toUpperCase() + " · fingeravtryck " +
                          (win.st.fingerprint || "").slice(0, 16) + "…"
                }
                Item { width: 1; height: 14 }
                FlatButton { text: "Stäng av GoblinShare"; danger: true; onClicked: backend.turnOff() }
            }
        }
        FlatScrollBar { flick: setFlick }

        // ── Terminal: the code the other computer shows (4 Nov) ──

        Rectangle {
            anchors.fill: parent
            visible: !!win.codeTo
            color: "#C007090D"
            z: 11
            MouseArea { anchors.fill: parent; onClicked: win.codeTo = null }
            Rectangle {
                V2PopGlass {}
                G.Light {}
                V2PopTop {}
                anchors.centerIn: parent
                width: Math.min(520, stage.width - 80)
                height: codeCol.height + 48
                color: win.solid("#0E1420")
                border.width: win.v2 ? 0 : 1
                antialiasing: true   // a 1-unit border at 90–94 % is < 1 px: without this a side vanishes (22 Nov)
                border.color: "#1E2A40"
                MouseArea { anchors.fill: parent }
                Column {
                    id: codeCol
                    anchors { left: parent.left; right: parent.right; top: parent.top; margins: 24 }
                    spacing: 14
                    SectionTitle { text: "TERMINAL PÅ " + (win.codeTo ? win.codeTo.alias.toUpperCase() : "") }
                    Note {
                        width: parent.width
                        text: "Be " + (win.codeTo ? win.codeTo.alias : "") + " trycka Be om hjälp i GoblinShare och läsa upp koden som visas där."
                    }
                    FlatField {
                        id: codeField
                        width: 220
                        hint: "123 456"
                        field.font.family: "IBM Plex Mono"
                        field.font.pixelSize: 20
                        field.inputMethodHints: Qt.ImhDigitsOnly
                        onAccepted: if (win.codeTo && text.replace(/\D/g, "").length === 6) backend.connectWithCode(win.codeTo.fingerprint, text)
                    }
                    Note {
                        visible: win.codeWhy !== ""
                        width: parent.width
                        text: win.codeWhy
                        color: accent.errorBright
                    }
                    Row {
                        anchors.right: parent.right
                        spacing: 10
                        FlatButton { text: "Avbryt"; onClicked: win.codeTo = null }
                        FlatButton {
                            primary: true
                            text: win.codeTo && (win.peers.find(p => p.fingerprint === win.codeTo.fingerprint) || {}).sshState === "väntar" ? "Ansluter …" : "Anslut"
                            enabledState: codeField.text.replace(/\D/g, "").length === 6
                            onClicked: backend.connectWithCode(win.codeTo.fingerprint, codeField.text)
                        }
                    }
                }
            }
        }

        // ── Writing a message ────────────────────────────────────

        Rectangle {
            anchors.fill: parent
            visible: !!win.textTo
            color: "#C007090D"
            z: 10
            MouseArea { anchors.fill: parent; onClicked: win.textTo = null }
            Rectangle {
                V2PopGlass {}
                G.Light {}
                V2PopTop {}
                anchors.centerIn: parent
                width: Math.min(560, stage.width - 80)
                height: textCol.height + 48
                color: win.solid("#0E1420")
                border.width: win.v2 ? 0 : 1
                antialiasing: true   // a 1-unit border at 90–94 % is < 1 px: without this a side vanishes (22 Nov)
                border.color: "#1E2A40"
                MouseArea { anchors.fill: parent }
                Column {
                    id: textCol
                    anchors { left: parent.left; right: parent.right; top: parent.top; margins: 24 }
                    spacing: 14
                    SectionTitle { text: (win.ordering ? "BESTÄLLNING TILL " : "MEDDELANDE TILL ") + (win.textTo ? win.textTo.alias.toUpperCase() : "") }
                    Rectangle {
                        width: parent.width
                        height: 150
                        color: win.v2 ? win.fieldTone : "#07090D"
                        border.width: win.v2 ? 0 : 1
                        antialiasing: true   // a 1-unit border at 90–94 % is < 1 px: without this a side vanishes (22 Nov)
                        border.color: textEdit.activeFocus ? accent.color : "#2A3852"
                        V2Edge { on: textEdit.activeFocus }   // v2: writing = the accent line at the left, as the fields
                        Flickable {
                            id: textFlick
                            anchors { fill: parent; margins: 12 }
                            contentHeight: textEdit.contentHeight
                            clip: true
                            boundsBehavior: Flickable.StopAtBounds
                            FastWheel { flick: textFlick }
                            TextEdit {
                                id: textEdit
                                width: textFlick.width
                                color: "#E6ECF5"
                                selectionColor: accent.color
                                font.family: "IBM Plex Sans"
                                font.pixelSize: G.Type.body
                                wrapMode: TextEdit.Wrap
                                selectByMouse: true
                                Keys.onReturnPressed: e => {
                                    if (e.modifiers & Qt.ControlModifier) {
                                        win.sendWritten();
                                    } else {
                                        e.accepted = false;
                                    }
                                }
                            }
                        }
                    }
                    Note {
                        text: win.ordering
                            ? "Vad ska Goblin AI på " + (win.textTo ? win.textTo.alias : "") + " göra? T.ex. \"en bild på en katt i rustning, tecknad\". "
                              + "Hen får en notis och startar den när det passar – bilden eller svaret kommer hit av sig själv. Ctrl+Enter skickar."
                            : "En länk, en adress, en kod – kommer fram som ett meddelande som kan kopieras. Ctrl+Enter skickar."
                        width: parent.width
                    }
                    Row {
                        anchors.right: parent.right
                        spacing: 10
                        FlatButton { text: "Avbryt"; onClicked: win.textTo = null }
                        FlatButton {
                            primary: true
                            text: "Skicka"
                            enabledState: textEdit.text.trim().length > 0
                            onClicked: win.sendWritten()
                        }
                    }
                }
            }
        }

        // A short note at the bottom (copied, errors)
        Rectangle {
            visible: win.note !== ""
            anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: 24 }
            width: noteText.implicitWidth + 40
            height: 40
            color: win.solid("#12203A")
            border.width: win.v2 ? 0 : 1
            antialiasing: true   // a 1-unit border at 90–94 % is < 1 px: without this a side vanishes (22 Nov)
            border.color: accent.color
            z: 11
            V2PopGlass {}
            V2PopTop {}
            Text {
                id: noteText
                anchors.centerIn: parent
                text: win.note
                color: "#E6ECF5"
                font.family: "IBM Plex Sans"
                font.pixelSize: G.Type.body
            }
        }
    }
}
