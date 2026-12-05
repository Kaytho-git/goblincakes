// ── CLAUDE CODE: the map (qml/Goblin/ClaudeMap.qml) ──
// (Dashboard v2 step 1: out of Main.qml – shared by Main.qml and MainV2.qml)
import QtQuick
import "../../qml/Goblin" as G

Item {
    id: view
    property var win   // the dashboard window
    property bool always: false   // v2's Översikt shows it whatever the middle showed last
    property bool detail: false   // v2: the session chips with the start and the session's title
    property real maxWidth: 0     // v2: at most this wide, in the middle (0 = the whole width)
    Item {
        id: claudeView
        visible: view.always || win.mid === "claude"
        anchors.horizontalCenter: parent.horizontalCenter
        width: view.maxWidth > 0 ? Math.min(parent.width, view.maxWidth) : parent.width
        height: parent.height
        Row {
            id: claudeHead
            spacing: 14
            // VILANDE when no AI works (13 Nov, the user) – the map shows the latest session, calm
            readonly property string who: ({ claude: "Claude Code", codex: "Codex", kakan: win.ai })[win.claude.tool] || ""
            BigTitle { id: claudeTitle; text: win.claude.busy ? (win.claude.title || "AI-KARTAN") : "VILANDE" }
            SubTitle {
                anchors.baseline: claudeTitle.baseline
                text: win.claude.busy ? "vad " + ({ claude: "Claude", codex: "Codex", kakan: win.ai })[win.claude.tool] + " gör just nu"
                    : win.claude.none || !claudeHead.who ? "ingen AI jobbar just nu"
                    : "ingen AI jobbar just nu · senast " + claudeHead.who
                      + (win.claude.tool !== "kakan" && win.claude.folder ? " i " + win.claude.folder : "")
            }
        }
        G.ClaudeMap {
            anchors { top: claudeHead.bottom; topMargin: 16; left: parent.left; right: parent.right; bottom: parent.bottom }
            info: win.claude
            rowsMax: 24
            chipDetail: view.detail
            onPicked: id => claudeFeed.pick(id)
        }
    }
}
