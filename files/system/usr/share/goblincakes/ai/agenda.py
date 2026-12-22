#!/usr/bin/python3
"""The calendar and the reminders, done by the code (22 Dec 2026, moved out of sortera.py and made whole).

The user's decision 22 Dec: put in, take away, move and repeat are done AT ONCE, with a clear answer ("Klart – …") and
Ångra on the card – no Tillåt. She asks only when unsure: two events fit, the time can be read two ways, the same thing
is already there, or the model (not a pattern) guessed that something was to be put in. Never a silent guess.

    change(question, …)   "avboka tandläkaren", "flytta mötet till torsdag", "ta bort påminnelsen om pizzan" → answer/None
    add / remind / show / reminders_list
    reply(question, before, …)   the answer to her own question back ("19:30", "den andra", "strunta i det") or
                                 "ta bort den" about what she just did

The model reads one thing only: what it is called. Times are read by tider.py, events by desktop.py, and what was done
is read back before "Klart". What a question back was about lies in fraga.json (this computer only), found by her answer.
Tried by tools/tid-prov.py (no model) and tools/kakan-prov.py (with it).
"""
import datetime as dt
import json
import os
import re
import time
from pathlib import Path

import desktop
import tider

ASKED = Path(os.environ.get("XDG_DATA_HOME") or Path.home() / ".local/share") / "goblincakes/ai/fraga.json"
FAR = 400  # days ahead an event is looked for

REMOVE = re.compile(r"\b(?:ta|tar|tag|plocka)\s+(?:[\wåäö]+\s+){0,6}?bort\b|\b(?:radera|stryk|avboka|släng)\b|\bboka\s+av\b|"
                    r"\bställ\s+in\b", re.I)
MOVE = re.compile(r"\b(?:flytta|senarelägg|tidigarelägg|skjut|ändra)\b|\bboka\s+om\b|\bbyt\s+(?:tid|dag)\b", re.I)
HOW = re.compile(r"^\W*(?:hur|varför|vad|vem|när|går det|kan man|måste|bör|ska jag)\b|\binte\b", re.I)
ALL = re.compile(r"\b(?:alla|allt|båda|bägge|samtliga|allihop\w*)\b", re.I)
CALENDAR = re.compile(r"\bkalender\w*", re.I)
REMINDER = re.compile(r"\bpåminnelse\w*", re.I)
STOP = re.compile(r"^\W*(?:nej|nä|nej tack|strunta i (?:det|den)|glöm (?:det|den)|avbryt|skit i (?:det|den)|låt bli|"
                  r"det var inget|inget|ingenting|ingen(?: av dem)?)\b[\s,.!]*(?:tack|då|strunta i det|glöm det)?[\s.!]*$", re.I)
YES = re.compile(r"^\W*(?:ja|japp|jo|jepp|jadå|okej|ok|gör det|kör|stämmer|precis|yes)\b[\s,.!]*(?:tack|gör det|den|det)?[\s.!]*$", re.I)
WHOLE = re.compile(r"\bhela\s+(?:dagen|dan)\b|\bheldag\b|\bingen (?:särskild )?tid\b|\bspelar ingen roll\b", re.I)
WHOLE_SPAN = re.compile(r"\bhela\b", re.I)
FILL = set("""kan du snälla skulle vill ha ta tar tag plocka radera stryk avboka boka av ställ in om bort flytta flyttar senarelägg
tidigarelägg skjut upp ändra byt tid tiden dag dagen den det de dem där här som jag har min mitt mina ur från i på till för med och
att så nu tack hej kakan goblin vara blir blev inställt inställd inställda är händelse händelsen händelser bokning bokningen
inbokad inbokat inbokade bokad bokat grej grejen alla allt båda bägge samtliga en ett mig oss också istället stället fram framåt
bakåt tillbaka senare tidigare hos vid kl borde behöver ok okej ja nej igen helt bara denna detta dessa vecka veckor månad månader timme timmar minut minuter min""".split())
ORDER = {"första": 0, "ettan": 0, "översta": 0, "andra": 1, "tvåan": 1, "tredje": 2, "trean": 2, "fjärde": 3, "fyran": 3, "sista": -1}


# ── What her last answer was about ─────────────────────────────────────────────

def _key(text):
    return " ".join(str(text).split())[:400]


def _asked():
    try:
        rows = json.loads(ASKED.read_text())
        return rows if isinstance(rows, list) else []
    except (OSError, ValueError):
        return []


def note(answer, **about):
    """Remembers what the answer was about, for the user's next message → the answer."""
    rows = [r for r in _asked() if r["answer"] != _key(answer)][-39:] + [{"answer": _key(answer), **about}]
    try:
        ASKED.parent.mkdir(parents=True, exist_ok=True)
        tmp = ASKED.with_suffix(".tmp")
        tmp.write_text(json.dumps(rows, ensure_ascii=False))
        tmp.replace(ASKED)
    except OSError:
        pass
    return answer


