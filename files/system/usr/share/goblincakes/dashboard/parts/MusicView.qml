// ── MUSIK – v2's page for what plays (5 Dec, the user: "Visa spellistan och grafen i botten av rutan. ta bort
// spelaren där ifrån, döp om hela fliken till Musik"): the song and its cover, what comes next (Spotify's queue,
// or GoblinAmp's own "Nu spelas" list – backend → dash.music_queue) and the music's bars at the bottom (goblin graph's
// reading, backend.levels – only while this page shows). No buttons or time line: they are in the list at the top. ──
import QtQuick
import "../../qml/Goblin" as G

Frame {
    id: music
    property var win   // the dashboard window
    readonly property var rows: (win.queue && win.queue.rows) || []
    readonly property var levels: backend.levels || []
    onVisibleChanged: backend.setMusic(visible)
    Component.onDestruction: backend.setMusic(false)

    // The song: the cover, the title, the artist, the album and the program
    Row {
        id: songRow
        x: 20
        y: 20
        width: parent.width - 40
        spacing: 20
        Rectangle {
            width: 132
            height: 132
            color: "#0E1420"
            Image {
                anchors.fill: parent
                visible: !!win.player.art
                source: win.player.art || ""
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
                smooth: true
            }
        }
        Column {
            anchors.verticalCenter: parent.verticalCenter
            width: songRow.width - 152
            spacing: 6
            Heading { text: win.player.status === "Playing" ? "SPELAS NU" : win.player.status === "Paused" ? "PAUSAD" : "MUSIK" }
            Text {
                width: parent.width
                elide: Text.ElideRight
                text: win.player.title || "Ingenting spelas"
                color: "#E6ECF5"
                font.family: "Chakra Petch"
                font.weight: Font.Bold
                font.pixelSize: 28
            }
            Text {
                width: parent.width
                elide: Text.ElideRight
                text: win.player.artist || ""
                color: "#C3CCDA"
                font.family: "IBM Plex Sans"
                font.pixelSize: G.Type.body
            }
            Text {
                width: parent.width
                elide: Text.ElideRight
                text: [win.player.album, win.player.app ? win.player.app[0].toUpperCase() + win.player.app.slice(1) : ""].filter(t => t).join(" · ")
                color: "#8B98AD"
                font.family: "IBM Plex Sans"
                font.pixelSize: G.Type.small
            }
        }
    }

    // SPELLISTAN: what plays and what comes next
    Item {
        id: listHead
        x: 20
        y: songRow.y + songRow.height + 24
        width: parent.width - 40
        height: 30
        Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: "#1E2A40" }
        HeadCell {
            anchors.verticalCenter: parent.verticalCenter
            horizontalAlignment: Text.AlignLeft
            text: "SPELLISTAN" + (win.queue && win.queue.source ? " · " + win.queue.source.toUpperCase() : "")
        }
        HeadCell {
            anchors { right: parent.right; rightMargin: 10; verticalCenter: parent.verticalCenter }
            text: "LÄNGD"
        }
    }
    ListView {
        id: queueList
        x: 20
        anchors { top: listHead.bottom; bottom: barBox.top; bottomMargin: 16 }
        width: parent.width - 40
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        model: music.rows
        delegate: Rectangle {
            required property var modelData
            required property int index
            width: queueList.width
            height: 36
            color: modelData.now ? "#12203A" : "transparent"
            Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: "#141C2C" }
            Text {
                x: 10
                width: 30
                anchors.verticalCenter: parent.verticalCenter
                text: modelData.now ? "▶" : String(index + (music.rows.length && music.rows[0].now ? 0 : 1))
                color: modelData.now ? accent.text : "#5C6880"
                font.family: modelData.now ? "" : "IBM Plex Mono"   // ▶ from the system's font
                font.pixelSize: G.Type.meta
            }
            Text {
                x: 46
                width: (parent.width - 46 - 80) * 0.55
                anchors.verticalCenter: parent.verticalCenter
                elide: Text.ElideRight
                text: modelData.title
                color: modelData.now ? "#E6ECF5" : "#C3CCDA"
                font.family: "IBM Plex Sans"
                font.weight: modelData.now ? Font.DemiBold : Font.Normal
                font.pixelSize: G.Type.small
            }
            Text {
                x: 46 + (parent.width - 46 - 80) * 0.55 + 12
                width: (parent.width - 46 - 80) * 0.45 - 12
                anchors.verticalCenter: parent.verticalCenter
                elide: Text.ElideRight
                text: modelData.artist
                color: "#8B98AD"
                font.family: "IBM Plex Sans"
                font.pixelSize: G.Type.small
            }
            Text {
                anchors { right: parent.right; rightMargin: 10; verticalCenter: parent.verticalCenter }
                text: modelData.seconds ? win.clock(modelData.seconds) : ""
                color: "#8B98AD"
                font.family: "IBM Plex Mono"
                font.pixelSize: G.Type.meta
            }
        }
        FastWheel { dash: win; flick: queueList }
    }
    FlatScrollBar { flick: queueList }
    Text {
        anchors { top: listHead.bottom; topMargin: 12; left: listHead.left }
        visible: music.rows.length === 0
        width: listHead.width
        wrapMode: Text.WordWrap
        text: win.queue && win.queue.why ? win.queue.why
            : win.player.name ? "Spellistan visas när GoblinAmp eller Spotify spelar." : "Ingenting spelas just nu."
        color: "#8B98AD"
        font.family: "IBM Plex Sans"
        font.pixelSize: G.Type.small
    }

    // The bars at the bottom of the box – the music itself, as GoblinAmp's
    Item {
        id: barBox
        x: 20
        anchors { bottom: parent.bottom; bottomMargin: 20 }
        width: parent.width - 40
        height: 96
        Row {
            anchors.bottom: parent.bottom
            spacing: 3
            Repeater {
                model: music.levels
                Item {
                    required property real modelData
                    width: (barBox.width - 3 * (music.levels.length - 1)) / Math.max(1, music.levels.length)
                    height: barBox.height
                    Rectangle {
                        anchors.bottom: parent.bottom
                        width: parent.width
                        height: Math.max(2, Math.round(parent.height * modelData))
                        color: modelData > 0.8 ? accent.hover : accent.color
                        opacity: 0.45 + 0.55 * modelData
                    }
                }
            }
        }
    }
}
