// A row in a side frame that shows something in the middle
// (Dashboard v2 step 1: shared by Main.qml and MainV2.qml)
import QtQuick
import "../../qml/Goblin" as G

Rectangle {
    G.Light { hovered: cardArea.containsMouse }
    id: card
    property bool on: false
    property string title
    property string line
    property color titleColor: "#E6ECF5"
    property string side
    property bool big: false
    property bool live: false      // ● PÅGÅR to the right (tonight's raid is still on)
    signal clicked()
    width: parent ? parent.width : 0
    height: 56
    color: on || cardArea.containsMouse ? "#12203A" : "#0E1420"
    border.width: on ? 2 : 1
    antialiasing: true   // a 1-unit border at 90–94 % is < 1 px: without this a side vanishes (22 Nov)
    border.color: on ? accent.color : "#1E2A40"
    Column {
        anchors { left: parent.left; leftMargin: 12; right: rightText.left; rightMargin: card.live ? 80 : 8; verticalCenter: parent.verticalCenter }
        spacing: 2
        Text {
            width: parent.width
            elide: Text.ElideRight
            text: card.title
            color: card.titleColor
            font.family: card.big ? "Chakra Petch" : "IBM Plex Sans"
            font.weight: card.big ? Font.Bold : Font.DemiBold
            font.pixelSize: card.big ? 17 : 15
        }
        Text {
            width: parent.width
            elide: Text.ElideRight
            visible: text !== ""
            text: card.line
            color: "#8B98AD"
            font.family: "IBM Plex Sans"
            font.pixelSize: G.Type.label
        }
    }
    G.LiveTag {
        visible: card.live
        anchors { right: rightText.left; rightMargin: card.side !== "" ? 8 : 0; verticalCenter: parent.verticalCenter }
        tone: accent.text
    }
    Text {
        id: rightText
        anchors { right: parent.right; rightMargin: 12; verticalCenter: parent.verticalCenter }
        text: card.side
        textFormat: Text.StyledText
        color: "#8B98AD"
        font.family: "IBM Plex Sans"
        font.pixelSize: G.Type.small
    }
    MouseArea {
        id: cardArea
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: card.clicked()
    }
}
