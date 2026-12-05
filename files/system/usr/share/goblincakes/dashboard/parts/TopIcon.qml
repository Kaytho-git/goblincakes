// An icon in the row under the logo (KVOT, the power button) – like the tray's
// (Dashboard v2 step 1: shared by Main.qml and MainV2.qml)
import QtQuick
import "../../qml/Goblin" as G

Rectangle {
    id: topIcon
    property string path
    property bool on: false
    property bool warn: false
    signal clicked()
    width: 40
    height: 36
    color: on ? accent.dim : topArea.containsMouse ? "#1A2438" : "transparent"
    border.width: 1
    antialiasing: true   // a 1-unit border at 90–94 % is < 1 px: without this a side vanishes (22 Nov)
    border.color: on ? accent.color : warn ? "#F06B6B" : "#1E2A40"
    Glyph {
        anchors.centerIn: parent
        scale: 0.8
        path: topIcon.path
        stroke: topIcon.warn ? "#F06B6B" : topIcon.on ? "#E6ECF5" : "#C3CCDA"
    }
    MouseArea {
        id: topArea
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: topIcon.clicked()
    }
}
