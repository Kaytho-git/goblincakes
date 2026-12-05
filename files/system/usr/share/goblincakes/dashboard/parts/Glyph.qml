// A line-drawn symbol (24 × 24 SVG path)
// (Dashboard v2 step 1: shared by Main.qml and MainV2.qml)
import QtQuick
import QtQuick.Shapes
import "../../qml/Goblin" as G

Shape {
    id: glyph
    property string path
    property color stroke: "#C3CCDA"
    property bool filled: false
    width: 24
    height: 24
    preferredRendererType: Shape.CurveRenderer
    ShapePath {
        strokeColor: glyph.filled ? "transparent" : glyph.stroke
        strokeWidth: 1.6
        fillColor: glyph.filled ? glyph.stroke : "transparent"
        capStyle: ShapePath.SquareCap
        joinStyle: ShapePath.MiterJoin
        PathSvg { path: glyph.path }
    }
}
