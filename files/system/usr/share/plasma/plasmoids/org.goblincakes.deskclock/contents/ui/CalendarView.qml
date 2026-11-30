/*
    The calendar behind the clock box (a click on the clock): Plasma's own month view with week numbers and
    Swedish public holidays, as the top bar's clock. In its own file, loaded by a Loader: should Plasma's
    calendar module ever change name, only the popup is empty – the clock box itself still loads.

    Own events (30 Nov, the user: Kakan's "Julbord i Väderstad" was in the calendar but not here): "pimevents"
    = Akonadi's calendars (Merkuro's, Google too). The plugin only exists when the calendar is on in Config
    (kdepim-addons) – without it the name is skipped and only the holidays show. Under the month: KOMMANDE, the
    coming events from today: the month shown plus next month (a hidden Calendar with its own plugins – the month
    view only loads the weeks it shows), holidays left out (they have no colour; calendar events have their
    calendar's). Which Akonadi calendars the plugin shows is its own list – plasmashellrc [PIMEventsPlugin]
    calendars, set by goblincakes-tweak (empty = nothing, like Merkuro's).
*/
import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.plasma.workspace.calendar as PlasmaCalendar

Item {
    id: view
    readonly property int maxRows: 5
    property var upcoming: []
    readonly property var weekdays: ["sön", "mån", "tis", "ons", "tor", "fre", "lör"]
    readonly property var months: ["jan", "feb", "mar", "apr", "maj", "jun", "jul", "aug", "sep", "okt", "nov", "dec"]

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
        displayedDate: { const d = new Date(); return new Date(d.getFullYear(), d.getMonth() + 1, 1); }
        Component.onCompleted: daysModel.setPluginsManager(aheadPlugins)
    }

    function pad(n) { return n < 10 ? "0" + n : "" + n; }

    function readUpcoming() {
        const found = [];
        const start = new Date();
        start.setHours(0, 0, 0, 0);
        const now = new Date();
        const seen = {};
        // 62 days: the loaded grid is at most six weeks, so this covers it whichever month is shown
        for (let i = 0; i < 62 && found.length < 40; i++) {
            const day = new Date(start.getFullYear(), start.getMonth(), start.getDate() + i);
            const events = (month.daysModel.eventsForDate(day) || []).concat(ahead.daysModel.eventsForDate(day) || []);
            for (const e of events) {
                if (!e.title || !("" + e.eventColor))  // a holiday (no colour) – the month view marks those already
                    continue;
                const from = new Date(e.startDateTime);
                const to = new Date(e.endDateTime);
                if (!e.isAllDay && to < now)
                    continue;  // over today
                const key = e.title + "|" + from.getTime();
                if (seen[key])
                    continue;  // a several-day event comes on each of its days
                seen[key] = true;
                const shown = from < day ? day : from;
                found.push({
                    sort: e.isAllDay ? new Date(shown.getFullYear(), shown.getMonth(), shown.getDate()).getTime() : shown.getTime(),
                    when: (i === 0 ? "idag" : i === 1 ? "imorgon" : weekdays[shown.getDay()] + " " + shown.getDate() + " " + months[shown.getMonth()])
                          + (e.isAllDay ? "" : " " + pad(from.getHours()) + ":" + pad(from.getMinutes())),
                    title: e.title,
                    color: e.eventColor || Kirigami.Theme.highlightColor
                });
            }
        }
        found.sort((a, b) => a.sort - b.sort);
        upcoming = found.slice(0, maxRows);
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
    Component.onCompleted: later.restart()

    ColumnLayout {
        anchors.fill: parent
        spacing: Kirigami.Units.smallSpacing

        PlasmaCalendar.MonthView {
            id: month
            Layout.fillWidth: true
            Layout.fillHeight: true
            today: new Date()
            showWeekNumbers: true
            eventPluginsManager: plugins
        }

        ColumnLayout {
            visible: view.upcoming.length > 0
            Layout.fillWidth: true
            Layout.leftMargin: Kirigami.Units.largeSpacing
            Layout.rightMargin: Kirigami.Units.largeSpacing
            Layout.bottomMargin: Kirigami.Units.smallSpacing
            spacing: 2

            Text {
                text: "KOMMANDE"
                color: Kirigami.Theme.disabledTextColor
                font.pixelSize: 10
                font.letterSpacing: 1
                font.weight: Font.DemiBold
            }
            Repeater {
                model: view.upcoming
                delegate: RowLayout {
                    required property var modelData
                    Layout.fillWidth: true
                    spacing: Kirigami.Units.smallSpacing
                    Rectangle {
                        Layout.preferredWidth: 3
                        Layout.preferredHeight: 14
                        color: modelData.color
                    }
                    Text {
                        text: modelData.when
                        color: Kirigami.Theme.disabledTextColor
                        font.pixelSize: 12
                        Layout.preferredWidth: Kirigami.Units.gridUnit * 7
                        elide: Text.ElideRight
                    }
                    Text {
                        text: modelData.title
                        color: Kirigami.Theme.textColor
                        font.pixelSize: 12
                        Layout.fillWidth: true
                        elide: Text.ElideRight
                    }
                }
            }
        }
    }
}
