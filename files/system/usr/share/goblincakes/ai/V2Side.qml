// ── Goblin AI v2: the menu at the left (5 Dec, the user: "ge goblin ai en v2 också, i samma look som v2 dashboard
// har") – Kakan's profile at the top (her picture without a frame, name, model, what she does, minne · lärdomar ·
// kvot, the code's version), then Svar, Historia, Projekt (folds out: MAPPAR and Kakan's projects), Lär dig koda,
// Terminal, Kommandon, Modeller, Inställningar. As Dashboard v2's menu: no frames, the chosen row in accent.dim with
// the accent line at the right. A standing window (win.portrait): only the icons. ──
import QtQuick
import QtQuick.Shapes
import "../qml/Goblin" as G

Rectangle {
    id: side
    property var win               // Goblin AI's window
    property int termWaiting: 0    // terminal tabs where Claude Code is done or asks
    property real quotaPct: -1     // the first subscription's 5 h window, -1 = none
    property bool compact: false   // a standing window: the icons only
    property bool projOpen: false  // Projekt folded out
    readonly property bool thinking: backend.busy
    readonly property bool moving: typeof look !== "undefined" && !!look && look.motion === true
    color: "transparent"

    // A line-drawn symbol (24 × 24, as Dashboard v2's Glyph)
    component Glyph: Shape {
        id: glyph
        property string path
        property color stroke: "#C3CCDA"
        width: 24
        height: 24
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            strokeColor: glyph.stroke
            strokeWidth: 1.6
            fillColor: "transparent"
            capStyle: ShapePath.SquareCap
            joinStyle: ShapePath.MiterJoin
            PathSvg { path: glyph.path }
        }
    }

    readonly property var icons: ({
        "chat": "M4 5h16v11H10l-5 4v-4H4z",
        "chats": "M12 4a8 8 0 1 1 -0.01 0M12 8v4l3 2",
        "proj": "M3 6h6l2 2h10v11H3z",
        "learn": "M8 7l-5 5 5 5M16 7l5 5-5 5M13.5 5l-3 14",
        "terminal": "M4 6l5 5-5 5M11 17h9",
        "commands": "M15 4L9 20",
        "models": "M7 7h10v10H7zM10 3v4M14 3v4M10 17v4M14 17v4M3 10h4M3 14h4M17 10h4M17 14h4",
        "settings": "M4 7h10M18 7h2M4 17h4M12 17h8M16 5v4M10 15v4"
    })

    // The rows: {name, to, icon} – a sub row has sub: true and what it does in kind (folder/project/manage/group)
    readonly property var rows: {
        const r = [{ "name": "Svar", "to": "chat", "icon": "chat" },
                   { "name": "Historia", "to": "chats", "icon": "chats" },
                   { "name": "Projekt", "to": "#proj", "icon": "proj", "fold": true }];
        if (projOpen && !compact) {
            if (win.folders.length)
                r.push({ "name": "MAPPAR", "kind": "group", "sub": true });
            for (const f of win.folders)
                r.push({ "name": f.name, "kind": "folder", "folder": f, "sub": true, "dim": !f.exists });
            r.push({ "name": (backend.aiName || "Goblin AI").toUpperCase(), "kind": "group", "sub": true });
            r.push({ "name": "Inget projekt", "kind": "project", "id": "", "sub": true });
            for (const p of win.projects)
                r.push({ "name": p.name, "kind": "project", "id": p.id, "sub": true });
            r.push({ "name": "Hantera projekt …", "kind": "manage", "sub": true, "dim": true });
        }
        r.push({ "name": "Lär dig koda", "to": "learn", "icon": "learn" });
        if (hasWeb)
            r.push({ "name": "Terminal", "to": "terminal", "icon": "terminal" });
        r.push({ "name": "Kommandon", "to": "commands", "icon": "commands" });
        r.push({ "name": "Modeller", "to": "models", "icon": "models" });
        r.push({ "name": "Inställningar", "to": "settings", "icon": "settings" });
        return r;
    }

    function current(row) {
        if (row.kind === "project")
            return win.view === "project" && row.id === backend.currentProject;
        if (row.kind === "manage")
            return win.view === "projects";
        if (row.kind)
            return false;
        if (row.to === "#proj")
            return !projOpen && (win.view === "project" || win.view === "projects");
        return win.view === row.to;
    }
    function press(row, item) {
        if (row.to === "#proj") {
            if (compact)
                win.openTab("projects");
            else
                projOpen = !projOpen;
        } else if (row.kind === "folder") {
            win.openFolderMenu(item, row.folder);
        } else if (row.kind === "project") {
            backend.selectProject(row.id);
            win.view = backend.hasKeys ? "chat" : "settings";
        } else if (row.kind === "manage") {
            win.openTab("projects");
        } else if (!row.kind) {
            win.openTab(row.to);
        }
    }

    // ── The profile: Kakan ──
    Item {
        id: profile
        width: parent.width
        height: side.compact ? 72 : profileCol.implicitHeight + 32
        Column {
            id: profileCol
            x: side.compact ? 0 : 20
            y: side.compact ? 12 : 20
            width: parent.width - 2 * x
            spacing: 6
            Item {
                anchors.horizontalCenter: parent.horizontalCenter
                width: side.compact ? 44 : 112
                height: width
                readonly property string picture: side.thinking && backend.avatarThinking !== "" ? backend.avatarThinking : backend.avatar
                Image {
                    anchors.fill: parent
                    anchors.margins: parent.picture !== "" ? 0 : parent.width * 0.18
                    source: parent.picture !== "" ? parent.picture : logoUrl
                    sourceSize: Qt.size(256, 256)
                    fillMode: parent.picture !== "" ? Image.PreserveAspectCrop : Image.PreserveAspectFit
                    cache: false
                    asynchronous: true
                    smooth: true
                    mipmap: true
                }
                // while she works: a line in the accent under the picture that breathes (still in Platt)
                Rectangle {
                    anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
                    height: 2
                    color: accent.color
                    visible: side.thinking
                    SequentialAnimation on opacity {
                        running: side.thinking && side.moving
                        loops: Animation.Infinite
                        NumberAnimation { to: 0.25; duration: 700 }
                        NumberAnimation { to: 1; duration: 700 }
                    }
                }
                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: win.openSettings("kakan")
                }
            }
            Item { width: 1; height: 4; visible: !side.compact }
            Text {
                visible: !side.compact
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                elide: Text.ElideRight
                text: backend.aiName || "Goblin AI"
                color: "#E6ECF5"
                font.family: "Chakra Petch"
                font.weight: Font.DemiBold
                font.pixelSize: 20
            }
            G.FadeText {
                visible: !side.compact
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                elide: Text.ElideRight
                value: win.modelName(backend.model) + (backend.memoryUse !== "" ? " · " + backend.memoryUse : "")
                color: "#8B98AD"
                font.family: "IBM Plex Sans"
                font.pixelSize: G.Type.small
            }
            G.FadeText {
                visible: !side.compact
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                elide: Text.ElideRight
                value: side.thinking ? (backend.status || "tänker …") : "redo"
                color: side.thinking ? accent.text : "#5C6880"
                font.family: "IBM Plex Sans"
                font.pixelSize: G.Type.meta
            }
            // Three numbers, as the dashboard's profile: minne, lärdomar, kvot
            Row {
                visible: !side.compact
                width: parent.width
                topPadding: 6
                Repeater {
                    model: [{ "v": String(JSON.parse(backend.memory).length), "l": "minne", "col": "#E6ECF5" },
                            { "v": String(JSON.parse(backend.lessons).length), "l": "lärdomar", "col": "#E6ECF5" },
                            { "v": side.quotaPct < 0 ? "–" : Math.round(side.quotaPct) + "%", "l": "kvot",
                              "col": side.quotaPct >= 90 ? "#F06B6B" : side.quotaPct >= 75 ? "#F0B232" : "#E6ECF5" }]
                    Column {
                        required property var modelData
                        width: profileCol.width / 3
                        spacing: 2
                        Text {
                            width: parent.width
                            horizontalAlignment: Text.AlignHCenter
                            text: modelData.v
                            color: modelData.col
                            font.family: "Chakra Petch"
                            font.weight: Font.Medium
                            font.pixelSize: 16
                        }
                        Text {
                            width: parent.width
                            horizontalAlignment: Text.AlignHCenter
                            text: modelData.l
                            color: "#8B98AD"
                            font.family: "IBM Plex Sans"
                            font.pixelSize: G.Type.meta
                        }
                    }
                }
            }
        }
    }
    Rectangle { id: profileLine; y: profile.height; width: parent.width; height: 1; color: "#1A2438"; opacity: 0.7 }

    // ── The menu ──
    ListView {
        id: menuList
        anchors { top: profileLine.bottom; topMargin: 8; bottom: sideFoot.top; bottomMargin: 6 }
        width: parent.width
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        model: side.rows
        delegate: Rectangle {
            id: item
            required property var modelData
            required property int index
            readonly property bool sub: !!modelData.sub
            readonly property bool group: modelData.kind === "group"
            readonly property bool on: side.current(modelData)
            readonly property bool chosenProject: modelData.kind === "project" && modelData.id === backend.currentProject
            // the rows end before the scroll bar when it shows (as Dashboard v2)
            width: menuList.width - (menuBar.needed ? 12 : 0)
            height: group ? 26 : sub ? 30 : 46
            color: on ? accent.dim : itemArea.containsMouse && !group ? "#121A28" : "transparent"
            Behavior on color { enabled: side.moving; ColorAnimation { duration: 160 } }
            Rectangle { visible: item.on; anchors.right: parent.right; width: 3; height: parent.height; color: accent.color }
            Glyph {
                visible: !item.sub
                x: side.compact ? Math.round((side.width - width) / 2) : 22
                anchors.verticalCenter: parent.verticalCenter
                path: side.icons[item.modelData.icon] || ""
                stroke: item.on ? accent.text : "#8B98AD"
            }
            // TERMINAL: Claude Code is done or asks in a tab (as the Klassisk tab's dot – breathes in Levande)
            Rectangle {
                id: waitDot
                visible: item.modelData.to === "terminal" && side.termWaiting > 0 && !item.on
                x: side.compact ? side.width / 2 + 8 : 38
                y: 9
                width: 8
                height: 8
                radius: 4
                color: accent.color
                SequentialAnimation on opacity {
                    running: waitDot.visible && side.moving
                    loops: Animation.Infinite
                    NumberAnimation { to: 0.3; duration: 900 }
                    NumberAnimation { to: 1; duration: 900 }
                }
            }
            Text {
                visible: !side.compact
                anchors { left: parent.left; leftMargin: item.group ? 44 : item.sub ? 56 : 58; right: foldMark.left; rightMargin: 8
                          verticalCenter: parent.verticalCenter }
                elide: Text.ElideRight
                text: item.modelData.name
                color: item.group ? "#5C6880" : item.chosenProject ? accent.text
                       : item.modelData.dim ? "#5C6880" : item.sub && !item.on ? "#8B98AD" : "#E6ECF5"
                font.family: "IBM Plex Sans"
                font.letterSpacing: item.group ? 1.5 : 0
                font.weight: item.chosenProject ? Font.DemiBold : Font.Normal
                font.pixelSize: item.group ? G.Type.meta : item.sub ? G.Type.small : G.Type.body
            }
            Glyph {
                id: foldMark
                visible: !!item.modelData.fold && !side.compact
                anchors { right: parent.right; rightMargin: 14; verticalCenter: parent.verticalCenter }
                width: visible ? 24 : 0
                scale: 0.7
                path: side.projOpen ? "M6 9l6 6 6-6" : "M9 6l6 6-6 6"
                stroke: "#8B98AD"
            }
            MouseArea {
                id: itemArea
                anchors.fill: parent
                enabled: !item.group
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: side.press(item.modelData, item)
            }
        }
        G.FastWheel { flick: menuList }
    }
    G.FlatScrollBar { id: menuBar; flick: menuList; margin: 2; endMargin: 0; trackColor: "transparent" }
    // The code's version (which code runs – the user reads it when trying the repo's)
    Text {
        id: sideFoot
        visible: !side.compact && text !== ""
        anchors { left: parent.left; leftMargin: 22; right: parent.right; rightMargin: 12; bottom: parent.bottom; bottomMargin: 14 }
        height: visible ? implicitHeight : 0
        elide: Text.ElideRight
        text: backend.version
        color: "#5C6880"
        font.family: "IBM Plex Mono"
        font.pixelSize: G.Type.meta
    }
}
