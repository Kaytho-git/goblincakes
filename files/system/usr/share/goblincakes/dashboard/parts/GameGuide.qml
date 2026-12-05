// v2: WoW or CS2 is installed but no stats are in yet – how to get them (Dashboard v2 step 2, 5 Dec; the mockup's
// guide). The paths in GoblinRecorder: Inställningar → WARCRAFT LOGS (Client ID + Secret), Inställningar → Koppla in CS2.
import QtQuick
import "../../qml/Goblin" as G

Item {
    id: guide
    property var win   // the dashboard window
    property string game: "wow"   // wow | cs2
    readonly property bool wow: game === "wow"
    readonly property var recorder: (win.own || []).find(a => a.path.indexOf("goblin-recorder") >= 0) || null
    readonly property var steps: wow
        ? ["Öppna GoblinRecorder → Inställningar → WARCRAFT LOGS och lägg in din Warcraft Logs-nyckel (Client ID och Client Secret – stegen står där).",
           "Ladda upp en raid eller en nyckel till Warcraft Logs, så hämtas parse, kills och wipes hit.",
           "För bild, ilvl, M+ rating och raidprogress: GOBLINCAKES Config → Dashboard → BLIZZARD → skapa en nyckel och spara den."]
        : ["Öppna GoblinRecorder → Inställningar.",
           "Under Counter-Strike 2, tryck Koppla in CS2 och starta om CS2 om det är igång.",
           "Spela en officiell match (Premier eller Competitive), så kommer K/D, ADR, KAST och kartorna hit."]

    Frame {
        width: Math.min(parent.width, 760)
        height: guideCol.implicitHeight + 48
        Column {
            id: guideCol
            x: 28
            y: 24
            width: parent.width - 56
            spacing: 14
            Text {
                text: guide.wow ? "VISA DINA WOW-STATS" : "VISA DINA CS2-STATS"
                color: "#E6ECF5"
                font.family: "Chakra Petch"
                font.weight: Font.Bold
                font.pixelSize: 22
            }
            Text {
                width: parent.width
                wrapMode: Text.Wrap
                text: guide.wow ? "World of Warcraft är installerat, men inga stats är inkopplade än."
                                : "Counter-Strike 2 är installerat, men inga matcher är inkopplade än."
                color: "#8B98AD"
                font.family: "IBM Plex Sans"
                font.pixelSize: G.Type.body
            }
            Repeater {
                model: guide.steps
                Row {
                    required property string modelData
                    required property int index
                    spacing: 12
                    Text {
                        width: 20
                        text: (index + 1) + "."
                        color: accent.text
                        font.family: "IBM Plex Mono"
                        font.pixelSize: G.Type.body
                    }
                    Text {
                        width: guideCol.width - 32
                        wrapMode: Text.Wrap
                        text: modelData
                        color: "#C3CCDA"
                        font.family: "IBM Plex Sans"
                        font.pixelSize: G.Type.body
                    }
                }
            }
            FlatButton {
                visible: !!guide.recorder
                text: "Öppna GoblinRecorder"
                onClicked: backend.launch(guide.recorder.path)
            }
        }
    }
}
