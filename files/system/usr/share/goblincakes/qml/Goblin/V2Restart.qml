// ── v2: "Starta om för glaset" (6 Dec) – v2 was chosen in Config while the window was open, so it is not
// see-through (that is decided when the window is made) and shows the picture glass. A strip along the bottom (atTop:
// along the top – Goblin AI, whose bottom is the text field): an accent line towards the window, the menu's tone, a
// short text, Starta om and ✕ (hidden until the next switch). Narrow windows (GoblinAmp): the text above the button.
// The window restarts itself instead when it lies hidden in the tray and nothing is going on (goblinapp.restart_self). ──
import QtQuick

Rectangle {
    id: strip
    property bool wanted: false          // v2 + Levande chosen, the window not see-through
    property string extra: ""            // e.g. GoblinAmp: "Musiken stannar."
    property bool atTop: false
    property bool dismissed: false
    signal restart()
    readonly property bool narrow: width < 560
    onWantedChanged: if (!wanted) dismissed = false
    visible: wanted && !dismissed
    z: 900
    anchors { left: parent.left; right: parent.right }
    y: atTop ? 0 : parent.height - height
    height: narrow ? label.height + btn.height + 30 : 48
    color: "#131B28"
    MouseArea { anchors.fill: parent; hoverEnabled: true }   // nothing under the strip reacts
    Rectangle { width: parent.width; height: 2; y: strip.atTop ? parent.height - 2 : 0; color: accent.color }
    Text {
        id: label
        x: 16
        y: strip.narrow ? 12 : (strip.height - height) / 2
        width: strip.narrow ? strip.width - 32 : btn.x - 28
        text: "Glaset kommer när fönstret startas om." + (strip.extra ? " " + strip.extra : "")
        color: "#C9D3E0"
        wrapMode: Text.WordWrap
        maximumLineCount: strip.narrow ? 3 : 1
        elide: Text.ElideRight
        font.family: "IBM Plex Sans"
        font.pixelSize: Type.small
    }
    V2Button {
        id: btn
        x: close.x - width - 6
        y: strip.narrow ? label.y + label.height + 8 : (strip.height - height) / 2
        text: "Starta om för glaset"
        primary: true
        implicitHeight: 32
        onClicked: strip.restart()
    }
    Text {
        id: close
        x: strip.width - width - 8
        y: btn.y + (btn.height - height) / 2
        width: 28; height: 28
        horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter
        text: "✕"
        color: closeArea.containsMouse ? "#E6ECF5" : "#8B98AD"
        font.pixelSize: 14
        MouseArea { id: closeArea; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                    onClicked: strip.dismissed = true }
    }
}
