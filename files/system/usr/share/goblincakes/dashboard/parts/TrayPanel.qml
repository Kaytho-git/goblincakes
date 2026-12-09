// The small box behind a system tray icon
// (Dashboard v2: out of Main.qml – shared by Main.qml and MainV2.qml)
import QtQuick
import "../../qml/Goblin" as G

Frame {
    property var win   // the dashboard window
    id: trayPanel
    visible: backend.tray !== ""
    width: win.trayBox.notices ? 420 : 340
    height: trayColumn.implicitHeight + 28
    border.color: accent.color
    // always dense, also over the glass (as the popups in Goblin AI): the user 9 Dec – the menu showed through
    color: "#131B28"
    MouseArea { anchors.fill: parent }   // a press in the box is not a press on what lies under it
    Column {
        id: trayColumn
        x: 16
        y: 14
        width: parent.width - 32
        spacing: 6
        Item {
            width: parent.width
            height: 28
            Heading { anchors.verticalCenter: parent.verticalCenter; text: win.trayBox.title || "" }
            Text {
                anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                text: "✕"
                color: closeTrayArea.containsMouse ? "#E6ECF5" : "#8B98AD"
                font.pixelSize: G.Type.small
                MouseArea {
                    id: closeTrayArea
                    anchors.fill: parent
                    anchors.margins: -8
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: backend.closeTray()
                }
            }
        }
        Repeater {
            model: win.trayBox.rows || []
            Item {
                required property var modelData
                width: trayColumn.width
                height: modelData.c ? 54 : 40
                // no "transparent" ground: such rows cut holes through the box on the real screen (bf68096f)
                Rectangle { anchors.fill: parent; visible: rowArea.containsMouse && !!modelData.act; color: "#1A2438" }
                Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: "#1A2438" }
                Column {
                    anchors { left: parent.left; right: rowRight.left; rightMargin: 8; verticalCenter: parent.verticalCenter }
                    spacing: 2
                    Text {
                        width: parent.width
                        elide: Text.ElideRight
                        text: modelData.a
                        color: "#E6ECF5"
                        font.family: "IBM Plex Sans"
                        font.pixelSize: G.Type.small
                    }
                    // NOTISER: the program and the text under the heading
                    Text {
                        visible: !!modelData.c
                        width: parent.width
                        elide: Text.ElideRight
                        text: modelData.c || ""
                        color: "#8B98AD"
                        font.family: "IBM Plex Sans"
                        font.pixelSize: G.Type.small
                    }
                }
                Text {
                    id: rowRight
                    anchors { right: parent.right; top: modelData.c ? parent.top : undefined; topMargin: 9
                              verticalCenter: modelData.c ? undefined : parent.verticalCenter }
                    text: modelData.b
                    color: "#8B98AD"
                    font.family: "IBM Plex Sans"
                    font.pixelSize: G.Type.small
                }
                MouseArea {
                    id: rowArea
                    anchors.fill: parent
                    hoverEnabled: true
                    enabled: !!modelData.act
                    cursorShape: Qt.PointingHandCursor
                    // urklipp: copy; notiser: open the program that sent it, or Kakan checks what it means
                    onClicked: modelData.act === "open" ? backend.launch(modelData.text)
                               : modelData.act === "ask" ? backend.askKakan(modelData.text) : backend.copyClip(modelData.text)
                }
            }
        }
        // Ljud: the volume (press or drag) and Tyst
        Row {
            visible: !!win.trayBox.volume
            width: parent.width
            height: 44
            spacing: 12
            Item {
                width: parent.width - muteButton.width - 12
                height: parent.height
                Meter {
                    anchors.verticalCenter: parent.verticalCenter
                    width: parent.width
                    height: 8
                    percent: win.trayBox.volume ? win.trayBox.volume.percent : 0
                    opacity: win.trayBox.volume && win.trayBox.volume.muted ? 0.4 : 1
                }
                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    function set(x) { backend.setVolume(Math.round(Math.max(0, Math.min(1, x / width)) * 100)); }
                    onPressed: mouse => set(mouse.x)
                    onPositionChanged: mouse => { if (pressed) set(mouse.x); }
                }
            }
            FlatButton {
                id: muteButton
                anchors.verticalCenter: parent.verticalCenter
                width: 96
                height: 34
                text: win.trayBox.volume && win.trayBox.volume.muted ? "Ljud på" : "Tyst"
                onClicked: backend.toggleMute()
            }
        }
        // NOTISER: empty the box (Plasma's own list is left as it is)
        FlatButton {
            visible: !!win.trayBox.notices && (win.trayBox.rows || []).some(r => r.b)
            anchors.right: parent.right
            width: 96
            height: 34
            text: "Rensa"
            onClicked: backend.clearNotices()
        }
        Text {
            visible: (win.trayBox.rows || []).length === 0
            text: "Läser …"
            color: "#8B98AD"
            font.family: "IBM Plex Sans"
            font.pixelSize: G.Type.small
        }
    }
}
