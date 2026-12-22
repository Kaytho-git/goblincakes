#!/usr/bin/env python3
"""Tidsprovet (22 dec 2026) – no model, nothing of the user's read or written: does ai/tider.py read Swedish times
right, does sortera.py sort and do the calendar and reminder questions right (on a calendar and a reminder file made
here), and are repeating events on their right days? Every line that says a time was once read wrong without a word
("kl halv 8" → 08:00). Runs in tools/check.py. A new sentence that went wrong = a new line here.

    python3 tools/tid-prov.py
"""
import datetime as dt
import os
import shutil
import sys
import tempfile
import time
from pathlib import Path

os.environ["TZ"] = "Europe/Stockholm"
time.tzset()
TMP = Path(tempfile.mkdtemp(prefix="tid-prov-"))
for var in ("XDG_DATA_HOME", "XDG_STATE_HOME", "XDG_CONFIG_HOME", "XDG_CACHE_HOME"):
    os.environ[var] = str(TMP / var.lower())
AI = Path(__file__).resolve().parents[1] / "files/system/usr/share/goblincakes/ai"
sys.path.insert(0, str(AI))

import tider  # noqa: E402

NOW = dt.datetime(2026, 12, 22, 22, 30)      # a Tuesday evening
wrong, total = [], 0


def check(what, got, want):
    global total
    total += 1
    if got != want:
        wrong.append(f"{what}: {got!r} (ska vara {want!r})")


def short(w):
    """What was read, as one line."""
    if w.question:
        return "? " + w.question
    if w.at:
        return f"{w.at:%m-%d %H:%M}"
    out = f"{w.day:%m-%d}" if w.day else ""
    out += f"..{w.end_day:%m-%d}" if w.end_day else ""
    out += f" {w.time:%H:%M}" if w.time else ""
    out += f"-{w.end_time:%H:%M}" if w.end_time else ""
    out += f" [{w.part}]" if w.part and not w.time else ""
    out += f" {tider.say_repeat(w.repeat)}" if w.repeat else ""
    out += f" -{w.before}" if w.before is not None else ""
    return out.strip()


