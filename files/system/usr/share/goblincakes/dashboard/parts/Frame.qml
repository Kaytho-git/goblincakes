// (Dashboard v2 step 1: shared by Main.qml and MainV2.qml)
// v2 with the glass (step 3, Stil: Levande + a desktop picture): the frames are see-through – a frame that sets its
// own color keeps it. Klassisk has no glassOn: as before.
import QtQuick
import "../../qml/Goblin" as G
import "../../qml/Goblin/glass.js" as Glass

G.Frame {
    color: Window.window && Window.window.glassOn === true ? Qt.rgba(0.043, 0.063, 0.094, Glass.a(0.72, typeof look !== "undefined" ? look : null)) : "#0B1018"
}
