// ── The builds ──
// (Dashboard v2 step 1: out of Main.qml – shared by Main.qml and MainV2.qml)
import QtQuick
import "../../qml/Goblin" as G

Item {
    id: view
    property var win   // the dashboard window
    Item {
        id: buildView
        visible: win.mid === "builds"
        anchors.fill: parent
        Column {
            id: buildHead
            width: parent.width
            spacing: 16
            Row {
                spacing: 14
                BigTitle { id: buildTitle; text: "BYGGEN" }
                SubTitle {
                    anchors.baseline: buildTitle.baseline
                    text: (win.builds.about || "GOBLINCAKES-imagen på GitHub · varje push + dagligen") + (win.builds.error ? " · " + win.builds.error : "")
                }
            }
            Row {
                id: buildTiles
                width: parent.width
                spacing: 10
                readonly property real cell: (width - 30) / 4
                readonly property var last: win.builds.last || ({})
                Tile { width: buildTiles.cell; value: buildTiles.last.state || "–"; label: "SENASTE BYGGET"; tint: win.resultColor(buildTiles.last.kind) }
                Tile { width: buildTiles.cell; value: buildTiles.last.length || "–"; label: "TOG" }
                Tile { width: buildTiles.cell; value: String(win.builds.ok || 0); label: "LYCKADE AV DE SENASTE " + (win.builds.rows || []).length; tint: "#3BD16F" }
                Tile { width: buildTiles.cell; value: String(win.builds.failed || 0); label: "MISSLYCKADE"; tint: win.builds.failed ? "#F06B6B" : "#E6ECF5" }
            }
            Item {
                width: parent.width
                height: 30
                Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: "#1E2A40" }
                HeadCell { text: "RESULTAT"; horizontalAlignment: Text.AlignLeft; anchors.verticalCenter: parent.verticalCenter }
                HeadCell { x: 132; visible: win.buildRepoW > 0; text: "REPO"; horizontalAlignment: Text.AlignLeft; anchors.verticalCenter: parent.verticalCenter }
                HeadCell { x: 132 + win.buildRepoW; text: "COMMIT"; horizontalAlignment: Text.AlignLeft; anchors.verticalCenter: parent.verticalCenter }
                HeadCell { x: 234 + win.buildRepoW; text: "VAD SOM ÄNDRADES"; horizontalAlignment: Text.AlignLeft; anchors.verticalCenter: parent.verticalCenter }
                HeadCell { anchors { right: parent.right; rightMargin: 100; verticalCenter: parent.verticalCenter } text: "NÄR" }
                HeadCell { anchors { right: parent.right; rightMargin: 12; verticalCenter: parent.verticalCenter } text: "TID" }
            }
        }
        ListView {
            id: buildList
            anchors { top: buildHead.bottom; left: parent.left; right: parent.right; bottom: buildButtons.top; bottomMargin: 12 }
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            model: win.builds.rows || []
            delegate: Rectangle {
                id: buildRow
                required property var modelData
                readonly property bool open: !!modelData.id && win.buildSteps.id === modelData.id
                width: buildList.width
                height: 48 + (open ? stepBox.height + 14 : 0)
                color: rowHover.containsMouse ? "#101A2C" : open ? "#0B1220" : "transparent"
                Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: "#1A2438" }
                Cell { width: 124; height: 48; horizontalAlignment: Text.AlignLeft; text: modelData.state
                       color: win.resultColor(modelData.kind); font.weight: Font.DemiBold }
                Cell { x: 132; visible: win.buildRepoW > 0; width: win.buildRepoW - 12; height: 48; horizontalAlignment: Text.AlignLeft
                       text: modelData.repoName || ""; color: "#B9C3D3" }
                Cell { x: 132 + win.buildRepoW; width: 90; height: 48; horizontalAlignment: Text.AlignLeft; text: modelData.hash
                       color: accent.text; font.family: "IBM Plex Mono"; font.pixelSize: 12 }
                Cell { x: 234 + win.buildRepoW; width: parent.width - 234 - win.buildRepoW - 270; height: 48; horizontalAlignment: Text.AlignLeft; text: modelData.title }
                Cell { anchors { right: parent.right; rightMargin: 100 } width: 160; height: 48; text: modelData.when; color: "#8B98AD" }
                Cell { anchors { right: parent.right; rightMargin: 12 } width: 84; height: 48; text: modelData.length
                       color: "#8B98AD"; font.family: "IBM Plex Mono"; font.pixelSize: 12 }
                MouseArea {
                    id: rowHover
                    width: parent.width
                    height: 48
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: modelData.id ? backend.openBuild(modelData.id) : backend.openUrl(modelData.url)
                }
                // ── The open build: each part (the check, one per variant) with what is done and what is left ──
                Column {
                    id: stepBox
                    visible: buildRow.open
                    x: 16
                    y: 48
                    width: parent.width - 32
                    spacing: 4
                    // what the build brought: every commit since the build before, whole title and text
                    HeadCell {
                        readonly property int count: buildRow.open ? (win.buildSteps.commits || []).length : 0
                        visible: count > 0 || (buildRow.open && !!win.buildSteps.jobs && !!win.buildSteps.commits)
                        topPadding: 6
                        text: count === 0 ? (buildRow.modelData.own ? "INGA NYA COMMITS – SAMMA KOD BYGGS OM MED FEDORAS NYA PAKET"
                                                                    : "INGA NYA COMMITS – SAMMA KOD SOM FÖRRA KÖRNINGEN")
                              : count === 1 ? "COMMIT I BYGGET" : "COMMITS I BYGGET (" + count + ")"
                    }
                    Repeater {
                        model: buildRow.open ? (win.buildSteps.commits || []) : []
                        delegate: Item {
                            required property var modelData
                            width: stepBox.width
                            height: commitText.y + commitText.height + 6
                            Text {
                                y: 4
                                width: 70
                                text: modelData.hash
                                color: accent.text
                                font.family: "IBM Plex Mono"
                                font.pixelSize: G.Type.meta
                                topPadding: 1
                            }
                            Text {
                                id: commitTitle
                                x: 76; y: 4
                                width: parent.width - 76
                                text: modelData.title
                                wrapMode: Text.Wrap
                                color: "#E6ECF5"
                                font.family: "IBM Plex Sans"
                                font.pixelSize: G.Type.body
                                font.weight: Font.DemiBold
                            }
                            Text {
                                id: commitText
                                x: 76
                                y: commitTitle.y + commitTitle.height + (text ? 2 : 0)
                                width: parent.width - 76
                                height: text ? implicitHeight : 0
                                text: modelData.text
                                wrapMode: Text.Wrap
                                lineHeight: 1.15
                                color: "#8B98AD"
                                font.family: "IBM Plex Sans"
                                font.pixelSize: G.Type.small
                            }
                        }
                    }
                    Rectangle { visible: buildRow.open && !!win.buildSteps.jobs; width: parent.width; height: 1; color: "#1A2438" }
                    Item { visible: buildRow.open && !!win.buildSteps.jobs; width: 1; height: 2 }
                    Cell {
                        visible: !!win.buildSteps.loading || !!win.buildSteps.error
                        width: parent.width; height: 26; horizontalAlignment: Text.AlignLeft; color: "#8B98AD"
                        text: win.buildSteps.error || "Hämtar stegen från GitHub …"
                    }
                    Repeater {
                        model: buildRow.open ? (win.buildSteps.jobs || []) : []
                        delegate: Column {
                            id: jobCol
                            required property var modelData
                            // the steps of a part that is going on or went wrong – done and waiting ones are one line
                            readonly property bool showSteps: modelData.kind === "run" || modelData.kind === "fail"
                            width: stepBox.width
                            spacing: 2
                            Item {
                                width: parent.width
                                height: 26
                                StepMark { dash: win; id: jobMark; kind: jobCol.modelData.kind; anchors.verticalCenter: parent.verticalCenter }
                                Cell { x: 26; width: parent.width - 26 - 140; height: parent.height; horizontalAlignment: Text.AlignLeft
                                       text: jobCol.modelData.name; font.weight: Font.DemiBold
                                       color: jobCol.modelData.kind === "wait" ? "#8B98AD" : "#E6ECF5" }
                                Cell { anchors.right: parent.right; width: 130; height: parent.height; color: "#8B98AD"
                                       font.family: "IBM Plex Mono"; font.pixelSize: 12
                                       text: win.jobText(jobCol.modelData) }
                            }
                            Repeater {
                                model: jobCol.showSteps ? jobCol.modelData.steps : []
                                delegate: Item {
                                    required property var modelData
                                    width: jobCol.width
                                    height: 22
                                    StepMark { dash: win; x: 26; kind: modelData.kind; small: true; anchors.verticalCenter: parent.verticalCenter }
                                    Cell { x: 48; width: parent.width - 48; height: parent.height; horizontalAlignment: Text.AlignLeft
                                           font.pixelSize: 13; text: modelData.name
                                           color: modelData.kind === "wait" ? "#8B98AD" : modelData.kind === "run" ? win.resultColor("run") : "#E6ECF5" }
                                }
                            }
                        }
                    }
                    Item { width: 1; height: 4 }
                    FlatButton { text: "Öppna bygget på GitHub"; onClicked: backend.openUrl(buildRow.modelData.url) }
                }
            }
            FastWheel { dash: win; flick: buildList }
        }
        FlatScrollBar { flick: buildList }
        Row {
            id: buildButtons
            anchors.bottom: parent.bottom
            spacing: 8
            FlatButton { text: "Öppna på GitHub"; onClicked: backend.openUrl(win.builds.url || "") }
            FlatButton {
                visible: !!win.builds.running
                text: "Säg till när bygget är klart"
                onClicked: backend.watchBuild(win.builds.running.sha)
            }
            FlatButton {
                primary: true
                visible: !!win.builds.failedOwn
                text: "Fråga " + win.ai + " varför det misslyckades"
                onClicked: backend.askKakan("Varför misslyckades det senaste misslyckade bygget av GOBLINCAKES?")
            }
        }
    }
}
