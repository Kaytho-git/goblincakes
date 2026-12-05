// ── Goblin AI v2: KOMMANDON (5 Dec, the remake): the /commands as tiles – the command and what it does; a press runs
// it, or writes it in the input when it needs more (as Klassisk's KOMMANDON box: win.useCommand). Your own buttons
// (Inställningar → Egna knappar, also /<namn>) under them. ──
import QtQuick
import "../qml/Goblin" as G

Flickable {
    id: page
    property var win   // Goblin AI's window
    readonly property real colW: Math.min(1100, width - 80)
    readonly property int cols: Math.max(1, Math.floor((colW + 12) / 292))
    readonly property real tileW: (colW - 12 * (cols - 1)) / cols
    readonly property var own: JSON.parse(backend.daily)
    contentHeight: col.implicitHeight + 64
    clip: true
    boundsBehavior: Flickable.StopAtBounds

    component Heading: Row {
        property string text
        property string count
        spacing: 10
        Text {
            text: parent.text
            color: "#8B98AD"
            font.family: "Chakra Petch"
            font.weight: Font.DemiBold
            font.pixelSize: G.Type.meta
            font.letterSpacing: 2
        }
        Text {
            text: parent.count
            color: "#5C6880"
            font.family: "IBM Plex Mono"
            font.pixelSize: G.Type.meta
        }
    }

    Column {
        id: col
        x: 40
        y: 32
        width: page.colW
        spacing: 14

        Heading { text: "KOMMANDON"; count: String(win.commands.length) }
        Text {
            width: parent.width
            wrapMode: Text.WordWrap
            text: "Skriv / i rutan på Svar för att se dem där också. Tryck på ett kommando för att köra det – behöver det mer skrivs det i rutan åt dig."
            color: "#8B98AD"
            font.family: "IBM Plex Sans"
            font.pixelSize: G.Type.small
        }
        Flow {
            width: parent.width
            spacing: 12
            Repeater {
                model: win.commands
                V2Tile {
                    required property var modelData
                    width: page.tileW
                    mono: true
                    title: "/" + modelData.name + (modelData.args ? " …" : "")
                    note: modelData.note
                    onClicked: win.useCommand(modelData)
                }
            }
        }

        Item { width: 1; height: 18; visible: page.own.length > 0 }
        Heading { visible: page.own.length > 0; text: "DINA KNAPPAR"; count: String(page.own.length) }
        Flow {
            visible: page.own.length > 0
            width: parent.width
            spacing: 12
            Repeater {
                model: page.own
                V2Tile {
                    required property var modelData
                    required property int index
                    width: page.tileW
                    title: modelData.name
                    note: modelData.model ? "svarar med " + win.modelName(modelData.model) : "svarar med den valda modellen"
                    dim: backend.busy
                    onClicked: if (!backend.busy) { win.view = "chat"; backend.runButton(index); }
                }
            }
        }
    }
    G.FastWheel { flick: page }
}
