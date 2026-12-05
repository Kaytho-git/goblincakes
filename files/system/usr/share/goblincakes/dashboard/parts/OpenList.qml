// (Dashboard v2: out of Main.qml – shared by Main.qml and MainV2.qml)
import QtQuick
import "../../qml/Goblin" as G

ListView {
    property var win   // the dashboard window
    property Item menuLayer   // the window's scaled layer (zoomer.layer): the right-click menu is placed in it
    id: openList
    orientation: ListView.Horizontal
    spacing: 8
    clip: true
    boundsBehavior: Flickable.StopAtBounds
    model: win.windows
    delegate: Rectangle {
        G.Light { hovered: chipArea.containsMouse }
        required property var modelData
        required property int index
        width: Math.min(260, chipRow.implicitWidth + 24)
        height: 44
        color: chipArea.containsMouse ? accent.dim : "#0E1420"
        border.width: 1
        antialiasing: true   // a 1-unit border at 90–94 % is < 1 px: without this a side vanishes (22 Nov)
        border.color: index === 0 || chipArea.containsMouse ? accent.color : "#1E2A40"
        opacity: modelData.min ? 0.6 : 1
        Row {
            id: chipRow
            x: 10
            anchors.verticalCenter: parent.verticalCenter
            spacing: 10
            AppIcon { side: 24; icon: modelData.icon; name: modelData.name; anchors.verticalCenter: parent.verticalCenter }
            Text {
                anchors.verticalCenter: parent.verticalCenter
                width: Math.min(implicitWidth, 200)
                elide: Text.ElideRight
                text: modelData.name
                color: "#E6ECF5"
                font.family: "IBM Plex Sans"
                font.pixelSize: G.Type.body
            }
        }
        MouseArea {
            id: chipArea
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            onClicked: mouse => {
                if (mouse.button === Qt.RightButton) {
                    // the small menu under the chip (10 Nov, the user's wish: close a program from here)
                    const at = mapToItem(openList.menuLayer, 0, height);
                    win.winMenu = {id: modelData.id, name: modelData.name,
                                   x: Math.min(at.x, openList.menuLayer.width - 220), y: at.y + 4};
                } else {
                    win.winMenu = null;
                    backend.activate(modelData.id);
                }
            }
        }
    }
    Text {
        anchors.verticalCenter: parent.verticalCenter
        visible: win.windows.length === 0
        text: "Inga program är öppna"
        color: "#5C6880"
        font.family: "IBM Plex Sans"
        font.pixelSize: G.Type.small
    }
}
