// ── Kakan's reports ──
// (Dashboard v2 step 1: out of Main.qml – shared by Main.qml and MainV2.qml)
import QtQuick
import "../../qml/Goblin" as G

Item {
    id: view
    property var win   // the dashboard window
    Item {
        id: reportView
        visible: win.mid === "reports"
        anchors.fill: parent
        Row {
            id: reportHead
            spacing: 14
            BigTitle { id: reportTitle; text: (/[A-Z]{2}$/.test(win.ai) ? win.ai + ":s" : /[sxz]$/i.test(win.ai) ? win.ai : win.ai + "s").toUpperCase() + " RAPPORTER" }
            SubTitle { anchors.baseline: reportTitle.baseline; text: "det hon har lämnat till Claude · tryck för att läsa" }
        }
        ListView {
            id: reportList
            anchors { top: reportHead.bottom; topMargin: 16; left: parent.left; right: parent.right; bottom: parent.bottom }
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            model: win.reports.rows || []
            delegate: Rectangle {
                required property var modelData
                width: reportList.width
                height: 56
                color: reportHover.containsMouse ? "#101A2C" : "transparent"
                Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: "#1A2438" }
                Rectangle { visible: modelData.new; width: 3; height: parent.height - 1; color: accent.color }
                Cell { x: 14; width: 150; height: parent.height; horizontalAlignment: Text.AlignLeft; text: modelData.when; color: "#8B98AD" }
                Cell { x: 172; width: parent.width - 184; height: parent.height; horizontalAlignment: Text.AlignLeft; text: modelData.title }
                MouseArea {
                    id: reportHover
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: backend.openFile(modelData.path)
                }
            }
            FastWheel { dash: win; flick: reportList }
        }
        FlatScrollBar { flick: reportList }
    }
}
