// ── CS2 ──
// (Dashboard v2 step 1: out of Main.qml – shared by Main.qml and MainV2.qml)
import QtQuick
import "../../qml/Goblin" as G

Item {
    id: view
    property var win   // the dashboard window
    Item {
        id: csView
        visible: win.mid === "cs2" && !!win.cs2.count
        anchors.fill: parent
        readonly property var maps: win.cs2.maps || []
        readonly property var chosen: {
            for (const m of maps)
                if (m.name === win.csMap)
                    return m;
            return maps[0] || ({"rows": [], "name": ""});
        }
        Column {
            width: parent.width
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
                    width: parent.width - 400
                    Item {
                        width: parent.width
                        height: 30
                        Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: "#1E2A40" }
                        HeadCell { x: 10; text: "KARTA – TRYCK FÖR MATCHERNA"; horizontalAlignment: Text.AlignLeft; anchors.verticalCenter: parent.verticalCenter }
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
                        Rectangle {
                            required property var modelData
                            width: mapTable.width
                            height: 44
                            color: csView.chosen.name === modelData.name ? "#12203A" : mapArea.containsMouse ? "#101A2C" : "transparent"
                            Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: "#1A2438" }
                            Cell { x: 10; width: parent.width - 390; height: parent.height; horizontalAlignment: Text.AlignLeft; text: modelData.name }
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
                                onClicked: win.csMap = modelData.name
                            }
                        }
                    }
                }
                Frame {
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
    }
}
