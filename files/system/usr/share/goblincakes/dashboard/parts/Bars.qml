// The history as small bars (0–100), the newest to the right
// (Dashboard v2 step 1: shared by Main.qml and MainV2.qml)
import QtQuick
import "../../qml/Goblin" as G

Item {
    id: bars
    property var values: []
    property int count: 40
    Row {
        anchors.fill: parent
        spacing: 3
        Repeater {
            model: bars.count
            Item {
                required property int index
                readonly property int at: index - (bars.count - bars.values.length)
                width: (bars.width - (bars.count - 1) * 3) / bars.count
                height: bars.height
                Rectangle {
                    anchors.bottom: parent.bottom
                    width: parent.width
                    height: parent.at < 0 ? 2 : Math.max(2, bars.height * bars.values[parent.at] / 100)
                    color: parent.at < 0 ? "#1A2438" : accent.color
                }
            }
        }
    }
}
