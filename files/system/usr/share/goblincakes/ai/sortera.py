#!/usr/bin/python3
"""Sorteraren – steg 1 av Kakans ombyggnad (16 dec 2026).

The user, after Kakan made up a calendar ("Fixa bilen", "Möte med arkitekten") although she had a lesson against it:
"gå samma väg" as Home Assistant / Rasa – the code does what must be right, the model only reads what the user means
and talks. The question is sorted first; for the calendar and reminders the code reads, adds, checks and reads back
itself, and Kakan never writes a fact about them.

    kind(question)          → "kalender_visa" | "kalender_lagg" | "paminn" | "paminnelser" | "annat"
                              patterns first (0 s); only a question with calendar words that no pattern settles asks
                              the local model, with a locked answer form (JSON schema, ~700 tokens, ~1 s)
    handle(question, …)     → {"answer", "service", "kind", "secs"} or None = the old way (ask() as before)

Before the sorting: a dashboard notice (steg 2, notiser.py) and the computer's health or a fault with a card (steg 3,
felkoll.py). Everything that isn't one of the kinds goes the old way, unchanged. Each sorting is logged on this computer
only (sortering.jsonl, the last KEEP lines) – what kind, how long, which way – to measure the rebuild.
Tried: tools/kakan-prov.py (the fixed everyday questions, before/after) and `python3 sortera.py prov` (the patterns
on the user's old questions, no model).
"""
import datetime as dt
import json
import os
import re
import sys
import time
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))

import desktop  # noqa: E402

LOG = Path(os.environ.get("XDG_DATA_HOME") or Path.home() / ".local/share") / "goblincakes/ai/sortering.jsonl"
KEEP = 500
KINDS = ("kalender_visa", "kalender_lagg", "paminn", "paminnelser", "annat")

# ── The patterns ────────────────────────────────────────────────────────────────

DAY_WORDS = (r"i\s*dag|idag|i\s*kväll|ikväll|i\s*morgon|imorgon|i\s*övermorgon|övermorgon|i\s*veckan|veckan|"
             r"nästa\s+vecka|i\s*helgen|helgen|måndag\w*|tisdag\w*|onsdag\w*|torsdag\w*|fredag\w*|lördag\w*|"
             r"söndag\w*|\d{1,2}\s*(?:e|:e)?\s*(?:jan|feb|mar|apr|maj|jun|jul|aug|sep|okt|nov|dec)\w*|\d{4}-\d{2}-\d{2}")
CAL_HINT = re.compile(rf"\bkalender\w*|\bpåminn\w*|\bpaminn\w*|\binbokat\b|\bbokat\b|\bplanerat\b|\bschema\w*\b|"
                      rf"\b(?:{DAY_WORDS})\b", re.I)
# Not about the calendar even with a day word in it: the weather, the computer, games, sport, money, news
OTHER = re.compile(r"\bväder\w*|\bregn\w*|\bsnö\b|\bgrader\b|\bfel\b|\bfelet\b|\bproblem\w*|\bdator\w*|\buppdater\w*|"
                   r"\bbygg\w*|\bkrasch\w*|\blogg\w*|\bwow\b(?!.{0,40}\b(?:göra|ha för mig)\b)|\bcs2\b|\bmatch\w*|"
                   r"\braid\w*|\bnyckel\w*|\bnhl\b|\bducks\b|\bkronan\b|\bvaluta\w*|\bnyheter\w*|\bpatch\w*|"
                   r"\bspelade\b|\bgjorde\b|\bhände\b|\bvad är det för (?:dag|datum|vecka)\b|\bvilket datum är det\b|"
                   r"\bvad är klockan\b|\bvilken (?:dag|vecka) är det\b", re.I)
REMINDERS_LIST = re.compile(r"\b(?:vilka|mina|visa|lista|har jag (?:några|någon))\b.{0,25}\bpåminnelse\w*|"
                            r"^\s*påminnelser\s*\??\s*$", re.I)
REMIND = re.compile(r"^\W*(?:\w+[,!]?\s+)?(?:kan du\s+|snälla\s+)?påminn\w*\s+(?:mig|oss|mej)\b", re.I)
ADD = re.compile(r"\b(?:lägg|lägga|lagg|skriv|sätt|boka|för)\s+(?:in|upp|till)?\b.{0,120}?"
                 r"(?:\bkalender\w*|\b(?:" + DAY_WORDS + r")\b|\bkl\.?\s*\d|\b\d{1,2}[:.]\d{2}\b)", re.I)
