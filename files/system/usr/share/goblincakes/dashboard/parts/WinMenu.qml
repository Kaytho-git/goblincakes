// (Dashboard v2: out of Main.qml – shared by Main.qml and MainV2.qml)
import QtQuick
import "../../qml/Goblin" as G

Frame {
    property var win   // the dashboard window
    id: winMenuBox
    visible: !!win.winMenu
    x: win.winMenu ? win.winMenu.x : 0
    y: win.winMenu ? win.winMenu.y : 0
    z: 5
    width: 200
    height: menuColumn.implicitHeight + 16
    border.color: accent.color
    MouseArea { anchors.fill: parent }   // a press in the menu is not a press on what lies under it
    Column {
        id: menuColumn
        x: 8
        y: 8
        width: parent.width - 16
        Text {
            width: parent.width
            height: 28
            verticalAlignment: Text.AlignVCenter
            elide: Text.ElideRight
            text: win.winMenu ? win.winMenu.name : ""
            color: "#8B98AD"
            font.family: "IBM Plex Sans"
            font.pixelSize: G.Type.small
            font.capitalization: Font.AllUppercase
        }
        Repeater {
            model: [{text: "Växla till", act: "activate"}, {text: "Stäng", act: "close"}]
            Rectangle {
                required property var modelData
                width: menuColumn.width
                height: 36
                color: itemArea.containsMouse ? "#1A2438" : "transparent"
                Text {
                    anchors { left: parent.left; leftMargin: 8; verticalCenter: parent.verticalCenter }
                    text: modelData.text
                    color: modelData.act === "close" && itemArea.containsMouse ? "#E5534B" : "#E6ECF5"
                    font.family: "IBM Plex Sans"
                    font.pixelSize: G.Type.body
                }
                MouseArea {
                    id: itemArea
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        const id = win.winMenu.id;
                        win.winMenu = null;
                        if (modelData.act === "close")
                            backend.closeWindow(id);
                        else
                            backend.activate(id);
                    }
                }
            }
        }
    }
}
