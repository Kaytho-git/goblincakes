// GOBLINCAKES Dashboard v2 "Panelen" – step 1 of 3 (5 Dec, the plan: grep "Dashboard v2 – planen" in the notes;
// the mockup's proposal A, docs/mockups/dashboard-v2.html): the menu to the left, the search line and the clock at the
// top, the middle changes with the menu (Esc → Översikt), GOBLINCAKES' own programs without names above the
// dock's programs under the middle. The same goblin-dashboard and the same views as Klassisk (parts/). Chosen in
// Config → Dashboard (dashboard.json "look": "v2"). Step 2 (5 Dec): Översikt = SNABBREGLAGE + the AI map (the system
// without an AI), the profile (parts/Profile.qml), the list at the top (Kvot, GoblinUp, Spelas nu), the build button,
// the guides when WoW/CS2 is installed without stats. Step 3 (5 Dec) – only with Stil: Levande: the glass (the
// desktop's picture blurred and darkened behind, the bars see-through), the parts rise when it opens and the middle
// at every new page, the rings glide. Platt is as before.
import QtQuick
import QtQuick.Window
import "parts"   // the pieces, the views and DashWindow (the data) – shared with Main.qml
import "../qml/Goblin" as G
import "../qml/Goblin/glass.js" as Glass