ADD_WORD = re.compile(r"\b(?:lägg|lägga|lagg|boka)\s+(?:in|upp|till)\b|\bboka\b|\bskriv\s+in\b|\bsätt\s+upp\b", re.I)
SHOW = re.compile(r"\bhar jag (?:något|nåt|nånting|någonting|några|mycket|en)\b|\bvad (?:ska|har|står) jag\b|"
                  r"\bvad (?:står|finns|händer) (?:det )?i (?:min |mitt )?kalender\w*|\bvad står det\b|"
                  r"\b(?:inbokat|bokat|planerat)\b|\bmin(?:a)? (?:planer|kalender)\b|\bkalendern\b|"
                  r"\bvad (?:ska jag|jag ska) (?:göra|ha för mig)\b|\bvad jag har (?:inbokat|bokat|planerat|för mig)\b|"
                  r"\bär jag ledig\b|\bledig\b", re.I)


def pattern_kind(question):
    """The kind from the patterns, "annat" when nothing about the calendar is in it, "" = unsure (ask the model)."""
    q = " ".join(question.split())
    if len(q) > 400 or not CAL_HINT.search(q):
        return "annat"
    if REMINDERS_LIST.search(q):
        return "paminnelser"
    if REMIND.search(q):
        return "paminn"
    if ADD_WORD.search(q) and ADD.search(q) and not re.search(r"\blägg\w* in\b.{0,30}\b(?:mod|tillägg|addon|fil)\w*", q, re.I):
        return "kalender_lagg"
    if SHOW.search(q) and not (OTHER.search(q) and not re.search(r"kalender|vad (?:ska jag|jag ska) (?:göra|ha för mig)",
                                                                  q, re.I)):
        return "kalender_visa"
    if OTHER.search(q):
        return "annat"
    return ""


# ── The local model, with a locked answer form ─────────────────────────────────

def weekdays_ahead(today):
    """The next 14 days with their names – a small model counts weekdays badly."""
    return "\n".join(f"- {desktop.WEEKDAYS[d.weekday()]} {d:%Y-%m-%d}" + (" (i dag)" if n == 0 else " (i morgon)"
                                                                             if n == 1 else "")
                     for n, d in ((n, today + dt.timedelta(days=n)) for n in range(14)))


def ask_json(system, user, schema, model=None):
    """One question to the local AI whose answer can only be JSON in the schema's form; None when it couldn't."""
    import goblinai  # noqa: PLC0415
    if goblinai.LOCAL_PAUSED.exists():
        return None
    try:
        # the everyday model always – a build log looks like code and loaded qwen2.5-coder (33 s, gemma out; 16 Dec)
        model = model or goblinai.local_models([{"role": "user", "content": "Hej"}])[0]
        body = {"model": model, "temperature": 0, "reasoning_effort": "none", "max_tokens": 300,
                "messages": [{"role": "system", "content": system}, {"role": "user", "content": user[:800]}],
                "response_format": {"type": "json_schema", "json_schema": {"name": "svar", "schema": schema}}}
        reply = goblinai.request(goblinai.LOCAL, "", "/chat/completions", body, timeout=60)
        text = reply["choices"][0]["message"]["content"] or ""
        return json.loads(text[text.find("{"):text.rfind("}") + 1])
    except Exception:  # noqa: BLE001 – the old way then
        return None


SORT_PROMPT = """Du sorterar en fråga till en hjälpare. Svara bara med JSON.
sort:
- "kalender_visa": användaren vill veta vad som står i sin kalender (en dag, veckan, när något är)
- "kalender_lagg": användaren vill lägga in en händelse i kalendern
- "paminn": användaren vill bli påmind om något vid en tid
- "paminnelser": användaren vill se eller ta bort sina påminnelser
- "annat": allt annat (väder, spel, datorn, sport, nyheter, frågor om fakta, prat)"""
SORT_SCHEMA = {"type": "object", "properties": {"sort": {"type": "string", "enum": list(KINDS)}},
               "required": ["sort"]}


