// v2 in Stil: Levande (Goblin AI v2 first, qml/Goblin since GoblinShare v2 5 Dec): the desktop's picture small and
// blurred (Dashboard v2's dash.glass_picture), darkened, behind the whole window – first in it with z: -1.
//   G.V2Glass { id: glassBg; on: win.glassOn; source: backend.glass }
import QtQuick
import "glass.js" as Glass

Item {
    property bool on: false
    property string source
    property int fillMode: Image.Stretch
    property bool real: false   // real glass (KWin's blur behind the window, 6 Dec): only the tone, no picture   // GoblinAmp: PreserveAspectCrop (a small window, rolled up a thin strip)
    anchors.fill: parent
    z: -1
    visible: on
    Image {
        visible: !parent.real
        anchors.fill: parent
        fillMode: parent.fillMode
        smooth: true
        source: parent.on && !parent.real && parent.source !== "" ? "file://" + parent.source : ""
    }
    Rectangle { anchors.fill: parent; color: "#07090D"; opacity: Glass.a(0.62, typeof look !== "undefined" ? look : null) }   // Glasets toning (6 Dec)
}
