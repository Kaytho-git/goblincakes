// KVOT: the small box behind its icon (11 Nov – was a frame at the bottom left)
// (Dashboard v2: out of Main.qml – shared by Main.qml and MainV2.qml)
import QtQuick
import "../../qml/Goblin" as G

Frame {
    property var win   // the dashboard window
    id: quotaPanel
    visible: win.box === "kvot"
    width: 340
    height: quotaColumn.implicitHeight + 28
    border.color: accent.color
    color: "#131B28"   // always dense, also over the glass (as the popups in Goblin AI)
    MouseArea { anchors.fill: parent }
    Column {
        id: quotaColumn
        x: 16
        y: 14
        width: parent.width - 32
        spacing: 16
        Item {
            width: parent.width
            height: 20
            Heading { anchors.verticalCenter: parent.verticalCenter; text: "KVOT" }
            Text {
                anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                text: "✕"
                color: closeQuotaArea.containsMouse ? "#E6ECF5" : "#8B98AD"
                font.pixelSize: G.Type.small
                MouseArea {
                    id: closeQuotaArea
                    anchors.fill: parent
                    anchors.margins: -8
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: win.box = ""
                }
            }
        }
        Repeater {
            model: win.quota.services || []
            Column {
                id: service
                required property var modelData
                width: quotaColumn.width
                spacing: 8
                Item {
                    width: parent.width
                    height: 18
                    Heading { text: String(service.modelData.name || service.modelData.id).toUpperCase() }
                    Text {
                        anchors { right: parent.right; baseline: parent.children[0].baseline }
                        readonly property var first: (service.modelData.windows || [])[0]
                        text: service.modelData.error ? "" : first && first.resets ? "nollställs " + win.resetText(first.resets) : ""
                        color: "#8B98AD"
                        font.family: "IBM Plex Sans"
                        font.pixelSize: G.Type.meta
                    }
                }
                Repeater {
                    model: service.modelData.windows || []
                    Item {
                        required property var modelData
                        width: service.width
                        height: 18
                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: modelData.label
                            color: "#E6ECF5"
                            font.family: "IBM Plex Sans"
                            font.pixelSize: G.Type.small
                        }
                        Meter {
                            x: 64
                            anchors.verticalCenter: parent.verticalCenter
                            width: parent.width - 64 - 50
                            percent: modelData.percent
                            warn: modelData.percent >= 90
                        }
                        G.Count {   // Stil: Levande – counts to the new number
                            anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                            value: modelData.percent
                            suffix: " %"
                            color: "#C3CCDA"
                            font.family: "IBM Plex Mono"
                            font.pixelSize: G.Type.meta
                        }
                    }
                }
                Text {   // why there is no number, or (Claude) when an older one is from
                    readonly property bool old: !!service.modelData.stale && (service.modelData.windows || []).length > 0
                    visible: text !== ""
                    width: parent.width
                    wrapMode: Text.WordWrap
                    text: service.modelData.error
                          ? service.modelData.error + (old ? " – siffrorna är från " + win.resetText(service.modelData.stale) : "")
                          : old ? "från " + win.resetText(service.modelData.stale) + " – ny siffra när du använder Claude Code här" : ""
                    color: service.modelData.error && !service.modelData.state ? "#F0B232" : "#8B98AD"
                    font.family: "IBM Plex Sans"
                    font.pixelSize: G.Type.meta
                }
                FlatButton {   // 22 Dec: Claude's numbers from Claude Code's own status line (goblincakes-quota --connect)
                    visible: service.modelData.state === "connect"
                    text: "Koppla Claude"
                    onClicked: backend.quotaConnect()
                }
                Text {
                    visible: service.modelData.state === "connect"
                    width: parent.width
                    wrapMode: Text.WordWrap
                    text: "Lägger en rad med kvoten längst ner i Claude Code och läser siffran därifrån."
                    color: "#8B98AD"
                    font.family: "IBM Plex Sans"
                    font.pixelSize: G.Type.meta
                }
            }
        }
        // The website's usage page: the "Reset for free" button is only shown there
        FlatButton {
            text: "Användning på claude.ai"
            onClicked: backend.openUrl("https://claude.ai/settings/usage")
        }
    }
}