READ = [
    # said at 22:30 on Tuesday 22 December 2026
    ("Påminn mig kl halv 8 om tvätten", "07:30"), ("påminn mig kvart i åtta", "07:45"), ("kl 20", "20:00"),
    ("Lägg in tandläkaren på fredag halv åtta", "? Menar du 07:30 eller 19:30?"),
    ("Lägg in frukost på fredag halv åtta", "12-25 07:30"), ("middag på fredag halv åtta", "12-25 19:30"),
    ("fredag halv åtta på kvällen", "12-25 19:30"), ("fredag halv nio", "12-25 08:30"),
    ("mötet kvart över tre imorgon", "12-23 15:15"), ("tio i tre imorgon", "12-23 14:50"),
    ("fem över halv tre på torsdag", "12-24 14:35"), ("imorgon klockan tre", "12-23 15:00"),
    ("imorgon kl 8", "12-23 08:00"), ("imorgon 8", "12-23 08:00"), ("fredag 19", "12-25 19:00"),
    ("på fredag 2 biljetter till bion", "12-25"), ("boka bord fredag 19 på krogen", "12-25 19:00"),
    ("imorgon bitti", "12-23 [morgon]"), ("ikväll", "12-22 [kväll]"), ("imorgon kväll kl 8", "12-23 20:00"),
    ("lördag om två veckor kl 17", "01-09 17:00"), ("om en vecka", "12-29"), ("om tre dagar kl 10", "12-25 10:00"),
    ("om 20 minuter", "12-22 22:50"), ("om en halvtimme", "12-22 23:00"), ("om en och en halv timme", "12-23 00:00"),
    ("om 1 h 30 min", "12-23 00:00"), ("om en timme", "12-22 23:30"),
    ("om 10 minuter och sen igen om en timme", "? Jag läser flera tider – skriv en påminnelse i taget."),
    ("24 december", "12-24"), ("den 24:e", "12-24"), ("den 24 december att ringa mormor", "12-24"), ("den 5:e", "01-05"),
    ("fredag den 25:e kl 15", "12-25 15:00"), ("fredag 25 december", "12-25"),
    ("fredag 26 december", "? 26 dec är en lördag, inte fredag – vilken dag menar du?"),
    ("28 december till 3 januari", "12-28..01-03"), ("28-30 december", "12-28..12-30"), ("28/12 - 3/1", "12-28..01-03"),
    ("fredag till söndag", "12-25..12-27"), ("den 28:e till den 3:e", "12-28..01-03"), ("måndag 8-10", "12-28 08:00-10:00"),
    ("imorgon kl 13-15", "12-23 13:00-15:00"), ("torsdag från 13:00 till 15:30", "12-24 13:00-15:30"),
    ("julafton kl 15", "12-24 15:00"), ("på nyårsafton", "12-31"), ("midsommarafton", "06-25"), ("påskafton", "03-27"),
    ("5 januari", "01-05"), ("4 nov 23:59", "11-04 23:59"), ("2026-12-28 23:59", "12-28 23:59"), ("29/12 kl 10", "12-29 10:00"),
    ("fjärde januari", "01-04"), ("17:de december klockan 18.30", "12-17 18:30"),
    ("nästa vecka tisdag", "12-29"), ("tisdag nästa vecka", "12-29"), ("nästa måndag", "12-28"),
    ("nästa fredag kl 14", "? Menar du fredag 25 dec eller fredag 1 jan?"),
    ("varje dag kl 8", "12-23 08:00 varje dag"), ("varje morgon", "12-23 [morgon] varje dag"),
    ("varje onsdag kl 18", "12-23 18:00 varje onsdag"), ("varannan vecka på fredag", "12-25 varannan vecka"),
    ("på vardagar kl 7", "12-23 07:00 varje vardag"), ("varje måndag och torsdag kl 17", "12-24 17:00 varje måndag och torsdag"),
    ("varje dag kl 8 till fredag", "12-23..12-25 08:00 varje dag"),
    ("var tredje dag kl 9", "12-23 09:00 var 3:e dag"),
    ("varje timme", "? Jag kan upprepa varje dag, vecka, månad eller år – inte flera gånger om dagen."),
    ("fredag kl 14, påminn mig en timme innan", "12-25 14:00 -60"), ("imorgon kl 10 och påminn mig dagen innan", "12-23 10:00 -1440"),
    ("raid +17 fredag kl 19", "12-25 19:00"), ("hur gick 13-11 matchen", ""), ("i tisdags", "12-15"), ("igår", "12-21"),
]

LOOSE = [("19:45", "19:45"), ("20 min", "12-22 22:50"), ("4 nov 9", "11-04 09:00"), ("idag kl 23.30", "12-22 23:30"), ("8", "08:00")]

ICS = """BEGIN:VCALENDAR
VERSION:2.0
{}END:VCALENDAR
"""


def event(uid, title, start, end, extra=""):
    return f"BEGIN:VEVENT\nUID:{uid}\nSUMMARY:{title}\nDTSTART{start}\nDTEND{end}\n{extra}END:VEVENT\n"


def reading():
    for text, want in READ:
        check(f"”{text}”", short(tider.read(text, NOW)), want)
    for text, want in LOOSE:
        check(f"bara tid ”{text}”", short(tider.read(text, NOW, loose=True)), want)
    morning = dt.datetime(2026, 12, 22, 10, 0)
    check("kl halv 8 sagt kl 10", short(tider.read("påminn mig kl halv 8", morning)), "19:30")
    check("idag kl 3 sagt kl 10", short(tider.read("idag kl 3", morning)), "12-22 15:00")
    for text, want in (("på fredag", True), ("om 10 min", True), ("kl 20 tack", True), ("hur blir vädret imorgon?", False),
                       ("strunta i det", False), ("hur blir vädret imorgon", False), ("vi ses på fredag på jobbet", False)):
        check(f"svar på när? ”{text}”", tider.is_reply(text), want)
    first = tider.read("tandläkaren på fredag halv åtta", NOW)
    for reply, want in (("på morgonen", "12-25 07:30"), ("19:30", "12-25 19:30"), ("kvällen", "12-25 19:30")):
        check(f"halv åtta → ”{reply}”", short(tider.merge(first, tider.read(reply, NOW, loose=True))), want)