def about(before):
    key = _key(before or "")
    return next((r for r in reversed(_asked()) if key and r["answer"] == key), None)


# ── The card under the answer ──────────────────────────────────────────────────

def card(title, when, state="saved", **more):
    """```kalenderkort for the window: what was done, with Ångra (state saved) – or Lägg in / Nej (state new)."""
    data = {"title": title, "when": when, "day": "", "time": "", "before": 0, "state": state, "action": "add", **more}
    return f"```kalenderkort\n{json.dumps(data, ensure_ascii=False)}\n```"


def bold(title):
    return "**" + title.replace("*", "") + "**"


# ── What there is: events and reminders ────────────────────────────────────────

class Target:
    """An event or a reminder that can be taken away or moved."""

    def __init__(self, event=None, reminder=None):
        self.event, self.reminder = event, reminder
        if event:
            self.id, self.title, self.start, self.all_day = event.uid, event.title, event.start, event.all_day
            self.repeats, self.when = event.repeats, desktop.say_when(event.start, event.all_day, event.shown_end)
        else:
            self.id, self.title, self.all_day = reminder["id"], reminder["text"], False
            self.start, self.repeats = dt.datetime.fromtimestamp(reminder["at"]), bool(reminder.get("repeat"))
            self.when = desktop._fmt_when(self.start, False)
        if self.repeats and reminder:
            self.when += f" ({tider.say_repeat(reminder['repeat'])})"
        elif self.repeats:
            self.when += " (upprepas)"

    @property
    def ref(self):
        return ["event" if self.event else "reminder", self.id]


def reminder_items():
    import reminders  # noqa: PLC0415
    now = time.time()
    return sorted((i for i in reminders.load() if i.get("kind") == "tid" and i.get("at", 0) > now), key=lambda i: i["at"])


def targets(first=None, last=None, calendar=True, reminder=True):
    """Everything between the days (today … FAR days ahead), a repeating event once. An event's own reminder isn't one."""
    today = dt.date.today()
    first, last = first or today, last or today + dt.timedelta(days=FAR)
    out, seen = [], set()
    events = []
    try:
        events = desktop.cal_events(first, last)[0]
    except OSError:
        pass
    for e in events:
        if e.uid and e.uid not in seen:
            seen.add(e.uid)
            out.append(Target(event=e))
    own = {f"{t.title} (" for t in out}
    rows = [Target(reminder=i) for i in reminder_items()] if reminder else []
    rows = [t for t in rows if first <= t.start.date() <= last]
    if not calendar:
        return rows
    return out + [t for t in rows if not any(t.title.startswith(o) for o in own)]


def by_ref(ref):
    kind, key = ref
    if kind == "event":
        got = desktop.event_by_uid(key)
        return Target(event=got[0]) if got else None
    return next((Target(reminder=i) for i in reminder_items() if i["id"] == key), None)


def words(text):
    return [w for w in re.findall(r"[\wåäöé]+", text.lower()) if w not in FILL and not REMINDER.match(w) and not CALENDAR.match(w)
            and not w.isdigit()]


def same_word(a, b):
    """"tandläkaren" = "tandläkare", "mötet" = "möte": the same beginning, only the ending differs."""
    n = len(os.path.commonprefix([a, b]))
    short = min(len(a), len(b))
    return a == b or (n >= 3 and n >= short - 1 and max(len(a), len(b)) - n <= 4) or n >= 7


def choose(said, pool):
    """([the ones that fit best], [words that fit none of them])."""
    if not said:
        return pool, []
    scored = [(sum(any(same_word(w, x) for x in words(t.title)) for w in said), t) for t in pool]
    best = max((n for n, _ in scored), default=0)
    fit = [t for n, t in scored if n == best] if best else []
    left = [w for w in said if not any(same_word(w, x) for t in fit for x in words(t.title))]
    return fit, left


# ── Take away and move ─────────────────────────────────────────────────────────