def kind(question, model=None):
    """(kind, how) – how = "mönster" or "modell"."""
    found = pattern_kind(question)
    if found:
        return found, "mönster"
    got = ask_json(SORT_PROMPT, question, SORT_SCHEMA, model)
    sort = (got or {}).get("sort")
    return (sort if sort in KINDS else "annat"), "modell"


# ── Visa: which days ────────────────────────────────────────────────────────────

def days_asked(question, today=None):
    """(first, last, words) – the days the question is about; the coming 7 days when it says none."""
    today = today or dt.date.today()
    q = question.lower()
    if re.search(r"\bi\s*övermorgon\b|\bövermorgon\b", q):
        d = today + dt.timedelta(days=2)
        return d, d, "i övermorgon"
    if re.search(r"\bi\s*morgon\b|\bimorgon\b", q):
        d = today + dt.timedelta(days=1)
        return d, d, "i morgon"
    if re.search(r"\bi\s*dag\b|\bidag\b|\bi\s*kväll\b|\bikväll\b", q):
        return today, today, "i dag"
    if re.search(r"\bnästa\s+vecka\b", q):
        first = today + dt.timedelta(days=(7 - today.weekday()))
        return first, first + dt.timedelta(days=6), "nästa vecka"
    if re.search(r"\bhelgen\b", q):
        sat = today + dt.timedelta(days=(5 - today.weekday()) % 7) if today.weekday() < 5 else today
        return sat, today + dt.timedelta(days=6 - today.weekday()), "i helgen"
    if re.search(r"\bveckan\b", q):
        return today, today + dt.timedelta(days=6), "den närmaste veckan"
    for n, name in enumerate(desktop.WEEKDAYS):
        if re.search(rf"\b{name}", q):
            d = today + dt.timedelta(days=(n - today.weekday()) % 7)
            return d, d, f"på {name}"
    m = re.search(r"\b(\d{1,2})\s*(?:e|:e)?\s*(" + "|".join(desktop.MONTHS) + r")\w*", q) or \
        re.search(r"\b(\d{4}-\d{2}-\d{2})\b", q)
    if m:
        when, _ = desktop.parse_when(m.group(0))
        if when is not None:
            return when.date(), when.date(), f"den {when.day} {desktop.MONTHS[when.month - 1]}"
    return today, today + dt.timedelta(days=6), "den närmaste veckan"


def day_name(d, today):
    if d == today:
        return "I dag"
    if d == today + dt.timedelta(days=1):
        return "I morgon"
    return f"{desktop.WEEKDAYS[d.weekday()].capitalize()} {d.day} {desktop.MONTHS[d.month - 1]}"


def show(question, today=None):
    """The answer to "har jag något i morgon?" – written here from the calendar, never by the model."""
    today = today or dt.date.today()
    first, last, words = days_asked(question, today)
    try:
        found = desktop.cal_between(first, last)
    except OSError:
        return "Jag hittar ingen kalender – öppna Merkuro en gång, så skapas den."
    if not found:
        return f"Inget i kalendern {words}." if first == last or words != "den närmaste veckan" else \
            "Inget i kalendern den närmaste veckan."
    lines = []
    one_day = first == last
    for start, all_day, title, before, repeats in found:
        when = ("hela dagen" if all_day else f"kl {start:%H:%M}") if one_day else \
            f"{day_name(start.date(), today)}" + ("" if all_day else f" kl {start:%H:%M}")
        lines.append(f"- **{when}:** {title}" + (" (upprepas)" if repeats else "")
                     + (f" – påminnelse {desktop._fmt_before(before)}" if before is not None else ""))
    head = f"Det här står i kalendern {words}:" if not (first == last and words.startswith(("i ", "på ", "den "))) \
        else f"{words[0].upper() + words[1:]} har du:"
    return head + "\n" + "\n".join(lines)


# ── Lägg in: the model reads the words, the code decides ───────────────────────

