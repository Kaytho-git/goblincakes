
// (Dashboard v2: out of Main.qml – shared by Main.qml and MainV2.qml)
import QtQuick
import QtQuick.Shapes
import "../../qml/Goblin" as G

Frame {
    id: playFrame
    property var win   // the dashboard window
    property int riseOrder: 0   // where it comes in the opening (G.Rise, Stil: Levande)
    G.Rise { order: playFrame.riseOrder; trigger: win.opened }
    height: playColumn.implicitHeight + 32
    readonly property bool has: !!win.player.name
    readonly property bool playing: win.player.status === "Playing"
    // The time runs on between the readings
    property real position: 0
    property real readAt: 0
    Connections {
        target: win
        function onPlayerChanged() { playFrame.position = win.player.position || 0; playFrame.readAt = Date.now(); }
    }
    readonly property real shownPosition: {
        const tick = win.now;   // worked out again once a second
        const p = position + (playing ? (Date.now() - readAt) / 1000 : 0);
        return win.player.length ? Math.min(p, win.player.length) : p;
    }
    Column {
        id: playColumn
        x: 16
        y: 16
        width: parent.width - 32
        spacing: 12
        Heading { text: "SPELAS NU" }
        Row {
            width: parent.width
            spacing: 14
            Rectangle {
                G.Light {}
                width: 84
                height: 84
                color: "#12203A"
                border.width: 1
                antialiasing: true   // a 1-unit border at 90–94 % is < 1 px: without this a side vanishes (22 Nov)
                border.color: "#1E2A40"
                Glyph {
                    anchors.centerIn: parent
                    visible: cover.status !== Image.Ready
                    path: "M9 18V5l10-2v13M9 18a3 3 0 1 1-6 0 3 3 0 0 1 6 0zM19 16a3 3 0 1 1-6 0 3 3 0 0 1 6 0z"
                    stroke: "#8B98AD"
                }
                Image {
                    id: cover
                    anchors.fill: parent
                    anchors.margins: 1
                    source: win.player.art || ""
                    sourceSize: Qt.size(168, 168)
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                }
            }
            Column {
                width: parent.width - 98
                anchors.verticalCenter: parent.verticalCenter
                spacing: 3
                G.FadeText {   // Stil: Levande – fades over to the next song
                    width: parent.width
                    elide: Text.ElideRight
                    value: playFrame.has ? (win.player.title || "Okänd titel") : "Inget spelas"
                    color: "#E6ECF5"
                    font.family: "IBM Plex Sans"
                    font.weight: Font.DemiBold
                    font.pixelSize: G.Type.body
                }
                G.FadeText {
                    width: parent.width
                    elide: Text.ElideRight
                    visible: playFrame.has
                    value: win.player.artist || ""
                    color: "#C3CCDA"
                    font.family: "IBM Plex Sans"
                    font.pixelSize: G.Type.small
                }
                Text {
                    width: parent.width
                    elide: Text.ElideRight
                    text: playFrame.has ? [win.player.album, win.player.app ? win.player.app.charAt(0).toUpperCase() + win.player.app.slice(1) : ""].filter(t => t).join(" · ")
                                        : "Starta musik i t.ex. GoblinAmp"
                    color: "#8B98AD"
                    font.family: "IBM Plex Sans"
                    font.pixelSize: G.Type.small
                }
            }
        }
        Item {
            width: parent.width
            height: 14
            visible: playFrame.has && win.player.length > 0
            Text {
                id: posText
                anchors.verticalCenter: parent.verticalCenter
                text: win.clock(playFrame.shownPosition)
                color: "#8B98AD"
                font.family: "IBM Plex Mono"
                font.pixelSize: G.Type.meta
            }
            Rectangle {
                anchors { left: posText.right; leftMargin: 8; right: lenText.left; rightMargin: 8; verticalCenter: parent.verticalCenter }
                height: 4
                color: "#1A2438"
                Rectangle {
                    width: parent.width * (win.player.length ? playFrame.shownPosition / win.player.length : 0)
                    height: parent.height
                    color: "#E6ECF5"
                }
            }
            Text {
                id: lenText
                anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                text: win.clock(win.player.length || 0)
                color: "#8B98AD"
                font.family: "IBM Plex Mono"
                font.pixelSize: G.Type.meta
            }
        }
        Row {
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: 12
            visible: playFrame.has
            Repeater {
                model: [
                    {"what": "Previous", "path": "M5 5h2v14H5zM19 5L9 12l10 7z", "main": false},
                    {"what": "PlayPause", "path": playFrame.playing ? "M7 5h4v14H7zM13 5h4v14h-4z" : "M7 4l13 8-13 8z", "main": true},
                    {"what": "Next", "path": "M17 5h2v14h-2zM5 5l10 7-10 7z", "main": false}
                ]
                Rectangle {
                    required property var modelData
                    width: modelData.main ? 64 : 52
                    height: 44
                    color: modelData.main ? (mediaArea.containsMouse ? accent.hover : accent.color)
                                          : (mediaArea.containsMouse ? "#1A2438" : "transparent")
                    border.width: modelData.main ? 0 : 1
                    antialiasing: true   // a 1-unit border at 90–94 % is < 1 px: without this a side vanishes (22 Nov)
                    border.color: "#1E2A40"
                    Glyph {
                        anchors.centerIn: parent
                        scale: 0.8
                        filled: true
                        path: parent.modelData.path
                        stroke: parent.modelData.main ? accent.on : "#E6ECF5"
                    }
                    MouseArea {
                        id: mediaArea
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: backend.media(parent.modelData.what)
                    }
                }
            }
        }
    }
}
