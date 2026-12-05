// GOBLINCAKES Dashboard v2 "Panelen" – step 1 of 3 (5 Dec, the plan: grep "Dashboard v2 – planen" in the notes;
// the mockup's proposal A, docs/mockups/dashboard-v2.html): the menu to the left, the search line and the clock at the
// top, the middle changes with the menu (Esc → Översikt), GOBLINCAKES' own programs without names above the
// dock's programs under the middle. The same goblin-dashboard and the same views as Klassisk (parts/). Chosen in
// Config → Dashboard (dashboard.json "look": "v2"). Step 2: Översikt (snabbreglage + the AI map), the profile, the list
// at the top (Kvot, GoblinUp, Spelas nu), the build button; step 3: Levande (the glass, the motion).
import QtQuick
import QtQuick.Window
import "parts"   // the pieces, the views and DashWindow (the data) – shared with Main.qml
import "../qml/Goblin" as G

DashWindow {
    G.Backdrop {}   // Stil: Levande – the soft background (qml/Goblin)
    id: win
    title: "GOBLINCAKES Dashboard"
    color: "#07090D"
    // Drawn at 94 % × the screen factor, full screen so never growing (docs/ux/norm.md 2) – as Main.qml
    G.Zoom { id: zoomer; win: win; growing: false }

    readonly property int sideW: 250
    // What the middle shows: "oversikt" (where it opens, and Esc), otherwise a view – backend.mid, as in Klassisk
    property string page: "oversikt"
    query: search.text
    claudeWanted: visible && page !== "oversikt" && mid === "claude"

    function go(to) {
        if (to === "oversikt") {
            page = "oversikt";
            return;
        }
        backend.setMid(to);
        page = to;
    }
    function showApps() { go("apps"); search.forceActiveFocus(); }
    // Esc: the search first, then back to Översikt, last the dashboard itself
    onBackWanted: {
        if (search.text !== "")
            search.text = "";
        else if (page !== "oversikt")
            page = "oversikt";
        else
            win.hide();
    }
    onVisibleChanged: {
        if (visible) {
            page = "oversikt";
            search.text = "";
            search.forceActiveFocus();
        }
    }
    // The view the backend shows can change from elsewhere (a frame, Kakan's notice): the menu follows
    onMidChanged: if (page !== "oversikt") page = mid

    // ── The menu: only what there is (WoW/CS2 only when there are stats, Byggen only with GitHub – the plan) ──
    function short(path) { return path.split("/").filter(s => s).pop() || path; }
    readonly property var menu: {
        const m = [{ "name": "Översikt", "to": "oversikt" }, { "name": "Program", "to": "apps" }];
        const players = wow.players || [];
        if (players.length > 0) {
            m.push({ "name": "WoW", "to": wow.raid ? "raid" : "char:" + players[0].player });
            for (const p of players)
                m.push({ "name": p.player.split("-")[0], "to": "char:" + p.player, "sub": true });
            if (wow.raid)
                m.push({ "name": "Senaste raiden", "to": "raid", "sub": true });
            if (wowup.installed)
                m.push({ "name": "Tillägg", "to": "goblinup", "sub": true });
        }
        if (cs2.count)
            m.push({ "name": "CS2", "to": "cs2" });
        m.push({ "name": "System", "to": "system" });
        if (projects.length > 0) {
            m.push({ "name": "Projekt", "to": "project:" + projects[0].path });
            for (const p of projects)
                if (page.indexOf("project:") === 0)   // the projects folded out only in Projekt (there can be many)
                    m.push({ "name": p.name || short(p.path), "to": "project:" + p.path, "sub": true });
        }
        if (builds.builder && (builds.rows || []).length > 0)
            m.push({ "name": "Byggen", "to": "builds" });
        if ((reports.rows || []).length > 0)
            m.push({ "name": ai, "to": "reports" });
        m.push({ "name": "AI-kartan", "to": "claude" });
        return m;
    }
    // The marked row: the last one that leads to the page (a row under WoW/Projekt rather than the heading itself)
    readonly property int menuAt: {
        let at = -1;
        for (let i = 0; i < menu.length; i++)
            if (menu[i].to === page)
                at = i;
        return at;
    }
    function pageTitle() {
        if (page === "oversikt")
            return "Översikt";
        if (menuAt >= 0)
            return menu[menuAt].name;
        return page.indexOf("project:") === 0 ? short(page.slice(8)) : page;
    }

    // ── Left: the logo, the menu and how to leave ──
    Rectangle {
        id: side
        width: win.sideW
        height: parent.height
        color: "#0B1018"
        Rectangle { anchors.right: parent.right; width: 1; height: parent.height; color: "#1A2438" }
        Row {
            id: logoRow
            x: 24
            height: 56
            spacing: 12
            Image { anchors.verticalCenter: parent.verticalCenter; source: logoUrl; width: 28; height: 28; sourceSize: Qt.size(64, 64) }
            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: "GOBLINCAKES"
                color: "#E6ECF5"
                font.family: "Chakra Petch"
                font.weight: Font.Bold
                font.pixelSize: 18
                font.letterSpacing: 2
            }
        }
        Rectangle { y: 56; width: parent.width - 1; height: 1; color: "#1A2438" }
        ListView {
            id: menuList
            anchors { top: logoRow.bottom; topMargin: 12; bottom: sideFoot.top; bottomMargin: 8 }
            width: parent.width - 1
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            model: win.menu
            delegate: Rectangle {
                id: item
                required property var modelData
                required property int index
                readonly property bool sub: !!modelData.sub
                readonly property bool current: index === win.menuAt
                width: menuList.width
                height: sub ? 32 : 46
                color: current ? accent.dim : itemArea.containsMouse ? "#121A28" : "transparent"
                Rectangle { visible: item.current; anchors.right: parent.right; width: 3; height: parent.height; color: accent.color }
                Text {
                    anchors { left: parent.left; leftMargin: item.sub ? 44 : 24; right: parent.right; rightMargin: 12
                              verticalCenter: parent.verticalCenter }
                    elide: Text.ElideRight
                    text: item.modelData.name
                    color: item.sub && !item.current ? "#8B98AD" : "#E6ECF5"
                    font.family: "IBM Plex Sans"
                    font.pixelSize: item.sub ? G.Type.small : G.Type.body
                }
                MouseArea {
                    id: itemArea
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: win.go(item.modelData.to)
                }
            }
            FastWheel { dash: win; flick: menuList }
        }
        FlatScrollBar { flick: menuList }
        Text {
            id: sideFoot
            anchors { left: parent.left; leftMargin: 24; bottom: parent.bottom; bottomMargin: 18 }
            text: "Meta stänger · Esc går tillbaka"
            color: "#5C6880"
            font.family: "IBM Plex Sans"
            font.pixelSize: G.Type.meta
        }
    }

    // ── At the top: the search line (typing anywhere searches the programs) and the clock ──
    Rectangle {
        id: topBar
        x: win.sideW
        width: parent.width - win.sideW
        height: 56
        color: "#0B1018"
        Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: search.text !== "" ? accent.color : "#1A2438" }
        Text {
            id: prompt
            x: 24
            anchors.verticalCenter: parent.verticalCenter
            text: "❯"
            color: accent.text
            font.family: "IBM Plex Mono"
            font.pixelSize: 18
        }
        TextInput {
            id: search
            anchors { left: prompt.right; leftMargin: 12; right: clockBox.left; rightMargin: 24; verticalCenter: parent.verticalCenter }
            focus: true
            clip: true
            color: "#E6ECF5"
            selectionColor: accent.color
            selectedTextColor: accent.on
            font.family: "IBM Plex Sans"
            font.pixelSize: 18
            onTextChanged: if (text !== "" && win.page !== "apps") win.go("apps")
            Keys.onEscapePressed: win.back()
            Keys.onReturnPressed: if (win.page === "apps" && win.shown.length > 0) backend.launch(win.shown[win.sel].path)
            Keys.onEnterPressed: if (win.page === "apps" && win.shown.length > 0) backend.launch(win.shown[win.sel].path)
            Keys.onDownPressed: if (win.page === "apps") appsView.grid.step(appsView.grid.columns)
            Keys.onUpPressed: if (win.page === "apps") appsView.grid.step(-appsView.grid.columns)
            Keys.onRightPressed: event => {
                if (win.page === "apps" && cursorPosition === text.length) appsView.grid.step(1);
                else event.accepted = false;
            }
            Keys.onLeftPressed: event => {
                if (win.page === "apps" && text === "") appsView.grid.step(-1);
                else event.accepted = false;
            }
            Text {
                visible: search.text === ""
                text: "Skriv för att söka bland programmen"
                color: "#5C6880"
                font: search.font
            }
        }
        Column {
            id: clockBox
            anchors { right: parent.right; rightMargin: 24; verticalCenter: parent.verticalCenter }
            G.RollText {   // Stil: Levande – the digits roll at a new minute
                anchors.right: parent.right
                text: Qt.formatTime(win.now, "HH:mm")
                color: "#E6ECF5"
                font.family: "Chakra Petch"
                font.weight: Font.DemiBold
                font.pixelSize: 22
            }
            Text {
                anchors.right: parent.right
                text: win.now.toLocaleDateString(Qt.locale("sv_SE"), "dddd d MMMM")
                color: "#8B98AD"
                font.family: "IBM Plex Sans"
                font.pixelSize: G.Type.label
            }
        }
    }

    // ── The view's heading (step 2: Kvot, GoblinUp and Spelas nu centred in this list) ──
    Item {
        id: strip
        x: win.sideW
        y: topBar.height
        width: parent.width - win.sideW
        height: 72
        Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: "#1A2438" }
        Column {
            x: 28
            anchors.verticalCenter: parent.verticalCenter
            spacing: 4
            Text {
                text: win.pageTitle()
                color: "#E6ECF5"
                font.family: "Chakra Petch"
                font.weight: Font.Medium
                font.pixelSize: 24
            }
            Text {
                visible: win.page !== "oversikt"
                text: "Esc → Översikt"
                color: "#8B98AD"
                font.family: "IBM Plex Sans"
                font.pixelSize: G.Type.meta
            }
        }
    }

    // ── The middle: Översikt or the view (the same files as Klassisk, parts/*View.qml) ──
    Item {
        id: middle
        x: win.sideW + 28
        y: strip.y + strip.height + 20
        width: parent.width - win.sideW - 56
        height: bottomBar.y - y - 16
        Item {
            anchors.fill: parent
            visible: win.page === "oversikt"
            Text {
                anchors.centerIn: parent
                width: Math.min(parent.width, 560)
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.Wrap
                text: "Översikten – snabbreglagen och AI-kartan – kommer i nästa steg. Välj något i menyn till vänster."
                color: "#5C6880"
                font.family: "IBM Plex Sans"
                font.pixelSize: G.Type.body
            }
        }
        Item {
            anchors.fill: parent
            visible: win.page !== "oversikt"
            AppsView { id: appsView; win: dash; anchors.fill: parent }
            SystemView { win: dash; anchors.fill: parent }
            ProjectView { win: dash; anchors.fill: parent }
            RaidView { win: dash; anchors.fill: parent }
            CharView { win: dash; anchors.fill: parent }
            Cs2View { win: dash; anchors.fill: parent }
            BuildsView { win: dash; anchors.fill: parent }
            ReportsView { win: dash; anchors.fill: parent }
            GoblinUpView { win: dash; anchors.fill: parent }
            ClaudeView { win: dash; anchors.fill: parent }
        }
    }

    // A line for a moment (why something could not be started)
    Rectangle {
        visible: win.note !== ""
        anchors { bottom: bottomBar.top; bottomMargin: 16; horizontalCenter: middle.horizontalCenter }
        width: noteText.implicitWidth + 32
        height: 40
        color: "#0B1018"
        border.width: 1
        antialiasing: true
        border.color: accent.color
        Text {
            id: noteText
            anchors.centerIn: parent
            text: win.note
            color: "#E6ECF5"
            font.family: "IBM Plex Sans"
            font.pixelSize: G.Type.small
        }
    }

    // ── At the bottom, under the middle only: GOBLINCAKES' own programs without names, the dock's programs ──
    BottomBar {
        id: bottomBar
        win: dash
        ownNames: false
        x: win.sideW
        width: parent.width - win.sideW
        anchors.bottom: parent.bottom
        onAllPressed: { search.text = ""; win.group = ""; win.showApps(); }
    }
}
