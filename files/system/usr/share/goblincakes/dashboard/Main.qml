// GOBLINCAKES Dashboard – step 1–3 (10 Nov): the open programs at the top, the own programs at the bottom,
// the frames of the view (SPEL, JOBB, … – chosen in Config → Dashboard) to the left and right with KVOT and
// SPELAS NU always at the bottom, and in the middle every program (type = search) or what was pressed in a
// frame. The data comes from goblin-dashboard (backend.get(key) = JSON).
import QtQuick
import "parts"   // the pieces and the middle views (shared with MainV2.qml, Dashboard v2 step 1)
import "../qml/Goblin" as G
import QtQuick.Window
import QtQuick.Shapes
import QtQuick.Effects

DashWindow {   // parts/DashWindow.qml: the data, the helpers and the timers (shared with MainV2.qml)
    G.Backdrop {}   // Stil: Levande – the soft background (qml/Goblin)
    id: win
    title: "GOBLINCAKES Dashboard"
    color: "#07090D"
    // Drawn at 94 % × the screen factor (a 1440p screen ≈ 17 % bigger), full screen so never growing
    // (docs/ux/norm.md 2, 22 Nov – before QT_SCALE_FACTOR 0.9: the same pixels on every screen)
    G.Zoom { id: zoomer; win: win; growing: false }

    query: search.text
    claudeWanted: visible && (mid === "claude" || currentView.left.concat(currentView.right).indexOf("claude") >= 0)
    // The views: [{name, left: [frame ids], right: [frame ids], mid}] and the one shown
    readonly property var views: JSON.parse(backend.views)
    readonly property var currentView: views[backend.view] || ({ "left": [], "right": [] })
    function frameComponent(id) {
        return ({ "projects": projectsFrame, "system": systemFrame, "wow": wowFrame, "cs2": cs2Frame,
                  "builds": buildsFrame, "reports": reportsFrame, "claude": claudeFrame, "addons": addonsFrame,
                  "wowinfo": wowinfoFrame })[id] || null;
    }
    // A frame is shown only when it has something to show (projects and the system always have)
    function shows(id) {
        return id === "projects" || id === "system" || id === "claude" || id === "wowinfo" ? true
             : id === "wow" ? (wow.players || []).length > 0
             : id === "cs2" ? !!cs2.count
             : id === "builds" ? !!builds.builder && (builds.rows || []).length > 0
             : id === "reports" ? (reports.rows || []).length > 0
             : id === "addons" ? !!wowup.installed : false;
    }
    property bool adding: false        // + in PROJEKT: the folder chooser over the middle (11 Nov)

    function showApps() { backend.setMid("apps"); search.forceActiveFocus(); }
    // Esc: one step at a time – the small box/menu, the search, the middle, and last the dashboard itself
    onBackWanted: {
        if (winMenu)
            winMenu = null;
        else if (box !== "")
            box = "";
        else if (adding)
            adding = false;
        else if (backend.tray !== "")
            backend.closeTray();
        else if (search.text !== "")
            search.text = "";
        else if (mid !== backend.startMid)
            backend.startMid === "claude" ? backend.setMid("claude") : showApps();   // back to where it opens
        else
            win.hide();
    }
    // (DashWindow counts the openings and tells the backend; here the small boxes close and the search empties)
    onVisibleChanged: {
        winMenu = null;
        box = "";
        adding = false;
        if (visible) {
            search.text = "";
            search.forceActiveFocus();
        }
    }


    // ── Pieces (same as GOBLINCAKES Config) ──────────────────



    // A column of frames (left or right): each frame as tall as it needs, PROJEKT takes the room that is left and
    // scrolls in itself (11 Nov – before, the whole column scrolled). The column itself scrolls only when even
    // that does not fit.
    component FrameColumn: Flickable {
        id: fc
        property var frames: []
        property int firstOrder: 0         // where its frames come in the dashboard's opening (G.Rise)
        // the frames' own heights, PROJEKT left out
        readonly property real framesHeight: {
            let h = 0;
            for (let i = 0; i < fcRepeater.count; i++) {
                const l = fcRepeater.itemAt(i);
                if (l && l.item && l.modelData !== "projects")
                    h += l.item.implicitHeight;
            }
            return h;
        }
        // 16 between the frames – less (down to 6) when that makes them fit, so the column doesn't scroll a few
        // pixels and cut the last frame's bottom edge (22 Nov, the user). PROJEKT takes the room that is left anyway.
        readonly property bool hasProjects: frames.indexOf("projects") >= 0
        readonly property real gap: hasProjects || fcRepeater.count < 2 ? 16
            : Math.max(6, Math.min(16, (height - framesHeight) / (fcRepeater.count - 1)))
        readonly property real fixed: framesHeight + Math.max(0, fcRepeater.count - 1) * gap
        contentHeight: fcColumn.implicitHeight
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        interactive: contentHeight > height + 1
        Column {
            id: fcColumn
            width: fc.width
            spacing: fc.gap
            Repeater {
                id: fcRepeater
                model: fc.frames
                Loader {
                    required property string modelData
                    width: fcColumn.width
                    height: !item ? 0
                          : modelData === "projects" ? Math.max(item.minHeight, Math.min(item.implicitHeight, fc.height - fc.fixed))
                          : item.implicitHeight
                    sourceComponent: win.frameComponent(modelData)
                    required property int index
                    G.Rise { order: fc.firstOrder + index; trigger: win.opened }
                }
            }
        }
        FastWheel { dash: win; flick: fc }
    }













    // ── At the top: the open programs ─────────────────────────
    Rectangle {
        id: topBar
        width: parent.width
        height: 112
        color: "#05070A"
        z: 3
        Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: "#1A2438" }

        Column {
            id: brand
            x: 24
            anchors.verticalCenter: parent.verticalCenter
            width: Math.max(300, trayRow.implicitWidth)
            spacing: 8
            Row {
                spacing: 10
                Image { source: logoUrl; width: 32; height: 32; sourceSize: Qt.size(64, 64) }
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: "GOBLINCAKES"
                    color: "#E6ECF5"
                    font.family: "Chakra Petch"
                    font.weight: Font.Bold
                    font.pixelSize: 20
                    font.letterSpacing: 3
                }
            }
            TrayIcons { id: trayRow; win: dash }   // parts/TrayIcons.qml
        }

        Heading {
            id: openLabel
            anchors { left: brand.right; leftMargin: 20; verticalCenter: parent.verticalCenter }
            text: "ÖPPNA PROGRAM"
            font.pixelSize: G.Type.small
        }
        OpenList {   // parts/OpenList.qml
            id: openList
            win: dash
            menuLayer: zoomer.layer
            anchors { left: openLabel.right; leftMargin: 20; right: customizeButton.left; rightMargin: 20; verticalCenter: parent.verticalCenter }
            height: 44
        }
        // Anpassa: Config → Dashboard (the views, what each frame shows, the programs at the bottom)
        Rectangle {
            id: customizeButton
            anchors { right: batteryRow.visible ? batteryRow.left : clockBox.left; rightMargin: 20; verticalCenter: parent.verticalCenter }
            width: customizeRow.implicitWidth + 28
            height: 44
            color: customizeArea.containsMouse ? "#1A2438" : "transparent"
            border.width: 1
            antialiasing: true   // a 1-unit border at 90–94 % is < 1 px: without this a side vanishes (22 Nov)
            border.color: "#1E2A40"
            Row {
                id: customizeRow
                anchors.centerIn: parent
                spacing: 8
                Glyph {
                    anchors.verticalCenter: parent.verticalCenter
                    scale: 0.7
                    path: "M4 6h10M18 6h2M4 12h4M12 12h8M4 18h12M14 4h4v4h-4zM8 10h4v4H8zM16 16h4v4h-4z"
                    stroke: "#8B98AD"
                }
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: "Anpassa"
                    color: customizeArea.containsMouse ? "#E6ECF5" : "#8B98AD"
                    font.family: "IBM Plex Sans"
                    font.pixelSize: G.Type.small
                }
            }
            MouseArea {
                id: customizeArea
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: backend.customize()
            }
        }
        // The mouse's battery (and the keyboard's, controller's, headset's) – 11 Nov, the user: "vår musladdnings widget
        // synlig i dashboard med"; the same reading and colours as the desktop row: orange under 50 %, red at 10 % and below
        Row {
            id: batteryRow
            anchors { right: clockBox.left; rightMargin: 24; verticalCenter: parent.verticalCenter }
            visible: win.batteries.length > 0
            spacing: 18
            readonly property var paths: ({
                "mouse": "M6 3h12v18H6z M12 3v6",
                "keyboard": "M2 6h20v12H2z M6 10h1 M10 10h1 M14 10h1 M18 10h1 M7 14h10",
                "gaming-input": "M2 8h20v10H2z M7 11v4 M5 13h4 M15 12h1 M18 14h1",
                "headset": "M4 15v-3a8 8 0 0 1 16 0v3 M3 14h4v6H3z M17 14h4v6h-4z",
                "headphones": "M4 15v-3a8 8 0 0 1 16 0v3 M3 14h4v6H3z M17 14h4v6h-4z",
                "speakers": "M6 3h12v18H6z M10 8h4 M12 13a2 2 0 1 0 0.01 0"
            })
            Repeater {
                model: win.batteries
                Row {
                    id: battery
                    required property var modelData
                    readonly property color tone: modelData.percent <= 10 ? "#E5484D" : modelData.percent < 50 ? "#D9822B" : "#C3CCDA"
                    spacing: 7
                    Glyph {
                        anchors.verticalCenter: parent.verticalCenter
                        path: batteryRow.paths[battery.modelData.kind] || batteryRow.paths["mouse"]
                        stroke: battery.tone
                    }
                    Column {
                        anchors.verticalCenter: parent.verticalCenter
                        G.Count {
                            value: battery.modelData.percent
                            suffix: battery.modelData.charging ? " % ⚡" : " %"
                            color: battery.tone
                            font.family: "IBM Plex Mono"
                            font.pixelSize: G.Type.small
                        }
                        Text {
                            width: Math.min(implicitWidth, 120)
                            elide: Text.ElideRight
                            text: battery.modelData.name || ""
                            color: "#5C6880"
                            font.family: "IBM Plex Sans"
                            font.pixelSize: G.Type.meta
                        }
                    }
                }
            }
        }
        Column {
            id: clockBox
            anchors { right: parent.right; rightMargin: 24; verticalCenter: parent.verticalCenter }
            G.RollText {   // Stil: Levande – the digits roll at a new minute
                anchors.right: parent.right
                text: Qt.formatTime(win.now, "HH:mm")
                color: "#E6ECF5"
                font.family: "Chakra Petch"
                font.weight: Font.DemiBold
                font.pixelSize: 22
            }
            Text {
                anchors.right: parent.right
                text: win.now.toLocaleDateString(Qt.locale("sv_SE"), "dddd d MMMM")
                color: "#8B98AD"
                font.family: "IBM Plex Sans"
                font.pixelSize: G.Type.label
            }
        }
    }

    // The small box behind a system tray icon (parts/TrayPanel.qml)
    TrayPanel { id: trayPanel; win: dash; x: 24; y: topBar.height - 6; z: 5 }

    // KVOT: the small box behind its icon (parts/QuotaPanel.qml)
    QuotaPanel { id: quotaPanel; win: dash; x: 24; y: topBar.height - 6; z: 5 }

    // ── The frames: each view (Config → Dashboard) picks which ones it shows, left and right ──
    // A frame with nothing to show is left out (win.shows), and the dashboard grows the middle instead.
    // PROJEKT (11 Nov): + next to the heading opens the dashboard's own folder chooser, every project is in the
    // list (scrolls in the frame when the column has no more room – FrameColumn), ✕ on a row takes it out
    Component {
        id: projectsFrame
        Frame {
            id: projFrame
            width: parent.width
            readonly property int rowHeight: 56
            readonly property real listHeight: win.projects.length ? win.projects.length * (rowHeight + 6) - 6 : 40
            implicitHeight: 16 + 30 + 10 + listHeight + 16
            readonly property real minHeight: 16 + 30 + 10 + Math.min(listHeight, 2 * (rowHeight + 6) - 6) + 16
            Item {
                id: projHead
                x: 16
                y: 16
                width: parent.width - 32
                height: 30
                Heading { anchors.verticalCenter: parent.verticalCenter; text: "PROJEKT" }
                Rectangle {
                    anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                    width: 30
                    height: 30
                    color: win.adding ? accent.dim : addArea.containsMouse ? "#1A2438" : "transparent"
                    border.width: 1
                    antialiasing: true   // a 1-unit border at 90–94 % is < 1 px: without this a side vanishes (22 Nov)
                    border.color: win.adding || addArea.containsMouse ? accent.color : "#1E2A40"
                    Glyph {
                        anchors.centerIn: parent
                        scale: 0.7
                        path: "M12 5v14M5 12h14"
                        stroke: addArea.containsMouse || win.adding ? "#E6ECF5" : "#8B98AD"
                    }
                    MouseArea {
                        id: addArea
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            win.adding = !win.adding;
                            if (win.adding)
                                backend.browse("");
                        }
                    }
                }
            }
            Text {
                x: 16
                y: 56
                width: parent.width - 32
                visible: win.projects.length === 0
                wrapMode: Text.WordWrap
                text: "Inga projekt ännu – tryck på + för att lägga till en mapp"
                color: "#5C6880"
                font.family: "IBM Plex Sans"
                font.pixelSize: G.Type.small
            }
            ListView {
                id: projList
                x: 16
                y: 56
                width: parent.width - 32
                height: parent.height - 56 - 16
                clip: true
                spacing: 6
                boundsBehavior: Flickable.StopAtBounds
                model: win.projects
                delegate: Rectangle {
                    G.Light {}
                    required property var modelData
                    readonly property bool on: win.midProject === modelData.path
                    readonly property bool hovered: projArea.containsMouse || removeArea.containsMouse
                    width: projList.width - (projBar.visible ? 12 : 0)
                    height: projFrame.rowHeight
                    color: on || hovered ? "#12203A" : "#0E1420"
                    border.width: on ? 2 : 1
                    antialiasing: true   // a 1-unit border at 90–94 % is < 1 px: without this a side vanishes (22 Nov)
                    border.color: on ? accent.color : "#1E2A40"
                    opacity: modelData.exists ? 1 : 0.5
                    Glyph {
                        x: 12
                        anchors.verticalCenter: parent.verticalCenter
                        path: "M3 6h7l2 3h9v10H3z"
                        stroke: "#8B98AD"
                    }
                    Column {
                        anchors { left: parent.left; leftMargin: 48; right: parent.right; rightMargin: 36; verticalCenter: parent.verticalCenter }
                        spacing: 2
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
                            elide: Text.ElideMiddle
                            text: !modelData.exists ? "mappen finns inte längre"
                                  : modelData.short + (modelData.changed ? " · " + modelData.changed + " ändrade" : "")
                            color: "#8B98AD"
                            font.family: "IBM Plex Mono"
                            font.pixelSize: G.Type.meta
                        }
                    }
                    MouseArea {
                        id: projArea
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: { win.adding = false; backend.setMid("project:" + modelData.path); }
                    }
                    // ✕: out of the list (the folder and its files are not touched)
                    Text {
                        anchors { right: parent.right; rightMargin: 12; verticalCenter: parent.verticalCenter }
                        visible: parent.hovered
                        text: "✕"
                        color: removeArea.containsMouse ? accent.errorBright : "#8B98AD"
                        font.pixelSize: G.Type.small
                        MouseArea {
                            id: removeArea
                            anchors.fill: parent
                            anchors.margins: -8
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: backend.removeProject(modelData.path)
                        }
                    }
                }
                FastWheel { dash: win; flick: projList }
            }
            FlatScrollBar { id: projBar; flick: projList }
        }
    }
    Component {
        id: systemFrame
        Frame {
            width: parent.width
            implicitHeight: systemColumn.implicitHeight + 32
            color: win.mid === "system" ? "#0E1420" : "#0B1018"
            border.color: win.mid === "system" ? accent.color : "#1E2A40"
            Column {
                id: systemColumn
                x: 16
                y: 16
                width: parent.width - 32
                spacing: 2
                Heading { text: "SYSTEM"; bottomPadding: 8 }
                Repeater {
                    // DISK only in the middle (press SYSTEM) – 11 Nov, the user's wish
                    model: (win.system.rows || []).filter(r => r.id !== "disk")
                    Item {
                        required property var modelData
                        width: systemColumn.width
                        height: 40
                        Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: "#1A2438" }
                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: modelData.k
                            color: "#E6ECF5"
                            font.family: "IBM Plex Sans"
                            font.pixelSize: G.Type.small
                        }
                        Meter {
                            x: 56
                            anchors.verticalCenter: parent.verticalCenter
                            width: parent.width - 56 - 84
                            percent: modelData.p
                            warn: modelData.warn
                        }
                        Text {
                            anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                            text: modelData.v
                            color: "#C3CCDA"
                            font.family: "IBM Plex Mono"
                            font.pixelSize: G.Type.meta
                        }
                    }
                }
            }
            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: backend.setMid(win.mid === "system" ? "apps" : "system")
            }
        }
    }
    Component {
        id: wowFrame
        Frame {
            width: parent.width
            implicitHeight: wowColumn.implicitHeight + 32
            Column {
                id: wowColumn
                x: 16
                y: 16
                width: parent.width - 32
                spacing: 8
                Heading { text: "WOW STATS"; bottomPadding: 4 }
                SideCard {
                    visible: !!win.wow.raid
                    on: win.mid === "raid"
                    title: "Senaste raiden"
                    live: !!(win.wow.raid && win.wow.raid.live)
                    line: win.wow.raid ? win.wow.raid.short + " · " + win.wow.raid.difficulty + " · "
                                         + win.wow.raid.killed + "/" + win.wow.raid.bosses.length + " bossar" : ""
                    onClicked: backend.setMid("raid")
                }
                Text {
                    topPadding: 6
                    text: "KARAKTÄRER"
                    color: "#8B98AD"
                    font.family: "IBM Plex Sans"
                    font.pixelSize: G.Type.meta
                    font.letterSpacing: 1
                }
                Repeater {
                    model: (win.wow.players || []).slice(0, 3)
                    SideCard {
                        required property var modelData
                        big: true
                        on: win.midChar === modelData.player
                        title: modelData.name
                        titleColor: win.classColors[modelData["class"]] || "#E6ECF5"
                        line: [modelData.spec, modelData["class"], modelData.realm].filter(t => t).join(" · ")
                        // ilvl (Blizzard's when there is a key – it follows the gear, GoblinRecorder's the last fight) + M+ score
                        readonly property var bz: (win.blizzard.chars || {})[modelData.player] || ({})
                        readonly property var ilvl: bz.ilvl || modelData.ilvl
                        readonly property var score: (bz.mplus || {}).score
                        side: (ilvl ? "ilvl <b><font color='#E6ECF5'>" + ilvl + "</font></b>" : "")
                              + (score ? (ilvl ? "  " : "") + "M+ <b><font color='" + (bz.mplus.color || "#E6ECF5") + "'>" + score + "</font></b>" : "")
                        onClicked: backend.setMid("char:" + modelData.player)
                    }
                }
            }
        }
    }
    // WOW-LÄGET (18 Nov, Blizzard's API): the WoW Token's price + Köp token (Blizzard's shop in the browser – the
    // game's own shop is a web page that often fails under Proton), the weekly reset and the realms' status
    Component {
        id: wowinfoFrame
        Frame {
            id: infoFrame
            width: parent.width
            implicitHeight: infoColumn.implicitHeight + 32
            readonly property var w: win.blizzard.world || ({})
            Column {
                id: infoColumn
                x: 16
                y: 16
                width: parent.width - 32
                spacing: 10
                Heading { text: "WOW-LÄGET" + (infoFrame.w.region ? " · " + infoFrame.w.region : "") }
                Text {
                    visible: !win.blizzard.configured
                    width: parent.width
                    wrapMode: Text.WordWrap
                    text: "Token-priset, veckoreset och realmstatus kommer från Blizzard – lägg in en gratis nyckel i Config → Dashboard."
                    color: "#8B98AD"
                    font.family: "IBM Plex Sans"
                    font.pixelSize: G.Type.small
                }
                FlatButton { visible: !win.blizzard.configured; text: "Anpassa …"; onClicked: backend.customize() }
                Row {
                    visible: !!win.blizzard.configured
                    width: parent.width
                    spacing: 8
                    Tile {
                        width: (parent.width - 8) / 2
                        value: infoFrame.w.token ? Number(infoFrame.w.token).toLocaleString(Qt.locale("sv_SE"), "f", 0) + " g" : "–"
                        label: "WOW TOKEN"
                    }
                    Tile {
                        width: (parent.width - 8) / 2
                        value: infoFrame.w.resetText || "–"
                        label: "VECKORESET OM"
                    }
                }
                Repeater {
                    model: win.blizzard.configured ? (infoFrame.w.realms || []) : []
                    Row {
                        required property var modelData
                        width: infoColumn.width
                        spacing: 8
                        Rectangle {
                            anchors.verticalCenter: parent.verticalCenter
                            width: 8
                            height: 8
                            color: modelData.up === true ? "#3BD16F" : modelData.up === false ? "#F06B6B" : "#5C6880"
                        }
                        Text {
                            width: parent.width - 16
                            elide: Text.ElideRight
                            text: modelData.name + "  <font color='#8B98AD'>" + modelData.text + "</font>"
                            textFormat: Text.StyledText
                            color: "#E6ECF5"
                            font.family: "IBM Plex Sans"
                            font.pixelSize: G.Type.small
                        }
                    }
                }
                Text {
                    visible: !!win.blizzard.configured && !!infoFrame.w.why
                    width: parent.width
                    wrapMode: Text.WordWrap
                    text: "Blizzard: " + (infoFrame.w.why || "")
                    color: "#8B98AD"
                    font.family: "IBM Plex Sans"
                    font.pixelSize: G.Type.small
                }
                Text {
                    visible: !!win.blizzard.configured && !infoFrame.w.at
                    text: "Hämtar från Blizzard …"
                    color: "#8B98AD"
                    font.family: "IBM Plex Sans"
                    font.pixelSize: G.Type.small
                }
                FlatButton {
                    visible: !!win.blizzard.configured
                    width: parent.width
                    text: "Köp token i Blizzards butik"
                    onClicked: backend.openUrl(infoFrame.w.shop || "https://shop.battle.net/family/world-of-warcraft")
                }
            }
        }
    }
    Component {
        id: cs2Frame
        Frame {
            width: parent.width
            implicitHeight: csColumn.implicitHeight + 32
            Column {
                id: csColumn
                x: 16
                y: 16
                width: parent.width - 32
                spacing: 10
                Heading { text: "CS2 STATS" }
                Rectangle {
                    G.Light { hovered: csArea.containsMouse }
                    width: parent.width
                    height: csInner.implicitHeight + 20
                    color: win.mid === "cs2" || csArea.containsMouse ? "#12203A" : "#0E1420"
                    border.width: win.mid === "cs2" ? 2 : 1
                    antialiasing: true   // a 1-unit border at 90–94 % is < 1 px: without this a side vanishes (22 Nov)
                    border.color: win.mid === "cs2" ? accent.color : "#1E2A40"
                    Column {
                        id: csInner
                        x: 12
                        y: 10
                        width: parent.width - 24
                        spacing: 6
                        Text {
                            text: "Senaste " + (win.cs2.count || 0) + " matcherna"
                            color: "#E6ECF5"
                            font.family: "IBM Plex Sans"
                            font.weight: Font.DemiBold
                            font.pixelSize: G.Type.body
                        }
                        Text {
                            text: win.cs2.count ? win.cs2.wins + " vinster, " + win.cs2.losses + " förluster · K/D "
                                                  + win.cs2.avg.kd + " · ADR " + win.cs2.avg.adr : ""
                            color: "#8B98AD"
                            font.family: "IBM Plex Sans"
                            font.pixelSize: G.Type.small
                        }
                        Row {
                            spacing: 4
                            Repeater {
                                model: win.cs2.form || []
                                Rectangle { required property string modelData; width: 18; height: 8; color: win.resultColor(modelData) }
                            }
                        }
                    }
                    MouseArea {
                        id: csArea
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: backend.setMid("cs2")
                    }
                }
            }
        }
    }
    Component {
        id: buildsFrame
        Frame {
            width: parent.width
            implicitHeight: buildColumn.implicitHeight + 32
            Column {
                id: buildColumn
                x: 16
                y: 16
                width: parent.width - 32
                spacing: 10
                Heading { text: "BYGGEN" }
                Rectangle {
                    G.Light { hovered: buildArea.containsMouse }
                    width: parent.width
                    height: buildInner.implicitHeight + 20
                    color: win.mid === "builds" || buildArea.containsMouse ? "#12203A" : "#0E1420"
                    border.width: win.mid === "builds" ? 2 : 1
                    antialiasing: true   // a 1-unit border at 90–94 % is < 1 px: without this a side vanishes (22 Nov)
                    border.color: win.mid === "builds" ? accent.color : "#1E2A40"
                    Column {
                        id: buildInner
                        x: 12
                        y: 10
                        width: parent.width - 24
                        spacing: 6
                        G.LiveTag {   // a build is running
                            visible: (win.builds.last || {}).kind === "run"
                        }
                        Text {
                            readonly property var last: win.builds.last || ({})
                            text: "Senaste bygget " + (last.state || "")
                            color: win.resultColor(last.kind) === "#8B98AD" ? "#E6ECF5" : win.resultColor(last.kind)
                            font.family: "IBM Plex Sans"
                            font.weight: Font.DemiBold
                            font.pixelSize: G.Type.body
                        }
                        Text {
                            width: parent.width
                            elide: Text.ElideRight
                            text: win.builds.last ? win.builds.last.when + " · " + win.builds.last.length
                                                    + ((win.builds.repos || 1) > 1 ? " · " + win.builds.last.repoName : "") : ""
                            color: "#8B98AD"
                            font.family: "IBM Plex Sans"
                            font.pixelSize: G.Type.small
                        }
                        Row {
                            spacing: 4
                            Repeater {
                                model: (win.builds.rows || []).slice().reverse()
                                Rectangle { required property var modelData; width: 18; height: 8; color: win.resultColor(modelData.kind) }
                            }
                        }
                    }
                    MouseArea {
                        id: buildArea
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: backend.setMid("builds")
                    }
                }
            }
        }
    }
    Component {
        id: reportsFrame
        Frame {
            width: parent.width
            implicitHeight: kakanColumn.implicitHeight + 32
            Column {
                id: kakanColumn
                x: 16
                y: 16
                width: parent.width - 32
                spacing: 10
                Heading { text: win.ai.toUpperCase() }
                SideCard {
                    on: win.mid === "reports"
                    title: win.reports.new ? win.reports.new + (win.reports.new === 1 ? " ny rapport" : " nya rapporter") : "Rapporter"
                    line: (win.reports.rows || []).length ? "senast: " + win.reports.rows[0].title : ""
                    onClicked: backend.setMid("reports")
                }
            }
        }
    }

    Component {
        id: claudeFrame
        Frame {
            width: parent.width
            implicitHeight: claudeColumn.implicitHeight + 32
            Column {
                id: claudeColumn
                x: 16
                y: 16
                width: parent.width - 32
                spacing: 10
                Heading { text: "AI-KARTAN" }
                SideCard {
                    on: win.mid === "claude"
                    live: !!win.claude.busy
                    title: win.claude.none ? "Ingen session ännu"
                         : ({ claude: "Claude Code", codex: "Codex", kakan: win.ai })[win.claude.tool] + (win.claude.tool !== "kakan" && win.claude.folder ? " · " + win.claude.folder : "")
                    line: win.claude.none ? "Claude Code, Codex eller " + win.ai + " när de jobbar" : (win.claude.now || "")
                    side: win.claude.context ? "kontext " + win.claude.context + " %" : ""
                    onClicked: backend.setMid(win.mid === "claude" ? "apps" : "claude")
                }
            }
        }
    }

    // TILLÄGG (GoblinUp, 18 Nov): WowUp's updates – press = GoblinUp in the middle
    Component {
        id: addonsFrame
        Frame {
            width: parent.width
            implicitHeight: addonsColumn.implicitHeight + 32
            Column {
                id: addonsColumn
                x: 16
                y: 16
                width: parent.width - 32
                spacing: 10
                Heading { text: "TILLÄGG" }
                SideCard {
                    readonly property var withUpdates: win.upClients.filter(c => c.updates > 0)
                    on: win.mid === "goblinup"
                    live: win.upBusy
                    title: win.wowup.updates ? win.wowup.updates + (win.wowup.updates === 1 ? " uppdatering finns" : " uppdateringar finns")
                         : win.wowup.clients ? "Allt uppdaterat" : "GoblinUp"
                    line: win.wowup.game ? "WoW körs – WowUp vilar"
                        : withUpdates.length ? withUpdates.map(c => c.rows.filter(r => r.update).map(r => r.name).join(", ") + " · " + c.name).join(" · ")
                        : win.upClients.map(c => c.name + " " + c.rows.length).join(" · ")
                    onClicked: backend.setMid(win.mid === "goblinup" ? "apps" : "goblinup")
                }
            }
        }
    }

    // ── The middle part ───────────────────────────────────────
    Item {
        id: body
        anchors { top: topBar.bottom; bottom: bottomBar.top; left: parent.left; right: parent.right
                  topMargin: 20; bottomMargin: 16; leftMargin: 24; rightMargin: 24 }

        // Left: the view's frames (PROJEKT, SYSTEM, …) – PROJEKT takes the room that is left and scrolls in itself
        // (11 Nov); KVOT is an icon at the top now
        Item {
            id: leftCol
            readonly property var frames: win.currentView.left.filter(f => win.shows(f))
            visible: frames.length > 0
            width: visible ? 300 : 0     // nothing chosen to the left: the middle gets the room
            height: parent.height

            FrameColumn {
                id: leftFlick
                anchors.fill: parent
                frames: leftCol.frames
            }
        }

        // The middle: every program (type = search), or what was pressed in a frame
        Rectangle {
            G.Light {}
            id: middle
            anchors { left: leftCol.right; leftMargin: leftCol.visible ? 16 : 0; right: rightCol.left; rightMargin: 16
                      top: parent.top; bottom: viewStrip.visible ? viewStrip.top : parent.bottom }
            // Stil: Levande (step 5): the frames glide up one at a time when the dashboard opens – left, middle, right
            G.Rise { order: leftCol.frames.length; trigger: win.opened }
            color: "#0E1420"
            border.width: 1
            antialiasing: true   // a 1-unit border at 90–94 % is < 1 px: without this a side vanishes (22 Nov)
            border.color: "#1E2A40"
            clip: true

            // ── + in PROJEKT: the dashboard's own folder chooser (11 Nov – the system's folder dialog over the
            // full-screen dashboard added nothing). Over everything else in the middle; Esc/Avbryt closes it.
            Rectangle {
                id: addView
                visible: win.adding
                anchors.fill: parent
                anchors.margins: 1
                z: 20
                color: "#0E1420"
                readonly property var b: win.browse
                onVisibleChanged: visible ? forceActiveFocus() : search.forceActiveFocus()
                Keys.onEscapePressed: win.back()
                Keys.onReturnPressed: if (b.path && !b.added) { win.adding = false; backend.addProject(b.path); }
                Keys.onPressed: event => {
                    if (event.key === Qt.Key_Backspace && b.parent) {
                        backend.browse(b.parent);
                        event.accepted = true;
                    }
                }
                MouseArea { anchors.fill: parent }   // a press here is not a press on the view under it
                Column {
                    id: addHead
                    x: 28
                    y: 22
                    width: parent.width - 56
                    spacing: 6
                    BigTitle { text: "LÄGG TILL PROJEKT" }
                    SubTitle {
                        width: parent.width
                        wrapMode: Text.WordWrap
                        text: "Välj en mapp. Samma lista som PROJEKT → MAPPAR i Goblin AI – mappen och filerna rörs inte."
                    }
                    Item { width: 1; height: 8 }
                    // The Git folders in the home folder that are not in the list yet: one press adds
                    Heading {
                        visible: (addView.b.suggest || []).length > 0
                        text: "GIT-MAPPAR I HEMMAPPEN"
                        font.pixelSize: G.Type.small
                    }
                    Flow {
                        visible: (addView.b.suggest || []).length > 0
                        width: parent.width
                        spacing: 8
                        Repeater {
                            model: addView.b.suggest || []
                            Rectangle {
                                G.Light { hovered: suggestArea.containsMouse }
                                required property var modelData
                                width: suggestText.implicitWidth + 28
                                height: 38
                                color: suggestArea.containsMouse ? accent.dim : "#0B1018"
                                border.width: 1
                                antialiasing: true   // a 1-unit border at 90–94 % is < 1 px: without this a side vanishes (22 Nov)
                                border.color: suggestArea.containsMouse ? accent.color : "#1E2A40"
                                Text {
                                    id: suggestText
                                    anchors.centerIn: parent
                                    text: "+ " + modelData.name
                                    color: "#E6ECF5"
                                    font.family: "IBM Plex Sans"
                                    font.pixelSize: G.Type.body
                                }
                                MouseArea {
                                    id: suggestArea
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: { win.adding = false; backend.addProject(modelData.path); }
                                }
                            }
                        }
                    }
                    Item { width: 1; height: 8; visible: (addView.b.suggest || []).length > 0 }
                    // Where the chooser is: up, the folder, and Lägg till
                    Item {
                        width: parent.width
                        height: 44
                        FlatButton {
                            id: upButton
                            anchors.verticalCenter: parent.verticalCenter
                            visible: !!addView.b.parent
                            width: visible ? 96 : 0
                            height: 36
                            text: "↑ Upp"
                            onClicked: backend.browse(addView.b.parent)
                        }
                        Text {
                            anchors { left: upButton.right; leftMargin: upButton.visible ? 14 : 0; right: addButtons.left
                                      rightMargin: 14; verticalCenter: parent.verticalCenter }
                            elide: Text.ElideMiddle
                            text: addView.b.short || ""
                            color: "#E6ECF5"
                            font.family: "IBM Plex Mono"
                            font.pixelSize: G.Type.body
                        }
                        Row {
                            id: addButtons
                            anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                            spacing: 8
                            FlatButton {
                                visible: !!addView.b.path && !addView.b.added
                                primary: true
                                height: 36
                                text: "Lägg till den här mappen"
                                onClicked: { win.adding = false; backend.addProject(addView.b.path); }
                            }
                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                visible: !!addView.b.added
                                rightPadding: 8
                                text: "Finns redan i listan"
                                color: "#8B98AD"
                                font.family: "IBM Plex Sans"
                                font.pixelSize: G.Type.small
                            }
                            FlatButton {
                                height: 36
                                text: "Avbryt  (Esc)"
                                onClicked: win.adding = false
                            }
                        }
                    }
                }
                // The folders in it: press = go in
                ListView {
                    id: dirList
                    anchors { top: addHead.bottom; topMargin: 10; left: parent.left; right: parent.right; bottom: parent.bottom
                              leftMargin: 28; rightMargin: 20; bottomMargin: 16 }
                    clip: true
                    boundsBehavior: Flickable.StopAtBounds
                    model: addView.b.dirs || []
                    onModelChanged: contentY = 0
                    delegate: Rectangle {
                        required property var modelData
                        width: dirList.width - 12
                        height: 42
                        color: dirArea.containsMouse ? "#12203A" : "transparent"
                        Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: "#1A2438" }
                        Glyph {
                            x: 10
                            anchors.verticalCenter: parent.verticalCenter
                            scale: 0.8
                            path: "M3 6h7l2 3h9v10H3z"
                            stroke: modelData.git ? accent.text : "#8B98AD"
                        }
                        Text {
                            anchors { left: parent.left; leftMargin: 44; right: gitTag.left; rightMargin: 10; verticalCenter: parent.verticalCenter }
                            elide: Text.ElideRight
                            text: modelData.name
                            color: "#E6ECF5"
                            font.family: "IBM Plex Sans"
                            font.pixelSize: G.Type.body
                        }
                        Text {
                            id: gitTag
                            anchors { right: parent.right; rightMargin: 12; verticalCenter: parent.verticalCenter }
                            text: modelData.git ? "Git" : ""
                            color: accent.text
                            font.family: "IBM Plex Mono"
                            font.pixelSize: G.Type.meta
                        }
                        MouseArea {
                            id: dirArea
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: backend.browse(modelData.path)
                        }
                    }
                    Text {
                        visible: (addView.b.dirs || []).length === 0
                        topPadding: 8
                        text: addView.b.path ? "Inga fler mappar här" : "Läser …"
                        color: "#5C6880"
                        font.family: "IBM Plex Sans"
                        font.pixelSize: G.Type.small
                    }
                    FastWheel { dash: win; flick: dirList }
                }
                FlatScrollBar { flick: dirList }
            }

            // The search line is always there: typing anywhere searches the programs
            Item {
                id: searchRow
                x: 28
                y: 20
                width: parent.width - 56
                height: 44
                Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: search.text !== "" ? accent.color : "#1E2A40" }
                Text {
                    id: prompt
                    anchors.verticalCenter: parent.verticalCenter
                    text: "❯"
                    color: accent.text
                    font.family: "IBM Plex Mono"
                    font.pixelSize: 18
                }
                TextInput {
                    id: search
                    anchors { left: prompt.right; leftMargin: 12; right: backButton.left; rightMargin: 12; verticalCenter: parent.verticalCenter }
                    focus: true
                    clip: true
                    color: "#E6ECF5"
                    selectionColor: accent.color
                    selectedTextColor: accent.on
                    font.family: "IBM Plex Sans"
                    font.pixelSize: 18
                    onTextChanged: if (text !== "" && win.mid !== "apps") backend.setMid("apps")
                    Keys.onEscapePressed: win.back()
                    Keys.onReturnPressed: if (win.mid === "apps" && win.shown.length > 0) backend.launch(win.shown[win.sel].path)
                    Keys.onEnterPressed: if (win.mid === "apps" && win.shown.length > 0) backend.launch(win.shown[win.sel].path)
                    Keys.onDownPressed: appsView.grid.step(appsView.grid.columns)
                    Keys.onUpPressed: appsView.grid.step(-appsView.grid.columns)
                    // Ctrl+← → changes the view; plain ← → too when the middle shows no program grid
                    Keys.onRightPressed: event => {
                        if (event.modifiers & Qt.ControlModifier || (text === "" && win.mid !== "apps")) backend.stepView(1);
                        else if (cursorPosition === text.length) appsView.grid.step(1);
                        else event.accepted = false;
                    }
                    Keys.onLeftPressed: event => {
                        if (event.modifiers & Qt.ControlModifier || (text === "" && win.mid !== "apps")) backend.stepView(-1);
                        else if (text === "") appsView.grid.step(-1);
                        else event.accepted = false;
                    }
                    Text {
                        visible: search.text === ""
                        text: "Skriv för att söka bland programmen"
                        color: "#5C6880"
                        font: search.font
                    }
                }
                FlatButton {
                    id: backButton
                    anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                    visible: win.mid !== "apps"
                    width: visible ? 150 : 0
                    height: 34
                    text: backend.startMid === "claude" ? "Alla program" : "Alla program  (Esc)"   // Esc goes back to the AI map then
                    onClicked: win.showApps()
                }
            }

            // ── Every program ──
            AppsView {
                id: appsView
                win: dash
                anchors { top: searchRow.bottom; topMargin: 14; left: parent.left; right: parent.right; bottom: parent.bottom
                          leftMargin: 28; rightMargin: 20; bottomMargin: 16 }
            }

            // ── The system ──
            SystemView {
                win: dash
                anchors { top: searchRow.bottom; topMargin: 20; left: parent.left; right: parent.right; bottom: parent.bottom
                          leftMargin: 28; rightMargin: 28; bottomMargin: 20 }
            }

            // ── A project ──
            ProjectView {
                win: dash
                anchors { top: searchRow.bottom; topMargin: 20; left: parent.left; right: parent.right; bottom: parent.bottom
                          leftMargin: 28; rightMargin: 28; bottomMargin: 20 }
            }

            // ── The latest raid ──
            RaidView {
                win: dash
                anchors { top: searchRow.bottom; topMargin: 20; left: parent.left; right: parent.right; bottom: parent.bottom
                          leftMargin: 28; rightMargin: 28; bottomMargin: 20 }
            }

            // ── A character – WoW Stats' own numbers (GoblinRecorder, Warcraft Logs) + Blizzard's API (18 Nov):
            // the picture, Mythic+ this season, raid progress and PvP – only with a Blizzard key (Config → Dashboard) ──
            CharView {
                win: dash
                anchors { top: searchRow.bottom; topMargin: 20; left: parent.left; right: parent.right; bottom: parent.bottom
                          leftMargin: 28; rightMargin: 28; bottomMargin: 20 }
            }

            // ── CS2 ──
            Cs2View {
                win: dash
                anchors { top: searchRow.bottom; topMargin: 20; left: parent.left; right: parent.right; bottom: parent.bottom
                          leftMargin: 28; rightMargin: 28; bottomMargin: 20 }
            }

            // ── The builds ──
            BuildsView {
                win: dash
                anchors { top: searchRow.bottom; topMargin: 20; left: parent.left; right: parent.right; bottom: parent.bottom
                          leftMargin: 28; rightMargin: 28; bottomMargin: 20 }
            }

            // ── Kakan's reports ──
            ReportsView {
                win: dash
                anchors { top: searchRow.bottom; topMargin: 20; left: parent.left; right: parent.right; bottom: parent.bottom
                          leftMargin: 28; rightMargin: 28; bottomMargin: 20 }
            }

            // ── GOBLINUP (18 Nov): WowUp's add-ons – WowUp does the work in the background (goblincakes-wowup) ──
            GoblinUpView {
                win: dash
                anchors { top: searchRow.bottom; topMargin: 20; left: parent.left; right: parent.right; bottom: parent.bottom
                          leftMargin: 28; rightMargin: 28; bottomMargin: 16 }
            }

            // ── CLAUDE CODE: the map (qml/Goblin/ClaudeMap.qml) ──
            ClaudeView {
                win: dash
                anchors { top: searchRow.bottom; topMargin: 20; left: parent.left; right: parent.right; bottom: parent.bottom
                          leftMargin: 28; rightMargin: 28; bottomMargin: 20 }
            }

            // A line for a moment (why something could not be started)
            Rectangle {
                visible: win.note !== ""
                anchors { bottom: parent.bottom; bottomMargin: 16; horizontalCenter: parent.horizontalCenter }
                width: noteText.implicitWidth + 32
                height: 40
                color: "#0B1018"
                border.width: 1
                antialiasing: true   // a 1-unit border at 90–94 % is < 1 px: without this a side vanishes (22 Nov)
                border.color: accent.color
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

        // The views under the middle: ‹ • SPEL ◦ JOBB › – the wheel here, a sideways swipe or Ctrl+← → changes it
        Item {
            id: viewStrip
            visible: win.views.length > 1
            anchors { left: middle.left; right: middle.right; bottom: parent.bottom }
            height: 40
            WheelHandler {
                target: null
                acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
                property real sum: 0
                onWheel: event => {
                    const d = event.angleDelta.y !== 0 ? event.angleDelta.y : event.angleDelta.x;
                    sum += d;
                    if (Math.abs(sum) >= 120) {
                        backend.stepView(sum < 0 ? 1 : -1);
                        sum = 0;
                    }
                }
            }
            Row {
                anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom }
                height: 32
                spacing: 14
                Repeater {
                    model: [-1].concat(win.views.map((v, i) => i)).concat([-2])
                    Rectangle {
                        required property int modelData
                        readonly property bool arrow: modelData < 0
                        readonly property bool on: modelData === backend.view
                        width: arrow ? 44 : viewName.implicitWidth + 30
                        height: 32
                        color: stripArea.containsMouse ? "#12203A" : "transparent"
                        Text {
                            visible: parent.arrow
                            anchors.centerIn: parent
                            text: parent.modelData === -1 ? "‹" : "›"
                            color: "#8B98AD"
                            font.pixelSize: 20
                        }
                        Rectangle {
                            visible: !parent.arrow
                            x: 6
                            anchors.verticalCenter: parent.verticalCenter
                            width: 10
                            height: 10
                            color: parent.on ? accent.color : "transparent"
                            border.width: parent.on ? 0 : 1
                            antialiasing: true   // a 1-unit border at 90–94 % is < 1 px: without this a side vanishes (22 Nov)
                            border.color: "#5C6880"
                        }
                        Text {
                            id: viewName
                            visible: !parent.arrow
                            x: 24
                            anchors.verticalCenter: parent.verticalCenter
                            text: parent.arrow ? "" : (win.views[parent.modelData] || {}).name || ""
                            color: parent.on ? "#E6ECF5" : "#5C6880"
                            font.family: "Chakra Petch"
                            font.pixelSize: G.Type.label
                            font.letterSpacing: 2
                        }
                        MouseArea {
                            id: stripArea
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: parent.modelData === -1 ? backend.stepView(-1) : parent.modelData === -2
                                       ? backend.stepView(1) : backend.setView(parent.modelData)
                        }
                    }
                }
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: "bläddra med hjulet eller Ctrl+← →"
                    color: "#5C6880"
                    font.family: "IBM Plex Sans"
                    font.pixelSize: G.Type.meta
                }
            }
        }

        // A sideways swipe anywhere else changes the view too (the lists leave it alone – FastWheel)
        WheelHandler {
            target: null
            acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
            onWheel: event => {
                const side = event.pixelDelta.x !== 0 ? event.pixelDelta.x : event.angleDelta.x;
                const down = event.pixelDelta.y !== 0 ? event.pixelDelta.y : event.angleDelta.y;
                if (Math.abs(side) > Math.abs(down))
                    win.nudgeView(side);
            }
        }

        // Right: the view's frames, GOBLINRECORDER, and SPELAS NU at the bottom
        Item {
            id: rightCol
            readonly property var frames: win.currentView.right.filter(f => win.shows(f))
            anchors.right: parent.right
            width: 340
            height: parent.height

            // The view's frames to the right (WOW STATS, CS2 STATS, BYGGEN, KAKAN …), GOBLINRECORDER and
            // SPELAS NU always
            FrameColumn {
                id: statsFlick
                anchors { top: parent.top; bottom: recFrame.top; bottomMargin: 16 }
                width: parent.width
                frames: rightCol.frames
                firstOrder: leftCol.frames.length + 1
            }

            // GOBLINRECORDER above SPELAS NU (11 Nov, the user's wish): GoblinRecorder's own checks – the same as
            // the chips in its window. Press = GoblinRecorder opens.
            RecorderFrame {   // parts/RecorderFrame.qml
                id: recFrame
                win: dash
                riseOrder: leftCol.frames.length + 1 + rightCol.frames.length
                anchors { bottom: playFrame.top; bottomMargin: 16 }
                width: parent.width
            }

            PlayerFrame {   // parts/PlayerFrame.qml
                id: playFrame
                win: dash
                riseOrder: leftCol.frames.length + 2 + rightCol.frames.length
                anchors.bottom: parent.bottom
                width: parent.width
            }
        }
    }

    // A press beside the small box closes it
    MouseArea {
        anchors.fill: parent
        z: 4
        enabled: backend.tray !== ""
        visible: enabled
        onClicked: backend.closeTray()
    }

    // The menu behind a right-click on an open program: Växla till, Stäng
    MouseArea {
        anchors.fill: parent
        z: 4
        enabled: !!win.winMenu
        visible: enabled
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        onClicked: win.winMenu = null
    }
    WinMenu { id: winMenuBox; win: dash }   // parts/WinMenu.qml: Växla till, Stäng

    // ── At the bottom: the own programs (parts/BottomBar.qml) ──
    BottomBar {
        id: bottomBar
        win: dash
        anchors.bottom: parent.bottom
        width: parent.width
        onAllPressed: { search.text = ""; win.group = ""; win.showApps(); }
    }
}
