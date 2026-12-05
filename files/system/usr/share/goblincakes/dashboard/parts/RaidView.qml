// ── The latest raid ──
// (Dashboard v2 step 1: out of Main.qml – shared by Main.qml and MainV2.qml)
import QtQuick
import "../../qml/Goblin" as G

Item {
    id: view
    property var win   // the dashboard window
    Flickable {
        id: raidView
        // "raid" = the character that raided last (Klassisk); v2's "raid:<player>" = that character's latest raid
        // evening as the chosen spec (stats.wow()'s raids, 5 Dec)
        readonly property var c: win.midRaid !== "" ? win.wowPlayer(win.midRaid) : null
        readonly property string spec: c ? win.specOf(c.player) : ""
        readonly property var raid: win.midRaid !== "" ? (c ? (c.raids || {})[spec] || null : null) : win.wow.raid
        visible: win.mid === "raid" ? !!win.wow.raid : win.midRaid !== "" && !!c
        anchors.fill: parent
        contentHeight: raidColumn.implicitHeight
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        readonly property var r: raid || ({"bosses": []})
        readonly property int at: win.boss >= 0 && win.boss < r.bosses.length ? win.boss : r.bosses.length - 1
        readonly property var b: r.bosses[at] || ({"pulls": []})
        Column {
            id: raidColumn
            width: raidView.width
            spacing: 16
            Row {
                spacing: 14
                BigTitle { id: raidTitle; text: "SENASTE RAIDEN" }
                G.LiveTag {
                    visible: !!raidView.r.live
                    anchors.verticalCenter: raidTitle.verticalCenter
                    tone: accent.text
                }
                SubTitle {
                    anchors.baseline: raidTitle.baseline
                    text: [raidView.r.name, raidView.spec, raidView.r.difficulty, raidView.r.day, raidView.r.length].filter(t => t).join(" · ")
                }
            }
            SpecChips { visible: !!raidView.c; win: view.win; c: raidView.c }
            Text {
                visible: !!raidView.c && !raidView.raid
                text: "Ingen raid" + (raidView.spec ? " som " + raidView.spec : "") + " den här säsongen."
                color: "#8B98AD"
                font.family: "IBM Plex Sans"
                font.pixelSize: G.Type.small
            }
            Row {
                id: raidTiles
                visible: !!raidView.raid
                width: parent.width
                spacing: 10
                readonly property real cell: (width - 40) / 5
                Tile { width: raidTiles.cell; value: (raidView.r.killed || 0) + "/" + raidView.r.bosses.length; label: "BOSSAR"; tint: "#3BD16F" }
                Tile { width: raidTiles.cell; value: String(raidView.r.pulls || 0); label: "PULLS" }
                Tile { width: raidTiles.cell; value: raidView.r.length || ""; label: "RAIDTID" }
                Tile { width: raidTiles.cell; value: raidView.r.bestParse === null || raidView.r.bestParse === undefined ? "–" : String(raidView.r.bestParse)
                       label: "DIN BÄSTA PARSE"; tint: win.parseColor(raidView.r.bestParse) }
                Tile { width: raidTiles.cell; value: String(raidView.r.deaths || 0); label: "DINA DÖDSFALL" }
            }
            Column {
                visible: !!raidView.raid
                width: parent.width
                Item {
                    width: parent.width
                    height: 30
                    Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: "#1E2A40" }
                    HeadCell { x: 10; text: "BOSS – TRYCK FÖR PULLARNA"; horizontalAlignment: Text.AlignLeft; anchors.verticalCenter: parent.verticalCenter }
                    Row {
                        anchors { right: parent.right; rightMargin: 10; verticalCenter: parent.verticalCenter }
                        HeadCell { width: 110; text: "PULLS" }
                        HeadCell { width: 110; text: "BÄSTA" }
                        HeadCell { width: 110; text: "DIN PARSE" }
                        HeadCell { width: 130; text: "DINA DÖDSFALL" }
                    }
                }
                Repeater {
                    model: raidView.r.bosses
                    Rectangle {
                        required property var modelData
                        required property int index
                        width: raidColumn.width
                        height: 44
                        color: raidView.at === index ? "#12203A" : bossArea.containsMouse ? "#101A2C" : "transparent"
                        Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: "#1A2438" }
                        Cell { x: 10; width: parent.width - 490; height: parent.height; horizontalAlignment: Text.AlignLeft; text: modelData.name }
                        Row {
                            anchors { right: parent.right; rightMargin: 10 }
                            height: parent.height
                            Cell { width: 110; height: parent.height; text: String(modelData.count) }
                            Cell { width: 110; height: parent.height; text: modelData.best; color: modelData.kill ? "#3BD16F" : "#F0B232" }
                            Cell { width: 110; height: parent.height; text: modelData.parse === null ? "–" : String(modelData.parse); color: win.parseColor(modelData.parse) }
                            Cell { width: 130; height: parent.height; text: String(modelData.deaths) }
                        }
                        MouseArea {
                            id: bossArea
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: win.boss = index
                        }
                    }
                }
            }
            Frame {
                visible: !!raidView.raid
                width: parent.width
                height: pullColumn.implicitHeight + 32
                Column {
                    id: pullColumn
                    x: 16
                    y: 16
                    width: parent.width - 32
                    spacing: 12
                    Row {
                        spacing: 12
                        Heading { id: pullHead; text: "PULLARNA · " + String(raidView.b.name || "").toUpperCase() }
                        Text {
                            anchors.baseline: pullHead.baseline
                            text: raidView.b.bars ? "bossens hälsa när pullen tog slut – grön = kill"
                                                  : "grön = kill · bossens hälsa visas när Warcraft Logs har svarat"
                            color: "#8B98AD"
                            font.family: "IBM Plex Sans"
                            font.pixelSize: G.Type.small
                        }
                    }
                    Row {
                        width: parent.width
                        height: 64
                        spacing: 4
                        Repeater {
                            model: raidView.b.pulls
                            Item {
                                required property var modelData
                                width: Math.min(48, (pullColumn.width - (raidView.b.pulls.length - 1) * 4) / Math.max(1, raidView.b.pulls.length))
                                height: 64
                                Rectangle {
                                    anchors.bottom: parent.bottom
                                    width: parent.width
                                    height: modelData.kill ? 64 : raidView.b.bars ? Math.max(6, 64 * modelData.pct / 100) : 20
                                    color: modelData.kill ? "#3BD16F" : accent.color
                                }
                            }
                        }
                    }
                    Row {
                        spacing: 8
                        FlatButton { text: "Öppna i Warcraft Logs"; visible: !!raidView.b.url; onClicked: backend.openUrl(raidView.b.url) }
                        FlatButton { text: "Hela kvällen i Warcraft Logs"; visible: !!raidView.r.url; onClicked: backend.openUrl(raidView.r.url) }
                        FlatButton {
                            primary: true
                            text: "Fråga " + win.ai + " om bossen"
                            onClicked: backend.askKakan("Titta på pullarna på " + raidView.b.name + " (" + raidView.b.difficulty
                                + ") från senaste raiden" + (raidView.b.url ? ": " + raidView.b.url : "")
                                + ". Vad gick fel och vad kan jag göra bättre?")
                        }
                    }
                }
            }
        }
        FastWheel { dash: win; flick: raidView }
    }
    FlatScrollBar { flick: raidView }
}
