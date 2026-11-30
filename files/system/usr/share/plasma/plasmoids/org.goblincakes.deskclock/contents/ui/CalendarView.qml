/*
    The calendar behind the clock box (a click on the clock): Plasma's own month view with week numbers and
    Swedish public holidays, as the top bar's clock. In its own file, loaded by a Loader: should Plasma's
    calendar module ever change name, only the popup is empty – the clock box itself still loads.

    Own events (30 Nov, the user: Kakan's "Julbord i Väderstad" was in the calendar but not here): "pimevents"
    = Akonadi's calendars (Merkuro's, Google too). The plugin only exists when the calendar is on in Config
    (kdepim-addons) – without it the name is skipped and only the holidays show. Which Akonadi calendars it shows
    is its own list – plasmashellrc [PIMEventsPlugin] calendars, set by goblincakes-tweak (empty = nothing).

    Under the month, one of two:
    - KOMMANDE: the coming events from today – the month shown plus next month (a hidden Calendar with its own
      plugins; the month view only loads the weeks it shows – an open day's month instead while a day is open), holidays left out (no colour; calendar events have
      their calendar's colour).
    - A day (a click on any day but today; Idag or "+ Lägg in idag" for today): everything that day, holidays
      alike (the user: "som det andra"), and with the calendar on a form – Vad, Tid (empty = all day), Påminn mig
      15 min / 1 h / 1 dag (1 h chosen) – that runs desktop.py --clock-add: the event like Kakan's, Kakan
      reminds, the calendar's own reminder only as the backup (desktop.clock_add).
    - Ändra (same evening, the user's wish): a click on one of the day's own events (not holidays – no colour)
      fills the form (--clock-info: found in Personlig kalender? Kakan's reminder?) with Dag added; Spara /
      Ta bort (a second click, "Säkert?") / Avbryt run --clock-edit (desktop.clock_edit: Kakan's reminder moves
      with it or goes; Ångra in Goblin AI's log). Not in the file (Google, Outlook) = "ändra den i Merkuro".
*/
import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.plasma.plasma5support as P5Support
import org.kde.plasma.workspace.calendar as PlasmaCalendar

