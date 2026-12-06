// ── Kakan's reports ──
// (Dashboard v2 step 1: out of Main.qml – shared by Main.qml and MainV2.qml)
import QtQuick
import "../../qml/Goblin" as G
import "../../qml/Goblin/glass.js" as Glass

Item {
    id: view
    property var win   // the dashboard window
    // v2 (the user 5 Dec: "Skulle man inte få skriva till Kakan i denna vyn med?"): a field – Enter opens Goblin AI
    // with the question in a new chat (goblin-ai --ask, as the "Fråga Kakan" buttons)
    property bool askField: false
    Item {
        id: reportView
        visible: win.mid === "reports"
        anchors.fill: parent
        Row {
            id: reportHead
            spacing: 14
            BigTitle { id: reportTitle; text: (/[A-Z]{2}$/.test(win.ai) ? win.ai + ":s" : /[sxz]$/i.test(win.ai) ? win.ai : win.ai + "s").toUpperCase() + " RAPPORTER" }
            SubTitle { anchors.baseline: reportTitle.baseline; text: "det hon har lämnat till Claude · tryck för att läsa" }
        }
        Row {
            id: askRow
            visible: view.askField
            anchors { top: reportHead.bottom; topMargin: 16 }
            width: parent.width
            height: visible ? 44 : 0
            spacing: 8
            Keys.onEscapePressed: { askInput.text = ""; win.back(); }   // from the field (keys go up to its parents)
            function send() {
                const q = askInput.text.trim();
                if (q === "")
                    return;
                askInput.text = "";
                backend.askKakan(q);
            }
            G.FlatField {
                id: askInput
                width: parent.width - askSend.width - 8
                color: Window.window && Window.window.glassOn === true ? Qt.rgba(0.027, 0.035, 0.051, Glass.a(0.6, typeof look !== "undefined" ? look : null)) : "#07090D"
                hint: "Skriv till " + win.ai + " – Enter öppnar Goblin AI med frågan"
                onAccepted: askRow.send()
            }
            FlatButton { id: askSend; primary: true; height: 44; text: "Skicka"; onClicked: askRow.send() }
        }
        ListView {
            id: reportList
            anchors { top: askRow.bottom; topMargin: view.askField ? 20 : 16; left: parent.left; right: parent.right; bottom: parent.bottom }
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            model: win.reports.rows || []
            delegate: Rectangle {
                required property var modelData
                width: reportList.width
                height: 56
                color: reportHover.containsMouse ? "#101A2C" : "transparent"
                Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: "#1A2438" }
                Rectangle { visible: modelData.new; width: 3; height: parent.height - 1; color: accent.color }
                Cell { x: 14; width: 150; height: parent.height; horizontalAlignment: Text.AlignLeft; text: modelData.when; color: "#8B98AD" }
                Cell { x: 172; width: parent.width - 184; height: parent.height; horizontalAlignment: Text.AlignLeft; text: modelData.title }
                MouseArea {
                    id: reportHover
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: backend.openFile(modelData.path)
                }
            }
            FastWheel { dash: win; flick: reportList }
        }
        FlatScrollBar { flick: reportList }
    }
}