ADD_PROMPT = """Du läser vad användaren vill lägga in i kalendern. Svara bara med JSON.
- titel: vad händelsen heter, kort, med plats om den sägs ("Julbord i Väderstad", "Tandläkaren"). Inte "påminn mig".
- nar: dag och tid så som användaren skrev dem ("fredag kl 14", "17 dec 18:30", "imorgon"). Tomt om ingen dag sägs.
- paminnelse: hur långt innan användaren vill bli påmind, så som det skrevs ("en timme", "1 dag", "30 min").
  Tomt om inget sägs.
Hitta inte på något som inte står i texten. I dag är {today}. De närmaste dagarna:
{days}"""
ADD_SCHEMA = {"type": "object", "properties": {"titel": {"type": "string"}, "nar": {"type": "string"},
                                               "paminnelse": {"type": "string"}},
              "required": ["titel", "nar", "paminnelse"]}

REMIND_PROMPT = """Du läser en påminnelse användaren vill ha. Svara bara med JSON.
- vad: vad påminnelsen ska säga, kort ("pizzan", "ring tandläkaren"). Inte "påminn mig".
- nar: när, så som användaren skrev det ("om 20 minuter", "19:45", "imorgon kl 8"). Tomt om inget sägs.
I dag är {today}."""
REMIND_SCHEMA = {"type": "object", "properties": {"vad": {"type": "string"}, "nar": {"type": "string"}},
                 "required": ["vad", "nar"]}

BEFORE_IN_Q = re.compile(r"påminn\w*(?:\s+mig|\s+oss)?\s+(?P<b>(?:\d+|en|ett|en halv)\s*(?:min\w*|h|timm\w*|tim|dag\w*|"
                         r"vecka|veckor))\s+(?:innan|före|i förväg)|(?P<d>dagen|kvällen) (?:innan|före)", re.I)


ORDINALS = {w: n for n, w in enumerate(
    "första andra tredje fjärde femte sjätte sjunde åttonde nionde tionde elfte tolfte trettonde fjortonde femtonde "
    "sextonde sjuttonde artonde nittonde tjugonde".split(), 1)}
ORDINALS |= {f"tjugo{w}": 20 + n for w, n in list(ORDINALS.items())[:9]} | {"trettionde": 30, "trettioförsta": 31}


def normalize(text):
    """"den fjärde november" → "den 4 november", "17:de december"/"17:e" → "17 december", "klockan" → "kl"."""
    text = re.sub(r"\b(" + "|".join(sorted(ORDINALS, key=len, reverse=True)) + r")\b",
                  lambda m: str(ORDINALS[m.group(1).lower()]), text, flags=re.I)
    text = re.sub(r"\b(\d{1,2})(?::?d?e)\b", r"\1", text)
    return re.sub(r"\bklockan\b", "kl", text, flags=re.I)


def own_words(said, question):
    """The numbers and day/month words in the model's `said` are in the question too (she can't make up a time)."""
    q, said = normalize(question).lower(), normalize(said)
    for tok in re.findall(r"\d+|[a-zåäö]+", said.lower()):
        if tok.isdigit():
            if tok.lstrip("0") not in re.findall(r"\d+", q) and tok not in re.findall(r"\d+", q):
                return False
        elif any(tok.startswith(w[:3]) for w in desktop.WEEKDAYS + desktop.MONTHS) and len(tok) >= 3 \
                and tok[:3] not in q:
            return False
    return True


def when_from(question, said):
    """(datetime, all_day) – the model's words when they are the user's own and can be read; else the question's."""
    if said and own_words(said, question):
        when, all_day = desktop.parse_when(normalize(said))
        if when is not None:
            return when, all_day
    rest = BEFORE_IN_Q.sub(" ", normalize(question))  # "påminn mig 2 timmar innan" isn't the time
    return desktop.parse_when(rest)


def before_from(question, said):
    """Minutes before, or None. 'dagen innan' = 1 day."""
    m = BEFORE_IN_Q.search(question)
    if m and m.group("d"):
        return 1440 if m.group("d").lower() == "dagen" else None
    if m:
        return desktop.parse_before(m.group("b"))
    if said and own_words(said, question):
        return desktop.parse_before(said)
    if re.search(r"\bpåminn\w*\b", question, re.I):  # "påminn mig" without how long: one hour
        return 60
    return None


