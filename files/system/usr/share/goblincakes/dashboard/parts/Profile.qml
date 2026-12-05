// The profile at the top of v2's menu (Dashboard v2 step 2, 5 Dec): the chosen WoW character with Blizzard's picture,
// name in the class colour, spec · realm, ilvl, Mythic+ rating (Blizzard's colour) and raid progress – Byt karaktär
// lists WoW Stats' characters (wow-history.json; Blizzard's key is client credentials and cannot list the account's).
// Without a Blizzard key or without WoW: the computer's user (KDE's picture, else the logo), GOBLINCAKES · Fedora,
// uppdaterad / upptid / program – and with WoW but no key a line about the key in Config.
import QtQuick
import "../../qml/Goblin" as G

Item {
    id: prof
    property var win   // the dashboard window
    property bool listOpen: false
    readonly property var players: (win.wow && win.wow.players) || []
    readonly property string chosen: (win.profile && win.profile.character) || ""
    readonly property var c: players.find(p => p.player === chosen) || players[0] || null
    readonly property var bz: {
        const b = c && win.blizzard && win.blizzard.chars ? win.blizzard.chars[c.player] : null;
        return b && !b.missing && b.level ? b : ({});
    }
    // with a key the character shows at once (a newly chosen one gets its picture when Blizzard has answered)
    readonly property bool showChar: !!c && !!win.blizzard && !!win.blizzard.configured
    // the newest raid: the highest difficulty with a kill, e.g. "8/8 H"
    readonly property string raidText: {
        const r = bz.raids && bz.raids.length ? bz.raids.find(x => x.modes && x.modes.length && x.modes[0].total > 1) || bz.raids[0] : null;
        if (!r)
            return "–";
        const done = (r.modes || []).filter(m => m.done > 0);
        const m = done.length ? done[done.length - 1] : (r.modes || [])[0];
        return m ? m.done + "/" + m.total + " " + (({"LFR": "LFR", "NORMAL": "N", "HEROIC": "H", "MYTHIC": "M"})[m.kind] || "") : "–";
    }
    implicitHeight: col.implicitHeight + 24

    Column {
        id: col
        x: 20
        y: 16
        width: parent.width - 40
        spacing: 8

        // The picture: the character's head (blizzard.head_picture – transparent, straight on the glass, no frame: the
        // user 5 Dec), the render's upper part until the head is made, the user's own picture, or the logo
        readonly property bool headOn: prof.showChar && !!prof.bz.head
        Rectangle {
            anchors.horizontalCenter: parent.horizontalCenter
            width: col.headOn ? 112 : 96
            height: width
            color: col.headOn ? "transparent" : "#0E1420"
            border.width: col.headOn ? 0 : 1
            antialiasing: true
            border.color: prof.showChar ? (win.classColors[prof.c["class"]] || "#1E2A40") : "#1E2A40"
            clip: true
            Image {
                visible: col.headOn
                anchors.fill: parent
                fillMode: Image.PreserveAspectFit
                source: visible ? "file://" + prof.bz.head : ""
                sourceSize: Qt.size(256, 256)
                smooth: true
                mipmap: true
            }
            Image {
                visible: prof.showChar && !!prof.bz.picture && !col.headOn
                anchors.horizontalCenter: parent.horizontalCenter
                y: -height * 0.12
                width: parent.width * 2.6
                height: width
                fillMode: Image.PreserveAspectFit
                source: visible ? "file://" + prof.bz.picture : ""
                smooth: true
            }
            Image {
                visible: !prof.showChar
                anchors.centerIn: parent
                width: win.profile && win.profile.picture ? parent.width - 2 : 56
                height: width
                fillMode: Image.PreserveAspectCrop
                source: win.profile && win.profile.picture ? "file://" + win.profile.picture : logoUrl
                sourceSize: Qt.size(192, 192)
            }
        }
        Text {
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            elide: Text.ElideRight
            text: prof.showChar ? prof.c.name : (win.profile && win.profile.user) || ""
            color: prof.showChar ? win.classColors[prof.c["class"]] || "#E6ECF5" : "#E6ECF5"
            font.family: "Chakra Petch"
            font.weight: Font.DemiBold
            font.pixelSize: 20
        }
        Text {
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            elide: Text.ElideRight
            // the spec chosen on the character's pages (SpecChips), else Blizzard's active one
            text: prof.showChar ? (win.specOf(prof.c.player) || prof.bz.spec || prof.c.spec || "") + " · " + (prof.bz.realmName || prof.c.realm || "")
                                : (win.profile && win.profile.system) || "GOBLINCAKES"
            color: "#8B98AD"
            font.family: "IBM Plex Sans"
            font.pixelSize: G.Type.small
        }
        Text {
            visible: !prof.showChar && !!win.installed && !!win.installed.wow && !(win.blizzard && win.blizzard.configured)
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.Wrap
            text: "Lägg in en Blizzard-nyckel i Config → Dashboard för att visa din karaktär här"
            color: "#5C6880"
            font.family: "IBM Plex Sans"
            font.pixelSize: G.Type.meta
        }
        // Byt karaktär – WoW Stats' characters
        Rectangle {
            visible: prof.showChar && prof.players.length > 1
            anchors.horizontalCenter: parent.horizontalCenter
            width: chooseText.implicitWidth + 28
            height: 28
            color: chooseArea.containsMouse || prof.listOpen ? "#12203A" : "transparent"
            border.width: 1
            antialiasing: true
            border.color: prof.listOpen ? accent.color : "#1E2A40"
            Text {
                id: chooseText
                anchors.centerIn: parent
                text: "Byt karaktär " + (prof.listOpen ? "▴" : "▾")
                color: "#C3CCDA"
                font.family: "IBM Plex Sans"
                font.pixelSize: G.Type.meta
            }
            MouseArea {
                id: chooseArea
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: prof.listOpen = !prof.listOpen
            }
        }
        Column {
            visible: prof.listOpen && prof.showChar
            width: parent.width
            Repeater {
                model: prof.listOpen ? prof.players : []
                Rectangle {
                    required property var modelData
                    width: col.width
                    height: 30
                    color: pickArea.containsMouse ? "#12203A" : modelData.player === prof.c.player ? accent.dim : "transparent"
                    Rectangle { x: 8; anchors.verticalCenter: parent.verticalCenter; width: 8; height: 8
                                color: win.classColors[modelData["class"]] || "#8B98AD" }
                    Text {
                        x: 24
                        anchors.verticalCenter: parent.verticalCenter
                        width: parent.width - 30
                        elide: Text.ElideRight
                        text: modelData.name + "  ·  " + (modelData.ilvl || "?") + " · " + (modelData.spec || "")
                        color: "#C3CCDA"
                        font.family: "IBM Plex Sans"
                        font.pixelSize: G.Type.meta
                    }
                    MouseArea {
                        id: pickArea
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: { backend.chooseCharacter(modelData.player); prof.listOpen = false; }
                    }
                }
            }
        }
        // Three numbers: ilvl, M+ rating, raid – or uppdaterad, upptid, program
        Row {
            width: parent.width
            topPadding: 4
            Repeater {
                model: prof.showChar
                       ? [{ "v": prof.bz.ilvl || prof.c.ilvl || "–", "l": "ilvl", "col": "#E6ECF5" },
                          { "v": prof.bz.mplus && prof.bz.mplus.score ? String(Math.round(prof.bz.mplus.score)) : "–", "l": "M+ rating",
                            "col": prof.bz.mplus && prof.bz.mplus.color ? prof.bz.mplus.color : "#E6ECF5" },
                          { "v": prof.raidText, "l": "raid", "col": "#E6ECF5" }]
                       : [{ "v": (win.profile && win.profile.built) || "–", "l": "uppdaterad", "col": "#E6ECF5" },
                          { "v": (win.profile && win.profile.uptime) || "–", "l": "upptid", "col": "#E6ECF5" },
                          { "v": win.profile && win.profile.apps ? String(win.profile.apps) : "–", "l": "program", "col": "#E6ECF5" }]
                Column {
                    required property var modelData
                    width: col.width / 3
                    spacing: 2
                    Text {
                        width: parent.width
                        horizontalAlignment: Text.AlignHCenter
                        text: modelData.v
                        color: modelData.col
                        font.family: "Chakra Petch"
                        font.weight: Font.Medium
                        font.pixelSize: 16
                    }
                    Text {
                        width: parent.width
                        horizontalAlignment: Text.AlignHCenter
                        text: modelData.l
                        color: "#8B98AD"
                        font.family: "IBM Plex Sans"
                        font.pixelSize: G.Type.meta
                    }
                }
            }
        }
    }
}
