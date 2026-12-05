// A thin bar: how much of something is used
// (Dashboard v2 step 1: shared by Main.qml and MainV2.qml)
import QtQuick
import "../../qml/Goblin" as G

Rectangle {
    property real percent: 0
    property bool warn: false
    height: 6
    color: "#1A2438"
    Rectangle {
        width: parent.width * Math.max(0, Math.min(100, parent.percent)) / 100
        G.Glide on width {}   // Stil: Levande – the bar glides to the new value
        height: parent.height
        color: parent.warn ? "#F06B6B" : accent.color
    }
}
