// ── GOBLINUP (18 Nov): WowUp's add-ons – WowUp does the work in the background (goblincakes-wowup) ──
// (Dashboard v2 step 1: out of Main.qml – shared by Main.qml and MainV2.qml)
import QtQuick
import "../../qml/Goblin" as G

Item {
    id: view
    property var win   // the dashboard window
    Item {
        id: upView
        visible: win.mid === "goblinup"
        anchors.fill: parent
        onVisibleChanged: if (visible) upList.forceActiveFocus()
        readonly property string state: win.wowup.game ? "game" : win.wowup.connected ? "on" : win.wowup.running ? "plain" : "off"
        readonly property var cols: [Math.max(200, width - 640), 170, 220, 120, 130]

        Item {
            id: upHead
            width: parent.width
            height: 40
            Row {
                spacing: 16
                anchors.verticalCenter: parent.verticalCenter
                BigTitle { id: upTitle; text: "GOBLINUP"; anchors.verticalCenter: parent.verticalCenter }
                Row {
                    anchors.verticalCenter: parent.verticalCenter
                    Repeater {
                        model: win.upClients
                        FlatButton {
                            required property var modelData
                            small: true
                            minWidth: 92
                            primary: modelData.id === win.upCurrent.id
                            text: modelData.name + " · " + modelData.rows.length
                            onClicked: { win.upClient = modelData.id; win.upSel = 0; }
                        }
                    }
                }
            }
            Row {
                anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                spacing: 8
                Rectangle {
                    anchors.verticalCenter: parent.verticalCenter
                    width: 8; height: 8
                    color: upView.state === "on" ? "#3BD16F" : upView.state === "game" ? "#F0B232" : "#8B98AD"
                }
                SubTitle {
                    text: upView.state === "game" ? "WoW körs – WowUp vilar tills WoW stängs"
                        : upView.state === "on" ? "WowUp ansluten · kollat " + win.upTime(win.wowup.checked)
                        : upView.state === "plain" ? "WowUp körs – startas om med fjärrstyrningen när du trycker"
                        : "WowUp är stängt – startas när du trycker"
                }
            }
        }

        Item {
            id: upActions
            anchors { top: upHead.bottom; topMargin: 14 }
            width: parent.width
            height: 40
            Row {
                spacing: 10
                FlatButton {
                    primary: true
                    enabledState: !win.upBusy && win.upCurrent.updates > 0 && upView.state !== "game"
                    text: win.upCurrent.updates ? "Uppdatera alla · " + win.upCurrent.updates : "Uppdatera alla"
                    onClicked: win.upDo("update-all", win.upCurrent.id)
                }
                FlatButton {
                    enabledState: !win.upBusy && upView.state !== "game"
                    text: "Kolla uppdateringar"
                    onClicked: win.upDo("check")
                }
                FlatButton {
                    text: "Öppna WowUp"
                    onClicked: win.upDo("open")
                }
            }
            // Finding and installing new add-ons happens in WowUp's own window (2 Dec: WowUp's search
            // came back empty after WowUp had been hidden a while – even in its own window)
            FlatButton {
                anchors.right: parent.right
                text: "Hitta nya tillägg i WowUp"
                onClicked: win.upDo("open")
            }
        }

        // What a button is doing, or why it could not (WowUp has changed its looks, a game runs …)
        Row {
            id: upNote
            anchors { top: upActions.bottom; topMargin: 10 }
            height: visible ? 22 : 0
            spacing: 10
            visible: win.upBusy || win.wowupAct.ok === false || win.wowupAct.ok === true
            G.LiveTag { visible: win.upBusy; anchors.verticalCenter: parent.verticalCenter; tone: accent.text }
            SubTitle {
                anchors.verticalCenter: parent.verticalCenter
                color: win.wowupAct.ok === false && !win.upBusy ? "#F0B232" : "#8B98AD"
                text: win.upBusy ? ({ "check": win.wowupAct.name ? "Kollar " + win.wowupAct.name + " …" : "Kollar uppdateringar …",
                                      "ignore": "Ändrar " + (win.wowupAct.name || "") + " …",
                                      "remove": "Tar bort " + (win.wowupAct.name || "") + " …",
                                      "update-all": "Uppdaterar alla …",
                                      "update": "Uppdaterar " + (win.wowupAct.name || "") + " …",
                                    })[win.wowupAct.what]
                                      + "   WowUp gör jobbet i bakgrunden"
                    : win.wowupAct.ok === false ? (win.wowupAct.why || "Det gick inte.")
                    : ({ "check": win.wowupAct.name ? win.wowupAct.name + ": " + (win.wowupAct.update ? "uppdatering finns (" + win.wowupAct.latest + ")" : "senaste versionen") : "Kollat.",
                         "ignore": (win.wowupAct.name || "") + ": " + (win.wowupAct.result || "klart"),
                         "remove": (win.wowupAct.name || "") + ": " + (win.wowupAct.result || "klart"),
                         "update-all": "Uppdaterat.", "update": (win.wowupAct.name || "") + ": " + (win.wowupAct.result || "klart"),
                       })[win.wowupAct.what] || ""
            }
        }

        // The table's heading
        Row {
            id: upCols
            anchors { top: upNote.bottom; topMargin: 12 }
            HeadCell { width: upView.cols[0]; leftPadding: 12; horizontalAlignment: Text.AlignLeft; text: "TILLÄGG" }
            HeadCell { width: upView.cols[1]; horizontalAlignment: Text.AlignLeft; text: "AV" }
            HeadCell { width: upView.cols[2]; horizontalAlignment: Text.AlignLeft; text: "VERSION" }
            HeadCell { width: upView.cols[3]; horizontalAlignment: Text.AlignLeft; text: "KÄLLA" }
            HeadCell { width: upView.cols[4]; horizontalAlignment: Text.AlignLeft; text: "STATUS" }
        }
        Rectangle { id: upRule; anchors { top: upCols.bottom; topMargin: 8 } width: parent.width; height: 1; color: "#1E2A40" }

        ListView {
            id: upList
            anchors { top: upRule.bottom; left: parent.left; right: parent.right; bottom: upDetail.top; bottomMargin: 12 }
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            model: win.upCurrent.rows || []
            currentIndex: win.upSel
            keyNavigationEnabled: false
            Keys.onUpPressed: win.upSel = Math.max(0, win.upSel - 1)
            Keys.onDownPressed: win.upSel = Math.min(count - 1, win.upSel + 1)
            Keys.onReturnPressed: if (win.upRow && win.upRow.update && !win.upBusy) win.upDo("update", win.upRow.id, "", win.upRow.name)
            Keys.onEnterPressed: if (win.upRow && win.upRow.update && !win.upBusy) win.upDo("update", win.upRow.id, "", win.upRow.name)
            Keys.onTabPressed: if (win.upClients.length > 1) {
                const i = win.upClients.findIndex(c => c.id === win.upCurrent.id);
                win.upClient = win.upClients[(i + 1) % win.upClients.length].id;
                win.upSel = 0;
            }
            Keys.onPressed: event => {
                if (event.key === Qt.Key_R && !win.upBusy) { win.upDo("check"); event.accepted = true; }
                else if (event.key === Qt.Key_Escape) { if (upMenu.visible) upMenu.visible = false; else win.back(); event.accepted = true; }
                else if (event.key === Qt.Key_Menu && win.upRow) { upMenu.openAt(Qt.point(upView.cols[0] / 2, upList.y + 40 * (win.upSel + 1) - upList.contentY), win.upRow); event.accepted = true; }
            }
            delegate: Rectangle {
                required property var modelData
                required property int index
                readonly property bool chosen: index === win.upSel
                width: upList.width
                height: 40
                color: chosen ? "#12203A" : upRowArea.containsMouse ? "#101A2C" : "transparent"
                border.width: chosen ? 1 : 0
                antialiasing: true   // a 1-unit border at 90–94 % is < 1 px: without this a side vanishes (22 Nov)
                border.color: accent.color
                Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: "#141C2C"; visible: !parent.chosen }
                Row {
                    height: parent.height
                    Cell { width: upView.cols[0]; height: parent.height; leftPadding: 12; rightPadding: 12; horizontalAlignment: Text.AlignLeft
                           font.weight: Font.Medium; text: modelData.name }
                    Cell { width: upView.cols[1]; height: parent.height; rightPadding: 12; horizontalAlignment: Text.AlignLeft
                           color: "#8B98AD"; text: modelData.author }
                    Cell { width: upView.cols[2]; height: parent.height; rightPadding: 12; horizontalAlignment: Text.AlignLeft
                           font.family: "IBM Plex Mono"; font.pixelSize: 13; textFormat: Text.StyledText
                           text: modelData.version + (modelData.update ? " <font color='" + accent.text + "'>→ " + modelData.latest + "</font>" : "") }
                    Cell { width: upView.cols[3]; height: parent.height; horizontalAlignment: Text.AlignLeft; color: "#8B98AD"; text: modelData.provider }
                    Item {
                        width: upView.cols[4]; height: parent.height
                        Rectangle {
                            visible: modelData.update
                            anchors.verticalCenter: parent.verticalCenter
                            width: upBadge.implicitWidth + 16; height: 22
                            color: accent.color
                            Text { id: upBadge; anchors.centerIn: parent; text: "Uppdatering"; color: accent.on
                                   font.family: "IBM Plex Sans"; font.pixelSize: 12; font.weight: Font.DemiBold }
                        }
                        Cell { visible: !modelData.update; height: parent.height; horizontalAlignment: Text.AlignLeft; color: "#8B98AD"
                               font.pixelSize: 13; text: modelData.ignored ? "Ignoreras" : "Uppdaterad" }
                    }
                }
                MouseArea {
                    id: upRowArea
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                    onClicked: mouse => {
                        win.upSel = index;
                        upList.forceActiveFocus();
                        if (mouse.button === Qt.RightButton)
                            upMenu.openAt(mapToItem(upView, mouse.x, mouse.y), modelData);
                    }
                    onDoubleClicked: mouse => { if (mouse.button === Qt.LeftButton && modelData.update && !win.upBusy) win.upDo("update", modelData.id, "", modelData.name); }
                }
            }
            footer: Text {
                width: upList.width
                visible: (win.upCurrent.outside || []).length > 0
                height: visible ? implicitHeight + 24 : 0
                topPadding: 14
                leftPadding: 12
                rightPadding: 12
                wrapMode: Text.WordWrap
                textFormat: Text.StyledText
                color: "#8B98AD"
                font.family: "IBM Plex Sans"
                font.pixelSize: G.Type.label
                text: "<font face='Chakra Petch'>UTANFÖR WOWUP · " + (win.upCurrent.outside || []).length + "</font> — "
                      + (win.upCurrent.outside || []).join(", ") + " (visas, men uppdateras inte härifrån)"
            }
            FastWheel { dash: win; flick: upList }
        }
        FlatScrollBar { flick: upList }

        // The marked add-on
        Rectangle {
            id: upDetail
            anchors { bottom: upKeys.top; bottomMargin: 10 }
            width: parent.width
            height: visible ? 64 : 0
            visible: !!win.upRow
            color: "#0E1420"
            border.width: 1
            antialiasing: true   // a 1-unit border at 90–94 % is < 1 px: without this a side vanishes (22 Nov)
            border.color: "#1E2A40"
            Column {
                anchors { left: parent.left; leftMargin: 16; right: upDetailButtons.left; rightMargin: 16; verticalCenter: parent.verticalCenter }
                spacing: 3
                Text { width: parent.width; elide: Text.ElideRight; text: win.upRow ? win.upRow.name : ""; color: "#E6ECF5"
                       font.family: "Chakra Petch"; font.weight: Font.DemiBold; font.pixelSize: 16 }
                Text { width: parent.width; elide: Text.ElideRight; color: "#8B98AD"; font.family: "IBM Plex Sans"; font.pixelSize: 13
                       text: win.upRow ? (win.upRow.summary || "") + (win.upRow.auto ? " · auto-uppdatering på" : " · auto-uppdatering av") : "" }
            }
            Row {
                id: upDetailButtons
                anchors { right: parent.right; rightMargin: 12; verticalCenter: parent.verticalCenter }
                spacing: 8
                FlatButton {
                    primary: true
                    visible: !!win.upRow && win.upRow.update
                    enabledState: !win.upBusy && upView.state !== "game"
                    text: "Uppdatera"
                    onClicked: win.upDo("update", win.upRow.id, "", win.upRow.name)
                }
                FlatButton {
                    visible: !!win.upRow && !!win.upRow.url
                    text: "Tilläggets sida"
                    onClicked: backend.openUrl(win.upRow.url)
                }
            }
        }

        // Right click on an add-on (18 Nov, the user: "Kolla, uppdatera, tilläggets sida, ta bort" + ignorera)
        MouseArea {   // a click beside the menu closes it
            anchors.fill: parent
            visible: upMenu.visible
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            onClicked: upMenu.visible = false
        }
        Rectangle {
            id: upMenu
            property var row: null
            property bool sure: false          // Ta bort: a second press confirms
            visible: false
            z: 10
            width: 260
            height: upMenuColumn.implicitHeight + 12
            color: "#0E1420"
            border.width: 1
            antialiasing: true   // a 1-unit border at 90–94 % is < 1 px: without this a side vanishes (22 Nov)
            border.color: "#2A3852"
            function openAt(p, row) {
                upMenu.row = row;
                upMenu.sure = false;
                x = Math.min(p.x, upView.width - width - 4);
                y = Math.min(p.y, upView.height - height - 4);
                visible = true;
            }
            function pick(what) {
                const r = upMenu.row;
                visible = false;
                if (!r)
                    return;
                if (what === "page")
                    backend.openUrl(r.url);
                else if (what === "ignore")
                    win.upDo("ignore", r.id, r.ignored ? "off" : "on", r.name);
                else
                    win.upDo(what, r.id, "", r.name);
            }
            Column {
                id: upMenuColumn
                x: 6
                y: 6
                width: parent.width - 12
                Text {
                    width: parent.width
                    leftPadding: 10
                    topPadding: 4
                    bottomPadding: 6
                    elide: Text.ElideRight
                    text: upMenu.row ? upMenu.row.name : ""
                    color: "#8B98AD"
                    font.family: "Chakra Petch"
                    font.pixelSize: G.Type.label
                    font.letterSpacing: 1
                }
                Repeater {
                    model: upMenu.row ? [
                        { "id": "check", "text": "Kolla uppdatering", "on": !win.upBusy && upView.state !== "game" },
                        { "id": "update", "text": "Uppdatera" + (upMenu.row.update ? " till " + upMenu.row.latest : ""),
                          "on": upMenu.row.update && !win.upBusy && upView.state !== "game" },
                        { "id": "ignore", "text": upMenu.row.ignored ? "Sluta ignorera" : "Ignorera",
                          "on": !win.upBusy && upView.state !== "game" },
                        { "id": "page", "text": "Tilläggets sida", "on": !!upMenu.row.url },
                        { "id": "remove", "text": upMenu.sure ? "Tryck igen för att ta bort" : "Ta bort",
                          "on": !win.upBusy && upView.state !== "game", "danger": true }
                    ] : []
                    Rectangle {
                        required property var modelData
                        width: upMenuColumn.width
                        height: 36
                        color: !modelData.on ? "transparent"
                             : upItemArea.containsMouse ? (modelData.danger ? "#3A1620" : "#12203A") : "transparent"
                        Text {
                            anchors { left: parent.left; leftMargin: 10; verticalCenter: parent.verticalCenter }
                            text: modelData.text
                            color: !modelData.on ? "#4A5870" : modelData.danger && (upItemArea.containsMouse || upMenu.sure) ? "#F06B6B" : "#E6ECF5"
                            font.family: "IBM Plex Sans"
                            font.pixelSize: G.Type.body
                        }
                        MouseArea {
                            id: upItemArea
                            anchors.fill: parent
                            hoverEnabled: true
                            enabled: modelData.on
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                if (modelData.id === "remove" && !upMenu.sure)
                                    upMenu.sure = true;
                                else
                                    upMenu.pick(modelData.id);
                            }
                        }
                    }
                }
            }
            onVisibleChanged: if (!visible) sure = false
        }

        Row {
            id: upKeys
            anchors.bottom: parent.bottom
            spacing: 18
            Repeater {
                model: [["↑↓", "välj"], ["Enter", "uppdatera"], ["R", "kolla"], ["Tab", "byt spelversion"], ["Esc", "tillbaka"]]
                Text {
                    required property var modelData
                    textFormat: Text.StyledText
                    text: "<font color='#E6ECF5'>" + modelData[0] + "</font> " + modelData[1]
                    color: "#8B98AD"
                    font.family: "IBM Plex Mono"
                    font.pixelSize: G.Type.meta
                }
            }
        }
    }
}