def repeating():
    d = dt.date
    start = dt.datetime(2026, 12, 2, 18, 0)
    rules = [
        ("FREQ=WEEKLY", (), [d(2026, 12, 23), d(2026, 12, 30)]), ("FREQ=WEEKLY", (d(2026, 12, 23),), [d(2026, 12, 30)]),
        ("FREQ=WEEKLY;INTERVAL=2", (), [d(2026, 12, 30)]), ("FREQ=WEEKLY;UNTIL=20261210T000000Z", (), []),
        ("FREQ=WEEKLY;COUNT=4", (), [d(2026, 12, 23)]), ("FREQ=WEEKLY;BYDAY=MO,WE", (), [d(2026, 12, 23), d(2026, 12, 28), d(2026, 12, 30)]),
        ("FREQ=MONTHLY;BYDAY=-1WE", (), [d(2026, 12, 30)]), ("FREQ=MONTHLY;BYMONTHDAY=-1", (), [d(2026, 12, 31)]),
        ("FREQ=YEARLY", (), []), ("FREQ=MONTHLY;BYSETPOS=1;BYDAY=MO", (), None)]
    for rule, skip, want in rules:
        check(rule, tider.occurrences(rule, start, d(2026, 12, 22), d(2026, 12, 31), skip), want)
    try:
        from dateutil.rrule import rrulestr
    except ImportError:
        return
    for rule in ("FREQ=DAILY;INTERVAL=3", "FREQ=WEEKLY;INTERVAL=2;BYDAY=TU,SA", "FREQ=WEEKLY;INTERVAL=3;BYDAY=SU,MO;WKST=SU",
                 "FREQ=MONTHLY", "FREQ=MONTHLY;INTERVAL=2;BYDAY=2TU", "FREQ=MONTHLY;BYMONTHDAY=31", "FREQ=YEARLY;BYMONTH=3,9",
                 "FREQ=YEARLY;BYMONTH=6;BYDAY=-1FR", "FREQ=DAILY;COUNT=40", "FREQ=WEEKLY;BYDAY=MO,TU,WE,TH,FR;COUNT=77"):
        first, last = d(2026, 12, 1), d(2029, 1, 31)
        want = [x.date() for x in rrulestr(rule, dtstart=start).between(dt.datetime(2026, 12, 1), dt.datetime(2029, 1, 31, 23, 59), inc=True)]
        check(f"som dateutil: {rule}", tider.occurrences(rule, start, first, last), want)


# ── The calendar and the reminders: what is really done (a fake model, a clock that stands still) ───────────────

TITLES = {"tandläkar": "tandläkaren", "pizza": "pizzan", "tvätt": "tvätten", "träning": "träningen", "semester": "semester",
          "klipp": "att jag ska klippa mig", "medicin": "ta medicinen", "biljett": "biljetter", "middag": "middag",
          "mormor": "ring mormor", "frisör": "frisören", "möte": "mötet"}


def freeze(moment):
    """dt.datetime.now(), dt.date.today() and time.time() stand still in every module (time creeps, for the ids)."""
    real, base = dt.datetime, moment.timestamp()
    ticks = iter(range(1, 10 ** 9))

    class Now(real):
        @classmethod
        def now(cls, tz=None):
            return real.fromtimestamp(base, tz) if tz else moment

    class Today(dt.date):
        @classmethod
        def today(cls):
            return moment.date()
    dt.datetime, dt.date = Now, Today
    time.time = lambda: base + next(ticks) / 1000


