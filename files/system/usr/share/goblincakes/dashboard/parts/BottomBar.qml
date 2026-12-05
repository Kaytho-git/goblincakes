// The bottom of the dashboard: GOBLINCAKES' own programs (small) above the dock's programs and "Alla program"
// (Dashboard v2 step 1: out of Main.qml – shared by Main.qml and MainV2.qml)
import QtQuick
import "../../qml/Goblin" as G

Rectangle {
    id: bottomBar
    property var win   // the dashboard window
    property bool ownNames: true   // v2: GOBLINCAKES' own programs without their names (the user, 5 Dec)
    // v2 (the user 5 Dec: "förminska med 50 % på dom stora ikonerna", names only under the mouse): half the icons
    property bool compact: false
    property bool line: true       // the line at the top (v2's glass: none – "ta bort ramarna")
    signal allPressed()            // "Alla program" – the window empties its search and shows them
    readonly property int dockSide: compact ? 26 : 52
    readonly property int dockW: compact ? 40 : 84
    readonly property int dockH: compact ? 36 : 88
    height: (compact ? 52 : 112) + (ownRow.visible ? ownRow.height : 0)
    color: "#0B1018"
    Rectangle { visible: bottomBar.line; width: parent.width; height: 1; color: "#1A2438" }
    // The name over an icon under the mouse (compact: the icons have no names under them)
    component Tip: Rectangle {
        property string text
        property bool shown
        visible: bottomBar.compact && shown
        z: 100
        anchors.horizontalCenter: parent.horizontalCenter
        y: -height - 6
        width: tipText.implicitWidth + 16
        height: 24
        color: "#0B1018"
        border.width: 1
        antialiasing: true
        border.color: "#1E2A40"
        Text {
            id: tipText
            anchors.centerIn: parent
            text: parent.text
            color: "#E6ECF5"
            font.family: "IBM Plex Sans"
            font.pixelSize: G.Type.meta
        }
    }
    // GOBLINCAKES' own programs, smaller, above the programs in every view (10 Nov, the user's wish)
    Row {
        id: ownRow
        visible: win.own.length > 0
        anchors.horizontalCenter: parent.horizontalCenter
        y: bottomBar.compact ? 8 : 10
        height: bottomBar.ownNames ? 56 : bottomBar.compact ? 30 : 42
        spacing: bottomBar.compact ? 4 : 6
        Repeater {
            model: win.own
            Rectangle {
                required property var modelData
                width: bottomBar.ownNames ? 72 : bottomBar.compact ? 32 : 46
                height: bottomBar.ownNames ? 56 : bottomBar.compact ? 30 : 42
                color: ownArea.containsMouse && !win.living ? "#12203A" : "transparent"
                AppIcon {
                    y: bottomBar.ownNames ? 4 : bottomBar.compact ? 4 : 6
                    anchors.horizontalCenter: parent.horizontalCenter
                    lifted: ownArea.containsMouse
                    side: bottomBar.compact ? 22 : 30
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
                Tip { text: modelData.name; shown: ownArea.containsMouse }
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
        anchors.verticalCenterOffset: bottomBar.compact ? -26 : -56
        spacing: bottomBar.compact ? 10 : 14
        Repeater {
            model: win.bottom
            Rectangle {
                required property var modelData
                width: bottomBar.dockW
                height: bottomBar.dockH
                color: dockArea.containsMouse && !win.living ? "#12203A" : "transparent"
                AppIcon {
                    y: bottomBar.compact ? 5 : 6
                    anchors.horizontalCenter: parent.horizontalCenter
                    lifted: dockArea.containsMouse
                    side: bottomBar.dockSide
                    icon: modelData.icon
                    name: modelData.name
                }
                Text {
                    visible: !bottomBar.compact
                    y: 66
                    width: parent.width
                    horizontalAlignment: Text.AlignHCenter
                    elide: Text.ElideRight
                    text: modelData.name
                    color: "#C3CCDA"
                    font.family: "IBM Plex Sans"
                    font.pixelSize: G.Type.small
                }
                Tip { text: modelData.name; shown: dockArea.containsMouse }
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
            width: bottomBar.dockW
            height: bottomBar.dockH
            color: allArea.containsMouse && !(bottomBar.compact && win.living) ? "#12203A" : "transparent"
            Rectangle {
                y: bottomBar.compact ? 5 : 6
                anchors.horizontalCenter: parent.horizontalCenter
                width: bottomBar.dockSide
                height: bottomBar.dockSide
                color: "transparent"
                border.width: 1
                antialiasing: true   // a 1-unit border at 90–94 % is < 1 px: without this a side vanishes (22 Nov)
                border.color: win.mid === "apps" ? accent.color : "#1E2A40"
                Grid {
                    anchors.centerIn: parent
                    columns: 3
                    spacing: bottomBar.compact ? 3 : 6
                    Repeater { model: 9; Rectangle { width: bottomBar.compact ? 4 : 8; height: width; color: "#8B98AD" } }
                }
            }
            Text {
                visible: !bottomBar.compact
                y: 66
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                text: "Alla program"
                color: "#C3CCDA"
                font.family: "IBM Plex Sans"
                font.pixelSize: G.Type.small
            }
            Tip { text: "Alla program"; shown: allArea.containsMouse }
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
