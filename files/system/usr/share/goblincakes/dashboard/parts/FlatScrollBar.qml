// (Dashboard v2 step 1: shared by Main.qml and MainV2.qml; v2's glass (step 3): no track, only the handle)
import QtQuick
import "../../qml/Goblin" as G

G.FlatScrollBar { margin: 2; endMargin: 0; trackColor: Window.window && Window.window.glassOn === true ? "transparent" : "#0B1018" }