def change(question, before="", sure=False):
    """Take away or move → the answer, or None when it isn't about the calendar or the reminders ("ta bort mappen").
    sure = the model has said that it is about the calendar: not found is then said, instead of the old way."""
    q = " ".join(question.split())
    if len(q) > 200 or HOW.search(q):
        return None
    act = "bort" if REMOVE.search(q) else "flytta" if MOVE.search(q) else ""
    if not act:
        return None
    calendar, reminder = bool(CALENDAR.search(q)), bool(REMINDER.search(q))
    sure = sure or calendar or reminder
    source, after = q, ""
    if act == "flytta":  # "flytta mötet på fredag till torsdag kl 14": which one | when
        parts = re.split(r"\s+(?=till\b)", q, flags=re.I)
        for n in range(1, len(parts)):
            if tider.read(re.sub(r"^till\s+", "", " ".join(parts[n:]), flags=re.I), loose=True).found:
                source, after = " ".join(parts[:n]), re.sub(r"^till\s+", "", " ".join(parts[n:]), flags=re.I)
                break
    w = tider.read(source)
    push = act == "flytta" and not after and w.shift is None and re.search(
        rf"\b(?P<n>{tider.NUM})\s*(?P<u>min\w*|tim\w*|dag(?:ar)?|veck(?:a|or))\b", source, re.I)
    if push:  # "skjut upp tandläkaren en vecka": the direction is in the verb
        back = re.search(r"\btidigare\w*|\bbakåt\b|\btillbaka\b", source, re.I)
        if back or re.search(r"\b(?:upp|fram|framåt|senare\w*)\b", source, re.I):
            after = f"{push.group(0)} {'tidigare' if back else 'senare'}"
            w = tider.read(source[:push.start()] + " " + source[push.end():])
    if act == "flytta" and not after and (w.shift or w.found or w.left):
        after = source  # "skjut upp tandläkaren en vecka", "flytta fram mötet en timme"
        if not w.day or w.shift is None:
            w = tider.replace(w, day=None, end_day=None, span="")
    if act == "bort" and re.search(r"\bavboka\b|\bboka\s+av\b", q, re.I):
        after = "avboka"  # she only has the calendar: do() says that the booking itself is the user's (22 Dec)
    said = words(w.rest)
    last = about(before)
    if not said and last and last.get("about") and not w.day and not ALL.search(q):  # "ta bort den"
        found = [t for t in map(by_ref, last["about"]) if t]
        if found:
            return do(act, found, after)
    first, end = (w.day, w.end_day or w.day) if w.day else (None, None)
    pool = targets(first, end, calendar=not reminder or calendar, reminder=not calendar or reminder)
    if not said and not w.day and not sure:
        return None
    fit, left = choose(said, pool)
    if not fit:
        if not sure:
            return None
        what = "påminnelse" if reminder and not calendar else "händelse"
        name = f"som heter ”{' '.join(said)}”" if said else ""
        day = f" {tider.say_day(w.day)}" if w.day else ""
        near = targets(calendar=not reminder or calendar, reminder=not calendar or reminder)[:5]
        return (f"Jag hittar ingen {what} {name}".rstrip() + f"{day}. Inget är ändrat."
                + ("\n\nDet här finns:\n" + listed(near) if near else ""))
    if left:
        whole = [t for t in fit if all(any(same_word(x, y) for y in said) for x in words(t.title))]
        if not sure and not whole:
            return None  # "ta bort bilen från bilden": something else
        return ask_which(act, whole if len(whole) == 1 else fit, after, f"Jag hittar inget som passar helt (”{' '.join(left)}”). ")
    if len(fit) > 1 and not (act == "bort" and ALL.search(q)):
        return ask_which(act, fit, after)
    return do(act, fit, after)


def listed(rows, numbers=False):
    return "\n".join((f"{n}. " if numbers else "- ") + f"{bold(t.title)} – {t.when}" + ("" if t.event else " (påminnelse)")
                     for n, t in enumerate(rows, 1))


def ask_which(act, rows, after, head=""):
    rows = rows[:9]
    if len(rows) == 1:
        text = f"{head}Menar du {bold(rows[0].title)} – {rows[0].when}? Svara *ja* eller *nej*."
    else:
        text = f"{head}Vilken menar du?\n\n{listed(rows, True)}\n\nSvara med numret" + (", eller *alla*." if act == "bort" else ".")
    return note(text, ask="which", act=act, targets=[t.ref for t in rows], after=after)


