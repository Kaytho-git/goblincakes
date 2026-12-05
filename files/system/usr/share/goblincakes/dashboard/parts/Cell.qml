// A table's cell text
// (Dashboard v2 step 1: shared by Main.qml and MainV2.qml)
import QtQuick
import "../../qml/Goblin" as G

Text {
    color: "#E6ECF5"
    font.family: "IBM Plex Sans"
    font.pixelSize: G.Type.body
    elide: Text.ElideRight
    verticalAlignment: Text.AlignVCenter
    horizontalAlignment: Text.AlignRight
}