def add_card(question, model=None, today=None):
    """(answer text with a ```kalenderkort, or a question back) – nothing is added before Tillåt."""
    today = today or dt.date.today()
    got = ask_json(ADD_PROMPT.format(today=f"{desktop.WEEKDAYS[today.weekday()]} {today:%Y-%m-%d}",
                                     days=weekdays_ahead(today)), question, ADD_SCHEMA, model)
    if got is None:
        return None
    title = " ".join(str(got.get("titel", "")).split()).strip(" .")[:200]
    title = re.sub(r"^(?:att\s+jag\s+ska\s+|att\s+)", "", title, flags=re.I)
    title = title[:1].upper() + title[1:]
    when, all_day = when_from(question, str(got.get("nar", "")))
    if not title:
        return "Vad ska händelsen heta? Skriv t.ex. *Lägg in tandläkaren på fredag kl 14*."
    if when is None:
        return f"När är **{title}**? Säg en dag (och gärna en tid), t.ex. *på fredag kl 14*."
    if when.date() < today or (not all_day and when < dt.datetime.now()):
        return f"{desktop._fmt_when(when, all_day).capitalize()} har redan varit – vilken dag menar du?"
    before = before_from(question, str(got.get("paminnelse", "")))
    try:  # the same event already there: said above the card, so it isn't added twice by mistake
        same = [e for e in desktop.cal_between(when.date(), when.date())
                if e[2].lower() == title.lower() and (all_day or e[1] or e[0] == when)]
    except OSError:
        same = []
    card = {"title": title, "day": f"{when:%Y-%m-%d}", "time": "" if all_day else f"{when:%H:%M}",
            "before": before or 0, "when": desktop._fmt_when(when, all_day)}
    note = (f"**Obs:** \"{title}\" står redan i kalendern {desktop._fmt_when(when, all_day)}.\n\n" if same else "")
    return note + f"```kalenderkort\n{json.dumps(card, ensure_ascii=False)}\n```"


def remind_now(question, model=None, conversation=""):
    """Adds a reminder at once (Ångra on the line, like before) – the text says only what the code did."""
    import reminders  # noqa: PLC0415
    today = dt.date.today()
    got = ask_json(REMIND_PROMPT.format(today=f"{desktop.WEEKDAYS[today.weekday()]} {today:%Y-%m-%d}"),
                   question, REMIND_SCHEMA, model)
    if got is None:
        return None
    what = " ".join(str(got.get("vad", "")).split()).strip(" .")[:300]
    what = re.sub(r"^(?:om\s+att\s+|att\s+|om\s+)", "", what, flags=re.I)
    said = str(got.get("nar", "")).strip()
    when = reminders.parse_at(said) if said and own_words(said, question) else None
    if when is None:
        m = re.search(r"\b(?:om|efter)\s+(?:\d+(?:[.,]\d+)?|en|ett|en halv)\s*(?:min\w*|h|timm\w*|tim|dag\w*)\b|"
                      r"\b(?:kl\.?\s*)?\d{1,2}[:.]\d{2}\b|\b(?:i\s*morgon|imorgon|i\s*kväll|ikväll|"
                      r"måndag|tisdag|onsdag|torsdag|fredag|lördag|söndag)\b(?:\s+(?:kl\.?\s*)?\d{1,2}(?:[:.]\d{2})?)?",
                      question, re.I)
        when = reminders.parse_at(m.group(0)) if m else None
    if not what:
        return "Vad ska jag påminna dig om?"
    if when is None:
        return f"När ska jag påminna dig om {what}? T.ex. *om 20 minuter* eller *kl 19:45*."
    said = reminders.remind(f"{when:%Y-%m-%d %H:%M} ; {what}", conversation)
    if not said.startswith("Påminner"):
        return f"Det gick inte: {said}"
    return said.replace("Påminner dig", "Klart – jag påminner dig", 1)


def reminders_list():
    import reminders  # noqa: PLC0415
    now = time.time()
    items = sorted((i for i in reminders.load() if i.get("kind") == "tid" and i.get("at", 0) > now),
                   key=lambda i: i["at"])
    if not items:
        return "Du har inga påminnelser."
    return "Dina påminnelser:\n" + "\n".join(f"- **{reminders._fmt(dt.datetime.fromtimestamp(i['at']))}:** {i['text']}"
                                            for i in items)


# ── The whole way ───────────────────────────────────────────────────────────────

def log(entry):
    try:
        LOG.parent.mkdir(parents=True, exist_ok=True)
        lines = LOG.read_text().splitlines()[-(KEEP - 1):] if LOG.exists() else []
        LOG.write_text("\n".join(lines + [json.dumps(entry, ensure_ascii=False)]) + "\n")
    except OSError:
        pass