def do(act, rows, after="", agreed=False):
    if act == "flytta":
        return move(rows[0], after) if len(rows) == 1 else ask_which(act, rows, after)
    again = [t for t in rows if t.repeats and t.event]
    if again and not agreed:
        text = (f"{bold(again[0].title)} upprepas – ska alla gånger bort? Svara *ja* eller *nej*. "
                "(Bara en av gångerna tar du bort i Merkuro.)")
        return note(text, ask="which", act=act, targets=[t.ref for t in rows], after=after, agreed=True)
    import reminders  # noqa: PLC0415
    lines, cards, failed = [], [], []
    for t in rows:
        if t.event:
            ok, said, key = desktop.remove_event(t.id)
            if not ok or desktop.event_by_uid(t.id):
                failed.append(f"{bold(t.title)}: {said if not ok else 'den står kvar i kalendern efteråt – kolla i Merkuro.'}")
                continue
            lines.append(f"{bold(t.title)} ({t.when.replace(' (upprepas)', ' och alla gånger efter')}) är borttagen ur kalendern" + (", och påminnelsen med den" if t.event.before else ""))
        else:
            reminders.remove(t.id)
            if by_ref(t.ref):
                failed.append(f"{bold(t.title)}: påminnelsen finns kvar.")
                continue
            key = desktop.log_undo(f"påminnelse bort: {t.title}", f"Tog bort påminnelsen {t.when}: {t.title}",
                                   {"reminders": {"put": [t.reminder]}})
            lines.append(f"påminnelsen {t.when} är borttagen: {bold(t.title)}")
        cards.append(card(t.title, t.when, action="delete", what="" if t.event else "påminnelse", undo=key))
    text = ""
    if lines:
        text = f"Klart – {lines[0]}." if len(lines) == 1 else "Klart – de här är borttagna:\n" + "\n".join(f"- {x}" for x in lines)
        if after == "avboka":
            text += " Själva bokningen kan jag inte avboka – det gör du hos dem."
    if failed:
        text += "\n\nDet gick inte:\n" + "\n".join(f"- {x}" for x in failed)
    return "\n\n".join([text.strip(), *cards])


def ask_when(t, after, text):
    return note(text, ask="when", sort="flytta", targets=[t.ref], q=after, now=dt.datetime.now().isoformat(), replies=[])


def move(t, after="", w=None, row_replies=()):
    """The event or reminder to the time in `after` – what isn't said (the day, the time, the length) is kept."""
    here = tider.When(day=t.start.date(), rest=t.title)
    w = w or tider.read(after, loose=True, hint=here)
    if t.event and t.repeats:
        return f"{bold(t.title)} upprepas – den flyttar du i Merkuro, där går det att välja en gång eller alla. Inget är ändrat."
    if not w.found:
        return ask_when(t, after, f"Till när ska jag flytta {bold(t.title)} ({t.when})? T.ex. *torsdag*, *kl 15* eller *en timme senare*.")
    if w.question:
        return ask_when(t, after, f"{bold(t.title)}: {w.question}")
    if w.span:
        return ask_when(t, after, f"Vilken dag {w.span} ska {bold(t.title)} flyttas till?")
    all_day, end = t.all_day, None
    if w.shift:
        if all_day and w.shift % dt.timedelta(days=1):
            return ask_when(t, after, f"{bold(t.title)} är en heldag – vilket klockslag ska den ha?")
        start = t.start + w.shift
    elif w.at:
        start, all_day = w.at, False
    else:
        day = w.day or t.start.date()
        if w.part and not w.time:
            return ask_when(t, after, f"Vilken tid ska {bold(t.title)} vara?")
        all_day = t.all_day and w.time is None
        start = dt.datetime.combine(day, w.time or (dt.time() if all_day else t.start.time()))
        if w.end_day and all_day:
            end = dt.datetime.combine(w.end_day, dt.time())
        elif w.end_time and not all_day:
            end = dt.datetime.combine(day, w.end_time)
        elif w.minutes and not all_day:
            end = start + dt.timedelta(minutes=w.minutes)
    now = dt.datetime.now()
    if start.date() < now.date() or (not all_day and start < now):
        return ask_when(t, after, f"{desktop._fmt_when(start, all_day).capitalize()} har redan varit – till när ska {bold(t.title)} flyttas?")
    if w.named and w.day and not w.end_day and len(row_replies) == 0:
        # "flytta den till fredag" about something next week: this Friday, or the one in that week?
        there = t.start.date() + dt.timedelta(days=w.day.weekday() - t.start.weekday())
        if there != w.day and there >= now.date():
            days = sorted((w.day, there))
            return ask_when(t, after, f"Till vilken fredag ska {bold(t.title)}?".replace("fredag", tider.WEEKDAYS[w.day.weekday()])
                            + f" {tider.say_day(days[0]).capitalize()} eller {tider.say_day(days[1])}?")
    if start == t.start and all_day == t.all_day and end is None:
        return f"{bold(t.title)} står redan {t.when}. Inget är ändrat."
    if t.event:
        ok, said, key = desktop.move_event(t.id, start, all_day, end)
        got = by_ref(t.ref) if ok else None
        if not got or got.start != start or got.all_day != all_day:
            return f"Det gick inte att flytta {bold(t.title)}: {said if not ok else 'den står inte på den nya tiden efteråt – kolla i Merkuro.'}"
        tail = said.rpartition(".")[0].rpartition(".")[2].strip() if "kunde inte flyttas" in said else ""
        text = f"Klart – {bold(t.title)} är flyttad från {t.when} till {got.when}." + (f" {tail}." if tail else "")
        return note(text + "\n\n" + card(t.title, got.when, action="move", said=f"Var: {t.when}", undo=key,
                                         before=got.event.before or 0), about=[t.ref])
    import reminders  # noqa: PLC0415
    if t.repeats and w.day:
        return f"Påminnelsen upprepas ({tider.say_repeat(t.reminder['repeat'])}) – säg bara ett nytt klockslag, eller ta bort den och be om en ny."
    new = {**t.reminder, "at": start.timestamp()}
    if t.repeats:
        new["repeat"] = {**t.reminder["repeat"], "clock": f"{start:%H:%M}"}
    reminders.put_back([new])
    got = by_ref(t.ref)
    if not got or got.start != start:
        return "Det gick inte att flytta påminnelsen."
    key = desktop.log_undo(f"påminnelse flyttad: {t.title} – {got.when}", f"Flyttade påminnelsen från {t.when} till {got.when}: {t.title}",
                           {"reminders": {"put": [t.reminder]}})
    return note(f"Klart – påminnelsen {bold(t.title)} är flyttad från {t.when} till {got.when}.\n\n"
                + card(t.title, got.when, action="move", what="påminnelse", said=f"Var: {t.when}", undo=key), about=[t.ref])


