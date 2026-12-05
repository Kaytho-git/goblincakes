// ── A project ──
// (Dashboard v2 step 1: out of Main.qml – shared by Main.qml and MainV2.qml)
import QtQuick
import "../../qml/Goblin" as G

Item {
    id: view
    property var win   // the dashboard window
    property bool openLeft: false   // v2 (the user 5 Dec): ÖPPNA to the left, the project and its commits to the right
    Item {
        id: projectView
        // where the big part (the name, the commits) is: beside ÖPPNA
        readonly property real mainX: view.openLeft ? openCol.width + 24 : 0
        readonly property real mainW: width - openCol.width - 24
        visible: win.midProject !== ""
        anchors.fill: parent
        readonly property var p: win.project
        Column {
            id: projectHead
            x: projectView.mainX
            width: projectView.mainW
            spacing: 8
            Text {
                width: parent.width
                elide: Text.ElideRight
                text: String(projectView.p.name || "").toUpperCase()
                color: "#E6ECF5"
                font.family: "Chakra Petch"
                font.weight: Font.Bold
                font.pixelSize: 34
            }
            Text {
                width: parent.width
                elide: Text.ElideMiddle
                text: [projectView.p.short, projectView.p.remote, projectView.p.branch ? "grenen " + projectView.p.branch : ""].filter(t => t).join(" · ")
                color: "#8B98AD"
                font.family: "IBM Plex Mono"
                font.pixelSize: G.Type.label
            }
            Text {
                visible: !!projectView.p.git
                text: (projectView.p.changed ? projectView.p.changed + " ändrade filer som inte är sparade i Git" : "Inga osparade ändringar")
                      + (projectView.p.waiting ? " · " + projectView.p.waiting + " commits väntar på push" : "")
                color: projectView.p.changed || projectView.p.waiting ? "#F0B232" : "#8B98AD"
                font.family: "IBM Plex Sans"
                font.pixelSize: G.Type.small
            }
            Heading { text: "SENASTE COMMITS"; topPadding: 14; visible: !!projectView.p.git }
        }
        ListView {
            id: commitList
            anchors { top: projectHead.bottom; topMargin: 8; bottom: parent.bottom }
            x: projectView.mainX
            width: projectView.mainW
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            model: projectView.p.commits || []
            delegate: Item {
                required property var modelData
                width: commitList.width
                height: 48
                Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: "#1A2438" }
                Text {
                    id: hashText
                    anchors.verticalCenter: parent.verticalCenter
                    width: 70
                    text: modelData.hash
                    color: accent.text
                    font.family: "IBM Plex Mono"
                    font.pixelSize: G.Type.meta
                }
                Text {
                    anchors { left: hashText.right; leftMargin: 14; right: whenText.left; rightMargin: 14; verticalCenter: parent.verticalCenter }
                    elide: Text.ElideRight
                    text: modelData.msg
                    color: "#E6ECF5"
                    font.family: "IBM Plex Sans"
                    font.pixelSize: G.Type.small
                }
                Text {
                    id: whenText
                    anchors { right: parent.right; rightMargin: 12; verticalCenter: parent.verticalCenter }
                    text: modelData.when
                    color: "#8B98AD"
                    font.family: "IBM Plex Sans"
                    font.pixelSize: G.Type.small
                }
            }
            FastWheel { dash: win; flick: commitList }
        }
        FlatScrollBar { flick: commitList }
        Text {
            anchors { top: projectHead.bottom; topMargin: 16 }
            x: projectView.mainX
            visible: !projectView.p.git && !projectView.p.loading
            text: "Mappen är inget Git-projekt – inga commits att visa."
            color: "#8B98AD"
            font.family: "IBM Plex Sans"
            font.pixelSize: G.Type.small
        }
        Column {
            id: openCol
            x: view.openLeft ? 0 : parent.width - width
            width: Math.min(380, parent.width * 0.4)
            Heading { text: "ÖPPNA"; topPadding: 12; bottomPadding: 12 }
            Rectangle { width: parent.width; height: 1; color: "#1E2A40" }
            Repeater {
                model: [
                    {"how": "code", "name": "VS Code", "note": win.tools.code ? "" : "inte installerat", "ok": true},
                    // as Goblin AI's folder menu (the user 5 Dec): Claude Code/Codex in its TERMINAL tab too
                    {"how": "ai-claude", "name": "Claude Code i Goblin AI", "note": "i TERMINAL", "ok": !!win.tools.claude},
                    {"how": "claude", "name": "Claude Code", "note": win.tools.claude ? "i eget terminalfönster" : "inte installerat", "ok": true},
                    {"how": "ai-codex", "name": "Codex i Goblin AI", "note": "i TERMINAL", "ok": !!win.tools.codex},
                    {"how": "codex", "name": "Codex", "note": "i eget terminalfönster", "ok": !!win.tools.codex},
                    {"how": "folder", "name": "Öppna mappen", "note": "filhanteraren", "ok": true}
                ].filter(o => o.ok)
                Rectangle {
                    required property var modelData
                    width: openCol.width
                    height: 52
                    color: openArea.containsMouse ? "#12203A" : "transparent"
                    Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: "#1E2A40" }
                    Text {
                        x: 8
                        anchors.verticalCenter: parent.verticalCenter
                        text: modelData.name
                        color: "#E6ECF5"
                        font.family: "IBM Plex Sans"
                        font.pixelSize: G.Type.body
                    }
                    Text {
                        anchors { right: parent.right; rightMargin: 8; verticalCenter: parent.verticalCenter }
                        text: modelData.note
                        color: "#8B98AD"
                        font.family: "IBM Plex Sans"
                        font.pixelSize: G.Type.small
                    }
                    MouseArea {
                        id: openArea
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: backend.openProject(win.midProject, modelData.how)
                    }
                }
            }
            Item { width: 1; height: 16 }
            FlatButton {
                danger: true
                height: 34
                text: "Ta bort ur listan"
                onClicked: backend.removeProject(win.midProject)
            }
            Text {
                topPadding: 10
                width: parent.width
                wrapMode: Text.WordWrap
                text: "Samma lista som PROJEKT → MAPPAR i Goblin AI. Mappen och filerna rörs inte."
                color: "#5C6880"
                font.family: "IBM Plex Sans"
                font.pixelSize: G.Type.small
                lineHeight: 1.3
            }
        }
    }
}
