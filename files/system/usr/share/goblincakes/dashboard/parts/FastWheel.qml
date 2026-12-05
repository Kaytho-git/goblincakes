// (Dashboard v2 step 1: shared by Main.qml and MainV2.qml)
import QtQuick
import "../../qml/Goblin" as G

// shared (qml/Goblin, P16); sideways = another view
G.FastWheel {
    property var dash   // the dashboard window (its nudgeView)
    takeSideways: true
    onSideways: amount => dash.nudgeView(amount)
}