# ── Put in ─────────────────────────────────────────────────────────────────────

ADD_PROMPT = """Du läser vad användaren vill lägga in i kalendern. Svara bara med JSON.
- titel: vad händelsen heter, kort, med plats om den sägs ("Julbord i Väderstad", "Tandläkaren"). Inte "påminn mig",
  ingen dag och ingen tid.
Hitta inte på något som inte står i texten."""
ADD_SCHEMA = {"type": "object", "properties": {"titel": {"type": "string"}}, "required": ["titel"]}

REMIND_PROMPT = """Du läser en påminnelse användaren vill ha. Svara bara med JSON.
- vad: vad påminnelsen ska säga, kort ("pizzan", "ring tandläkaren"). Inte "påminn mig", och inte när den ska komma.
Hitta inte på något som inte står i texten."""
REMIND_SCHEMA = {"type": "object", "properties": {"vad": {"type": "string"}}, "required": ["vad"]}


def add(question, model=None, sure=True):
    """Puts the event in at once; a card with Lägg in when unsure; a question back when the time isn't clear."""
    import sortera  # noqa: PLC0415
    got = sortera.ask_json(ADD_PROMPT, question, ADD_SCHEMA, model)
    if got is None:
        return None
    title = " ".join(str(got.get("titel", "")).split()).strip(" .")[:200]
    title = re.sub(r"^(?:att\s+jag\s+ska\s+|att\s+)", "", title, flags=re.I)
    title = title[:1].upper() + title[1:]
    row = {"sort": "kalender_lagg", "title": title, "q": question, "now": dt.datetime.now().isoformat(), "replies": [], "sure": sure}
    if not title:
        return note("Vad ska händelsen heta? Skriv t.ex. *tandläkaren*.", ask="title", **row)
    return put(tider.read(question), row)


def minutes_before(w, question, start, all_day):
    if w.before == "kväll":
        base = start.replace(hour=8) if all_day else start
        return round((base - dt.datetime.combine(start.date() - dt.timedelta(days=1), dt.time(19))).total_seconds() / 60)
    if w.before is None and re.search(r"\bpåminn\w*\b", question, re.I):  # "påminn mig" without how long: one hour
        return 60
    return w.before or 0