ASKED_REMIND = re.compile(r"^När ska jag påminna dig om (.+?)\? ")
ASKED_WHEN = re.compile(r"^När är \*\*(.+?)\*\*\? ")


def follow_up(question, before):
    """"om 10 min" after her "När ska jag påminna dig om pizzan?" → (kind, the whole wish), else None."""
    before = (before or "").strip()
    m = ASKED_REMIND.match(before)
    if m and len(question) < 80:
        return "paminn", f"Påminn mig om {m.group(1)} {question}"
    m = ASKED_WHEN.match(before)
    if m and len(question) < 80:
        return "kalender_lagg", f"Lägg in {m.group(1)} {question}"
    return None


def handle(question, model=None, conversation="", before=""):
    """The answer for the four kinds, or None = the old way. before = her last answer in the chat (a follow-up to
    her own question back). Never raises."""
    started = time.time()
    import notiser  # noqa: PLC0415 – steg 2: a notice pressed in the dashboard (or its Byggen button)
    if notiser.NOTICE.match(question) or notiser.BUILD_BUTTON.match(question.strip()):
        got = notiser.handle(question, model)
        secs = round(time.time() - started, 2)
        log({"t": dt.datetime.now().strftime("%Y-%m-%d %H:%M:%S"), "q": question[:200],
             "sort": f"notis_{got['kind']}" if got else "notis", "hur": "mönster", "väg": "ny" if got else "gamla",
             "sek": secs})
        return {"answer": got["answer"], "kind": "notis", "notice": got["kind"], "explained": got["explained"],
                "secs": secs} if got else None
    import felkoll  # noqa: PLC0415 – steg 3: the computer's health and the fault cards (Discord, GoblinRecorder)
    check = felkoll.kind(question)
    if check:
        got = felkoll.handle(question, model)
        secs = round(time.time() - started, 2)
        log({"t": dt.datetime.now().strftime("%Y-%m-%d %H:%M:%S"), "q": question[:200], "sort": check, "hur": "mönster",
             "väg": "ny" if got else "gamla", "sek": secs})
        return {"answer": got["answer"], "kind": "dator", "check": got["kind"], "explained": got["explained"],
                "secs": secs} if got else None
    try:
        again = follow_up(question, before)
        if again:
            (found, question), how = again, "följdsvar"
        else:
            found, how = kind(question, model)
        answer = None
        if found == "kalender_visa":
            answer = show(question) + "\n\n**Hämtat från:** kalendern"
        elif found == "kalender_lagg":
            answer = add_card(question, model)
            if answer and "```kalenderkort" in answer:
                answer = "Stämmer det här? Inget läggs in förrän du trycker **Lägg in**.\n\n" + answer
        elif found == "paminn":
            answer = remind_now(question, model, conversation)
        elif found == "paminnelser" and not re.search(r"\b(?:ta bort|radera|stryk)\b", question, re.I):
            answer = reminders_list() + "\n\n**Hämtat från:** dina påminnelser"
    except Exception as e:  # noqa: BLE001 – the old way then, and the log says why
        found, how, answer = "fel", f"{type(e).__name__}: {e}"[:200], None
    secs = round(time.time() - started, 2)
    log({"t": dt.datetime.now().strftime("%Y-%m-%d %H:%M:%S"), "q": question[:200], "sort": found, "hur": how,
         "väg": "ny" if answer else "gamla", "sek": secs})
    if not answer:
        return None
    return {"answer": answer, "kind": found, "secs": secs}


if __name__ == "__main__":
    if sys.argv[1:2] == ["prov"]:  # the patterns on the user's old questions – no model
        hist = Path(os.environ.get("XDG_DATA_HOME") or Path.home() / ".local/share") / "goblincakes/ai/historik.json"
        for q in json.loads(hist.read_text()):
            k = pattern_kind(q)
            if k != "annat":
                print(f"{k or 'OSÄKER':14} {' '.join(q.split())[:110]}")
    elif sys.argv[1:2] == ["sort"]:
        print(kind(" ".join(sys.argv[2:])))
    elif sys.argv[1:]:
        print(json.dumps(handle(" ".join(sys.argv[1:])), ensure_ascii=False, indent=1))
