// SNABBREGLAGE – v2's Översikt (Dashboard v2 step 2, 5 Dec): Spelläge (goblincakes-gameguard), Bluetooth (only with an
// adapter), Stör ej (Plasma's own, plasmanotifyrc), the volume and the microphone (wpctl). backend.setQuick(what, value);
// win.quick is read again every 3 s (dash.quick).
import QtQuick
import "../../qml/Goblin" as G

Frame {
    id: qc
    property var win   // the dashboard window
    readonly property var q: win.quick || ({})
    implicitHeight: qcCol.implicitHeight + 40
    Column {
        id: qcCol
        x: 20
        y: 18
        width: parent.width - 40
        spacing: 14
        Heading { text: "SNABBREGLAGE" }
        Flow {
            width: parent.width
            spacing: 12
            Repeater {
                model: [
                    { "id": "gaming", "name": "Spelläge", "note": "mer av datorn till spelet", "on": !!qc.q.gaming, "show": true },
                    { "id": "bluetooth", "name": "Bluetooth", "note": "", "on": !!qc.q.bluetooth,
                      "show": qc.q.bluetooth !== null && qc.q.bluetooth !== undefined },
                    { "id": "dnd", "name": "Stör ej", "note": "inga notiser tills du stänger av", "on": !!qc.q.dnd, "show": true }]
                Rectangle {
                    required property var modelData
                    visible: modelData.show
                    width: visible ? Math.max(220, (qcCol.width - 24) / 3) : 0
                    height: 56
                    // v2 without frames, also in Platt (the user 12 Dec – recipe rule 1): a light tile, on = accent.dim
                    // with the accent line at the left (as the other v2 programs' chosen tiles)
                    color: modelData.on ? accent.dim : Qt.rgba(0.9, 0.93, 0.96, 0.045)
                    Rectangle { visible: modelData.on; width: 2; height: parent.height; color: accent.color }
                    Column {
                        anchors { left: parent.left; leftMargin: 16; right: sw.left; rightMargin: 12; verticalCenter: parent.verticalCenter }
                        spacing: 2
                        Text {
                            text: modelData.name
                            color: "#E6ECF5"
                            font.family: "IBM Plex Sans"
                            font.pixelSize: G.Type.body
                        }
                        Text {
                            visible: text !== ""
                            width: parent.width
                            elide: Text.ElideRight
                            text: modelData.note
                            color: "#8B98AD"
                            font.family: "IBM Plex Sans"
                            font.pixelSize: G.Type.meta
                        }
                    }
                    G.ToggleSwitch {
                        id: sw
                        anchors { right: parent.right; rightMargin: 16; verticalCenter: parent.verticalCenter }
                        on: modelData.on
                        onToggled: backend.setQuick(modelData.id, modelData.on ? "off" : "on")
                    }
                }
            }
        }
        Repeater {
            model: [{ "id": "volume", "name": "Volym", "v": qc.q.volume }, { "id": "mic", "name": "Mikrofon", "v": qc.q.mic }]
            Item {
                required property var modelData
                visible: !!modelData.v
                width: qcCol.width
                height: visible ? 30 : 0
                Text {
                    id: slName
                    width: 110
                    anchors.verticalCenter: parent.verticalCenter
                    text: modelData.name
                    color: "#C3CCDA"
                    font.family: "IBM Plex Sans"
                    font.pixelSize: G.Type.body
                }
                G.FlatSlider {
                    anchors { left: slName.right; right: slPct.left; rightMargin: 16; verticalCenter: parent.verticalCenter }
                    value: modelData.v ? modelData.v.percent : 0
                    muted: !!modelData.v && modelData.v.muted
                    onMoved: percent => backend.setQuick(modelData.id, String(percent))
                }
                Text {
                    id: slPct
                    anchors { right: muteButton.left; rightMargin: 12; verticalCenter: parent.verticalCenter }
                    width: 44
                    horizontalAlignment: Text.AlignRight
                    text: modelData.v ? modelData.v.percent + " %" : ""
                    color: "#8B98AD"
                    font.family: "IBM Plex Mono"
                    font.pixelSize: G.Type.small
                }
                FlatButton {
                    id: muteButton
                    anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                    minWidth: 76
                    padding: 16
                    normalHeight: 28
                    fontSize: 12
                    text: modelData.v && modelData.v.muted ? "Slå på" : "Tyst"
                    onClicked: backend.setQuick(modelData.id, modelData.v && modelData.v.muted ? "unmute" : "mute")
                }
            }
        }
    }
}
