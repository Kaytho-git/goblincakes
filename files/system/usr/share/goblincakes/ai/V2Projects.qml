// ── Goblin AI v2: PROJEKT – "Hantera projekt …" in the menu (5 Dec, the remake): the folders and Kakan's projects as
// tiles, as Dashboard v2's. A folder: its menu (VS Code, Claude Code, Codex – the same folderMenu as the menu's);
// a project: chosen and a chat in it, ⚙ its settings; + Öppna mapp … and + Nytt projekt (the templates). Sorting is
// done by dragging in the menu (as Klassisk's PROJEKT). ──
import QtQuick
import "../qml/Goblin" as G

Flickable {
    id: page
    property var win   // Goblin AI's window
    property bool choosing: false   // + Nytt projekt: the templates shown
    readonly property bool moving: typeof look !== "undefined" && !!look && look.motion === true
    readonly property real colW: Math.min(1100, width - 80)
    readonly property int cols: Math.max(1, Math.floor((colW + 12) / 292))
    readonly property real tileW: (colW - 12 * (cols - 1)) / cols
    contentHeight: col.implicitHeight + 64
    clip: true
    boundsBehavior: Flickable.StopAtBounds

    function shortPath(p) { return (p || "").replace(/^\/home\/[^/]+/, "~"); }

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

        Heading { text: "MAPPAR"; count: String(win.folders.length) }
        Text {
            width: parent.width
            wrapMode: Text.WordWrap
            text: "Dina egna mappar – tryck för att öppna i VS Code, Claude Code eller Codex. Ordningen ändrar du genom att dra dem i menyn."
            color: "#8B98AD"
            font.family: "IBM Plex Sans"
            font.pixelSize: G.Type.small
        }
        Flow {
            width: parent.width
            spacing: 12
            Repeater {
                model: win.folders
                V2Tile {
                    width: page.tileW
                    id: folderTile
                    required property var modelData
                    icon: "M3 6h6l2 2h10v11H3z"
                    title: modelData.name
                    sub: page.shortPath(modelData.path)
                    note: modelData.exists ? "" : "finns inte"
                    noteColor: accent.errorBright
                    dim: !modelData.exists
                    onClicked: win.openFolderMenu(folderTile, modelData)
                }
            }
            V2Tile {
                width: page.tileW
                icon: "M12 5v14M5 12h14"
                title: "Öppna mapp …"
                sub: "lägg till en mapp i listan"
                dim: true
                onClicked: win.addFolder()
            }
        }

        Item { width: 1; height: 18 }
        Heading { text: (backend.aiName || "Goblin AI").toUpperCase() + "S PROJEKT"; count: String(win.projects.length) }
        Text {
            width: parent.width
            wrapMode: Text.WordWrap
            text: "Ett projekt har egna fasta filer och egna regler som följer med varje chatt i det. Tryck för att chatta i projektet."
            color: "#8B98AD"
            font.family: "IBM Plex Sans"
            font.pixelSize: G.Type.small
        }
        Flow {
            width: parent.width
            spacing: 12
            V2Tile {
                width: page.tileW
                icon: "M4 5h16v11H10l-5 4v-4H4z"
                title: "Inget projekt"
                sub: "vanliga chattar"
                chosen: backend.currentProject === ""
                onClicked: { backend.selectProject(""); win.view = backend.hasKeys ? "chat" : "settings"; }
            }
            Repeater {
                model: win.projects
                V2Tile {
                    width: page.tileW
                    required property var modelData
                    readonly property bool active: modelData.id === backend.currentProject
                    icon: "M3 6h6l2 2h10v11H3zM8 13h8"
                    title: modelData.name
                    sub: (modelData.files || []).length ? modelData.files.length + " fasta filer" : "inga fasta filer"
                    note: ({ "local-only": "bara lokal AI", "local-first": "lokal AI först", "cloud-first": "molnet först",
                             "cloud-only": "bara molnet" })[modelData.order] || ""
                    chosen: active
                    gear: true
                    onClicked: { backend.selectProject(modelData.id); win.view = backend.hasKeys ? "chat" : "settings"; }
                    onGearClicked: {
                        if (!active)
                            backend.selectProject(modelData.id);
                        win.removingProject = false;
                        win.view = "project";
                    }
                }
            }
            V2Tile {
                width: page.tileW
                icon: page.choosing ? "M6 6l12 12M18 6L6 18" : "M12 5v14M5 12h14"
                title: page.choosing ? "Avbryt" : "+ Nytt projekt"
                sub: page.choosing ? "" : "välj en mall"
                dim: true
                onClicked: page.choosing = !page.choosing
            }
        }
        // The templates (+ Nytt projekt)
        Flow {
            visible: page.choosing
            width: parent.width
            spacing: 8
            Repeater {
                model: page.choosing ? JSON.parse(backend.templates) : []
                G.FlatButton {
                    required property var modelData
                    small: true
                    text: modelData.name
                    onClicked: {
                        page.choosing = false;
                        backend.createProject(modelData.id);
                        win.view = "project";
                    }
                }
            }
        }
    }
    G.FastWheel { flick: page }
}
