// BYGGEN's steps: ✓ done, ● going on, ✗ went wrong, ○ left, – skipped
// (Dashboard v2 step 1: shared by Main.qml and MainV2.qml)
import QtQuick
import "../../qml/Goblin" as G

Text {
    property var dash   // the dashboard window (its resultColor)
    property string kind: ""
    property bool small: false
    width: small ? 16 : 20
    horizontalAlignment: Text.AlignHCenter
    font.family: "IBM Plex Sans"
    font.pixelSize: small ? 13 : 15
    font.weight: Font.Bold
    text: ({"ok": "✓", "run": "●", "fail": "✗", "wait": "○", "off": "–"})[kind] || "·"
    color: kind === "wait" ? "#4A5870" : dash.resultColor(kind)
    SequentialAnimation on opacity {
        running: kind === "run"
        loops: Animation.Infinite
        alwaysRunToEnd: true
        NumberAnimation { to: 0.35; duration: 700 }
        NumberAnimation { to: 1; duration: 700 }
    }
}
