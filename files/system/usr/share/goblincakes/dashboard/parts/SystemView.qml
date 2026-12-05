// ── The system ──
// (Dashboard v2 step 1: out of Main.qml – shared by Main.qml and MainV2.qml)
import QtQuick
import "../../qml/Goblin" as G

Item {
    id: view
    property var win   // the dashboard window
    property bool always: false   // v2's Översikt shows it whatever the middle showed last
    Flickable {
        id: sysView
        visible: view.always || win.mid === "system"
        anchors.fill: parent
        contentHeight: sysColumn.implicitHeight
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        Column {
            id: sysColumn
            width: sysView.width
            spacing: 18
            Row {
                spacing: 14
                Text {
                    id: sysTitle
                    text: "SYSTEMET"
                    color: "#E6ECF5"
                    font.family: "Chakra Petch"
                    font.weight: Font.Bold
                    font.pixelSize: 26
                }
                Text {
                    anchors.baseline: sysTitle.baseline
                    text: "sedan dashboarden öppnades · en stapel = 2 sekunder"
                    color: "#8B98AD"
                    font.family: "IBM Plex Sans"
                    font.pixelSize: G.Type.label
                }
            }
            Grid {
                id: sysGrid
                width: parent.width
                columns: width >= 780 ? 3 : 2
                spacing: 12
                Repeater {
                    model: win.system.rows || []
                    Frame {
                        required property var modelData
                        width: (sysGrid.width - (sysGrid.columns - 1) * 12) / sysGrid.columns
                        height: 150
                        Text {
                            x: 16
                            y: 18
                            text: ({"cpu": "PROCESSOR", "gpu": "GRAFIKKORT", "temp": "TEMPERATUR", "ram": "MINNE", "disk": "DISK – LEDIGT"})[modelData.id] || modelData.k
                            color: "#8B98AD"
                            font.family: "IBM Plex Sans"
                            font.pixelSize: G.Type.label
                            font.letterSpacing: 1
                        }
                        Text {
                            anchors { right: parent.right; rightMargin: 16 }
                            y: 10
                            text: modelData.v
                            color: modelData.warn ? "#F06B6B" : "#E6ECF5"
                            font.family: "Chakra Petch"
                            font.weight: Font.Bold
                            font.pixelSize: 22
                        }
                        Bars {
                            x: 16
                            y: 50
                            width: parent.width - 32
                            height: 56
                            values: modelData.bars || []
                        }
                        Text {
                            x: 16
                            y: 118
                            width: parent.width - 32
                            elide: Text.ElideRight
                            text: modelData.note
                            color: "#8B98AD"
                            font.family: "IBM Plex Sans"
                            font.pixelSize: G.Type.small
                        }
                    }
                }
            }
            Heading { text: "TAR MEST PROCESSOR JUST NU"; topPadding: 6 }
            Column {
                width: Math.min(parent.width, 560)
                Repeater {
                    model: win.top
                    Item {
                        required property var modelData
                        width: parent.width
                        height: 40
                        Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: "#1A2438" }
                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: modelData.name
                            color: "#E6ECF5"
                            font.family: "IBM Plex Sans"
                            font.pixelSize: G.Type.body
                        }
                        Text {
                            anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                            text: String(Math.round(modelData.cpu)) + " %"
                            color: "#C3CCDA"
                            font.family: "IBM Plex Mono"
                            font.pixelSize: G.Type.meta
                        }
                    }
                }
                Text {
                    topPadding: 8
                    text: "100 % = en hel processorkärna"
                    color: "#5C6880"
                    font.family: "IBM Plex Sans"
                    font.pixelSize: G.Type.meta
                }
            }
        }
        FastWheel { dash: win; flick: sysView }
    }
    FlatScrollBar { flick: sysView }
}