def put(w, row):
    title, name = row["title"], bold(row["title"])

    def ask(text):
        return note(text, ask="when", **row)
    if w.question:
        return ask(f"{name}: {w.question}")
    if w.at:
        w = tider.replace(w, day=w.at.date(), time=w.at.time().replace(second=0, microsecond=0), at=None)
    if w.day is None:
        return ask(f"Vilken dag är {name}? T.ex. *på fredag*." if w.time else f"När är {name}? Säg en dag (och gärna en tid), t.ex. *på fredag kl 14*.")
    if w.span:
        return ask(f"Vilken dag {w.span} är {name}? Eller *hela*, om det gäller alla dagarna.")
    if w.part and not w.time:
        return ask(f"Vilken tid är {name} {tider.say_day(w.day)}? Eller *hela dagen*.")
    all_day = w.time is None
    start = w.start()
    if w.day < dt.date.today() or (not all_day and start < dt.datetime.now()):
        return ask(f"{desktop._fmt_when(start, all_day).capitalize()} har redan varit – vilken dag menar du?")
    end = None
    last = None if w.repeat else w.end_day
    if all_day:
        end = dt.datetime.combine(last, dt.time()) if last else None
    elif w.end_time or last:
        end = dt.datetime.combine(last or w.day, w.end_time or dt.time(23, 59))
        end += dt.timedelta(days=1) if end <= start else dt.timedelta()
    elif w.minutes:
        end = start + dt.timedelta(minutes=w.minutes)
    rule = ""
    if w.repeat:
        until = ""
        if w.end_day:
            stop = dt.datetime.combine(w.end_day, dt.time(23, 59, 59))
            until = f"{stop:%Y%m%d}" if all_day else stop.astimezone(dt.timezone.utc).strftime("%Y%m%dT%H%M%SZ")
        rule = tider.rrule(w.repeat, until)
    before = minutes_before(w, row["q"] + " " + " ".join(row["replies"]), start, all_day)
    when = desktop.say_when(start, all_day, end) if (last or w.end_time or w.minutes) else desktop._fmt_when(start, all_day)
    if w.repeat:
        when = f"{tider.say_repeat(w.repeat)}" + (f" till och med {tider.say_day(w.end_day)}" if w.end_day else "") + f", första gången {when}"
    fields = {"day": f"{start:%Y-%m-%d}", "time": "" if all_day else f"{start:%H:%M}", "before": before,
              "end": f"{end:%Y-%m-%d %H:%M}" if end else "", "rrule": rule}
    try:
        same = [e for e in desktop.cal_events(w.day, w.day)[0]
                if e.title.lower() == title.lower() and (all_day or e.all_day or e.start == start)]
    except OSError:
        return "Jag hittar ingen kalender – öppna Merkuro en gång, så skapas den."
    if same:
        return note(f"{name} står redan i kalendern {desktop.say_when(same[0].start, same[0].all_day, same[0].shown_end)}. Inget är inlagt – "
                    "tryck **Lägg in** (eller svara *ja*) om du vill ha den en gång till.\n\n" + card(title, when, "new", **fields),
                    ask="add", sort="kalender_lagg", fields={"title": title, "when": when, **fields})
    if not row.get("sure", True):
        return note("Ska jag lägga in det här? Inget läggs in förrän du trycker **Lägg in** (eller svarar *ja*).\n\n"
                    + card(title, when, "new", **fields), ask="add", sort="kalender_lagg", fields={"title": title, "when": when, **fields})
    return put_now(title, when, fields)


def put_now(title, when, fields):
    name = bold(title)
    ok, said, more = put_card({"title": title, **fields})
    if not ok:
        return f"Det gick inte: {said}"
    return note(f"Klart – {name} står i kalendern {when}{more['tail']}.\n\n" + card(title, when, undo=more["undo"], **fields),
                about=[["event", more["uid"]]])


def put_card(fields):
    """A card's event into the calendar, read back → (ok, the line, {"undo", "uid", "tail"}). Also the button Lägg in."""
    all_day = not fields.get("time")
    start = dt.datetime.strptime(f"{fields['day']} {fields.get('time') or '00:00'}", "%Y-%m-%d %H:%M")
    end = dt.datetime.strptime(fields["end"], "%Y-%m-%d %H:%M") if fields.get("end") else None
    ok, said, uid = desktop.put_event(fields["title"], start, all_day, end, int(fields.get("before") or 0), fields.get("rrule") or "")
    if not ok:
        return False, said, {}
    got = desktop.event_by_uid(uid)
    if not got or got[0].start != start or got[0].all_day != all_day:
        return False, "Det står inte rätt i kalendern efteråt – kolla i Merkuro.", {}
    tail = said.partition(" – ")[2].rstrip(".") if fields.get("before") else ""
    return True, said, {"undo": desktop.undo_key(uid), "uid": uid, "tail": f" – {tail}" if tail else ""}


# ── Reminders ──────────────────────────────────────────────────────────────────

LATER = re.compile(r"\b(?:när|så fort|så snart|efter att|innan)\b", re.I)


def read_reminder(question):
    """The time of the reminder. "imorgon kl 8 om mötet kl 10": the time before "om/att", not the one in what it says."""
    w = tider.read(question)
    if w.cannot or w.times:
        m = re.search(rf"\b(?:om\s+att|att|om)\s+(?!{tider.NUM}\s*(?:h\b|sek|min|tim|dag|veck|mån|år)|(?:en\s+)?(?:halvtimme|kvart)|en\s+halv)", question, re.I)
        head = tider.read(question[:m.start()]) if m else None
        if head and head.found and not head.question and (head.time or head.at):
            return head
    return w


def remind(question, model=None):
    """A reminder at once, with Ångra. None = the old way: "när WoW är uppdaterat" is a watch, not a time."""
    import sortera  # noqa: PLC0415
    w = read_reminder(question)
    if not w.found and LATER.search(question):
        return None
    got = sortera.ask_json(REMIND_PROMPT, question, REMIND_SCHEMA, model)
    if got is None:
        return None
    what = " ".join(str(got.get("vad", "")).split()).strip(" .")[:300]
    what = re.sub(r"^(?:om\s+att\s+|att\s+|om\s+)", "", what, flags=re.I)
    row = {"sort": "paminn", "title": what, "q": question, "now": dt.datetime.now().isoformat(), "replies": []}
    if not what:
        return note("Vad ska jag påminna dig om?", ask="title", **row)
    return put_reminder(w, row)


