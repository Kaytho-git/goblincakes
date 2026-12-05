// ── Goblin AI v2: MODELLER (5 Dec, the remake): who answers, as tiles under each group's heading (Allmänt, Lokal AI,
// the services) – a press chooses it (backend.setModel), the chosen one in accent.dim with the accent line; a local
// model in memory says so in green. "Hantera modeller …" = Inställningar at Lokal AI, as Klassisk's "Hantera …". ──
import QtQuick
import "../qml/Goblin" as G

Flickable {
    id: page
    property var win   // Goblin AI's window
    readonly property real colW: Math.min(1100, width - 80)
    readonly property int cols: Math.max(1, Math.floor((colW + 12) / 292))
    readonly property real tileW: (colW - 12 * (cols - 1)) / cols
    // win.modelRows ({header} | a model) → [{name, models}]
    readonly property var groups: {
        const out = [];
        for (const r of win.modelRows) {
            if (r.header !== undefined)
                out.push({ "name": r.header, "models": [] });
            else if (out.length)
                out[out.length - 1].models.push(r);
        }
        return out;
    }
    contentHeight: col.implicitHeight + 64
    clip: true
    boundsBehavior: Flickable.StopAtBounds

    function icon(group) {
        return group === "Allmänt" ? "M12 3l2.2 6.8L21 12l-6.8 2.2L12 21l-2.2-6.8L3 12l6.8-2.2z"
             : group === "Lokal AI" ? "M7 7h10v10H7zM10 3v4M14 3v4M10 17v4M14 17v4M3 10h4M3 14h4M17 10h4M17 14h4"
             : "M7 18h10a4 4 0 0 0 .5-8A6 6 0 0 0 6 11a3.5 3.5 0 0 0 1 7z";
    }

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

        Text {
            width: parent.width
            wrapMode: Text.WordWrap
            text: "Tryck på en modell för att välja vem som svarar. Den valda gäller tills du byter – /modell i rutan på Svar gör samma sak."
            color: "#8B98AD"
            font.family: "IBM Plex Sans"
            font.pixelSize: G.Type.small
        }
        Repeater {
            model: page.groups
            Column {
                id: group
                required property var modelData
                required property int index
                width: col.width
                spacing: 14
                Item { width: 1; height: group.index === 0 ? 0 : 4 }
                Heading { text: group.modelData.name.toUpperCase(); count: String(group.modelData.models.length) }
                Flow {
                    width: parent.width
                    spacing: 12
                    Repeater {
                        model: group.modelData.models
                        V2Tile {
                            required property var modelData
                            width: page.tileW
                            icon: page.icon(group.modelData.name)
                            title: modelData.name || modelData.note || ""
                            sub: modelData.name ? (modelData.short || "").replace(/ · $/, "") : ""
                            subMono: false
                            note: modelData.inMemory ? "i minnet – svarar direkt" : ""
                            noteColor: "#4CC38A"
                            dim: !modelData.name
                            chosen: !!modelData.name && backend.model === modelData.id
                            onClicked: if (modelData.name) backend.setModel(modelData.id)
                        }
                    }
                }
            }
        }
        Text {
            visible: win.modelRows.length <= 2
            width: parent.width
            wrapMode: Text.WordWrap
            text: backend.modelsLoading ? "Hämtar modellerna …" : "Lägg till en tjänst eller lokal AI under Inställningar."
            color: "#8B98AD"
            font.family: "IBM Plex Sans"
            font.pixelSize: G.Type.body
        }
        Item { width: 1; height: 4 }
        Flow {
            width: parent.width
            spacing: 12
            V2Tile {
                width: page.tileW
                icon: "M4 7h10M18 7h2M4 17h4M12 17h8M14 5v4M8 15v4"
                title: "Hantera modeller …"
                sub: "tjänster, nycklar och lokal AI"
                dim: true
                onClicked: win.openSettings("lokal")
            }
        }
    }
    G.FastWheel { flick: page }
}
