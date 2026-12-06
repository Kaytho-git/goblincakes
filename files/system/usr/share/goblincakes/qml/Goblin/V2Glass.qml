// v2 in Stil: Levande (Goblin AI v2 first, qml/Goblin since GoblinShare v2 5 Dec): the desktop's picture small and
// blurred (Dashboard v2's dash.glass_picture), darkened, behind the whole window – first in it with z: -1.
//   G.V2Glass { id: glassBg; on: win.glassOn; source: backend.glass }
import QtQuick

Item {
    property bool on: false
    property string source
    property int fillMode: Image.Stretch   // GoblinAmp: PreserveAspectCrop (a small window, rolled up a thin strip)
    anchors.fill: parent
    z: -1
    visible: on
    Image {
        anchors.fill: parent
        fillMode: parent.fillMode
        smooth: true
        source: parent.on && parent.source !== "" ? "file://" + parent.source : ""
    }
    Rectangle { anchors.fill: parent; color: "#07090D"; opacity: 0.62 }
}
