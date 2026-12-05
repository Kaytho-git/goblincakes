// ── Goblin AI v2: PROJEKT – "Hantera projekt …" in the menu (5 Dec, the remake): the folders and Kakan's projects as
// tiles, as Dashboard v2's. A folder: its menu (VS Code, Claude Code, Codex – the same folderMenu as the menu's);
// a project: chosen and a chat in it, ⚙ its settings; + Öppna mapp … and + Nytt projekt (the templates). Sorting is
// done by dragging in the menu (as Klassisk's PROJEKT). ──
import QtQuick
import QtQuick.Shapes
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
    // A tile: an icon, a name, a line under it; chosen = accent.dim with the accent line at the left
    component Tile: Rectangle {
        id: tile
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
        width: page.tileW
        height: 84
        color: chosen ? accent.dim : tileArea.containsMouse || gearArea.containsMouse ? Qt.rgba(0.9, 0.93, 0.96, 0.09) : Qt.rgba(0.9, 0.93, 0.96, 0.045)
        Behavior on color { enabled: page.moving; ColorAnimation { duration: 140 } }
        G.Light { hovered: tileArea.containsMouse }
        Rectangle { visible: tile.chosen; width: 3; height: parent.height; color: accent.color }
        Glyph {
            x: 18
            y: 18
            path: tile.icon
            stroke: tile.chosen ? accent.text : tile.dim ? "#5C6880" : "#8B98AD"
        }
        Column {
            x: 54
            y: 16
            width: parent.width - x - (tile.gear ? 44 : 16)
            spacing: 4
            Text {
                width: parent.width
                elide: Text.ElideRight
                text: tile.title
                color: tile.dim ? "#8B98AD" : "#E6ECF5"
                font.family: "IBM Plex Sans"
                font.weight: Font.DemiBold
                font.pixelSize: G.Type.body
            }
            Text {
                width: parent.width
                visible: text !== ""
                elide: Text.ElideMiddle
                text: tile.sub
                color: "#8B98AD"
                font.family: "IBM Plex Mono"
                font.pixelSize: G.Type.meta
            }
            Text {
                visible: text !== ""
                text: tile.note
                color: tile.noteColor
                font.family: "IBM Plex Sans"
                font.pixelSize: G.Type.meta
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
                Tile {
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
            Tile {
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
            Tile {
                icon: "M4 5h16v11H10l-5 4v-4H4z"
                title: "Inget projekt"
                sub: "vanliga chattar"
                chosen: backend.currentProject === ""
                onClicked: { backend.selectProject(""); win.view = backend.hasKeys ? "chat" : "settings"; }
            }
            Repeater {
                model: win.projects
                Tile {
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
            Tile {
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