def put_reminder(w, row):
    import reminders  # noqa: PLC0415
    what = row["title"]

    def ask(text):
        return note(text, ask="when", **row)
    if w.question:
        return ask(f"{bold(what)}: {w.question}")
    if w.span:
        return ask(f"Vilken dag {w.span} ska jag påminna dig om {bold(what)}?")
    now = dt.datetime.now()
    when = reminders.moment(w)
    if when is None:
        return ask(f"När ska jag påminna dig om {bold(what)}? T.ex. *om 20 minuter* eller *kl 19:45*.")
    if when <= now:
        return ask(f"Vilken tid i dag ska jag påminna dig om {bold(what)}?" if w.day == now.date() and not w.time else
                   f"{desktop._fmt_when(when, False).capitalize()} har redan varit – när ska jag påminna dig om {bold(what)}?")
    same = [i for i in reminder_items() if i["text"].lower() == what.lower() and abs(i["at"] - when.timestamp()) < 60]
    if same:
        return note(f"Den påminnelsen finns redan: {bold(what)} – {Target(reminder=same[0]).when}. Inget är ändrat.", about=[["reminder", same[0]["id"]]])
    item = reminders.add_at(when, what, reminders.repeat_of(w))
    got = by_ref(["reminder", item["id"]])
    if not got:
        return "Det gick inte att spara påminnelsen."
    rep = item.get("repeat")
    said = desktop._fmt_when(when, False)
    if rep:
        last = f" till och med {tider.say_day(dt.date.fromisoformat(rep['until']))}" if rep.get("until") else ""
        said = f"{tider.say_repeat(rep)} kl {when:%H:%M}{last}, första gången {said}"
    key = desktop.log_undo(f"påminnelse: {what} – {said}", f"Påminner dig {said}: {what}", {"reminders": {"remove": [item["id"]]}})
    return note(f"Klart – jag påminner dig {said}: {bold(what)} (notis med ljud, även mitt i ett spel).\n\n"
                + card(what, said, what="påminnelse", undo=key), about=[got.ref])


def reminders_list():
    rows = [Target(reminder=i) for i in reminder_items()]
    if not rows:
        return "Du har inga påminnelser."
    return "Dina påminnelser:\n" + "\n".join(f"- **{t.when}:** {t.title}" for t in rows)


# ── Show ───────────────────────────────────────────────────────────────────────

def day_name(d, today):
    near = {0: "I dag", 1: "I morgon", -1: "I går"}.get((d - today).days)
    return near or tider.say_day(d).capitalize()


def days_asked(question, today=None):
    """(first, last, words) – the days the question is about; the coming 7 days when it says none."""
    today = today or dt.date.today()
    now = dt.datetime.combine(today, dt.datetime.now().time())
    w = tider.read(question, now)
    if w.cannot:  # "Idag ska jag spela wow, kan du kolla vad jag ska göra imorgon?": the day in the question itself
        parts = [tider.read(p, now) for p in re.split(r"[,.;:?!]|\bmen\b", question)]
        w = next((p for p in reversed(parts) if p.day and not p.cannot), w)
    if w.days:
        return w.days[0], w.days[-1], f"{tider.say_day(w.days[0])} – {tider.say_day(w.days[-1])}"
    if w.day is None or w.cannot:
        return today, today + dt.timedelta(days=6), "den närmaste veckan"
    if w.span:
        return w.day, w.end_day, w.span
    if w.end_day:
        return w.day, w.end_day, f"{tider.say_day(w.day)} – {tider.say_day(w.end_day)}"
    near = {0: "i dag", 1: "i morgon", 2: "i övermorgon", -1: "i går"}.get((w.day - today).days)
    return w.day, w.day, near or tider.say_day(w.day)


def show(question, today=None):
    """The answer to "har jag något i morgon?" – written here from the calendar, never by the model."""
    today = today or dt.date.today()
    first, last, said = days_asked(question, today)
    try:
        found, unknown = desktop.cal_events(first, last)
    except OSError:
        return "Jag hittar ingen kalender – öppna Merkuro en gång, så skapas den."
    also = "".join(f"\n\n**Obs:** {bold(t)} upprepas på ett sätt jag inte kan räkna ut – kolla den i Merkuro." for t in unknown)
    if not found:
        return f"Inget i kalendern {said}.{also}"
    lines = []
    for e in found:
        if e.shown_end:  # several days: said as such, whichever of them was asked about
            when = desktop.say_when(e.start, e.all_day, e.end)
        elif first == last:
            when = "hela dagen" if e.all_day else f"kl {e.start:%H:%M}"
        else:
            when = day_name(e.start.date(), today) + ("" if e.all_day else f" kl {e.start:%H:%M}")
        lines.append(f"- **{when[0].upper() + when[1:] if e.shown_end else when}:** {e.title}" + (" (upprepas)" if e.repeats else "")
                     + (f" – påminnelse {desktop._fmt_before(e.before)}" if e.before else ""))
    head = f"{said[0].upper() + said[1:]} {'hade' if last < today else 'har'} du:" if first == last else f"Det här står i kalendern {said}:"
    return head + "\n" + "\n".join(lines) + also


