// v2's menu at the left for a Goblin program (GoblinRecorder v2 first, 6 Dec – Goblin AI's V2Side without its own
// parts: the projects, the dragging, the terminal's dot). As Dashboard v2's and Goblin AI v2's menu: no frames, the
// chosen row in accent.dim with the accent line at the right, a line-drawn symbol per row. A standing window
// (compact): only the symbols.
//   G.V2Menu {
//       rows: [{ "name": "Inspelningar", "to": "videos", "icon": "M4 6h12v12H4z" }, …]   // icon = an SVG path, 24 × 24
//       current: win.tab
//       onPicked: to => win.tab = to
//       profile: Column { … }      // the program's own top (its picture, name, state)
//       foot: backend.version      // small at the bottom ("" = none)
//   }
import QtQuick
import QtQuick.Shapes

Rectangle {
    id: menu
    property var rows: []
    property string current: ""
    property bool compact: false
    property string foot: ""
    property alias profile: topSlot.data
    readonly property bool moving: typeof look !== "undefined" && !!look && look.motion === true
    signal picked(string to)
    color: "transparent"

    // A line-drawn symbol (24 × 24, as Dashboard v2's Glyph)
    component Glyph: Shape {
        id: glyph
        property string path
        property color stroke: "#C3CCDA"
        width: 24
        height: 24
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            strokeColor: glyph.stroke
            strokeWidth: 1.6
            fillColor: "transparent"
            capStyle: ShapePath.SquareCap
            joinStyle: ShapePath.MiterJoin
            PathSvg { path: glyph.path }
        }
    }

    // ── The program's own top ──
    Item {
        id: topSlot
        width: parent.width
        height: children.length ? children[0].y + children[0].height : 0   // the program's top: one item
    }

    // ── The rows ──
    Item { id: topLine; y: topSlot.height; width: parent.width; height: 1 }   // the place only – no line (the user 12 Dec)
    ListView {
        id: menuList
        anchors { top: topLine.bottom; topMargin: 8; bottom: footText.top; bottomMargin: 6 }
        width: parent.width
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        model: menu.rows
        delegate: Rectangle {
            id: item
            required property var modelData
            readonly property bool on: menu.current === modelData.to
            width: menuList.width - (menuBar.needed ? 12 : 0)
            height: 46
            color: on ? accent.dim : itemArea.containsMouse ? "#121A28" : "transparent"
            Behavior on color { enabled: menu.moving; ColorAnimation { duration: 160 } }
            Rectangle { visible: item.on; anchors.right: parent.right; width: 3; height: parent.height; color: accent.color }
            Glyph {
                x: menu.compact ? Math.round((menu.width - width) / 2) : 22
                anchors.verticalCenter: parent.verticalCenter
                path: item.modelData.icon || ""
                stroke: item.on ? accent.text : "#8B98AD"
            }
            Text {
                visible: !menu.compact
                anchors { left: parent.left; leftMargin: 58; right: parent.right; rightMargin: 12; verticalCenter: parent.verticalCenter }
                elide: Text.ElideRight
                text: item.modelData.name
                color: "#E6ECF5"
                font.family: "IBM Plex Sans"
                font.pixelSize: Type.body
            }
            MouseArea {
                id: itemArea
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: menu.picked(item.modelData.to)
            }
        }
        FastWheel { flick: menuList }
    }
    FlatScrollBar { id: menuBar; flick: menuList; margin: 2; endMargin: 0; trackColor: "transparent" }
    Text {
        id: footText
        visible: !menu.compact && text !== ""
        anchors { left: parent.left; leftMargin: 22; right: parent.right; rightMargin: 12; bottom: parent.bottom; bottomMargin: 14 }
        height: visible ? implicitHeight : 0
        elide: Text.ElideRight
        text: menu.foot
        color: "#5C6880"
        font.family: "IBM Plex Mono"
        font.pixelSize: Type.meta
    }
}