class Chat:
    """A chat with sortera.handle on a calendar and a reminder file made here."""

    def __init__(self, *events):
        import cmdlevel
        import desktop
        import reminders
        import sortera
        self.cal = TMP / "std.ics"
        self.cal.write_text(ICS.format("".join(events)))
        desktop.cal_file = lambda: self.cal
        desktop._vakt_runs = lambda: True
        cmdlevel.STATE, cmdlevel.LOG_FILE = TMP, TMP / "log.jsonl"
        reminders.DATA, reminders.STORE = TMP, TMP / "vakt.json"
        reminders.STORE.write_text("[]")
        sortera.ask_json = self.model
        self.sortera, self.desktop, self.reminders, self.last, self.sort = sortera, desktop, reminders, "", "kalender_lagg"

    def model(self, system, user, schema, model=None):
        keys = list(schema["properties"])
        if keys == ["sort"]:
            return {"sort": self.sort}
        title = next((v for k, v in TITLES.items() if k in user.lower()), "")
        return {keys[0]: title}

    def say(self, text):
        got = self.sortera.handle(text, before=self.last)
        self.last = got["answer"] if got else ""
        return self.last

    def events(self):
        """"Tandläkaren 12-25 14:00-15:00" for each event, sorted."""
        out = []
        for e, flat in self.desktop._events(self.cal.read_text()):
            if e.all_day:
                when = f"{e.start:%m-%d}" + (f"..{e.end:%m-%d}" if e.end.date() != e.start.date() else "")
            else:
                when = f"{e.start:%m-%d %H:%M}-{e.end:%H:%M}"
            rule = next((ln[6:] for ln in flat.splitlines() if ln.startswith("RRULE:")), "")
            out.append(f"{e.title} {when}" + (f" {rule}" if rule else ""))
        return sorted(out)

    def waits(self):
        return sorted(f"{dt.datetime.fromtimestamp(i['at']):%m-%d %H:%M} {i['text']}" for i in self.reminders.load())

    def undo(self):
        """Ångra on the last answer's card."""
        import json
        return self.desktop.cal_undo(json.loads(self.last.split("```kalenderkort\n")[1].split("\n```")[0])["undo"])[0]


TEETH = event("t1", "Tandläkaren", ":20261225T130000Z", ":20261225T140000Z")
MEET = event("m1", "Möte med arkitekten", ":20261225T090000Z", ":20261225T100000Z")
MEET2 = event("m2", "Möte med banken", ":20261228T090000Z", ":20261228T100000Z")
PARTY = event("p1", "Julbord i Väderstad", ";VALUE=DATE:20261228", ";VALUE=DATE:20261229")
WEEKLY = event("w1", "Träning", ";TZID=Europe/Stockholm:20261202T180000", ";TZID=Europe/Stockholm:20261202T190000",
               "RRULE:FREQ=WEEKLY\nEXDATE;TZID=Europe/Stockholm:20261230T180000\n")
HOLIDAY = event("h1", "Semester", ";VALUE=DATE:20261221", ";VALUE=DATE:20270104")


