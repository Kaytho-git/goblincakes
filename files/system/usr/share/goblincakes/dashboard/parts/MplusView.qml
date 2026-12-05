// ── MYTHIC+ per character – v2's "mplus:<player>" (5 Dec, the user: "Dela upp Wow delen per karaktär, mythic+ och raid
// under kaytho"): the season's keys from WoW Stats (GoblinRecorder, Warcraft Logs) as the chosen spec, and Blizzard's
// score and best run per dungeon (the whole character – Blizzard has no split per spec) ──
import QtQuick
import "../../qml/Goblin" as G

Item {
    id: view
    property var win   // the dashboard window
    Flickable {
        id: mpView
        readonly property var c: win.midMplus !== "" ? win.wowPlayer(win.midMplus) : null
        readonly property string spec: c ? win.specOf(c.player) : ""
        readonly property var st: !c ? ({ "keyRows": [] }) : spec === "" ? c
                                  : (c.bySpec || {})[spec] || ({ "keyRows": [], "keys": 0, "timed": 0 })
        readonly property var bz: {
            const b = c && win.blizzard.chars ? win.blizzard.chars[c.player] : null;
            return b && !b.missing && b.level ? b : ({});
        }
        readonly property var m: bz.mplus || ({})
        visible: !!c
        anchors.fill: parent
        contentHeight: mpColumn.implicitHeight
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        Column {
            id: mpColumn
            width: mpView.width
            spacing: 16
            Row {
                spacing: 14
                BigTitle { id: mpTitle; text: "MYTHIC+" }
                SubTitle {
                    anchors.baseline: mpTitle.baseline
                    text: mpView.c ? [mpView.c.name, mpView.spec, "den här säsongen"].filter(t => t).join(" · ") : ""
                }
            }
            SpecChips { win: view.win; c: mpView.c }
            Grid {
                id: mpTiles
                width: parent.width
                columns: 5
                spacing: 10
                readonly property real cell: (width - 40) / 5
                Tile { width: mpTiles.cell; value: mpView.m.score ? String(Math.round(mpView.m.score)) : "–"; label: "M+ SCORE"; tint: mpView.m.color || "#E6ECF5" }
                Tile { width: mpTiles.cell; value: (mpView.st.timed || 0) + " / " + (mpView.st.keys || 0); label: "NYCKLAR I TID" }
                Tile { width: mpTiles.cell; value: mpView.st.topKey ? "+" + mpView.st.topKey : "–"; label: "HÖGSTA I TID" }
                Tile {
                    width: mpTiles.cell
                    value: mpView.st.keyParse === null || mpView.st.keyParse === undefined ? "–" : String(mpView.st.keyParse)
                    label: "PARSE (SNITT)"
                    tint: win.parseColor(mpView.st.keyParse)
                }
                Tile { width: mpTiles.cell; value: mpView.m.top ? "+" + mpView.m.top : "–"; label: "BÄSTA I TID (BLIZZARD)" }
            }
            Row {
                width: parent.width
                spacing: 28
                // YOUR KEYS – WoW Stats', the newest first; press = the key in Warcraft Logs
                Column {
                    id: keyCol
                    width: (parent.width - 28) * 0.62
                    Item {
                        width: parent.width
                        height: 30
                        Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: "#1E2A40" }
                        HeadCell { x: 10; text: "DINA NYCKLAR – TRYCK FÖR WARCRAFT LOGS"; horizontalAlignment: Text.AlignLeft; anchors.verticalCenter: parent.verticalCenter }
                        Row {
                            anchors { right: parent.right; rightMargin: 10; verticalCenter: parent.verticalCenter }
                            HeadCell { width: 70; text: "NIVÅ" }
                            HeadCell { width: 90; text: "TID" }
                            HeadCell { width: 90; text: "PARSE" }
                            HeadCell { width: 90; text: "DÖDSFALL" }
                        }
                    }
                    Repeater {
                        model: mpView.st.keyRows || []
                        Rectangle {
                            required property var modelData
                            width: keyCol.width
                            height: 40
                            color: keyArea.containsMouse && !!modelData.url ? "#101A2C" : "transparent"
                            Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: "#1A2438" }
                            Text {
                                x: 10
                                width: 64
                                anchors.verticalCenter: parent.verticalCenter
                                text: modelData.date
                                color: "#8B98AD"
                                font.family: "IBM Plex Sans"
                                font.pixelSize: G.Type.small
                            }
                            Cell {
                                x: 80
                                width: parent.width - 80 - 350
                                height: parent.height
                                horizontalAlignment: Text.AlignLeft
                                text: modelData.name + (mpView.spec === "" && modelData.spec ? "  · " + modelData.spec : "")
                            }
                            Row {
                                anchors { right: parent.right; rightMargin: 10 }
                                height: parent.height
                                Cell {
                                    width: 70
                                    height: parent.height
                                    text: modelData.level ? "+" + modelData.level : "–"
                                    color: modelData.result === "timed" ? "#3BD16F" : "#F0B232"
                                }
                                Cell { width: 90; height: parent.height; text: modelData.result === "timed" ? modelData.time : "ej i tid"; color: "#C3CCDA" }
                                Cell {
                                    width: 90
                                    height: parent.height
                                    text: modelData.parse === null || modelData.parse === undefined ? "–" : String(modelData.parse)
                                    color: win.parseColor(modelData.parse)
                                }
                                Cell { width: 90; height: parent.height; text: String(modelData.deaths || 0) }
                            }
                            MouseArea {
                                id: keyArea
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: modelData.url ? Qt.PointingHandCursor : Qt.ArrowCursor
                                onClicked: if (modelData.url) backend.openUrl(modelData.url)
                            }
                        }
                    }
                    Text {
                        visible: (mpView.st.keyRows || []).length === 0
                        topPadding: 12
                        text: "Inga nycklar" + (mpView.spec ? " som " + mpView.spec : "") + " den här säsongen."
                        color: "#8B98AD"
                        font.family: "IBM Plex Sans"
                        font.pixelSize: G.Type.small
                    }
                }
                // BLIZZARD: the season's best run per dungeon (the whole character)
                Column {
                    width: (parent.width - 28) * 0.38
                    spacing: 4
                    Heading { text: "BÄSTA PER DUNGEON · BLIZZARD"; topPadding: 8; bottomPadding: 8 }
                    Repeater {
                        model: mpView.m.best || []
                        Rectangle {
                            required property var modelData
                            width: parent.width
                            height: 30
                            color: "transparent"
                            Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: "#1A2438" }
                            Text {
                                anchors { left: parent.left; right: bestKey.left; rightMargin: 8; verticalCenter: parent.verticalCenter }
                                elide: Text.ElideRight
                                text: modelData.dungeon
                                color: "#C9D3E3"
                                font.family: "IBM Plex Sans"
                                font.pixelSize: G.Type.small
                            }
                            Text {
                                id: bestKey
                                anchors { right: bestStars.left; rightMargin: 8; verticalCenter: parent.verticalCenter }
                                text: "+" + modelData.level
                                color: modelData.timed ? "#E6ECF5" : "#8B98AD"
                                font.family: "IBM Plex Mono"
                                font.pixelSize: G.Type.small
                            }
                            Text {
                                id: bestStars
                                width: 52
                                anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                                horizontalAlignment: Text.AlignRight
                                text: modelData.timed ? modelData.stars : "ej i tid"
                                color: modelData.timed ? accent.text : "#8B98AD"
                                font.family: "IBM Plex Sans"
                                font.pixelSize: G.Type.meta
                            }
                        }
                    }
                    Text {
                        visible: (mpView.m.best || []).length === 0
                        width: parent.width
                        wrapMode: Text.WordWrap
                        text: win.blizzard.configured ? "Blizzard har inga nycklar den här säsongen."
                                                      : "Blizzards score och bästa per dungeon: lägg in en gratis Blizzard-nyckel i Config → Dashboard."
                        color: "#8B98AD"
                        font.family: "IBM Plex Sans"
                        font.pixelSize: G.Type.small
                    }
                }
            }
            Flow {
                width: parent.width
                spacing: 8
                FlatButton { text: "Öppna på Warcraft Logs"; visible: !!mpView.c && mpView.c.wclUrl !== ""; onClicked: backend.openUrl(mpView.c.wclUrl) }
                FlatButton { text: "WoW Stats i GoblinRecorder"; onClicked: backend.launch("goblin-recorder.desktop") }
                FlatButton {
                    primary: true
                    text: "Fråga " + win.ai
                    onClicked: backend.askKakan("Hur går mina Mythic+-nycklar med " + mpView.c.name
                        + (mpView.spec ? " som " + mpView.spec : "") + " den här säsongen – vad ska jag förbättra först?")
                }
            }
        }
        FastWheel { dash: win; flick: mpView }
    }
    FlatScrollBar { flick: mpView }
}
