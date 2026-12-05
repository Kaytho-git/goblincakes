// A number with its label under it
// (Dashboard v2 step 1: shared by Main.qml and MainV2.qml)
import QtQuick
import "../../qml/Goblin" as G

Frame {
    property string value
    property string label
    property color tint: "#E6ECF5"
    height: 74
    Text {
        y: 12
        anchors.horizontalCenter: parent.horizontalCenter
        text: parent.value
        color: parent.tint
        font.family: "Chakra Petch"
        font.weight: Font.Bold
        font.pixelSize: 22
    }
    Text {
        y: 46
        anchors.horizontalCenter: parent.horizontalCenter
        text: parent.label
        color: "#8B98AD"
        font.family: "IBM Plex Sans"
        font.pixelSize: G.Type.meta
        font.letterSpacing: 1
    }
}