def agenda():
    freeze(dt.datetime(2026, 12, 22, 10, 0))  # Tuesday morning

    def one(name, events, says, want_events=None, want_waits=None, answer=None):
        chat = Chat(*events)
        for text in says if isinstance(says, (list, tuple)) else [says]:
            chat.say(text)
        if want_events is not None:
            check(f"{name} – kalendern", chat.events(), want_events)
        if want_waits is not None:
            check(f"{name} – påminnelserna", chat.waits(), want_waits)
        if answer is not None:
            check(f"{name} – svaret har ”{answer}”", answer in chat.last or chat.last[:160], True)
        return chat

    t14, meet = "Tandläkaren 12-25 14:00-15:00", "Möte med arkitekten 12-25 10:00-11:00"
    # Put in – at once, read back, Ångra
    c = one("lägg in", [], "Lägg in tandläkaren på fredag kl 14, påminn mig en timme innan", [t14],
            ["12-25 13:00 Tandläkaren (fredag 25 dec 2026 kl 14:00)"], "Klart – **Tandläkaren**")
    check("lägg in – Ångra", (c.undo(), c.events(), c.waits()), (True, [], []))
    check("lägg in – Ångra två gånger", c.undo(), False)
    one("halv åtta frågar", [], "Lägg in tandläkaren på fredag halv åtta", [], answer="07:30 eller 19:30")
    one("halv åtta svarad", [], ["Lägg in tandläkaren på fredag halv åtta", "på morgonen"], ["Tandläkaren 12-25 07:30-08:30"])
    one("ingen dag", [], ["Lägg in tandläkaren i kalendern", "fredag kl 14"], [t14])
    one("ingen dag, sen strunta", [], ["Lägg in tandläkaren i kalendern", "strunta i det"], [], [], "Okej")
    one("ingen dag, sen annat", [], ["Påminn mig om pizzan", "hur blir vädret imorgon?"], [], [])
    one("kväll frågar tid", [], ["Lägg in middag imorgon kväll", "7"], ["Middag 12-23 19:00-20:00"])
    one("hela dagen", [], ["Lägg in middag imorgon kväll", "hela dagen"], ["Middag 12-23"])
    one("nästa vecka", [], ["Boka in frisören nästa vecka", "onsdag kl 10"], ["Frisören 12-30 10:00-11:00"])
    one("flera dagar", [], "Lägg in semester 28 december till 3 januari i kalendern", ["Semester 12-28..01-03"])
    one("sluttid", [], "Lägg in mötet imorgon kl 13-15", ["Mötet 12-23 13:00-15:00"])
    one("upprepas", [], "Lägg in träning varje onsdag kl 18 i kalendern", ["Träningen 12-23 18:00-19:00 FREQ=WEEKLY;BYDAY=WE"])
    one("julafton", [], "Lägg in middag på julafton kl 15", ["Middag 12-24 15:00-16:00"])
    one("om två veckor", [], "Lägg in frisören lördag om två veckor kl 17", ["Frisören 01-09 17:00-18:00"])
    one("har varit", [], "Lägg in frisören idag kl 08:00", [], answer="har redan varit")
    one("dubblett", [TEETH], "Lägg in tandläkaren på fredag kl 14", [t14], answer="står redan")
    one("dubblett, ja", [TEETH], ["Lägg in tandläkaren på fredag kl 14", "ja"], [t14, t14])
    one("boka biljetter, ja tack", [], ["Boka biljetter på lördag", "ja tack"], ["Biljetter 12-26"])
    one("boka biljetter, nej", [], ["Boka biljetter på lördag", "nej tack"], [], answer="Okej")
    one("boka biljetter frågar", [], "Boka biljetter på lördag", [], answer='"state": "new"')
    # Take away
    c = one("avboka", [TEETH, MEET], "Avboka tandläkaren", [meet], answer="Klart – **Tandläkaren**")
    check("avboka – Ångra", (c.undo(), c.events()), (True, sorted([t14, meet])))
    one("avboka – bokningen är din", [TEETH], "Avboka tandläkaren", [], answer="det gör du hos dem")
    one("ta bort – inget om bokningen", [TEETH], "Ta bort tandläkaren ur kalendern", [], answer="borttagen ur kalendern.\n\n```")
    one("ta bort ur kalendern", [TEETH, PARTY], "Ta bort julbordet ur kalendern", [t14])
    c = one("två möten", [MEET, MEET2], "Ta bort mötet ur kalendern", answer="Vilken menar du?")
    c.say("den andra")
    check("två möten – den andra", c.events(), [meet])
    c = one("två möten, dagen", [MEET, MEET2], ["Ta bort mötet ur kalendern", "fredag"], ["Möte med banken 12-28 10:00-11:00"])
    one("två möten, alla", [MEET, MEET2], ["Ta bort mötet ur kalendern", "alla"], [])
    one("två möten, dag i frågan", [MEET, MEET2], "Ta bort mötet på fredag", ["Möte med banken 12-28 10:00-11:00"])
    one("fel möte", [MEET], "Ta bort mötet med chefen ur kalendern", [meet], answer="Menar du")
    one("fel möte, nej", [MEET], ["Ta bort mötet med chefen ur kalendern", "nej"], [meet])
    one("finns inte", [TEETH], "Ta bort bilbesiktningen ur kalendern", [t14], answer="Jag hittar ingen")
    one("avboka det som inte finns", [], "Avboka tandläkaren på fredag", [], answer="Jag hittar ingen")
    one("flytta det som inte finns", [], "Flytta tandläkaren till torsdag", [], answer="Jag hittar ingen")
    c = one("vilken fredag", [], ["Boka in frisören nästa vecka", "onsdag kl 10", "flytta den till fredag"],
            ["Frisören 12-30 10:00-11:00"], answer="Fredag 25 dec eller fredag 1 jan")
    c.say("den 1 januari")
    check("vilken fredag – svarad", c.events(), ["Frisören 01-01 10:00-11:00"])
    one("inte kalendern", [TEETH], "Ta bort mappen Bilder", [t14], answer="")
    one("fråga hur", [TEETH], "Hur tar jag bort tandläkaren ur kalendern?", [t14])
    one("den jag nyss la in", [], ["Lägg in tandläkaren på fredag kl 14", "ta bort den"], [])
    one("upprepad bort frågar", [WEEKLY], "Ta bort träningen ur kalendern", answer="alla gånger")
    c = one("upprepad bort", [WEEKLY], ["Ta bort träningen ur kalendern", "ja"], [])
    check("upprepad bort – Ångra", (c.undo(), len(c.events())), (True, 1))
    # Move
    c = one("flytta dag", [TEETH], "Flytta tandläkaren till torsdag", ["Tandläkaren 12-24 14:00-15:00"], answer="från fredag 25 dec")
    check("flytta – Ångra", (c.undo(), c.events()), (True, [t14]))
    one("flytta tid", [TEETH], "Flytta tandläkaren till kl 15:30", ["Tandläkaren 12-25 15:30-16:30"])
    one("flytta till 3", [TEETH], "Flytta tandläkaren till 3", ["Tandläkaren 12-25 15:00-16:00"])
    one("skjut upp en vecka", [TEETH], "Skjut upp tandläkaren en vecka", ["Tandläkaren 01-01 14:00-15:00"])
    one("tidigarelägg", [TEETH], "Tidigarelägg tandläkaren 30 min", ["Tandläkaren 12-25 13:30-14:30"])
    one("en vecka åt vilket håll", [TEETH], "Flytta tandläkaren en vecka", [t14], answer="Till när")
    one("en vecka fram", [TEETH], "Flytta fram tandläkaren en vecka", ["Tandläkaren 01-01 14:00-15:00"])
    one("en timme senare", [TEETH], "Flytta tandläkaren en timme senare", ["Tandläkaren 12-25 15:00-16:00"])
    one("från till", [TEETH, MEET], "Flytta tandläkaren på fredag till måndag kl 9", sorted([meet, "Tandläkaren 12-28 09:00-10:00"]))
    one("flytta utan tid", [TEETH], ["Flytta tandläkaren", "torsdag kl 10"], ["Tandläkaren 12-24 10:00-11:00"])
    one("flytta heldag", [PARTY], "Flytta julbordet till tisdag i kalendern", ["Julbord i Väderstad 12-29"])
    one("flytta fönstret", [TEETH], "Flytta fönstret till vänster", [t14], answer="")
    one("den till kl 15", [], ["Lägg in tandläkaren på fredag kl 14", "flytta den till kl 15"], ["Tandläkaren 12-25 15:00-16:00"])
    c = one("påminnelsen följer med", [], ["Lägg in tandläkaren på fredag kl 14, påminn mig en timme innan", "flytta den till torsdag"],
            ["Tandläkaren 12-24 14:00-15:00"], ["12-24 13:00 Tandläkaren (torsdag 24 dec 2026 kl 14:00)"])
    c.undo()
    check("påminnelsen följer med – Ångra", (c.events(), c.waits()), ([t14], ["12-25 13:00 Tandläkaren (fredag 25 dec 2026 kl 14:00)"]))
    # Reminders
    c = one("påminn halv 8", [], "Påminn mig kl halv 8 om tvätten", [], ["12-22 19:30 tvätten"], "Klart – jag påminner dig")
    check("påminn – Ångra", (c.undo(), c.waits()), (True, []))
    one("påminn varje dag", [], "Påminn mig varje dag kl 8 om medicinen", [], ["12-23 08:00 ta medicinen"], "varje dag kl 08:00")
    one("två tider", [], "Påminn mig om pizzan om 10 min och sen igen om en timme", [], [], "en påminnelse i taget")
    one("tid i det den säger", [], "Påminn mig imorgon kl 8 om mötet kl 10", [], ["12-23 08:00 mötet"])
    one("när något händer", [], "Påminn mig när WoW är uppdaterat", [], [], "")
    one("påminn den 24:e", [], "Påminn mig den 24:e kl 15 att ringa mormor", [], ["12-24 15:00 ring mormor"])
    one("påminnelse utan tid", [], ["Påminn mig om pizzan", "om 20 minuter"], [], ["12-22 10:20 pizzan"])
    one("ta bort påminnelsen", [], ["Påminn mig om pizzan om 20 minuter", "Påminn mig om tvätten kl 20", "Ta bort påminnelsen om pizzan"],
        [], ["12-22 20:00 tvätten"])
    one("flytta påminnelsen", [], ["Påminn mig om tvätten kl 20", "Flytta påminnelsen om tvätten till kl 21"], [], ["12-22 21:00 tvätten"])
    c = one("alla påminnelser", [], ["Påminn mig om pizzan om 20 minuter", "Påminn mig om tvätten kl 20", "Ta bort alla påminnelser"], [], [])
    # Show
    one("i tisdags", [TEETH], "Vad hade jag i kalendern i tisdags?", answer="Inget i kalendern tisdag 15 dec")
    one("två dagar nämns", [TEETH], "Idag ska jag spela lite wow, kan du kolla vad jag ska göra imorgon?", answer="Inget i kalendern i morgon")
    one("semestern pågår", [HOLIDAY], "Har jag något imorgon?", answer="Semester")
    one("upprepad rätt dag", [WEEKLY], "Har jag något imorgon?", answer="kl 18:00:** Träning")
    one("upprepad fel dag", [WEEKLY], "Har jag något på torsdag?", answer="Inget i kalendern")
    one("undantaget", [WEEKLY], "Vad har jag i kalendern den 30:e?", answer="Inget i kalendern")
    # The clock box: a time that can't be read costs nothing, and a week stays a week
    c = one("klockrutan", [], "Lägg in tandläkaren på fredag kl 14, påminn mig en timme innan")
    c.desktop.clock_edit("Tandläkaren", "2026-12-25 14:00", time_text="halv ett")
    check("klockrutan – ogiltig tid", (c.events(), len(c.waits())), ([t14], 1))
    c = Chat(HOLIDAY)
    c.desktop.clock_edit("Semester", "2026-12-21", new_title="Ledig")
    check("klockrutan – byt namn på veckan", c.events(), ["Ledig 12-21..01-03"])
    # Not the calendar at all
    import sortera
    for text in ("Vad ska jag köpa i julklapp imorgon?", "Har jag några mejl idag?", "Har du något roligt spel i helgen?",
                 "Lägg till mjölk på inköpslistan imorgon", "Hur blir vädret imorgon?", "Vad ska jag laga på fredag?"):
        check(f"inte kalendern: ”{text}”", sortera.pattern_kind(text), "annat")
    for text, want in (("Har jag något imorgon i min kalender?", "kalender_visa"), ("Vad ska jag göra på lördag?", "kalender_visa"),
                       ("Vad gör jag på julafton?", "kalender_visa"),
                       ("Lägg in att jag ska klippa mig på måndag", "kalender_lagg"), ("Vilka påminnelser har jag?", "paminnelser"),
                       ("Kan du påminna mig om pizzan om 10 min", "paminn")):
        check(f"sorten på ”{text}”", sortera.pattern_kind(text), want)
    # A repeating reminder comes again (reminders.run)
    c = Chat()
    item = c.reminders.add_at(dt.datetime(2026, 12, 25, 7, 0), "jobbet", {"freq": "WEEKLY", "interval": 1, "days": [0, 1, 2, 3, 4]})
    nxt = c.reminders.next_time(item, dt.datetime(2026, 12, 25, 7, 0, 5).timestamp())
    check("vardagspåminnelsen efter fredag", f"{dt.datetime.fromtimestamp(nxt):%m-%d %H:%M}", "12-28 07:00")
    item["repeat"]["until"] = "2026-12-27"
    check("upprepningen tar slut", c.reminders.next_time(item, dt.datetime(2026, 12, 25, 7, 0, 5).timestamp()), None)


def main():
    reading()
    repeating()
    agenda()
    print(f"Tidsprovet: {total - len(wrong)} av {total} som väntat")
    for line in wrong:
        print("  FEL " + line)
    shutil.rmtree(TMP, ignore_errors=True)
    sys.exit(1 if wrong else 0)


if __name__ == "__main__":
    main()
