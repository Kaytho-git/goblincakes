// ── Goblin AI v2: HISTORIA instead of CHATTAR (5 Dec, the user: Chattar "har varit lite rörig" – "Alla projekts
// chattar, uppdelade i projekt"): every chat under its project (Utanför projekt first, then the projects in the menu's
// order), the newest first in each, a search at the top. A press opens the chat (and its project); × under the mouse
// takes it away. The open chat in accent.dim with the accent line, as the menu. ──
import QtQuick
import "../qml/Goblin" as G

Item {
    id: hist
    property var win   // Goblin AI's window
    property string query: ""
    readonly property bool moving: typeof look !== "undefined" && !!look && look.motion === true

    function projectName(id) {
        if (id === "")
            return "Utanför projekt";
        if (id === "learn")
            return "Lär dig koda";
        const p = win.projects.find(x => x.id === id);
        return p ? p.name : id;
    }
    function when(t) {
        const d = new Date(t * 1000);
        const day = new Date();
        day.setHours(0, 0, 0, 0);
        const today = day.getTime() / 1000;
        return t >= today ? "i dag " + Qt.formatTime(d, "hh:mm")
             : t >= today - 86400 ? "i går " + Qt.formatTime(d, "hh:mm")
             : d.getDate() + " " + ["jan", "feb", "mar", "apr", "maj", "jun", "jul", "aug", "sep", "okt", "nov", "dec"][d.getMonth()]
               + (d.getFullYear() !== new Date().getFullYear() ? " " + d.getFullYear() : "");
    }
    // [{header, count} | {chat}] – the groups in the order: none, the projects as in the menu, any other
    readonly property var rows: {
        const q = query.trim().toLowerCase();
        const groups = {};
        for (const c of JSON.parse(backend.allConversations)) {
            if (q && c.title.toLowerCase().indexOf(q) < 0)
                continue;
            (groups[c.project] = groups[c.project] || []).push(c);
        }
        const order = [""].concat(win.projects.map(p => p.id));
        for (const k of Object.keys(groups))
            if (order.indexOf(k) < 0)
                order.push(k);
        const out = [];
        for (const k of order) {
            if (!groups[k])
                continue;
            out.push({ "header": projectName(k), "count": groups[k].length });
            for (const c of groups[k])
                out.push(c);
        }
        return out;
    }

    // The search
    Item {
        id: top
        x: 40
        y: 28
        width: Math.min(1000, hist.width - 80)
        height: 44
        Rectangle {
            anchors.fill: parent
            color: win.glassOn ? win.softColor : "#0E1420"
            Rectangle {
                anchors.bottom: parent.bottom
                width: parent.width
                height: 2
                color: accent.color
                opacity: search.activeFocus ? 1 : 0
                Behavior on opacity { enabled: hist.moving; NumberAnimation { duration: 160 } }
            }
        }
        Text {
            id: searchMark
            x: 16
            anchors.verticalCenter: parent.verticalCenter
            text: "❯"
            color: accent.text
            font.family: "IBM Plex Mono"
            font.pixelSize: 16
        }
        TextInput {
            id: search
            anchors { left: searchMark.right; leftMargin: 12; right: parent.right; rightMargin: 16; verticalCenter: parent.verticalCenter }
            clip: true
            color: "#E6ECF5"
            selectionColor: accent.color
            selectedTextColor: accent.on
            font.family: "IBM Plex Sans"
            font.pixelSize: G.Type.body
            onTextChanged: hist.query = text
            Keys.onEscapePressed: text = ""
            Text {
                visible: search.text === ""
                anchors.verticalCenter: parent.verticalCenter
                text: "Sök i chattarna …"
                color: "#5C6880"
                font: search.font
            }
        }
    }

    ListView {
        id: list
        anchors { top: top.bottom; topMargin: 12; bottom: parent.bottom; bottomMargin: 12 }
        x: top.x
        width: top.width + 16
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        model: hist.rows
        delegate: Item {
            id: row
            required property var modelData
            required property int index
            readonly property bool header: modelData.header !== undefined
            readonly property bool open: !header && modelData.id === backend.conversationId
            width: list.width - 16
            height: header ? (index === 0 ? 44 : 60) : 44
            // a project's name, as the dashboard's headings
            Row {
                visible: row.header
                anchors { left: parent.left; bottom: parent.bottom; bottomMargin: 10 }
                spacing: 10
                Text {
                    text: row.header ? row.modelData.header.toUpperCase() : ""
                    color: "#8B98AD"
                    font.family: "Chakra Petch"
                    font.weight: Font.DemiBold
                    font.pixelSize: G.Type.meta
                    font.letterSpacing: 2
                }
                Text {
                    text: row.header ? String(row.modelData.count) : ""
                    color: "#5C6880"
                    font.family: "IBM Plex Mono"
                    font.pixelSize: G.Type.meta
                }
            }
            Rectangle {
                visible: !row.header
                anchors.fill: parent
                color: row.open ? accent.dim : rowArea.containsMouse || delArea.containsMouse ? Qt.rgba(0.9, 0.93, 0.96, 0.06) : "transparent"
                Behavior on color { enabled: hist.moving; ColorAnimation { duration: 140 } }
                Rectangle { visible: row.open; anchors.right: parent.right; width: 3; height: parent.height; color: accent.color }
                Text {
                    anchors { left: parent.left; leftMargin: 16; right: whenText.left; rightMargin: 16; verticalCenter: parent.verticalCenter }
                    elide: Text.ElideRight
                    // older names were cut at 80 characters without a mark (12 Dec): show the "…"
                    text: row.header ? "" : (t => t.length === 80 ? t + "…" : t)(row.modelData.title || "")
                    color: "#E6ECF5"
                    font.family: "IBM Plex Sans"
                    font.pixelSize: G.Type.body
                }
                Text {
                    id: whenText
                    anchors { right: del.left; rightMargin: 12; verticalCenter: parent.verticalCenter }
                    text: row.header ? "" : hist.when(row.modelData.time)
                    color: "#8B98AD"
                    font.family: "IBM Plex Sans"
                    font.pixelSize: G.Type.small
                }
                MouseArea {
                    id: rowArea
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        backend.openConversation(row.modelData.id);
                        win.view = "chat";
                    }
                }
                // × only under the mouse (the user's choice: fewer crosses)
                Text {
                    id: del
                    anchors { right: parent.right; rightMargin: 14; verticalCenter: parent.verticalCenter }
                    width: 16
                    horizontalAlignment: Text.AlignHCenter
                    text: "×"
                    opacity: rowArea.containsMouse || delArea.containsMouse ? 1 : 0
                    color: delArea.containsMouse ? accent.errorBright : "#8B98AD"
                    font.pixelSize: 20
                    MouseArea {
                        id: delArea
                        anchors.fill: parent
                        anchors.margins: -8
                        enabled: parent.opacity > 0
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: backend.deleteConversation(row.modelData.id)
                    }
                }
            }
        }
        G.FastWheel { flick: list }
    }
    G.FlatScrollBar { flick: list; margin: 2; endMargin: 0; trackColor: "transparent" }
    Text {
        anchors { top: top.bottom; topMargin: 24; left: top.left }
        visible: hist.rows.length === 0
        text: hist.query ? "Ingen chatt med de orden." : "Inga chattar än."
        color: "#8B98AD"
        font.family: "IBM Plex Sans"
        font.pixelSize: G.Type.body
    }
}
