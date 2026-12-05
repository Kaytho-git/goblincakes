// (Dashboard v2, 5 Dec: out of Main.qml – shared by Main.qml and MainV2.qml, the user: "lägg till musladdnings
// widgeten med i dashboard vid klockan")
import QtQuick
import "../../qml/Goblin" as G

// The mouse's battery (and the keyboard's, controller's, headset's) – 11 Nov, the user: "vår musladdnings widget
// synlig i dashboard med"; the same reading and colours as the desktop row: orange under 50 %, red at 10 % and below
Row {
    id: batteryRow
    property var win   // the dashboard window
    visible: win.batteries.length > 0
    spacing: 18
    readonly property var paths: ({
        "mouse": "M6 3h12v18H6z M12 3v6",
        "keyboard": "M2 6h20v12H2z M6 10h1 M10 10h1 M14 10h1 M18 10h1 M7 14h10",
        "gaming-input": "M2 8h20v10H2z M7 11v4 M5 13h4 M15 12h1 M18 14h1",
        "headset": "M4 15v-3a8 8 0 0 1 16 0v3 M3 14h4v6H3z M17 14h4v6h-4z",
        "headphones": "M4 15v-3a8 8 0 0 1 16 0v3 M3 14h4v6H3z M17 14h4v6h-4z",
        "speakers": "M6 3h12v18H6z M10 8h4 M12 13a2 2 0 1 0 0.01 0"
    })
    Repeater {
        model: win.batteries
        Row {
            id: battery
            required property var modelData
            readonly property color tone: modelData.percent <= 10 ? "#E5484D" : modelData.percent < 50 ? "#D9822B" : "#C3CCDA"
            spacing: 7
            Glyph {
                anchors.verticalCenter: parent.verticalCenter
                path: batteryRow.paths[battery.modelData.kind] || batteryRow.paths["mouse"]
                stroke: battery.tone
            }
            Column {
                anchors.verticalCenter: parent.verticalCenter
                G.Count {
                    value: battery.modelData.percent
                    suffix: battery.modelData.charging ? " % ⚡" : " %"
                    color: battery.tone
                    font.family: "IBM Plex Mono"
                    font.pixelSize: G.Type.small
                }
                Text {
                    width: Math.min(implicitWidth, 120)
                    elide: Text.ElideRight
                    text: battery.modelData.name || ""
                    color: "#5C6880"
                    font.family: "IBM Plex Sans"
                    font.pixelSize: G.Type.meta
                }
            }
        }
    }
}
