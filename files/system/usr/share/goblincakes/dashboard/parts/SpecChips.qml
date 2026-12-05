// The spec to show for a character – v2's pages per character (5 Dec, the user: "Per karaktär låt mig välja vilken
// spec ska visas … väljer jag Restoration ska Restorations stats visas"). "Alla" = every spec together (as before).
// The class's specs; one not played this season is dimmer. Saved in dashboard.json "specs" (backend.chooseSpec).
import QtQuick
import "../../qml/Goblin" as G

Row {
    id: chips
    property var win      // the dashboard window
    property var c        // the character (stats.wow()'s player)
    readonly property string chosen: c ? win.specOf(c.player) : ""
    spacing: 6
    Text {
        anchors.verticalCenter: parent.verticalCenter
        rightPadding: 4
        text: "SPEC"
        color: "#5C6880"
        font.family: "IBM Plex Sans"
        font.letterSpacing: 1.5
        font.pixelSize: G.Type.meta
    }
    Repeater {
        model: chips.c ? [""].concat(chips.c.specs || []) : []
        Rectangle {
            required property var modelData
            readonly property bool on: modelData === chips.chosen
            readonly property bool played: modelData === "" || (chips.c.played || []).indexOf(modelData) >= 0
            width: chipText.implicitWidth + 22
            height: 26
            color: on ? "#12203A" : chipArea.containsMouse ? "#0E1420" : "transparent"
            border.width: 1
            antialiasing: true   // a 1-unit border at 90–94 % is < 1 px: without this a side vanishes (22 Nov)
            border.color: on ? accent.color : "#1E2A40"
            Text {
                id: chipText
                anchors.centerIn: parent
                text: modelData === "" ? "Alla" : modelData
                color: parent.on ? "#E6ECF5" : parent.played ? "#C3CCDA" : "#5C6880"
                font.family: "IBM Plex Sans"
                font.pixelSize: G.Type.meta
            }
            MouseArea {
                id: chipArea
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: backend.chooseSpec(chips.c.player, parent.modelData)
            }
        }
    }
}