Item {
    id: view
    readonly property int maxRows: 5
    readonly property string helper: "/usr/share/goblincakes/ai/desktop.py"
    readonly property string readyCommand: "test -e \"${XDG_STATE_HOME:-$HOME/.local/state}/goblincakes/calendar-ready\" && echo on"
    property var upcoming: []
    property var dayEvents: []
    property var day: null          // the day shown under the month – null = KOMMANDE
    property bool calendarOn: false // the calendar switched on in Config: the form and "+ Lägg in idag"
    property int before: 60         // Påminn mig: minutes before
    property bool remind: true
    property bool busy: false
    property string said: ""
    property bool saidOk: true
    property var editing: null      // the event being changed: {title, start, allDay} – null = Lägg in
    property bool sure: false       // Ta bort clicked once
    readonly property var weekdays: ["sön", "mån", "tis", "ons", "tor", "fre", "lör"]
    readonly property var months: ["jan", "feb", "mar", "apr", "maj", "jun", "jul", "aug", "sep", "okt", "nov", "dec"]
    readonly property color frame: Qt.rgba(Kirigami.Theme.textColor.r, Kirigami.Theme.textColor.g, Kirigami.Theme.textColor.b, 0.22)

    PlasmaCalendar.EventPluginsManager {
        id: plugins
        enabledPlugins: ["holidaysevents", "pimevents"]
    }
    PlasmaCalendar.EventPluginsManager {
        id: aheadPlugins
        enabledPlugins: ["pimevents"]
    }
    PlasmaCalendar.Calendar {
        id: ahead
        days: 7
        weeks: 6
        today: new Date()
        displayedDate: view.nextMonth()
        Component.onCompleted: daysModel.setPluginsManager(aheadPlugins)
    }

    P5Support.DataSource {
        id: exec
        engine: "executable"
        connectedSources: []
        onNewData: (source, data) => {
            const out = (data["stdout"] || "").trim();
            if (source === view.readyCommand) {
                view.calendarOn = out === "on";
            } else if (source.indexOf("--clock-info") >= 0) {
                view.busy = false;
                try {
                    const r = JSON.parse(out);
                    if (!r.found) {
                        view.editing = null;
                        view.said = "Den ligger inte i din egen kalender – ändra den i Merkuro.";
                        view.saidOk = false;
                    } else {
                        view.remind = r.before > 0;
                        if (r.before > 0)
                            view.before = r.before;
                        view.said = "";
                    }
                } catch (e) {
                    view.editing = null;
                }
            } else {
                view.busy = false;
                try {
                    const r = JSON.parse(out);
                    view.said = r.text;
                    view.saidOk = r.ok;
                    if (r.ok) {
                        what.text = "";
                        when.text = "";
                        dayField.text = "";
                        view.editing = null;
                        view.sure = false;
                    }
                } catch (e) {
                    view.said = "Det gick inte: " + ((data["stderr"] || "").trim().split("\n").pop() || "inget svar");
                    view.saidOk = false;
                }
            }
            exec.disconnectSource(source);
        }
    }

    function pad(n) { return n < 10 ? "0" + n : "" + n; }
    function sameDay(a, b) { return a.getFullYear() === b.getFullYear() && a.getMonth() === b.getMonth() && a.getDate() === b.getDate(); }
    function dayName(d) { return weekdays[d.getDay()] + " " + d.getDate() + " " + months[d.getMonth()]; }
    function iso(d) { return d.getFullYear() + "-" + pad(d.getMonth() + 1) + "-" + pad(d.getDate()); }

    function eventsOn(d) {
        return (month.daysModel.eventsForDate(d) || []).concat(ahead.daysModel.eventsForDate(d) || []);
    }

    function readUpcoming() {
        const found = [];
        const start = new Date();
        start.setHours(0, 0, 0, 0);
        const now = new Date();
        const seen = {};
        // 62 days: the shown grid (six weeks at most) + next month covers it
        for (let i = 0; i < 62 && found.length < 40; i++) {
            const d = new Date(start.getFullYear(), start.getMonth(), start.getDate() + i);
            for (const e of eventsOn(d)) {
                if (!e.title || !("" + e.eventColor))  // a holiday (no colour) – the month view marks those already
                    continue;
                const from = new Date(e.startDateTime);
                if (!e.isAllDay && new Date(e.endDateTime) < now)
                    continue;  // over today
                const key = e.title + "|" + from.getTime();
                if (seen[key])
                    continue;  // a several-day event comes on each of its days
                seen[key] = true;
                const shown = from < d ? d : from;
                found.push({
                    sort: e.isAllDay ? new Date(shown.getFullYear(), shown.getMonth(), shown.getDate()).getTime() : shown.getTime(),
                    when: (i === 0 ? "idag" : i === 1 ? "imorgon" : dayName(shown))
                          + (e.isAllDay ? "" : " " + pad(from.getHours()) + ":" + pad(from.getMinutes())),
                    title: e.title,
                    color: "" + e.eventColor
                });
            }
        }
        found.sort((a, b) => a.sort - b.sort);
        upcoming = found.slice(0, maxRows);
        readDay();
    }

    function readDay() {
        if (!day) {
            dayEvents = [];
            return;
        }
        const seen = {};
        const found = [];
        for (const e of eventsOn(day)) {
            const from = new Date(e.startDateTime);
            const key = e.title + "|" + from.getTime();
            if (!e.title || seen[key])
                continue;
            seen[key] = true;
            found.push({
                start: e.isAllDay ? iso(from) : iso(from) + " " + pad(from.getHours()) + ":" + pad(from.getMinutes()),
                allDay: e.isAllDay,
                own: !!("" + e.eventColor),
                sort: e.isAllDay ? 0 : from.getTime(),
                when: e.isAllDay || !sameDay(from, day) ? "hela dagen" : pad(from.getHours()) + ":" + pad(from.getMinutes()),
                title: e.title,
                color: ("" + e.eventColor) || ("" + Kirigami.Theme.highlightColor)
            });
        }
        found.sort((a, b) => a.sort - b.sort);
        dayEvents = found;
    }

    function nextMonth() {
        const d = new Date();
        return new Date(d.getFullYear(), d.getMonth() + 1, 1);
    }

    function shell(command, args) {
        return "python3 " + helper + " " + command + " '" + JSON.stringify(args).replace(/'/g, "'\\''") + "'";
    }

    function editEvent(ev) {
        if (!calendarOn || busy)
            return;
        if (!ev.own) {
            said = "En helgdag – den går inte att ändra.";
            saidOk = true;
            return;
        }
        editing = { title: ev.title, start: ev.start, allDay: ev.allDay };
        sure = false;
        what.text = ev.title;
        dayField.text = iso(day);
        when.text = ev.allDay ? "" : ev.start.slice(11);
        busy = true;
        said = "";
        exec.connectSource(shell("--clock-info", { title: ev.title, start: ev.start }));
    }

    function cancelEdit() {
        editing = null;
        sure = false;
        what.text = "";
        when.text = "";
        dayField.text = "";
        said = "";
    }

    function save(remove) {
        if (busy || !editing)
            return;
        if (remove && !sure) {
            sure = true;
            return;
        }
        if (!remove && !what.text.trim()) {
            said = "Skriv vad det är.";
            saidOk = false;
            return;
        }
        busy = true;
        said = remove ? "Tar bort …" : "Sparar …";
        saidOk = true;
        exec.connectSource(shell("--clock-edit", { title: editing.title, start: editing.start, newTitle: what.text.trim(),
                                                   day: dayField.text.trim(), time: when.text.trim(),
                                                   before: remind ? before : 0, delete: !!remove }));
    }

    function openDay(d) {
        editing = null;
        sure = false;
        what.text = "";
        when.text = "";
        dayField.text = "";
        // the hidden calendar loads the open day's month (13 Jan from November's view showed "Inget inlagt"),
        // next month again for KOMMANDE
        ahead.displayedDate = d ? new Date(d.getFullYear(), d.getMonth(), 1) : nextMonth();
        day = d;
        said = "";
        readDay();
    }

    function add() {
        if (busy || !day)
            return;
        if (!what.text.trim()) {
            said = "Skriv vad det är.";
            saidOk = false;
            what.forceActiveFocus();
            return;
        }
        const args = JSON.stringify({ day: iso(day), time: when.text.trim(), title: what.text.trim(), before: remind ? before : 0 });
        busy = true;
        said = "Lägger in …";
        saidOk = true;
        exec.connectSource("python3 " + helper + " --clock-add '" + args.replace(/'/g, "'\\''") + "'");
    }

    Timer {  // agendaUpdated comes once per day with data – read once they've all come
        id: later
        interval: 150
        onTriggered: view.readUpcoming()
    }
    Connections {
        target: month.daysModel
        function onAgendaUpdated() { later.restart(); }
    }
    Connections {
        target: ahead.daysModel
        function onAgendaUpdated() { later.restart(); }
    }
    Component.onCompleted: {
        later.restart();
        exec.connectSource(readyCommand);
    }

    component Label: Text {
        color: Kirigami.Theme.textColor
        font.pixelSize: 12
        elide: Text.ElideRight
    }
    component Heading: Text {
        color: Kirigami.Theme.disabledTextColor
        font.pixelSize: 10
        font.letterSpacing: 1
        font.weight: Font.DemiBold
    }
    component Field: Rectangle {
        id: field
        property alias text: input.text
        property alias maximumLength: input.maximumLength
        property string hint: ""
        signal accepted
        implicitHeight: 24
        color: "transparent"
        border.width: 1
        border.color: input.activeFocus ? Kirigami.Theme.highlightColor : view.frame
        function forceActiveFocus() { input.forceActiveFocus(); }
        TextInput {
            id: input
            anchors.fill: parent
            anchors.leftMargin: 6
            anchors.rightMargin: 6
            verticalAlignment: TextInput.AlignVCenter
            color: Kirigami.Theme.textColor
            selectionColor: Kirigami.Theme.highlightColor
            selectedTextColor: Kirigami.Theme.highlightedTextColor
            font.pixelSize: 12
            clip: true
            onAccepted: field.accepted()
        }
        Text {
            anchors.fill: input
            verticalAlignment: Text.AlignVCenter
            visible: !input.text && !input.activeFocus
            text: field.hint
            color: Kirigami.Theme.disabledTextColor
            font.pixelSize: 12
        }
    }
    component Chip: Rectangle {
        id: chip
        property string label
        property bool on: false
        property bool dim: false
        signal clicked
        implicitWidth: chipText.implicitWidth + 14
        implicitHeight: 22
        color: on ? Kirigami.Theme.highlightColor : "transparent"
        border.width: 1
        border.color: on ? Kirigami.Theme.highlightColor : view.frame
        opacity: dim ? 0.45 : 1
        Text {
            id: chipText
            anchors.centerIn: parent
            text: chip.label
            color: chip.on ? Kirigami.Theme.highlightedTextColor : Kirigami.Theme.textColor
            font.pixelSize: 11
        }
        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: chip.clicked()
        }
    }
    component EventRow: Item {
        id: row
        property string when
        property string title
        property color mark
        property bool clickable: false
        signal clicked
        Layout.fillWidth: true
        implicitHeight: line.implicitHeight
        RowLayout {
            id: line
            anchors.fill: parent
            spacing: Kirigami.Units.smallSpacing
            Rectangle {
                Layout.preferredWidth: 3
                Layout.preferredHeight: 14
                color: row.mark
            }
            Label {
                text: row.when
                color: Kirigami.Theme.disabledTextColor
                Layout.preferredWidth: Kirigami.Units.gridUnit * 6
            }
            Label {
                text: row.title
                Layout.fillWidth: true
            }
        }
        MouseArea {
            anchors.fill: parent
            enabled: row.clickable
            hoverEnabled: true
            cursorShape: row.clickable ? Qt.PointingHandCursor : Qt.ArrowCursor
            onClicked: row.clicked()
        }
    }

    ColumnLayout {
        anchors.fill: parent
        spacing: Kirigami.Units.smallSpacing

        PlasmaCalendar.MonthView {
            id: month
            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.minimumHeight: Kirigami.Units.gridUnit * 11
            today: new Date()
            showWeekNumbers: true
            eventPluginsManager: plugins
            // Idag or a click on today = KOMMANDE again, any other day = that day
            onCurrentDateChanged: view.sameDay(currentDate, new Date()) ? view.openDay(null) : view.openDay(new Date(currentDate))
        }

        // KOMMANDE
        ColumnLayout {
            visible: !view.day && (view.upcoming.length > 0 || view.calendarOn)
            Layout.fillWidth: true
            Layout.leftMargin: Kirigami.Units.largeSpacing
            Layout.rightMargin: Kirigami.Units.largeSpacing
            Layout.bottomMargin: Kirigami.Units.smallSpacing
            spacing: 2

            RowLayout {
                Layout.fillWidth: true
                Heading { text: "KOMMANDE"; Layout.fillWidth: true }
                Chip {
                    visible: view.calendarOn
                    label: "+ Lägg in idag"
                    onClicked: view.openDay(new Date())
                }
            }
            Label {
                visible: view.upcoming.length === 0
                text: "Inget inlagt de närmaste veckorna."
                color: Kirigami.Theme.disabledTextColor
            }
            Repeater {
                model: view.upcoming
                delegate: EventRow {
                    required property var modelData
                    when: modelData.when
                    title: modelData.title
                    mark: modelData.color
                }
            }
        }

        // A day
        ColumnLayout {
            visible: !!view.day
            Layout.fillWidth: true
            Layout.leftMargin: Kirigami.Units.largeSpacing
            Layout.rightMargin: Kirigami.Units.largeSpacing
            Layout.bottomMargin: Kirigami.Units.smallSpacing
            spacing: 3

            RowLayout {
                Layout.fillWidth: true
                Heading {
                    text: view.day ? view.dayName(view.day).toUpperCase()
                                     + (view.day.getFullYear() !== new Date().getFullYear() ? " " + view.day.getFullYear() : "") : ""
                    Layout.fillWidth: true
                }
                Chip {
                    label: "Kommande"
                    onClicked: { month.resetToToday(); view.openDay(null); }
                }
            }
            Label {
                visible: view.dayEvents.length === 0
                text: "Inget inlagt."
                color: Kirigami.Theme.disabledTextColor
            }
            Repeater {
                model: view.dayEvents
                delegate: EventRow {
                    required property var modelData
                    when: modelData.when
                    title: modelData.title
                    mark: modelData.color
                    opacity: view.editing && view.editing.title === modelData.title && view.editing.start === modelData.start ? 1
                             : view.editing ? 0.5 : 1
                    clickable: view.calendarOn
                    onClicked: view.editEvent(modelData)
                }
            }

            // Lägg in (only with the calendar on – it needs Akonadi and Merkuro's file)
            RowLayout {
                visible: view.calendarOn
                Layout.fillWidth: true
                Layout.topMargin: 4
                spacing: Kirigami.Units.smallSpacing
                Field {
                    id: what
                    hint: "Vad"
                    Layout.fillWidth: true
                    onAccepted: view.editing ? view.save(false) : view.add()
                }
                Field {
                    id: dayField
                    visible: !!view.editing
                    hint: "Dag"
                    Layout.preferredWidth: 86
                    onAccepted: view.save(false)
                }
                Field {
                    id: when
                    hint: "Tid"
                    maximumLength: 5
                    Layout.preferredWidth: 56
                    onAccepted: view.editing ? view.save(false) : view.add()
                }
            }
            RowLayout {
                visible: view.calendarOn
                Layout.fillWidth: true
                spacing: 4
                Chip {
                    label: (view.remind ? "✓ " : "") + "Påminn mig"
                    on: view.remind
                    onClicked: view.remind = !view.remind
                }
                Repeater {
                    model: [[15, "15 min"], [60, "1 h"], [1440, "1 dag"]]
                    delegate: Chip {
                        required property var modelData
                        label: modelData[1]
                        on: view.remind && view.before === modelData[0]
                        dim: !view.remind
                        onClicked: { view.remind = true; view.before = modelData[0]; }
                    }
                }
                Item { Layout.fillWidth: true }
                Chip {
                    visible: !view.editing
                    label: view.busy ? "…" : "Lägg in"
                    on: true
                    onClicked: view.add()
                }
            }
            RowLayout {
                visible: view.calendarOn && !!view.editing
                Layout.fillWidth: true
                spacing: 4
                Item { Layout.fillWidth: true }
                Chip {
                    label: "Avbryt"
                    onClicked: view.cancelEdit()
                }
                Chip {
                    label: view.sure ? "Säkert? Ta bort" : "Ta bort"
                    border.color: Kirigami.Theme.negativeTextColor
                    on: false
                    onClicked: view.save(true)
                }
                Chip {
                    label: view.busy ? "…" : "Spara"
                    on: true
                    onClicked: view.save(false)
                }
            }
            Label {
                visible: view.said !== ""
                text: view.said
                color: view.saidOk ? Kirigami.Theme.disabledTextColor : Kirigami.Theme.negativeTextColor
                wrapMode: Text.WordWrap
                elide: Text.ElideNone
                Layout.fillWidth: true
            }
        }
    }
}
