// Goblin AI's TERMINAL tab (1 Nov): xterm.js (terminal/index.html) in a web view, the shells in ptyterm.py.
// Its own file, loaded by Main.qml's Loader the first time the tab opens – without QtWebEngine the rest
// of the window still works.
import QtQuick
import QtWebEngine
import QtWebChannel

Item {
    id: root
    // Goblin AI v2 on the glass (5 Dec): the terminal clear on the glass (no box – the user 5 Dec) – Main.qml's win, read once
    readonly property bool glass: typeof win !== "undefined" && !!win && win.glassOn === true
    // The page waits for the glass (5 Dec): a cold start (the dashboard's Claude Code i Goblin AI) loaded the page
    // before backend.glass was made – no &bg, a black terminal. v2 + Levande: wait for the picture, at most 2 s.
    readonly property bool wantGlass: typeof win !== "undefined" && !!win && win.v2 === true
                                      && typeof look !== "undefined" && !!look && look.living === true
    property bool glassWaitOver: false
    readonly property bool pageGo: !wantGlass || glass || glassWaitOver
    Timer { interval: 2000; running: !root.pageGo; onTriggered: root.glassWaitOver = true }
    onPageGoChanged: if (pageGo) web.go()
    // The intro (5 Dec, the user: "gc os figur som rullar in i mitten av skärmen … och stannar i rätt"): the logo
    // rolls in whenever the terminal first loads – ~2 s, then it fades and the terminal comes in
    readonly property string introText: typeof win !== "undefined" && !!win ? (win.termIntro || "") : ""
    property bool pageReady: false
    property bool introDone: introText === ""
    // termHold (16 Dec): Claude Code/Codex is being updated first – the box stays up with its text
    readonly property bool showTerm: pageReady && introDone && !(typeof win !== "undefined" && !!win && win.termHold)
    function show(sid) { web.runJavaScript("show(" + sid + ")"); web.forceActiveFocus(); }
    function focusWeb() { web.forceActiveFocus(); }
    function focusTerminal() { web.forceActiveFocus(); web.runJavaScript("focusCurrent()"); }

    WebChannel {
        id: channel
        Component.onCompleted: registerObject("terms", terminals)
    }
    WebEngineView {
        id: web
        // Main.qml's zoomRoot enlarges everything 1–1.3× as a picture: the web view would be stretched (blurry,
        // half-redrawn rows on the real screen 1 Nov). Undone here – one pixel per pixel, the text bigger instead.
        width: root.width * zoomRoot.zoom
        height: root.height * zoomRoot.zoom
        scale: 1 / zoomRoot.zoom
        transformOrigin: Item.TopLeft
        backgroundColor: root.glass ? "transparent" : "#0B1018"
        webChannel: channel
        settings.focusOnNavigationEnabled: true
        opacity: root.showTerm ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: 260 } }
        // Set once (go()): a reload would lose the tabs' screens (the shells live on in ptyterm.py)
        Component.onCompleted: if (root.pageGo) go()
        function go() {
            if (url.toString() !== "")
                return;
            url = Qt.resolvedUrl("terminal/index.html") + "?accent=" + encodeURIComponent(accent.color)
                                     + "&accentText=" + encodeURIComponent(accent.text)
                                     + "&size=" + Math.round(13 * zoomRoot.zoom)
                                     + (root.glass ? "&bg=" + encodeURIComponent("rgba(11,16,24,0)") : "");   // v2: clear, as the box round it (no frame)
        }
        onContextMenuRequested: request => request.accepted = true  // the page's own right click (copy/paste)
        onNewWindowRequested: request => Qt.openUrlExternally(request.requestedUrl)
        onNavigationRequested: request => {
            if (request.url.toString().indexOf("terminal/index.html") < 0) {  // never leave the page
                request.reject();
                Qt.openUrlExternally(request.url);
            }
        }
        onLoadingChanged: info => {
            if (info.status === WebEngineLoadingInfo.LoadSucceededStatus) {
                root.pageReady = true;
                root.focusTerminal();
            } else if (info.status === WebEngineLoadingInfo.LoadFailedStatus) {
                root.pageReady = true;
            }
        }
    }
    Item {
        id: intro
        anchors.fill: parent
        visible: opacity > 0
        clip: true   // it rolls in from the terminal's own edge, not over the side menu
        opacity: root.showTerm || root.introText === "" ? 0 : 1
        Behavior on opacity { NumberAnimation { duration: 260 } }
        readonly property int size: 96
        Image {
            id: introLogo
            source: typeof logoUrl !== "undefined" ? logoUrl : ""
            width: intro.size; height: intro.size
            sourceSize: Qt.size(intro.size * 2, intro.size * 2)
            fillMode: Image.PreserveAspectFit
            smooth: true
            y: (intro.height - height) / 2 - 18
            x: -width
            transformOrigin: Item.Center
        }
        Text {
            anchors { horizontalCenter: parent.horizontalCenter; top: introLogo.bottom; topMargin: 16 }
            text: root.introText
            color: "#E6ECF5"
            font.pixelSize: 14
            opacity: 0
            NumberAnimation on opacity { running: root.introText !== ""; from: 0; to: 0.75; duration: 400 }
        }
        SequentialAnimation {   // in from the left, rolling a ball's turns, stops upright with a small rock
            running: root.introText !== ""
            ParallelAnimation {
                NumberAnimation { target: introLogo; property: "x"; from: -intro.size; to: (intro.width - intro.size) / 2
                                  duration: 1300; easing.type: Easing.OutCubic }
                NumberAnimation { target: introLogo; property: "rotation"
                                  from: -360 * Math.max(1, Math.round((intro.width / 2 + intro.size) / (Math.PI * intro.size)))
                                  to: 0; duration: 1300; easing.type: Easing.OutCubic }
            }
            NumberAnimation { target: introLogo; property: "rotation"; to: 8; duration: 110; easing.type: Easing.OutQuad }
            NumberAnimation { target: introLogo; property: "rotation"; to: -4; duration: 130; easing.type: Easing.InOutQuad }
            NumberAnimation { target: introLogo; property: "rotation"; to: 0; duration: 120; easing.type: Easing.InOutQuad }
            PauseAnimation { duration: 340 }
            ScriptAction { script: root.introDone = true }
        }
    }
}
