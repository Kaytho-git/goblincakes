// ── Every program ──
// (Dashboard v2 step 1: out of Main.qml – shared by Main.qml and MainV2.qml)
import QtQuick
import "../../qml/Goblin" as G

Item {
    id: view
    property var win   // the dashboard window
    property alias grid: grid   // the search line's arrow keys move in it
    Item {
        id: appsView
        visible: win.mid === "apps"
        anchors.fill: parent
        Flow {
            id: chips
            width: parent.width
            spacing: 6
            visible: win.query === ""
            Repeater {
                model: [""].concat(win.groups)
                Rectangle {
                    required property string modelData
                    readonly property bool on: win.group === modelData
                    width: chipText.implicitWidth + 24
                    height: 32
                    color: on ? accent.dim : groupArea.containsMouse ? "#1A2438" : "transparent"
                    border.width: 1
                    antialiasing: true   // a 1-unit border at 90–94 % is < 1 px: without this a side vanishes (22 Nov)
                    border.color: on ? accent.color : "#1E2A40"
                    Text {
                        id: chipText
                        anchors.centerIn: parent
                        text: parent.modelData === "" ? "Alla" : parent.modelData
                        color: parent.on ? "#E6ECF5" : "#8B98AD"
                        font.family: "IBM Plex Sans"
                        font.pixelSize: G.Type.small
                    }
                    MouseArea {
                        id: groupArea
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: win.group = parent.modelData
                    }
                }
            }
        }
        GridView {
            id: grid
            anchors { top: chips.visible ? chips.bottom : parent.top; topMargin: chips.visible ? 14 : 0
                      left: parent.left; right: parent.right; bottom: parent.bottom }
            readonly property int columns: Math.max(1, Math.floor((width - 12) / 132))
            cellWidth: Math.floor((width - 12) / columns)
            cellHeight: 122
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            model: win.shown
            currentIndex: win.sel
            function step(by) {
                if (win.mid !== "apps" || count === 0)
                    return;
                win.sel = Math.max(0, Math.min(count - 1, win.sel + by));
                positionViewAtIndex(win.sel, GridView.Contain);
            }
            delegate: Item {
                id: cell
                required property var modelData
                required property int index
                width: grid.cellWidth
                height: grid.cellHeight
                Rectangle {
                    anchors.fill: parent
                    anchors.margins: 3
                    readonly property bool marked: cell.index === win.sel && win.query !== ""
                    color: (cellArea.containsMouse && !win.living) || marked ? "#12203A" : "transparent"
                    border.width: marked ? 1 : 0
                    antialiasing: true   // a 1-unit border at 90–94 % is < 1 px: without this a side vanishes (22 Nov)
                    border.color: accent.color
                }
                AppIcon {
                    y: 14
                    anchors.horizontalCenter: parent.horizontalCenter
                    lifted: cellArea.containsMouse
                    side: 52
                    icon: cell.modelData.icon
                    name: cell.modelData.name
                }
                Text {
                    y: 74
                    x: 8
                    width: parent.width - 16
                    horizontalAlignment: Text.AlignHCenter
                    wrapMode: Text.Wrap
                    maximumLineCount: 2
                    elide: Text.ElideRight
                    text: cell.modelData.name
                    color: "#C3CCDA"
                    font.family: "IBM Plex Sans"
                    font.pixelSize: G.Type.small
                }
                MouseArea {
                    id: cellArea
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: backend.launch(cell.modelData.path)
                }
            }
            FastWheel { dash: win; flick: grid }
        }
        FlatScrollBar { flick: grid }
        Text {
            anchors.centerIn: grid
            visible: win.shown.length === 0 && win.apps.length > 0
            text: "Inget program heter så"
            color: "#8B98AD"
            font.family: "IBM Plex Sans"
            font.pixelSize: G.Type.body
        }
    }
}
