// The bottom of the dashboard: GOBLINCAKES' own programs (small) above the dock's programs and "Alla program"
// (Dashboard v2 step 1: out of Main.qml – shared by Main.qml and MainV2.qml)
import QtQuick
import "../../qml/Goblin" as G

Rectangle {
    id: bottomBar
    property var win   // the dashboard window
    property bool ownNames: true   // v2: GOBLINCAKES' own programs without their names (the user, 5 Dec)
    signal allPressed()            // "Alla program" – the window empties its search and shows them
    height: 112 + (ownRow.visible ? ownRow.height : 0)
    color: "#0B1018"
    Rectangle { width: parent.width; height: 1; color: "#1A2438" }
    // GOBLINCAKES' own programs, smaller, above the programs in every view (10 Nov, the user's wish)
    Row {
        id: ownRow
        visible: win.own.length > 0
        anchors.horizontalCenter: parent.horizontalCenter
        y: 10
        height: bottomBar.ownNames ? 56 : 42
        spacing: 6
        Repeater {
            model: win.own
            Rectangle {
                required property var modelData
                width: bottomBar.ownNames ? 72 : 46
                height: bottomBar.ownNames ? 56 : 42
                color: ownArea.containsMouse && !win.living ? "#12203A" : "transparent"
                AppIcon {
                    y: bottomBar.ownNames ? 4 : 6
                    anchors.horizontalCenter: parent.horizontalCenter
                    lifted: ownArea.containsMouse
                    side: 30
                    icon: modelData.icon
                    name: modelData.name
                }
                Text {
                    visible: bottomBar.ownNames
                    y: 38
                    width: parent.width - 4
                    anchors.horizontalCenter: parent.horizontalCenter
                    horizontalAlignment: Text.AlignHCenter
                    elide: Text.ElideRight
                    text: modelData.name.replace(/^GOBLINCAKES /, "")
                    color: "#8B98AD"
                    font.family: "IBM Plex Sans"
                    font.pixelSize: G.Type.meta
                }
                MouseArea {
                    id: ownArea
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: backend.launch(modelData.path)
                }
            }
        }
    }
    Row {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.verticalCenter: parent.bottom
        anchors.verticalCenterOffset: -56
        spacing: 14
        Repeater {
            model: win.bottom
            Rectangle {
                required property var modelData
                width: 84
                height: 88
                color: dockArea.containsMouse && !win.living ? "#12203A" : "transparent"
                AppIcon {
                    y: 6
                    anchors.horizontalCenter: parent.horizontalCenter
                    lifted: dockArea.containsMouse
                    side: 52
                    icon: modelData.icon
                    name: modelData.name
                }
                Text {
                    y: 66
                    width: parent.width
                    horizontalAlignment: Text.AlignHCenter
                    elide: Text.ElideRight
                    text: modelData.name
                    color: "#C3CCDA"
                    font.family: "IBM Plex Sans"
                    font.pixelSize: G.Type.small
                }
                MouseArea {
                    id: dockArea
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: backend.launch(modelData.path)
                }
            }
        }
        Rectangle {
            width: 84
            height: 88
            color: allArea.containsMouse ? "#12203A" : "transparent"
            Rectangle {
                y: 6
                anchors.horizontalCenter: parent.horizontalCenter
                width: 52
                height: 52
                color: "transparent"
                border.width: 1
                antialiasing: true   // a 1-unit border at 90–94 % is < 1 px: without this a side vanishes (22 Nov)
                border.color: win.mid === "apps" ? accent.color : "#1E2A40"
                Grid {
                    anchors.centerIn: parent
                    columns: 3
                    spacing: 6
                    Repeater { model: 9; Rectangle { width: 8; height: 8; color: "#8B98AD" } }
                }
            }
            Text {
                y: 66
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                text: "Alla program"
                color: "#C3CCDA"
                font.family: "IBM Plex Sans"
                font.pixelSize: G.Type.small
            }
            MouseArea {
                id: allArea
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: bottomBar.allPressed()
            }
        }
    }
}
