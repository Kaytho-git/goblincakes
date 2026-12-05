// A tile in the v2 look (Goblin AI v2 first, qml/Goblin since GoblinShare v2 5 Dec) – Goblin AI v2's pages (Projekt, Kommandon – 5 Dec): an icon, a name, a line under it, a note; chosen =
// accent.dim with the accent line at the left; ⚙ under the mouse when gear. As Dashboard v2's tiles: no frame.
import QtQuick
import QtQuick.Shapes

Rectangle {
    id: tile
    readonly property bool moving: typeof look !== "undefined" && !!look && look.motion === true
    property bool mono: false   // the title in IBM Plex Mono and the accent (a /command)
    property bool subMono: true   // the line under the title in Mono (a path); false = Sans (words)
    property string icon
    property string title
    property string sub
    property string note
    property color noteColor: "#8B98AD"
    property bool chosen: false
    property bool dim: false
    property bool gear: false
    signal clicked()
    signal gearClicked()
    component Glyph: Shape {
        id: glyph
        property string path
        property color stroke: "#8B98AD"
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
    width: 280
    height: 84
    color: chosen ? accent.dim : tileArea.containsMouse || gearArea.containsMouse ? Qt.rgba(0.9, 0.93, 0.96, 0.09) : Qt.rgba(0.9, 0.93, 0.96, 0.045)
    Behavior on color { enabled: tile.moving; ColorAnimation { duration: 140 } }
    Light {}   // only the light from above – its hover line in the top edge made half a frame with the chosen line (the user 5 Dec)
    // the accent line on the left: the chosen tile's, and under the mouse it grows out from the middle
    Rectangle {
        readonly property bool on: tile.chosen || tileArea.containsMouse || gearArea.containsMouse
        anchors.verticalCenter: parent.verticalCenter
        width: 3
        height: on ? parent.height : 0
        visible: height > 0
        color: accent.color
        Behavior on height { enabled: tile.moving; NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
    }
    Glyph {
        visible: tile.icon !== ""
        x: 18
        y: 18
        path: tile.icon
        stroke: tile.chosen ? accent.text : tile.dim ? "#5C6880" : "#8B98AD"
    }
    Column {
        x: tile.icon !== "" ? 54 : 18
        y: 16
        width: parent.width - x - (tile.gear ? 44 : 16)
        spacing: 4
        Text {
            width: parent.width
            elide: Text.ElideRight
            text: tile.title
            color: tile.mono ? accent.text : tile.dim ? "#8B98AD" : "#E6ECF5"
            font.family: tile.mono ? "IBM Plex Mono" : "IBM Plex Sans"
            font.weight: tile.mono ? Font.Medium : Font.DemiBold
            font.pixelSize: Type.body
        }
        Text {
            width: parent.width
            visible: text !== ""
            elide: Text.ElideMiddle
            text: tile.sub
            color: "#8B98AD"
            font.family: tile.subMono ? "IBM Plex Mono" : "IBM Plex Sans"
            font.pixelSize: Type.meta
        }
        Text {
            visible: text !== ""
            width: parent.width
            wrapMode: Text.WordWrap
            maximumLineCount: 2
            elide: Text.ElideRight
            text: tile.note
            color: tile.noteColor
            font.family: "IBM Plex Sans"
            font.pixelSize: Type.meta
        }
    }
    MouseArea {
        id: tileArea
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: tile.clicked()
    }
    // ⚙ a project's settings – under the mouse only
    Glyph {
        visible: tile.gear
        anchors { right: parent.right; rightMargin: 14; verticalCenter: parent.verticalCenter }
        opacity: tileArea.containsMouse || gearArea.containsMouse ? 1 : 0
        path: "M4 7h10M18 7h2M4 17h4M12 17h8M16 5v4M10 15v4"
        stroke: gearArea.containsMouse ? accent.text : "#C3CCDA"
        MouseArea {
            id: gearArea
            anchors.fill: parent
            anchors.margins: -8
            enabled: tile.gear
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: tile.gearClicked()
        }
    }
}
