// ── A character – WoW Stats' own numbers (GoblinRecorder, Warcraft Logs) + Blizzard's API (18 Nov):
// the picture, Mythic+ this season, raid progress and PvP – only with a Blizzard key (Config → Dashboard) ──
// (Dashboard v2 step 1: out of Main.qml – shared by Main.qml and MainV2.qml)
import QtQuick
import "../../qml/Goblin" as G

Item {
    id: view
    property var win   // the dashboard window
    property bool perSpec: false   // v2: the spec chips, the chosen spec's numbers, the render straight on the glass
    Flickable {
        id: charView
        readonly property var c: {
            for (const p of win.wow.players || [])
                if (p.player === win.midChar)
                    return p;
            return null;
        }
        // Blizzard's answer for the character ({} without a key or before the first answer)
        readonly property var bz: {
            const b = c && win.blizzard.chars ? win.blizzard.chars[c.player] : null;
            return b && !b.missing && b.level ? b : ({});
        }
        readonly property bool hasBz: !!bz.level
        // v2: the chosen spec's numbers (stats.wow()'s bySpec) – "" = every spec, as Klassisk
        readonly property string spec: view.perSpec && c ? win.specOf(c.player) : ""
        readonly property var st: !c ? ({ "trend": [] }) : spec === "" ? c
                                  : (c.bySpec || {})[spec] || ({ "trend": [], "keys": 0, "timed": 0, "kills": 0, "wipes": 0 })
        readonly property bool glass: Window.window && Window.window.glassOn === true
        readonly property bool hasPic: !!bz.picture
        visible: win.midChar !== "" && !!c
        anchors.fill: parent
        contentHeight: Math.max(charColumn.implicitHeight, charView.hasPic ? charPic.height : 0)
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        // Blizzard's render (a transparent picture of the whole character), kept as a file by blizzard.py
        Rectangle {
            id: charPic
            visible: charView.hasPic
            width: visible ? Math.min(300, charView.width * 0.26) : 0
            height: Math.min(560, Math.max(420, charView.height))
            color: charView.glass ? "transparent" : "#12203A"   // v2's glass: the character straight on it (the user 5 Dec)
            border.width: charView.glass ? 0 : 1
            antialiasing: true   // a 1-unit border at 90–94 % is < 1 px: without this a side vanishes (22 Nov)
            border.color: "#1A2438"
            Image {
                anchors.fill: parent
                anchors.margins: 1
                source: charView.hasPic ? "file://" + charView.bz.picture : ""
                fillMode: Image.PreserveAspectCrop
                horizontalAlignment: Image.AlignHCenter
                verticalAlignment: Image.AlignTop
                asynchronous: true
                smooth: true
                mipmap: true
            }
        }
        Column {
            id: charColumn
            x: charView.hasPic ? charPic.width + 22 : 0
            width: charView.width - x
            spacing: 16
            visible: !!charView.c
            Column {
                width: parent.width
                Text {
                    text: charView.c ? charView.c.name : ""
                    color: charView.c ? win.classColors[charView.c["class"]] || "#E6ECF5" : "#E6ECF5"
                    font.family: "Chakra Petch"
                    font.weight: Font.Bold
                    font.pixelSize: 34
                }
                SubTitle {
                    width: parent.width
                    wrapMode: Text.WordWrap
                    text: charView.c ? [charView.bz.level ? "Nivå " + charView.bz.level : "", charView.spec || charView.c.spec || charView.bz.spec,
                                        charView.c["class"] || charView.bz["class"], charView.bz.realmName || charView.c.realm,
                                        charView.bz.guild ? "<" + charView.bz.guild + ">" : "", charView.c.region,
                                        charView.bz.game === "Forever" ? "WoW Forever" : "",
                                        "spelade senast " + charView.c.last].filter(t => t).join(" · ") + " · den här säsongen" : ""
                    textFormat: Text.PlainText
                }
                SpecChips { visible: view.perSpec; win: view.win; c: charView.c; topPadding: 10 }
            }
            Grid {
                id: charTiles
                width: parent.width
                columns: 6
                spacing: 10
                readonly property real cell: (width - 50) / 6
                readonly property var c: charView.st
                function show(v, pre) { return v === null || v === undefined ? "–" : (pre || "") + v; }
                Tile { width: charTiles.cell; value: charTiles.show(charView.bz.ilvl || (charView.c || {}).ilvl); label: "ITEM LEVEL" }
                Tile { width: charTiles.cell; value: charTiles.show(charTiles.c.raidParse); label: "RAID-PARSE (SNITT)"; tint: win.parseColor(charTiles.c.raidParse) }
                Tile { width: charTiles.cell; value: charTiles.show(charTiles.c.bestParse); label: "BÄSTA PARSE"; tint: win.parseColor(charTiles.c.bestParse) }
                Tile { width: charTiles.cell; value: (charTiles.c.kills || 0) + " / " + (charTiles.c.wipes || 0); label: "KILLS / WIPES" }
                Tile { width: charTiles.cell; value: (charTiles.c.timed || 0) + " / " + (charTiles.c.keys || 0); label: "NYCKLAR I TID" }
                Tile { width: charTiles.cell; value: charTiles.show(charTiles.c.topKey, "+"); label: "HÖGSTA I TID" }
            }

            // ── From Blizzard ──
            Grid {
                id: bzTiles
                visible: charView.hasBz
                width: parent.width
                columns: 4
                spacing: 10
                readonly property real cell: (width - 30) / 4
                readonly property var m: charView.bz.mplus || ({})
                readonly property var pvp: (charView.bz.pvp || ({})).rows || []
                Tile { width: bzTiles.cell; value: bzTiles.m.score ? String(bzTiles.m.score) : "–"; label: "M+ SCORE"; tint: bzTiles.m.color || "#E6ECF5" }
                Tile { width: bzTiles.cell; value: bzTiles.m.top ? "+" + bzTiles.m.top : "–"; label: "BÄSTA NYCKEL I TID (BLIZZARD)" }
                Tile { width: bzTiles.cell; value: bzTiles.pvp.length ? String(bzTiles.pvp[0].rating) : "–"; label: bzTiles.pvp.length ? bzTiles.pvp[0].name.toUpperCase() : "PVP-RATING" }
                Tile { width: bzTiles.cell; value: charView.bz.achievements ? Number(charView.bz.achievements).toLocaleString(Qt.locale("sv_SE"), "f", 0) : "–"; label: "ACHIEVEMENT POINTS" }
            }
            Row {
                visible: charView.hasBz
                width: parent.width
                spacing: 28
                // RAIDPROGRESS – the newest expansion's raids, one bar per difficulty
                Column {
                    width: (parent.width - 28) / 2
                    spacing: 8
                    Heading { text: "RAIDPROGRESS" }
                    Repeater {
                        model: charView.bz.raids || []
                        Column {
                            required property var modelData
                            width: parent.width
                            spacing: 5
                            Text {
                                text: modelData.name
                                color: "#C9D3E3"
                                font.family: "IBM Plex Sans"
                                font.pixelSize: G.Type.small
                                font.weight: Font.DemiBold
                            }
                            Repeater {
                                model: modelData.modes
                                Row {
                                    required property var modelData
                                    spacing: 10
                                    Text {
                                        width: 70
                                        text: modelData.name
                                        color: "#8B98AD"
                                        font.family: "IBM Plex Sans"
                                        font.pixelSize: G.Type.small
                                    }
                                    Meter {
                                        anchors.verticalCenter: parent.verticalCenter
                                        width: parent.parent.width - 70 - 50 - 20
                                        height: 8
                                        percent: modelData.total ? 100 * modelData.done / modelData.total : 0
                                    }
                                    Text {
                                        width: 50
                                        horizontalAlignment: Text.AlignRight
                                        text: modelData.done + "/" + modelData.total
                                        color: "#E6ECF5"
                                        font.family: "IBM Plex Mono"
                                        font.pixelSize: G.Type.meta
                                    }
                                }
                            }
                        }
                    }
                    Text {
                        visible: (charView.bz.raids || []).length === 0
                        text: "Ingen raid den här expansionen."
                        color: "#8B98AD"
                        font.family: "IBM Plex Sans"
                        font.pixelSize: G.Type.small
                    }
                    // PVP – every bracket played this season
                    Heading { text: "PVP" + ((charView.bz.pvp || {}).honor ? " · HONOR LEVEL " + charView.bz.pvp.honor : ""); topPadding: 10 }
                    Repeater {
                        model: (charView.bz.pvp || ({})).rows || []
                        Row {
                            required property var modelData
                            spacing: 10
                            Text { width: 110; text: modelData.name; color: "#C9D3E3"; font.family: "IBM Plex Sans"; font.pixelSize: 13 }
                            Text { width: 60; text: String(modelData.rating); color: "#E6ECF5"; font.family: "IBM Plex Mono"; font.pixelSize: 13 }
                            Text {
                                text: modelData.played ? modelData.won + " vunna av " + modelData.played : ""
                                color: "#8B98AD"
                                font.family: "IBM Plex Sans"
                                font.pixelSize: G.Type.meta
                            }
                        }
                    }
                    Text {
                        visible: ((charView.bz.pvp || ({})).rows || []).length === 0
                        text: "Ingen rankad PvP den här säsongen."
                        color: "#8B98AD"
                        font.family: "IBM Plex Sans"
                        font.pixelSize: G.Type.small
                    }
                }
                // MYTHIC+ – the season's best run per dungeon
                Column {
                    width: (parent.width - 28) / 2
                    spacing: 4
                    Heading { text: "MYTHIC+ · BÄSTA PER DUNGEON"; bottomPadding: 4 }
                    Repeater {
                        model: (charView.bz.mplus || ({})).best || []
                        Rectangle {
                            required property var modelData
                            width: parent.width
                            height: 28
                            color: "transparent"
                            Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: "#1A2438" }
                            Text {
                                anchors { left: parent.left; right: keyText.left; rightMargin: 8; verticalCenter: parent.verticalCenter }
                                elide: Text.ElideRight
                                text: modelData.dungeon
                                color: "#C9D3E3"
                                font.family: "IBM Plex Sans"
                                font.pixelSize: G.Type.small
                            }
                            Text {
                                id: keyText
                                anchors { right: starText.left; rightMargin: 8; verticalCenter: parent.verticalCenter }
                                text: "+" + modelData.level
                                color: modelData.timed ? "#E6ECF5" : "#8B98AD"
                                font.family: "IBM Plex Mono"
                                font.pixelSize: G.Type.small
                            }
                            Text {
                                id: starText
                                width: 40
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
                        visible: ((charView.bz.mplus || ({})).best || []).length === 0
                        text: "Inga nycklar den här säsongen."
                        color: "#8B98AD"
                        font.family: "IBM Plex Sans"
                        font.pixelSize: G.Type.small
                    }
                }
            }
            Text {
                visible: !charView.hasBz && !!charView.c
                width: parent.width
                wrapMode: Text.WordWrap
                text: {
                    const b = charView.c && win.blizzard.chars ? win.blizzard.chars[charView.c.player] : null;
                    return !win.blizzard.configured ? "Bild, Mythic+ score, raidprogress och PvP från Blizzard: lägg in en gratis Blizzard-nyckel i Config → Dashboard."
                         : b && b.missing ? "Blizzard hittar inte " + charView.c.name + " (varken i Retail eller WoW Forever)."
                         : b && b.failed ? "Blizzard: " + b.failed
                         : "Hämtar från Blizzard …";
                }
                color: "#8B98AD"
                font.family: "IBM Plex Sans"
                font.pixelSize: G.Type.small
            }

            Heading { text: "PARSE ÖVER TID"; topPadding: 6 }
            Row {
                width: parent.width
                height: 80
                spacing: 4
                Repeater {
                    model: charView.c ? charView.st.trend : []
                    Item {
                        required property var modelData
                        width: Math.min(28, (charColumn.width - 39 * 4) / 40)
                        height: 80
                        Rectangle {
                            anchors.bottom: parent.bottom
                            width: parent.width
                            height: Math.max(3, 80 * modelData.parse / 100)
                            color: win.parseColor(modelData.parse)
                        }
                    }
                }
            }
            Text {
                visible: charView.c && charView.st.trend.length === 0
                text: "Inga parser den här säsongen ännu."
                color: "#8B98AD"
                font.family: "IBM Plex Sans"
                font.pixelSize: G.Type.small
            }
            Flow {
                width: parent.width
                spacing: 8
                FlatButton {
                    text: "Senaste raiden"
                    visible: view.perSpec ? !!charView.c && !!(charView.c.raids || {})[charView.spec] : !!win.wow.raid
                    onClicked: backend.setMid(view.perSpec ? "raid:" + charView.c.player : "raid")
                }
                FlatButton {
                    text: "Mythic+"
                    visible: view.perSpec && !!charView.c
                    onClicked: backend.setMid("mplus:" + charView.c.player)
                }
                FlatButton { text: "Öppna på Warcraft Logs"; visible: charView.c && charView.c.wclUrl !== ""; onClicked: backend.openUrl(charView.c.wclUrl) }
                FlatButton { text: "Öppna i Armory"; visible: !!charView.bz.armory; onClicked: backend.openUrl(charView.bz.armory) }
                FlatButton { text: "WoW Stats i GoblinRecorder"; onClicked: backend.launch("goblin-recorder.desktop") }
                FlatButton {
                    primary: true
                    text: "Fråga " + win.ai
                    onClicked: backend.askKakan("Hur ligger " + charView.c.name + " till den här säsongen i raid och Mythic+ – vad ska jag förbättra först?")
                }
            }
        }
        FastWheel { dash: win; flick: charView }
    }
    FlatScrollBar { flick: charView }
}
