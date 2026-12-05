// GOBLINCAKES Dashboard – what both windows share (Dashboard v2 step 1, 5 Dec): the data from goblin-dashboard
// (backend.get(key) = JSON, followed live), the helpers the views use (parse colours, times, GoblinUp's
// actions) and the timers. Main.qml (Klassisk) and MainV2.qml (v2) are built on it; the views in this folder
// get it as `win`.
import QtQuick
import QtQuick.Window

Window {
    id: win
    readonly property var dash: win   // for `win: dash` on a view (win: win would point at itself)
    // Stil: Levande – the icons glow under the mouse instead of the hover square (14 Nov: the square looked like a frame round the glow)
    readonly property bool living: typeof look !== "undefined" && !!look && look.living === true
    flags: Qt.Window | Qt.FramelessWindowHint
    width: 1920
    height: 1080

    // ── What is shown (read from the backend as JSON) ─────────
    property var apps: []
    property var bottom: []
    property var own: []         // GOBLINCAKES' own programs, small above the bottom row (dash.own_apps)
    property var windows: []
    property var system: ({})
    property var top: []
    property var player: ({})
    property var quota: ({})
    property var projects: []
    property var project: ({})
    property var trayBox: ({})
    property var recorder: ({})        // GoblinRecorder's checks – OBS, WoW, log, recording (dash.recorder, 11 Nov)
    property var notices: ({})         // {unread, running} – the number on NOTISER (goblincakes-notifications, 11 Nov)
    property var tools: ({})
    property var wow: ({})
    property var blizzard: ({})        // Blizzard's API (18 Nov): {configured, chars {player: …}, world} – blizzard.py
    // GoblinUp (18 Nov): WowUp's add-ons (goblincakes-wowup status), what a button is doing (the search went 2 Dec)
    property var wowup: ({})
    property var wowupAct: ({})
    property string upClient: ""       // the chosen game version (retail | forever …) – "" = the first
    property int upSel: 0              // the marked row
    readonly property var upClients: wowup.clients || []
    readonly property var upCurrent: upClients.find(c => c.id === upClient) || upClients[0] || ({ "rows": [], "outside": [], "updates": 0 })
    readonly property var upRow: (upCurrent.rows || [])[upSel] || null
    readonly property bool upBusy: !!wowupAct.busy
    function upDo(what, a, b, c) { backend.wowup(what, a || "", b || "", c || ""); }
    function upTime(stamp) {
        if (!stamp)
            return "";
        const d = new Date(stamp * 1000);
        const today = d.toDateString() === new Date().toDateString();
        return (today ? "" : d.getDate() + "/" + (d.getMonth() + 1) + " ") + Qt.formatTime(d, "HH:mm");
    }
    // The system tray's icons and their pictures, the small box open (kvot), the right-click menu on an open program
    readonly property var trayIcons: JSON.parse(backend.trayIcons)
    readonly property var trayPaths: ({
        "nätverk": "M3 14h18v7H3zM7 14V9h10v5M12 9V3",
        "ljud": "M4 9h4l5-4v14l-5-4H4zM16 9c1.5 1.5 1.5 4.5 0 6M19 6c3 3 3 9 0 12",
        "bluetooth": "M7 7l10 10-5 5V2l5 5L7 17",
        "notiser": "M6 16V10a6 6 0 0 1 12 0v6l2 2H4zM10 21h4",
        "urklipp": "M8 3h8v4H8zM8 5H4v16h16V5h-4M8 12h8M8 16h5",
        "enheter": "M10 2h4v6h-4zM7 8h10v6l-3 4v4h-4v-4l-3-4z"
    })
    property var winMenu: null         // right-click on an open program: {id, name, x, y} (Växla till / Stäng)
    property string box: ""            // the small box under the icons that is not the tray's: kvot (11 Nov)
    property var cs2: ({})
    // v2 (step 2, 5 Dec): SNABBREGLAGE {gaming, bluetooth|null, dnd, volume, mic}, the computer's user for the profile
    // {user, picture, system, built, uptime, apps, character}, what is installed {wow, cs2, ai} – read only in v2
    property var quick: ({})
    property var profile: ({})
    property var queue: ({})           // MUSIK (v2): what comes next – Spotify's queue or GoblinAmp's list (dash.music_queue)
    property var installed: ({})
    property var builds: ({})
    readonly property int buildRepoW: (builds.repos || 1) > 1 ? 160 : 0   // the REPO column with more than one repo
    property var buildSteps: ({})      // the open build in BYGGEN: {id, done, jobs [{name, kind, length, steps}]}
    property var reports: ({})
    // CLAUDE CODE (13 Nov): what Claude Code does – claudefeed.py, read every ½ s only while the frame or the middle shows
    readonly property string ai: backend.aiName || "Goblin AI"   // the AI's name (Goblin AI → Inställningar → Namn)
    readonly property var claude: {
        try {
            return JSON.parse(claudeFeed.state);
        } catch (e) {
            return ({});
        }
    }
    property bool claudeWanted: visible && mid === "claude"   // Main.qml: also when a frame shows it
    onClaudeWantedChanged: claudeFeed.active = claudeWanted
    property int boss: -1              // the chosen boss in SENASTE RAIDEN (-1 = the last one pulled)
    property string csMap: ""          // the chosen map in CS2 ("" = the most played)
    // A sideways swipe (touchpad) changes the view – once per swipe
    property real swipe: 0
    function nudgeView(dx) {
        if (swipeLock.running) {
            swipeLock.restart();
            return;
        }
        swipe += dx;
        if (Math.abs(swipe) >= 160) {
            backend.stepView(swipe < 0 ? 1 : -1);
            swipe = 0;
            swipeLock.restart();
        }
    }
    Timer { id: swipeLock; interval: 450; onTriggered: win.swipe = 0 }

    property string query: ""         // what is typed in the search line (the window binds it)
    property string group: ""          // the chosen kind of program ("" = all)
    property int sel: 0                // the marked program in the grid
    property string note: ""
    property bool dialogOpen: false
    property int opened: 0             // + 1 each time the dashboard is shown: the frames glide up (G.Rise, Stil: Levande)
    property var browse: ({})
    property var batteries: []        // the wireless mouse's (keyboard's, controller's, headset's) battery – next to the clock
    property date now: new Date()
    readonly property string mid: backend.mid
    readonly property string midProject: mid.indexOf("project:") === 0 ? mid.slice(8) : ""
    readonly property string midChar: mid.indexOf("char:") === 0 ? mid.slice(5) : ""
    // v2's pages per character (5 Dec): "mplus:<player>" and "raid:<player>"
    readonly property string midMplus: mid.indexOf("mplus:") === 0 ? mid.slice(6) : ""
    readonly property string midRaid: mid.indexOf("raid:") === 0 ? mid.slice(5) : ""
    // The spec chosen for a character (v2's profile data; "" = every spec – always "" in Klassisk)
    function specOf(player) { return (profile && profile.specs && profile.specs[player]) || ""; }
    function wowPlayer(player) { return (wow.players || []).find(p => p.player === player) || null; }
    readonly property var classColors: ({
        DeathKnight: "#C41E3A", DemonHunter: "#A330C9", Druid: "#FF7C0A", Evoker: "#33937F",
        Hunter: "#AAD372", Mage: "#3FC7EB", Monk: "#00FF98", Paladin: "#F48CBA", Priest: "#FFFFFF",
        Rogue: "#FFF468", Shaman: "#0070DD", Warlock: "#8788EE", Warrior: "#C69B6D" })
    // Warcraft Logs' parse colours
    function parseColor(p) {
        return p === null || p === undefined ? "#8B98AD" : p >= 100 ? "#E5CC80" : p >= 99 ? "#E268A8" : p >= 95 ? "#FF8000"
             : p >= 75 ? "#A335EE" : p >= 50 ? "#0070FF" : p >= 25 ? "#1EFF00" : "#8B98AD";
    }
    function jobText(job) {   // BYGGEN: a part's time, or why there is none
        return ({"run": "pågår " + job.length, "wait": "väntar", "fail": "fel · " + job.length, "off": "hoppades över"})[job.kind]
               || job.length;
    }
    function resultColor(kind) {
        return ({"ok": "#3BD16F", "win": "#3BD16F", "fail": "#F06B6B", "loss": "#F06B6B", "run": "#F0B232"})[kind] || "#8B98AD";
    }

    readonly property var groups: {
        const seen = [];
        for (const a of apps)
            if (seen.indexOf(a.group) < 0)
                seen.push(a.group);
        const order = ["Spel", "Internet", "Ljud och video", "Bild", "Kontor", "Utveckling", "Verktyg", "System",
                       "Inställningar", "Övrigt"];
        return order.filter(g => seen.indexOf(g) >= 0);
    }
    readonly property var shown: {
        const words = query.toLowerCase().split(/\s+/).filter(w => w);
        return apps.filter(a => {
            if (words.length === 0)
                return group === "" || a.group === group;
            const hay = a.name.toLowerCase() + " " + a.words;
            return words.every(w => hay.indexOf(w) >= 0);
        }).sort((a, b) => words.length === 0 ? 0 : rank(a, words[0]) - rank(b, words[0]));
    }
    // What was typed at the start of the name first, then at the start of a word in it, then anywhere in it
    function rank(app, word) {
        const name = app.name.toLowerCase();
        const at = name.indexOf(word);
        return at === 0 ? 0 : at > 0 && " -(".indexOf(name.charAt(at - 1)) >= 0 ? 1 : at > 0 ? 2 : 3;
    }
    onShownChanged: sel = 0

    function load(key) {
        try {
            win[key] = JSON.parse(backend.get(key));
        } catch (e) {
        }
    }
    // Esc (and the views' own Esc): one step back – each window decides what that is (onBackWanted)
    signal backWanted()
    function back() { backWanted(); }
    function say(text) { note = text; noteTimer.restart(); }
    function clock(seconds) {
        const s = Math.max(0, Math.floor(seconds));
        return Math.floor(s / 60) + ":" + String(s % 60).padStart(2, "0");
    }
    function resetText(epoch) {
        if (!epoch)
            return "";
        const d = new Date(epoch * 1000);
        const same = d.toDateString() === now.toDateString();
        return d.toLocaleString(Qt.locale("sv_SE"), same ? "HH:mm" : "ddd HH:mm");
    }

    Component.onCompleted: {
        for (const k of ["apps", "bottom", "windows", "system", "top", "player", "quota", "projects", "project",
                         "trayBox", "tools", "wow", "blizzard", "cs2", "builds", "reports", "own", "browse",
                         "batteries", "notices", "recorder", "quick", "profile", "installed", "queue"])
            load(k);
    }
    onVisibleChanged: {
        if (visible) {
            opened++;
            group = "";
        }
        backend.setVisible(visible);
    }
    // Like Plasma's "Instrumentpanel för program": another window in front = the dashboard steps aside
    onActiveChanged: if (!active && visible && !backend.stays && !dialogOpen) hideTimer.restart()
    Timer { id: hideTimer; interval: 250; onTriggered: if (!win.active && !win.dialogOpen) win.hide() }
    Timer { id: noteTimer; interval: 5000; onTriggered: win.note = "" }
    Timer { interval: 1000; running: win.visible; repeat: true; onTriggered: win.now = new Date() }

    Connections {
        target: backend
        function onChanged(key) { win.load(key); }
        function onSaid(text) { win.say(text); }
    }
}