# ── The answer to her question back ────────────────────────────────────────────

def reply(question, before, model=None):
    """(kind, answer) when the message answers what she just asked, else None – then it is sorted like any other."""
    row = about(before)
    if not row or not row.get("ask"):
        return None
    q = " ".join(question.split())
    kind = row.get("sort") or "kalender_" + row.get("act", "")
    if len(q) > 160:
        return None
    if STOP.match(q):
        return kind, "Okej, då gör jag inget."
    if row["ask"] == "add":
        fields = dict(row["fields"])
        return (kind, put_now(fields.pop("title"), fields.pop("when"), fields)) if YES.match(q) else None
    if row["ask"] == "which":
        rows = [t for t in map(by_ref, row["targets"]) if t]
        if not rows:
            return kind, "Den finns inte längre. Inget är ändrat."
        chosen = pick(q, rows, row["act"] == "bort")
        return (kind, do(row["act"], chosen, row.get("after", ""), row.get("agreed", False))) if chosen else None
    if row["ask"] == "title":
        import sortera  # noqa: PLC0415
        if "?" in q or len(q) > 100 or sortera.pattern_kind(q) not in ("annat", ""):
            return None
        row = {k: v for k, v in row.items() if k not in ("answer", "ask")}
        row["title"] = q[:1].upper() + q[1:] if row["sort"] == "kalender_lagg" else q
        w = tider.read(row["q"], dt.datetime.fromisoformat(row["now"]))
        return kind, (put if row["sort"] == "kalender_lagg" else put_reminder)(w, row)
    # when
    whole = WHOLE.search(q)
    if not (tider.is_reply(q) or whole or WHOLE_SPAN.match(q)):
        return None
    row = {k: v for k, v in row.items() if k not in ("answer", "ask")}
    row["replies"] = [*row["replies"], q]
    target = by_ref(row["targets"][0]) if row.get("targets") else None
    if row.get("targets") and not target:
        return kind, "Den finns inte längre. Inget är ändrat."
    asked = dt.datetime.fromisoformat(row["now"])
    hint = tider.When(day=target.start.date(), rest=target.title) if target else None
    w = tider.read(row["q"], asked, loose=bool(target), hint=hint) if target else \
        read_reminder(row["q"]) if row["sort"] == "paminn" else tider.read(row["q"], asked)
    w.rest += " " + row.get("title", "")
    for r in row["replies"]:
        if WHOLE.search(r):
            w = tider.replace(w, part="", time=None, times=[], left=[], cannot="")
        elif w.span and WHOLE_SPAN.search(r):
            w = tider.replace(w, span="")
        else:
            w = tider.merge(w, tider.read(r, loose=True, hint=tider.replace(w, day=w.day or (hint.day if hint else None))))
    if target:
        answer = move(target, row["q"], w, row["replies"])
        if answer.startswith(("Klart", "Det gick")):
            return kind, answer
        note(answer, ask="when", **row)
        return kind, answer
    return kind, (put if row["sort"] == "kalender_lagg" else put_reminder)(w, row)


def pick(q, rows, many):
    """Which of the listed ones the answer means – [] when it doesn't say."""
    low = q.lower()
    if YES.match(q):
        return rows if len(rows) == 1 else []
    if many and ALL.search(low):
        return rows
    m = re.fullmatch(r"\W*(?:nummer|nr|den)?\s*((?:\d\s*(?:,|och|&)?\s*)+)\W*", low)
    if m:
        got = [int(n) for n in re.findall(r"\d", m.group(1))]
        if all(1 <= n <= len(rows) for n in got) and (many or len(got) == 1):
            return [rows[n - 1] for n in dict.fromkeys(got)]
        return []
    if len(low) < 40:
        for w, n in ORDER.items():
            if re.search(rf"\b{w}\b", low) and (n < len(rows)):
                return [rows[n]]
        w = tider.read(q, loose=True)
        fit = [t for t in rows if (not w.day or t.start.date() == w.day) and (not w.time or t.start.time() == w.time)] if w.found else rows
        said = words(w.rest)
        if said:
            fit, left = choose(said, fit)
            fit = [] if left else fit
        elif not w.found:
            fit = []
        return fit if len(fit) == 1 else []
    return []
