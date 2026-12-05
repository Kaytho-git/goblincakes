// ── Dashboard v2: WOW's first page (5 Dec, the user: "Första sidan i WoW ska vara mina karaktärer som jag har loggar
// på") – the characters GoblinRecorder has logs for (stats.wow()'s players, the last played first) as cards: the name
// in the class's colour, spec · class · realm, ilvl and M+ score (as Klassisk's KARAKTÄRER), when last played.
// A press = the character's page. No frames (Goblin AI v2's rules): the accent line on the left under the mouse. ──
import QtQuick
import "../../qml/Goblin" as G

Flickable {
    id: page
    property var win   // the dashboard window
    readonly property var players: win.wow.players || []
    readonly property bool moving: typeof look !== "undefined" && !!look && look.motion === true
    readonly property real colW: Math.min(1100, width - 16)
    readonly property int cols: Math.max(1, Math.min(3, Math.floor((colW + 12) / 320)))
    readonly property real cardW: (colW - 12 * (cols - 1)) / cols
    contentHeight: col.implicitHeight + 40
    clip: true
    boundsBehavior: Flickable.StopAtBounds

    Column {
        id: col
        width: page.colW
        spacing: 14
        Row {
            spacing: 10
            Text {
                text: "DINA KARAKTÄRER"
                color: "#8B98AD"
                font.family: "Chakra Petch"
                font.weight: Font.DemiBold
                font.pixelSize: G.Type.meta
                font.letterSpacing: 2
            }
            Text {
                text: String(page.players.length)
                color: "#5C6880"
                font.family: "IBM Plex Mono"
                font.pixelSize: G.Type.meta
            }
        }
        Text {
            width: parent.width
            wrapMode: Text.WordWrap
            text: "Karaktärerna GoblinRecorder har loggar på, den senast spelade först. Tryck för karaktärens sida."
            color: "#8B98AD"
            font.family: "IBM Plex Sans"
            font.pixelSize: G.Type.small
        }
        Flow {
            width: parent.width
            spacing: 12
            Repeater {
                model: page.players
                Rectangle {
                    id: card
                    required property var modelData
                    // Blizzard's ilvl when there is a key (it follows the gear), GoblinRecorder's from the last fight
                    readonly property var bz: (win.blizzard.chars || {})[modelData.player] || ({})
                    readonly property var ilvl: bz.ilvl || modelData.ilvl
                    readonly property var score: (bz.mplus || {}).score
                    width: page.cardW
                    height: 104
                    color: Qt.rgba(0.9, 0.93, 0.96, cardArea.containsMouse ? 0.09 : 0.045)
                    Behavior on color { enabled: page.moving; ColorAnimation { duration: 140 } }
                    G.Light {}
                    Rectangle {   // under the mouse: the accent line on the left, growing out from the middle
                        anchors.verticalCenter: parent.verticalCenter
                        width: 3
                        height: cardArea.containsMouse ? parent.height : 0
                        visible: height > 0
                        color: accent.color
                        Behavior on height { enabled: page.moving; NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
                    }
                    Column {
                        x: 20
                        y: 16
                        width: parent.width - 40
                        spacing: 5
                        Text {
                            width: parent.width
                            elide: Text.ElideRight
                            text: card.modelData.name
                            color: win.classColors[card.modelData["class"]] || "#E6ECF5"
                            font.family: "IBM Plex Sans"
                            font.weight: Font.DemiBold
                            font.pixelSize: 18
                        }
                        Text {
                            width: parent.width
                            elide: Text.ElideRight
                            text: [card.modelData.spec, card.modelData["class"], card.modelData.realm].filter(t => t).join(" · ")
                            color: "#8B98AD"
                            font.family: "IBM Plex Sans"
                            font.pixelSize: G.Type.small
                        }
                        Text {
                            width: parent.width
                            elide: Text.ElideRight
                            textFormat: Text.StyledText
                            text: [card.ilvl ? "ilvl <b><font color='#E6ECF5'>" + card.ilvl + "</font></b>" : "",
                                   card.score ? "M+ <b><font color='" + (card.bz.mplus.color || "#E6ECF5") + "'>" + card.score + "</font></b>" : "",
                                   card.modelData.last ? "senast " + card.modelData.last : ""].filter(t => t).join("   ")
                            color: "#8B98AD"
                            font.family: "IBM Plex Sans"
                            font.pixelSize: G.Type.small
                        }
                    }
                    MouseArea {
                        id: cardArea
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: win.go("char:" + card.modelData.player)
                    }
                }
            }
        }
    }
    G.FastWheel { flick: page }
}
