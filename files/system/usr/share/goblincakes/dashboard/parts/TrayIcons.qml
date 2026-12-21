// The system tray as icons – press for more; then KVOT and the power button (11 Nov)
// (Dashboard v2: out of Main.qml – shared by Main.qml and MainV2.qml)
import QtQuick
import "../../qml/Goblin" as G

Row {
    property var win   // the dashboard window
    id: trayRow
    property bool showQuota: true   // v2: KVOT is the ring at the top instead
    property int cell: 40   // an icon's width (v2's menu: narrower)
    spacing: cell < 40 ? 2 : 4
    Repeater {
        model: win.trayIcons
        Rectangle {
            required property var modelData
            readonly property bool on: backend.tray === modelData.id
            width: trayRow.cell
            height: 36
            color: on ? accent.dim : trayArea.containsMouse ? "#1A2438" : "transparent"
            border.width: 1
            antialiasing: true   // a 1-unit border at 90–94 % is < 1 px: without this a side vanishes (22 Nov)
            border.color: on ? accent.color : "#1E2A40"
            Glyph {
                anchors.centerIn: parent
                scale: 0.8
                path: win.trayPaths[parent.modelData.id] || ""
                stroke: parent.on ? "#E6ECF5" : "#C3CCDA"
            }
            // NOTISER: how many are unread (since the box was last opened), like Plasma's bell
            Rectangle {
                readonly property int count: parent.modelData.id === "notiser" ? (win.notices.unread || 0) : 0
                visible: count > 0
                anchors { right: parent.right; top: parent.top; margins: -4 }
                width: Math.max(16, badgeText.implicitWidth + 8)
                height: 16
                color: accent.color
                Text {
                    id: badgeText
                    anchors.centerIn: parent
                    text: parent.count > 99 ? "99+" : parent.count
                    color: accent.on
                    font.family: "IBM Plex Sans"
                    font.weight: Font.DemiBold
                    font.pixelSize: G.Type.meta
                }
            }
            MouseArea {
                id: trayArea
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: { win.box = ""; backend.openTray(parent.modelData.id); }
            }
        }
    }
    Item { width: trayRow.cell < 40 ? 2 : 8; height: 36 }
    // KVOT (11 Nov – was a frame at the bottom left): red when a window is at 90 % or more
    TopIcon {
        width: trayRow.cell
        visible: trayRow.showQuota && (win.quota.services || []).length > 0
        on: win.box === "kvot"
        path: "M3 17a9 9 0 0 1 18 0M12 17l4-6M6 13l1 1M18 13l-1 1M12 8v1"
        warn: (win.quota.services || []).some(sv => (sv.windows || []).some(w => w.percent >= 90))
        onClicked: { backend.closeTray(); win.box = win.box === "kvot" ? "" : "kvot"; if (win.box === "kvot") backend.quotaNow(); }
    }
    // The power button (11 Nov – the dashboard layout has no top bar): the logout screen
    TopIcon {
        width: trayRow.cell
        path: "M12 3v9M7.5 6.5a7 7 0 1 0 9 0"
        onClicked: { win.box = ""; backend.closeTray(); backend.power(); }
    }
}