DashWindow {
    G.Backdrop { visible: living && !win.glassOn }   // Stil: Levande – the soft background (qml/Goblin); the glass instead when there is a picture
    id: win
    title: "GOBLINCAKES Dashboard"
    // real glass (6 Dec): see-through, KWin blurs what lies behind (backend.realGlass); else dark as before
    color: backend.realGlass ? "transparent" : "#07090D"
    onLivingChanged: backend.wantGlass(living)
    Component.onCompleted: backend.wantGlass(living)
    // Drawn at 94 % × the screen factor, full screen so never growing (docs/ux/norm.md 2) – as Main.qml
    G.Zoom { id: zoomer; win: win; growing: false }

    // ── Levande: the glass (the plan's choice a, 5 Dec) – the desktop's picture (dash.wallpaper, the main screen's)
    // blurred and darkened behind everything; without a picture the soft Backdrop as the other windows ──
    // Real glass (6 Dec): KWin's blur of what lies behind; without it the picture of the window's own screen
    // (backend.screenGlass), at first the main screen's (profile.wallpaper)
    readonly property string glassPicture: backend.screenGlass || profile.wallpaper || ""
    readonly property bool glassOn: living && (backend.realGlass || glassPicture !== "")
    // the top bar, the menu, the programs at the bottom and SNABBREGLAGE: lighter on the glass, without frames (the
    // user 5 Dec: "tona ner den, samma med vänstra ramen, ta bort ramarna"; the top bar too – it was 74 %)
    // Glasets toning (Config → Utseende, 6 Dec): every dark tone over the glass follows the chosen coverage
    function glassA(b) { return Glass.a(b, typeof look !== "undefined" ? look : null); }
    readonly property color softColor: glassOn ? Qt.rgba(0.043, 0.063, 0.094, win.glassA(0.42)) : "#0B1018"
    property int pageTurns: 0          // + 1 at each new page: the middle rises (G.Rise)
    onPageChanged: {
        pageTurns++;
        search.forceActiveFocus();   // typing searches again after the field on Kakan's page
    }
    // dash.glass_picture: a small blurred copy (160 × 90, made once per picture) drawn stretched and smooth – no shader
    Item {
        id: glass
        anchors.fill: parent
        z: -1   // behind everything, as G.Backdrop
        visible: win.glassOn
        Image {
            visible: !backend.realGlass
            anchors.fill: parent
            fillMode: Image.Stretch
            smooth: true
            source: win.glassOn && !backend.realGlass && win.glassPicture ? "file://" + win.glassPicture : ""
        }
        Rectangle { anchors.fill: parent; color: "#07090D"; opacity: win.glassA(0.62) }
    }

    readonly property int sideW: 250
    // What the middle shows: "oversikt" (where it opens, and Esc), a guide ("guide:wow"/"guide:cs2" – only here), or
    // a view – backend.mid, as in Klassisk
    property string page: "oversikt"
    readonly property bool localPage: page === "oversikt" || page === "spelas" || page === "wow" || page.indexOf("guide:") === 0
    readonly property bool hasAi: !!installed.ai
    property bool buildsOpen: false    // the box behind the build button
    // The search as a button (17 Dec, the user: "en search expand knapp istället för att få mer yta"): folded in
    // to the magnifier until it is pressed or something is typed; Esc or an emptied field folds it again. The room
    // goes to the open programs.
    property bool searchOpen: false
    readonly property bool searchShown: searchOpen || search.text !== ""
    query: search.text
    claudeWanted: visible && (page === "oversikt" ? hasAi : !localPage && mid === "claude")

    function go(to) {
        buildsOpen = false;
        box = "";
        winMenu = null;
        if (to === "oversikt" || to === "spelas" || to === "wow" || to.indexOf("guide:") === 0) {
            page = to;
            return;
        }
        backend.setMid(to);
        page = to;
    }
    function showApps() { go("apps"); search.forceActiveFocus(); }
    // Esc: the search first, then back to Översikt, last the dashboard itself
    onBackWanted: {
        if (winMenu)
            winMenu = null;
        else if (box !== "")
            box = "";
        else if (backend.tray !== "")
            backend.closeTray();
        else if (buildsOpen)
            buildsOpen = false;
        else if (search.text !== "")
            search.text = "";
        else if (searchOpen)
            searchOpen = false;
        else if (page !== "oversikt")
            page = "oversikt";
        else
            win.hide();
    }
    onVisibleChanged: {
        buildsOpen = false;
        box = "";
        winMenu = null;
        if (visible) {
            page = "oversikt";
            search.text = "";
            searchOpen = false;
            search.forceActiveFocus();
        }
    }
    // The view the backend shows can change from elsewhere (a frame, Kakan's notice): the menu follows
    onMidChanged: if (!localPage) page = mid

    // ── The menu: only what there is (WoW/CS2 only when installed – a guide until there are stats –, Byggen only
    // with GitHub, the plan). The AI map is on Översikt. ──
    function short(path) { return path.split("/").filter(s => s).pop() || path; }
    readonly property var menu: {
        const m = [{ "name": "Översikt", "to": "oversikt" }, { "name": "Program", "to": "apps" }];
        const players = wow.players || [];
        if (players.length > 0) {
            // WoW = the characters (parts/WowView.qml); folded out only on a WoW page, as Projekt (the user 5 Dec)
            m.push({ "name": "WoW", "to": "wow" });
            const onWow = page === "wow" || page === "goblinup" || page.indexOf("char:") === 0
                          || page.indexOf("mplus:") === 0 || page.indexOf("raid:") === 0;
            // per character (the user 5 Dec): the character, and under it Mythic+ and Raid when it has any
            for (const p of (onWow ? players : [])) {
                m.push({ "name": p.player.split("-")[0], "to": "char:" + p.player, "sub": true });
                const bz = blizzard.chars ? blizzard.chars[p.player] || {} : {};
                if ((p.keys || 0) > 0 || ((bz.mplus || {}).best || []).length > 0)
                    m.push({ "name": "Mythic+", "to": "mplus:" + p.player, "sub": true, "deep": true });
                if (p.raids && p.raids[""])
                    m.push({ "name": "Raid", "to": "raid:" + p.player, "sub": true, "deep": true });
            }
            if (wowup.installed && onWow)
                m.push({ "name": "Tillägg", "to": "goblinup", "sub": true });
        } else if (installed.wow) {
            m.push({ "name": "WoW", "to": "guide:wow" });
        }
        if (cs2.count)
            m.push({ "name": "CS2", "to": "cs2" });
        else if (installed.cs2)
            m.push({ "name": "CS2", "to": "guide:cs2" });
        m.push({ "name": "System", "to": "system" });   // + GoblinRecorder beside it
        if (player.name)
            m.push({ "name": "Musik", "to": "spelas" });   // "döp om hela fliken till Musik" (the user 5 Dec)
        if (projects.length > 0) {
            m.push({ "name": "Projekt", "to": "project:" + projects[0].path });
            for (const p of projects)
                if (page.indexOf("project:") === 0)   // the projects folded out only in Projekt (there can be many)
                    m.push({ "name": p.name || short(p.path), "to": "project:" + p.path, "sub": true });
        }
        if (builds.builder && (builds.rows || []).length > 0)
            m.push({ "name": "Byggen", "to": "builds" });
        // always: the page has the field to write to Kakan (the user 5 Dec), the reports under it when there are any
        m.push({ "name": ai, "to": "reports", "badge": reports["new"] || 0 });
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
        if (page.indexOf("mplus:") === 0 || page.indexOf("raid:") === 0)
            return (page.indexOf("mplus:") === 0 ? "Mythic+" : "Raid") + " · " + page.slice(page.indexOf(":") + 1).split("-")[0];
        if (menuAt >= 0)
            return menu[menuAt].name;
        if (page === "claude")
            return "AI-kartan";
        if (page === "spelas")
            return "Musik";
        if (page.indexOf("guide:") === 0)
            return page === "guide:wow" ? "WoW" : "CS2";
        return page.indexOf("project:") === 0 ? short(page.slice(8)) : page;
    }

    // ── Left: the logo, the profile, the menu and how to leave ──
    Rectangle {
        id: side
        width: win.sideW
        height: parent.height
        color: win.softColor
        // The system tray as icons (parts/TrayIcons.qml, as Klassisk) – press = the small box under it
        TrayIcons {
            id: trayIcons
            win: dash
            cell: 30
            showQuota: false
            x: Math.round((parent.width - 1 - width) / 2)
            y: 10
        }
        // on the same row as the search line's (y 55) and to the seam – the user 6 Dec saw it 1 px lower with a gap
        Rectangle { y: 55; width: parent.width; height: 1; color: "#1A2438" }
        Profile {
            id: profileBox
            win: dash
            y: 56
            width: parent.width - 1
            height: implicitHeight
            G.Rise { order: 0; trigger: win.opened }
        }
        Rectangle { id: profileLine; y: profileBox.y + profileBox.height; width: parent.width - 1; height: 1; color: "#1A2438" }
        ListView {
            id: menuList
            anchors { top: profileLine.bottom; topMargin: 8; bottom: sideFoot.top; bottomMargin: 8 }
            width: parent.width - 1
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            model: win.menu
            G.Rise { order: 1; trigger: win.opened }
            delegate: Rectangle {
                id: item
                required property var modelData
                required property int index
                readonly property bool sub: !!modelData.sub
                readonly property bool current: index === win.menuAt
                // the rows end before the scroll bar when it shows (the user 5 Dec: "scrollen ligger över det andra")
                width: menuList.width - (menuBar.needed ? 12 : 0)
                height: modelData.deep ? 28 : sub ? 32 : 46
                color: current ? accent.dim : itemArea.containsMouse ? "#121A28" : "transparent"
                Behavior on color { enabled: typeof look !== "undefined" && !!look && look.motion === true; ColorAnimation { duration: 160 } }
                Rectangle { visible: item.current; anchors.right: parent.right; width: 3; height: parent.height; color: accent.color }
                Text {
                    anchors { left: parent.left; leftMargin: item.modelData.deep ? 60 : item.sub ? 44 : 24; right: parent.right; rightMargin: 12
                              verticalCenter: parent.verticalCenter }
                    elide: Text.ElideRight
                    text: item.modelData.name
                    color: item.sub && !item.current ? "#8B98AD" : "#E6ECF5"
                    font.family: "IBM Plex Sans"
                    font.pixelSize: item.modelData.deep ? G.Type.meta : item.sub ? G.Type.small : G.Type.body
                }
                Rectangle {   // KAKAN: her new reports
                    visible: (item.modelData.badge || 0) > 0
                    anchors { right: parent.right; rightMargin: 16; verticalCenter: parent.verticalCenter }
                    width: Math.max(20, badgeText.implicitWidth + 10)
                    height: 20
                    color: accent.color
                    Text {
                        id: badgeText
                        anchors.centerIn: parent
                        text: (item.modelData.badge || 0) > 99 ? "99+" : String(item.modelData.badge || 0)
                        color: accent.on
                        font.family: "IBM Plex Sans"
                        font.weight: Font.DemiBold
                        font.pixelSize: G.Type.meta
                    }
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
        FlatScrollBar { id: menuBar; flick: menuList }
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
        color: win.softColor   // the same tint as the menu and the programs (the user 5 Dec: "lägg den i samma tint")
        Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: search.text !== "" ? accent.color : "#1A2438" }
        Image {
            id: topLogo
            x: 24
            anchors.verticalCenter: parent.verticalCenter
            source: logoUrl
            width: 26
            height: 26
            sourceSize: Qt.size(64, 64)
        }
        // The search: the magnifier as a button (as Byggen: a faint fill, the accent line under the mouse); pressed
        // or typed into it folds out to the field. The field always has the focus, so typing anywhere still searches.
        Item {
            id: searchBox
            readonly property bool moving: typeof look !== "undefined" && !!look && look.motion === true
            anchors { left: topLogo.right; leftMargin: 16; verticalCenter: parent.verticalCenter }
            width: win.searchShown ? Math.round(Math.min(420, Math.max(280, topBar.width * 0.3))) : 36
            height: 36
            clip: true
            Behavior on width { enabled: searchBox.moving; NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }
            Rectangle {
                anchors.fill: parent
                visible: !win.searchShown
                color: Qt.rgba(0.9, 0.93, 0.96, searchArea.containsMouse ? 0.14 : 0.06)
                Rectangle {
                    anchors { bottom: parent.bottom; horizontalCenter: parent.horizontalCenter }
                    width: searchArea.containsMouse ? parent.width : 0
                    height: 2
                    visible: width > 0
                    color: accent.color
                }
            }
            MouseArea {
                id: searchArea
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: win.searchShown ? Qt.IBeamCursor : Qt.PointingHandCursor
                onClicked: {
                    win.searchOpen = true;
                    search.forceActiveFocus();
                }
            }
            Glyph {
                id: searchGlyph
                x: 6
                anchors.verticalCenter: parent.verticalCenter
                path: "M10 3.5a6.5 6.5 0 1 1 0 13a6.5 6.5 0 1 1 0-13 M15 15 L20.5 20.5"
                stroke: win.searchShown ? accent.text : (searchArea.containsMouse ? "#E6ECF5" : "#C3CCDA")
            }
            TextInput {
                id: search
                anchors { left: searchGlyph.right; leftMargin: 12; right: parent.right; verticalCenter: parent.verticalCenter }
                // folded in it is clipped away but keeps the focus (it stays visible: a hidden item cannot have it)
                focus: true
                clip: true
                color: "#E6ECF5"
                selectionColor: accent.color
                selectedTextColor: accent.on
                font.family: "IBM Plex Sans"
                font.pixelSize: 18
                onTextChanged: {
                    if (text !== "" && win.page !== "apps")
                        win.go("apps");
                    if (text === "")
                        win.searchOpen = false;   // an emptied field folds in again
                }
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
        }
        // The open programs (parts/OpenList.qml, as Klassisk): press = to it, right-click = Växla till / Stäng
        OpenList {
            id: openList
            win: dash
            menuLayer: zoomer.layer
            showEmpty: false
            anchors { right: buildButton.left; rightMargin: buildButton.visible ? 16 : 24; verticalCenter: parent.verticalCenter }
            // all the room from the search button to Byggen (the search folds in to give it – 17 Dec)
            width: Math.max(0, Math.min(contentWidth, buildButton.x - anchors.rightMargin - (searchBox.x + searchBox.width + 24)))
            height: 44
        }
        // BYGGEN (only with GitHub): the latest build's colour – green, yellow while it runs, red – press = the box
        Rectangle {
            id: buildButton
            readonly property var last: (win.builds.rows || [])[0] || null
            visible: !!win.builds.builder && !!last
            anchors { right: batteryRow.visible ? batteryRow.left : clockBox.left; rightMargin: visible ? 24 : 0
                      verticalCenter: parent.verticalCenter }
            width: visible ? buildRow.implicitWidth + 28 : 0
            height: 36
            // no frame (5 Dec, as Goblin AI v2's V2Button): a faint fill, under the mouse lighter and the accent line
            // growing out from the middle of the bottom edge; open = accent.dim with the line
            readonly property bool moving: typeof look !== "undefined" && !!look && look.motion === true
            color: win.buildsOpen ? accent.dim : Qt.rgba(0.9, 0.93, 0.96, buildArea.containsMouse ? 0.14 : 0.06)
            Behavior on color { enabled: buildButton.moving; ColorAnimation { duration: 160 } }
            Rectangle {
                anchors { bottom: parent.bottom; horizontalCenter: parent.horizontalCenter }
                width: win.buildsOpen || buildArea.containsMouse ? parent.width : 0
                height: 2
                visible: width > 0
                color: accent.color
                Behavior on width { enabled: buildButton.moving; NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }
            }
            Row {
                id: buildRow
                anchors.centerIn: parent
                spacing: 10
                Rectangle {
                    anchors.verticalCenter: parent.verticalCenter
                    width: 10
                    height: 10
                    color: buildButton.last ? win.resultColor(buildButton.last.kind) : "#8B98AD"
                }
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: "Byggen"
                    color: "#C3CCDA"
                    font.family: "IBM Plex Sans"
                    font.pixelSize: G.Type.small
                }
            }
            MouseArea {
                id: buildArea
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: win.buildsOpen = !win.buildsOpen
            }
        }
        // The mouse's battery (and the keyboard's, controller's, headset's) by the clock, as Klassisk (the user 5 Dec)
        BatteryRow {
            id: batteryRow
            win: dash
            anchors { right: clockBox.left; rightMargin: 24; verticalCenter: parent.verticalCenter }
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

    // ── The view's heading, and in the middle of the list Kvot, GoblinUp and Spelas nu – each only when it is there ──
    Item {
        id: strip
        x: win.sideW
        y: topBar.height
        width: parent.width - win.sideW
        height: 88
        // KVOT: Claude/ChatGPT's first window (5 h) of the first service that has one – only when signed in.
        // Not read just now (21 Dec, Anthropic's 429): its last number stays, dimmed, for a day – not the next one's 0 %
        readonly property var quotaService: (win.quota.services || []).find(q => (q.windows || []).length > 0
                                                                       && (!q.error || (q.stale || 0) > Date.now() / 1000 - 86400)) || null
        readonly property real quotaPct: quotaService ? quotaService.windows[0].percent : 0
        readonly property int upTotal: win.upClients.reduce((n, c) => n + (c.rows || []).length, 0)
        Row {
            anchors.centerIn: parent
            spacing: 56
            G.Rise { order: 1; trigger: win.opened }
            Row {
                id: quotaItem
                visible: !!strip.quotaService
                spacing: 12
                Ring {
                    opacity: strip.quotaService && strip.quotaService.stale ? 0.5 : 1
                    value: strip.quotaPct / 100
                    text: Math.round(strip.quotaPct) + "%"
                    color: strip.quotaPct >= 90 ? "#F06B6B" : strip.quotaPct >= 75 ? "#F0B232" : accent.color
                    MouseArea {   // the ring = KVOT's box with every window (parts/QuotaPanel.qml)
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: { backend.closeTray(); win.box = win.box === "kvot" ? "" : "kvot"; if (win.box === "kvot") backend.quotaNow(); }
                    }
                }
                Column {
                    anchors.verticalCenter: parent.verticalCenter
                    Text { text: "Kvot"; color: "#E6ECF5"; font.family: "IBM Plex Sans"; font.pixelSize: G.Type.body }
                    Text {
                        text: strip.quotaService ? strip.quotaService.name + " · " + strip.quotaService.windows[0].label
                                                    + (strip.quotaService.stale ? " · från " + win.resetText(strip.quotaService.stale) : "") : ""
                        color: "#8B98AD"
                        font.family: "IBM Plex Sans"
                        font.pixelSize: G.Type.meta
                    }
                }
            }
            // GOBLINUP: the add-ons' updates (WowUp) – press = GoblinUp in the middle
            Item {
                visible: !!win.wowup.installed
                width: upRow.implicitWidth
                height: upRow.implicitHeight
                Row {
                    id: upRow
                    spacing: 12
                    Ring {
                        value: strip.upTotal ? (win.wowup.updates || 0) / strip.upTotal : 0
                        text: String(win.wowup.updates || 0)
                    }
                    Column {
                        anchors.verticalCenter: parent.verticalCenter
                        Text { text: "GoblinUp"; color: "#E6ECF5"; font.family: "IBM Plex Sans"; font.pixelSize: G.Type.body }
                        Text {
                            text: (win.wowup.updates || 0) === 1 ? "uppdatering av " + strip.upTotal : "uppdateringar av " + strip.upTotal
                            color: "#8B98AD"
                            font.family: "IBM Plex Sans"
                            font.pixelSize: G.Type.meta
                        }
                    }
                }
                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: win.go("goblinup")
                }
            }
            // SPELAS NU: the cover, the song and ⏮ ⏯ ⏭ (MPRIS) – the cover or the song = the page Spelas nu
            Row {
                visible: !!win.player.title
                spacing: 12
                Rectangle {
                    width: 56
                    height: 56
                    color: "#0E1420"
                    Image { anchors.fill: parent; source: win.player.art || ""; fillMode: Image.PreserveAspectCrop; visible: !!win.player.art }
                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: win.go("spelas") }
                }
                Column {
                    anchors.verticalCenter: parent.verticalCenter
                    width: 200
                    Text { text: "Spelas nu"; color: "#8B98AD"; font.family: "IBM Plex Sans"; font.pixelSize: G.Type.meta }
                    Text {
                        width: parent.width
                        elide: Text.ElideRight
                        text: win.player.title || ""
                        color: "#E6ECF5"
                        font.family: "IBM Plex Sans"
                        font.pixelSize: G.Type.body
                    }
                    Text {
                        width: parent.width
                        elide: Text.ElideRight
                        text: win.player.artist || ""
                        color: "#8B98AD"
                        font.family: "IBM Plex Sans"
                        font.pixelSize: G.Type.meta
                    }
                }
                Repeater {
                    model: [{ "t": "⏮", "what": "Previous" }, { "t": win.player.status === "Playing" ? "⏸" : "▶", "what": "PlayPause" },
                            { "t": "⏭", "what": "Next" }]
                    Rectangle {
                        required property var modelData
                        anchors.verticalCenter: parent.verticalCenter
                        width: 36
                        height: 36
                        color: mediaArea.containsMouse ? "#12203A" : "transparent"
                        Text { anchors.centerIn: parent; text: modelData.t; color: "#E6ECF5"; font.pixelSize: 16 }
                        MouseArea {
                            id: mediaArea
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: backend.media(modelData.what)
                        }
                    }
                }
            }
        }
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
        // ÖVERSIKT: SNABBREGLAGE in the full width, the AI map under it to the bottom – the system without an AI
        Item {
            anchors.fill: parent
            visible: win.page === "oversikt"
            G.Rise { order: 2; trigger: win.opened + win.pageTurns }
            QuickControls {
                id: quickBox
                win: dash
                width: parent.width
                height: implicitHeight
                color: win.glassOn ? win.softColor : "#0B1018"
                border.width: 0   // no frame, also in Platt (the user 12 Dec – recipe rule 1)
            }
            ClaudeView {
                visible: win.hasAi
                win: dash
                always: true
                detail: true     // the session chips: folder · start · Claude Code's own title (the user: hard to tell apart)
                maxWidth: 1320   // the map nearer the middle, the rows beside it narrower (the user 5 Dec)
                anchors { top: quickBox.bottom; topMargin: 20; left: parent.left; right: parent.right; bottom: parent.bottom }
            }
            SystemView {
                visible: !win.hasAi
                win: dash
                always: true
                anchors { top: quickBox.bottom; topMargin: 20; left: parent.left; right: parent.right; bottom: parent.bottom }
            }
        }
        // MUSIK (the page "spelas"): the song, the list and the bars (parts/MusicView.qml – the user 5 Dec)
        MusicView {
            visible: win.page === "spelas" && win.visible
            win: dash
            width: Math.min(parent.width, 1180)
            height: parent.height
            G.Rise { order: 2; trigger: win.opened + win.pageTurns }
        }
        // WOW: the characters with logs (parts/WowView.qml) – the first page under WoW
        WowView {
            visible: win.page === "wow"
            win: dash
            anchors.fill: parent
            G.Rise { order: 2; trigger: win.opened + win.pageTurns }
        }
        GameGuide {
            visible: win.page.indexOf("guide:") === 0
            win: dash
            game: win.page.slice(6)
            anchors.fill: parent
            G.Rise { order: 2; trigger: win.opened + win.pageTurns }
        }
        Item {
            anchors.fill: parent
            visible: !win.localPage
            G.Rise { order: 2; trigger: win.opened + win.pageTurns }
            AppsView { id: appsView; win: dash; anchors.fill: parent }
            SystemView { win: dash; anchors { fill: parent; rightMargin: win.page === "system" ? 356 : 0 } }
            // GOBLINRECORDER beside the system (parts/RecorderFrame.qml, as Klassisk's right column)
            RecorderFrame {
                visible: win.page === "system"
                win: dash
                anchors.right: parent.right
                width: 336
            }
            ProjectView { win: dash; openLeft: true; anchors.fill: parent }
            RaidView { win: dash; anchors.fill: parent }
            CharView { win: dash; perSpec: true; anchors.fill: parent }
            MplusView { win: dash; anchors.fill: parent }
            Cs2View { win: dash; foldOut: true; anchors.fill: parent }
            BuildsView { win: dash; anchors.fill: parent }
            ReportsView { win: dash; askField: true; anchors.fill: parent }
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
        compact: true
        line: false   // no line above, also in Platt (the user 12 Dec)
        color: win.softColor
        x: win.sideW
        width: parent.width - win.sideW
        anchors.bottom: parent.bottom
        onAllPressed: { search.text = ""; win.group = ""; win.showApps(); }
    }

    // The box behind the build button: the latest builds of your repos on GitHub – press = BYGGEN in the middle
    MouseArea {
        visible: win.buildsOpen
        anchors.fill: parent
        z: 9
        onClicked: win.buildsOpen = false
    }
    Frame {
        visible: win.buildsOpen
        z: 10
        x: topBar.x + buildButton.x + buildButton.width - width
        y: topBar.height - 4
        width: 460
        height: buildsCol.implicitHeight + 32
        border.color: accent.color
        MouseArea { anchors.fill: parent }
        Column {
            id: buildsCol
            x: 16
            y: 16
            width: parent.width - 32
            spacing: 4
            Row {
                spacing: 10
                bottomPadding: 6
                Heading { text: "BYGGEN" }
                Text { text: "dina repon på GitHub"; color: "#5C6880"; font.family: "IBM Plex Sans"; font.pixelSize: G.Type.meta }
            }
            Repeater {
                model: (win.builds.rows || []).slice(0, 6)
                Rectangle {
                    required property var modelData
                    width: buildsCol.width
                    height: 46
                    color: rowArea.containsMouse ? "#12203A" : "transparent"
                    StepMark { dash: win; x: 6; anchors.verticalCenter: parent.verticalCenter; kind: modelData.kind }
                    Column {
                        x: 34
                        width: parent.width - 40
                        anchors.verticalCenter: parent.verticalCenter
                        Text {
                            width: parent.width
                            elide: Text.ElideRight
                            text: modelData.title || modelData.hash || ""
                            color: "#E6ECF5"
                            font.family: "IBM Plex Sans"
                            font.pixelSize: G.Type.small
                        }
                        Text {
                            text: [modelData.state, modelData.when, modelData.length].filter(x => !!x).join(" · ")
                            color: "#8B98AD"
                            font.family: "IBM Plex Sans"
                            font.pixelSize: G.Type.meta
                        }
                    }
                    MouseArea {
                        id: rowArea
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: win.go("builds")
                    }
                }
            }
        }
    }

    // The small boxes (as Klassisk): the system tray's under its icons, KVOT's under its ring; a press beside closes
    MouseArea {
        anchors.fill: parent
        z: 4
        enabled: backend.tray !== "" || win.box !== ""
        visible: enabled
        onClicked: { backend.closeTray(); win.box = ""; }
    }
    TrayPanel { id: trayPanel; win: dash; x: 12; y: 50; z: 5 }
    QuotaPanel {
        win: dash
        z: 5
        x: Math.min(strip.x + strip.width / 2 - width / 2, parent.width - width - 16)
        y: strip.y + strip.height - 6
    }
    // The menu behind a right-click on an open program: Växla till, Stäng
    MouseArea {
        anchors.fill: parent
        z: 4
        enabled: !!win.winMenu
        visible: enabled
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        onClicked: win.winMenu = null
    }
    WinMenu { win: dash }
}
