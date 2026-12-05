// ── Goblin AI v2: a button in the v2 look (5 Dec, the user: the top bar's "Stäng chatten" and "+ Ny chatt" looked
// Klassisk) – no frame: a faint light fill as the tiles (white 6 %, lighter under the mouse); primary = accent.dim with
// an accent line underneath, as the menu's chosen row, instead of the full blue. ──
import QtQuick
import "../qml/Goblin" as G

Rectangle {
    id: btn
    property string text
    property bool primary: false
    property bool enabledState: true
    readonly property bool moving: typeof look !== "undefined" && !!look && look.motion === true
    signal clicked()
    implicitWidth: label.implicitWidth + 36
    implicitHeight: 38
    opacity: enabledState ? 1 : 0.45
    color: primary ? (area.containsMouse ? Qt.lighter(accent.dim, 1.35) : accent.dim)
                   : Qt.rgba(0.9, 0.93, 0.96, area.containsMouse ? 0.11 : 0.06)
    Behavior on color { enabled: btn.moving; ColorAnimation { duration: 140 } }
    Rectangle {
        visible: btn.primary
        anchors.bottom: parent.bottom
        width: parent.width
        height: 2
        color: accent.color
    }
    Text {
        id: label
        anchors.centerIn: parent
        text: btn.text
        color: btn.primary ? accent.text : "#E6ECF5"
        font.family: "IBM Plex Sans"
        font.weight: btn.primary ? Font.DemiBold : Font.Normal
        font.pixelSize: G.Type.small
    }
    MouseArea {
        id: area
        anchors.fill: parent
        enabled: btn.enabledState
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: btn.clicked()
    }
}
