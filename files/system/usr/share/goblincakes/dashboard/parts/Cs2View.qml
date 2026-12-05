// ── CS2 ──
// (Dashboard v2 step 1: out of Main.qml – shared by Main.qml and MainV2.qml)
import QtQuick
import "../../qml/Goblin" as G

Item {
    id: view
    property var win   // the dashboard window
    // v2 (the user 5 Dec): a map's matches fold out under it (no box to the right), a match folds out both teams
    // with every player's numbers, as the match in GoblinRecorder
    property bool foldOut: false
    property string openMap: ""
    property string openMatch: ""
    Flickable {
        id: csView
        visible: win.mid === "cs2" && !!win.cs2.count
        anchors.fill: parent
        contentHeight: csColumn.implicitHeight + 16
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        readonly property var maps: win.cs2.maps || []
        readonly property var chosen: {
            for (const m of maps)
                if (m.name === win.csMap)
                    return m;
            return maps[0] || ({"rows": [], "name": ""});
        }
        Column {
            id: csColumn
            width: csView.width
            spacing: 18
            Row {
                spacing: 14
                BigTitle { id: csTitle; text: "COUNTER-STRIKE 2" }
                SubTitle {
                    anchors.baseline: csTitle.baseline
                    text: "senaste " + (win.cs2.count || 0) + " matcherna · " + (win.cs2.all || 0) + " den här säsongen"
                }
            }
            Row {
                id: csTiles
                width: parent.width
                spacing: 10
                readonly property real cell: (width - 50) / 6
                readonly property var a: win.cs2.avg || ({})
                Tile { width: csTiles.cell; value: String(win.cs2.wins || 0); label: "VINSTER"; tint: "#3BD16F" }
                Tile { width: csTiles.cell; value: String(win.cs2.losses || 0); label: "FÖRLUSTER"; tint: "#F06B6B" }
                Tile { width: csTiles.cell; value: csTiles.a.kd || "–"; label: "K/D" }
                Tile { width: csTiles.cell; value: csTiles.a.adr || "–"; label: "ADR" }
                Tile { width: csTiles.cell; value: (csTiles.a.kast || "–") + (csTiles.a.kast && csTiles.a.kast !== "–" ? " %" : ""); label: "KAST" }
                Tile { width: csTiles.cell; value: (csTiles.a.hs || "–") + (csTiles.a.hs && csTiles.a.hs !== "–" ? " %" : ""); label: "HEADSHOTS" }
            }
            Row {
                width: parent.width
                spacing: 20
                Column {
                    id: mapTable
                    width: view.foldOut ? parent.width : parent.width - 400
                    Item {
                        width: parent.width
                        height: 30
                        Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: "#1E2A40" }
                        HeadCell { x: 10; text: view.foldOut ? "KARTA – TRYCK FÖR MATCHERNA, MATCHEN FÖR LAGEN" : "KARTA – TRYCK FÖR MATCHERNA"
                                   horizontalAlignment: Text.AlignLeft; anchors.verticalCenter: parent.verticalCenter }
                        Row {
                            anchors { right: parent.right; rightMargin: 10; verticalCenter: parent.verticalCenter }
                            HeadCell { width: 90; text: "MATCHER" }
                            HeadCell { width: 90; text: "VINST %" }
                            HeadCell { width: 90; text: "ADR" }
                            HeadCell { width: 90; text: "K/D" }
                        }
                    }
                    Repeater {
                        model: csView.maps
                        Column {
                        id: mapBlock
                        required property var modelData
                        readonly property bool open: view.foldOut && view.openMap === modelData.name
                        width: mapTable.width
                        Rectangle {
                            readonly property var modelData: mapBlock.modelData
                            width: mapTable.width
                            height: 44
                            color: (view.foldOut ? mapBlock.open : csView.chosen.name === modelData.name) ? "#12203A"
                                 : mapArea.containsMouse ? "#101A2C" : "transparent"
                            Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: "#1A2438" }
                            Glyph {
                                visible: view.foldOut
                                x: 6
                                anchors.verticalCenter: parent.verticalCenter
                                scale: 0.7
                                path: mapBlock.open ? "M7 10l5 5 5-5" : "M10 7l5 5-5 5"
                                stroke: "#8B98AD"
                            }
                            Cell { x: view.foldOut ? 30 : 10; width: parent.width - 390; height: parent.height; horizontalAlignment: Text.AlignLeft; text: modelData.name }
                            Row {
                                anchors { right: parent.right; rightMargin: 10 }
                                height: parent.height
                                Cell { width: 90; height: parent.height; text: String(modelData.matches) }
                                Cell { width: 90; height: parent.height; text: modelData.win }
                                Cell { width: 90; height: parent.height; text: modelData.adr }
                                Cell { width: 90; height: parent.height; text: modelData.kd }
                            }
                            MouseArea {
                                id: mapArea
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    win.csMap = modelData.name;
                                    view.openMap = view.openMap === modelData.name ? "" : modelData.name;
                                    view.openMatch = "";
                                }
                            }
                        }
                        // v2: the map's matches under it, the newest first – a match = both teams
                        Column {
                            visible: mapBlock.open
                            width: mapTable.width
                            Repeater {
                                model: mapBlock.open ? mapBlock.modelData.rows : []
                                Column {
                                    id: matchBlock
                                    required property var modelData
                                    readonly property bool open: view.openMatch === modelData.id
                                    width: mapTable.width
                                    Rectangle {
                                        width: parent.width
                                        height: 40
                                        color: matchBlock.open ? "#0E1A30" : matchArea.containsMouse ? "#101A2C" : "transparent"
                                        Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: "#1A2438" }
                                        Glyph {
                                            x: 26
                                            anchors.verticalCenter: parent.verticalCenter
                                            scale: 0.6
                                            path: matchBlock.open ? "M7 10l5 5 5-5" : "M10 7l5 5-5 5"
                                            stroke: "#5C6880"
                                        }
                                        Cell { x: 50; width: 90; height: parent.height; horizontalAlignment: Text.AlignLeft; text: matchBlock.modelData.date; color: "#8B98AD" }
                                        Cell { x: 150; width: 80; height: parent.height; horizontalAlignment: Text.AlignLeft; text: matchBlock.modelData.score
                                               color: win.resultColor(matchBlock.modelData.result); font.weight: Font.DemiBold }
                                        Row {
                                            anchors { right: parent.right; rightMargin: 10 }
                                            height: parent.height
                                            Cell { width: 180; height: parent.height; text: (matchBlock.modelData.players || []).length ? "lagen och spelarna" : "demon är inte läst"
                                                   color: "#5C6880"; font.pixelSize: G.Type.meta }
                                            Cell { width: 90; height: parent.height; text: "ADR " + matchBlock.modelData.adr }
                                            Cell { width: 90; height: parent.height; text: "K/D " + matchBlock.modelData.kd }
                                        }
                                        MouseArea {
                                            id: matchArea
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: view.openMatch = matchBlock.open ? "" : matchBlock.modelData.id
                                        }
                                    }
                                    // Both teams: K–D–A, ADR, KAST, HS – you in the accent, the cheat check's suspicion in colour
                                    Row {
                                        visible: matchBlock.open && (matchBlock.modelData.players || []).length > 0
                                        x: 50
                                        width: parent.width - 60
                                        spacing: 24
                                        topPadding: 10
                                        bottomPadding: 14
                                        Repeater {
                                            model: matchBlock.open ? [["mine", "DITT LAG"], ["theirs", "MOTSTÅNDARNA"]] : []
                                            Column {
                                                id: teamCol
                                                required property var modelData
                                                width: (parent.width - 24) / 2
                                                Item {
                                                    width: parent.width
                                                    height: 26
                                                    Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: "#1E2A40" }
                                                    HeadCell { text: teamCol.modelData[1]; horizontalAlignment: Text.AlignLeft; anchors.verticalCenter: parent.verticalCenter }
                                                    Row {
                                                        anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                                                        HeadCell { width: 90; text: "K–D–A" }
                                                        HeadCell { width: 60; text: "ADR" }
                                                        HeadCell { width: 60; text: "KAST" }
                                                        HeadCell { width: 60; text: "HS" }
                                                    }
                                                }
                                                Repeater {
                                                    model: (matchBlock.modelData.players || []).filter(p => p.team === teamCol.modelData[0])
                                                    Item {
                                                        required property var modelData
                                                        width: teamCol.width
                                                        height: 30
                                                        readonly property color tone: modelData.suspect === "hög" ? "#E5534B" : modelData.suspect === "medel" ? "#D29922"
                                                                                    : modelData.me ? accent.text : "#E6ECF5"
                                                        Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: "#141C2C" }
                                                        Cell { width: parent.width - 270; height: parent.height; horizontalAlignment: Text.AlignLeft
                                                               text: modelData.name || "?"; color: parent.tone; font.pixelSize: G.Type.small }
                                                        Row {
                                                            anchors.right: parent.right
                                                            height: parent.height
                                                            Cell { width: 90; height: parent.height; font.pixelSize: G.Type.small
                                                                   text: (modelData.kills || 0) + "–" + (modelData.deaths || 0) + "–" + (modelData.assists || 0) }
                                                            Cell { width: 60; height: parent.height; font.pixelSize: G.Type.small
                                                                   text: modelData.adr === null || modelData.adr === undefined ? "–" : String(Math.round(modelData.adr)) }
                                                            Cell { width: 60; height: parent.height; font.pixelSize: G.Type.small
                                                                   text: modelData.kast === null || modelData.kast === undefined ? "–" : Math.round(modelData.kast) + " %" }
                                                            Cell { width: 60; height: parent.height; font.pixelSize: G.Type.small
                                                                   text: modelData.hs === null || modelData.hs === undefined ? "–" : Math.round(modelData.hs) + " %" }
                                                        }
                                                    }
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                            Row {
                                x: 30
                                spacing: 8
                                topPadding: 10
                                bottomPadding: 14
                                FlatButton {
                                    primary: true
                                    text: "Fråga " + win.ai + " vad jag ska träna på här"
                                    onClicked: backend.askKakan("Titta på mina senaste CS2-matcher på " + mapBlock.modelData.name + ". Vad ska jag träna på där?")
                                }
                                FlatButton { text: "CS2 Stats i GoblinRecorder"; onClicked: backend.launch("goblin-recorder.desktop") }
                            }
                        }
                        }
                    }
                }
                Frame {
                    visible: !view.foldOut
                    width: 380
                    height: matchColumn.implicitHeight + 32
                    Column {
                        id: matchColumn
                        x: 16
                        y: 16
                        width: parent.width - 32
                        spacing: 6
                        Heading { text: String(csView.chosen.name).toUpperCase() + " · NYAST FÖRST"; bottomPadding: 4 }
                        Repeater {
                            model: csView.chosen.rows
                            Item {
                                required property var modelData
                                width: matchColumn.width
                                height: 44
                                Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: "#1A2438" }
                                Cell { width: 70; height: parent.height; horizontalAlignment: Text.AlignLeft; text: modelData.date; color: "#8B98AD" }
                                Cell { x: 78; width: 60; height: parent.height; horizontalAlignment: Text.AlignLeft; text: modelData.score
                                       color: win.resultColor(modelData.result); font.weight: Font.DemiBold }
                                Cell { x: 146; width: 90; height: parent.height; text: "ADR " + modelData.adr }
                                Cell { anchors.right: parent.right; width: 90; height: parent.height; text: "K/D " + modelData.kd }
                            }
                        }
                        Item { width: 1; height: 6 }
                        FlatButton {
                            primary: true
                            width: parent.width
                            text: "Fråga " + win.ai + " vad jag ska träna på här"
                            onClicked: backend.askKakan("Titta på mina senaste CS2-matcher på " + csView.chosen.name + ". Vad ska jag träna på där?")
                        }
                        FlatButton { width: parent.width; text: "CS2 Stats i GoblinRecorder"; onClicked: backend.launch("goblin-recorder.desktop") }
                    }
                }
            }
        }
        FastWheel { dash: win; flick: csView }
    }
    FlatScrollBar { flick: csView }
}
