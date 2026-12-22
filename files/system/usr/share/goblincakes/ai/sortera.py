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

import agenda  # noqa: E402
import tider  # noqa: E402

LOG = Path(os.environ.get("XDG_DATA_HOME") or Path.home() / ".local/share") / "goblincakes/ai/sortering.jsonl"
KEEP = 500
CHANGES = {"kalender_bort", "kalender_flytta"}  # done by agenda.change – the calendar and the reminders
KINDS = ("kalender_visa", "kalender_lagg", "paminn", "paminnelser", "annat")

# ── The patterns ────────────────────────────────────────────────────────────────

DAY_WORDS = (r"i\s*dag|idag|i\s*kväll|ikväll|i\s*morgon|imorgon|i\s*övermorgon|övermorgon|i\s*veckan|veckan|"
             r"nästa\s+vecka|i\s*helgen|helgen|måndag\w*|tisdag\w*|onsdag\w*|torsdag\w*|fredag\w*|lördag\w*|"
             r"söndag\w*|\d{1,2}\s*(?:e|:e)?\s*(?:jan|feb|mar|apr|maj|jun|jul|aug|sep|okt|nov|dec)\w*|\d{4}-\d{2}-\d{2}")
CAL_HINT = re.compile(rf"\bkalender\w*|\bpåminn\w*|\bpaminn\w*|\binbokat\b|\bbokat\b|\bplanerat\b|\bschema\w*\b|"
                      rf"\b(?:{DAY_WORDS})\b", re.I)
# Not about the calendar even with a day word in it: the weather, the computer, games, sport, money, news
OTHER = re.compile(r"\bväder\w*|\bvädret\b|\bregn\w*|\bsnö\b|\bgrader\b|\bfel\b|\bfelet\b|\bproblem\w*|\bdator\w*|\buppdater\w*|"
                   r"\bbygg\w*|\bkrasch\w*|\blogg\w*|\bwow\b(?!.{0,40}\b(?:göra|ha för mig)\b)|\bcs2\b|\bmatch\w*|"
                   r"\braid\w*|\bnyckel\w*|\bnhl\b|\bducks\b|\bkronan\b|\bvaluta\w*|\bnyheter\w*|\bpatch\w*|"
                   r"\bköp\w*|\bhandla\b|\blaga\b|\bäta\b|\bmejl\w*|\bmail\w*|\bspel\b|\bspelet\b|\bfilm\w*|\bserie\w*|"
                   r"\brecept\w*|\bspelade\b|\bgjorde\b|\bhände\b|\bvad är det för (?:dag|datum|vecka)\b|\bvilket datum är det\b|"
                   r"\bvad är klockan\b|\bvilken (?:dag|vecka) är det\b", re.I)
REMINDERS_LIST = re.compile(r"\b(?:vilka|mina|visa|lista|har jag (?:några|någon))\b.{0,25}\bpåminnelse\w*|"
                            r"^\s*påminnelser\s*\??\s*$", re.I)
REMIND = re.compile(r"^\W*(?:\w+[,!]?\s+)?(?:(?:kan|skulle|vill)\s+du\s+|snälla\s+)*påminn\w*\s+(?:mig|oss|mej)\b|"
                    r"^\W*(?:sätt|lägg in|skapa|gör|ställ)\s+(?:in\s+|upp\s+)?en\s+påminnelse\b", re.I)
ADD_WORD = re.compile(r"\b(?:lägg|lägga|lagg|boka)\s+(?:in|upp|till)\b|\bboka\b|\bskriv\s+in\b|\bsätt\s+upp\b", re.I)
# Said straight out – put in at once. "Boka biljetter till matchen på lördag" may be something else: a card asks
SURE_ADD = re.compile(r"\bkalender\w*|\b(?:lägg|lägga|lagg|boka|skriv|för)\s+(?:gärna\s+|då\s+)?in\b", re.I)
LISTS = re.compile(r"\b(?:inköps|handlings|handel|att[- ]göra|att[- ]gör|önske|spel|låt)\w*list\w*|\btodo\w*", re.I)
SHOW = re.compile(r"\bhar jag (?:något|nåt|nånting|någonting|några|mycket|en)\b|\bvad (?:ska|har|står) jag\b|"
                  r"\bvad (?:står|finns|händer) (?:det )?i (?:min |mitt )?kalender\w*|\bvad står det\b|"
                  r"\b(?:inbokat|bokat|planerat)\b|\bmin(?:a)? (?:planer|kalender)\b|\bkalendern\b|"
                  r"\bvad (?:ska jag|jag ska) (?:göra|ha för mig)\b|\bvad jag har (?:inbokat|bokat|planerat|för mig)\b|"
                  r"\bvad gör jag\b|\bär jag ledig\b|\bledig\b", re.I)


def pattern_kind(question):
    """The kind from the patterns, "annat" when nothing about the calendar is in it, "" = unsure (ask the model)."""
    q = " ".join(question.split())
    timed = len(q) <= 400 and bool(ADD_WORD.search(q) or SHOW.search(q)) and tider.read(q).found  # "på julafton", "den 5:e", "halv åtta"
    if len(q) > 400 or not (timed or CAL_HINT.search(q)) or (LISTS.search(q) and not re.search(r"kalender|\bpåminn", q, re.I)):
        return "annat"
    if REMINDERS_LIST.search(q):
        return "paminnelser"
    if REMIND.search(q):
        return "paminn"
    if ADD_WORD.search(q) and (timed or agenda.CALENDAR.search(q)) and not re.search(r"\blägg\w* in\b.{0,30}\b(?:mod|tillägg|addon|fil)\w*", q, re.I):
        return "kalender_lagg"
    if SHOW.search(q) and not (OTHER.search(q) and not re.search(r"kalender|vad (?:ska jag|jag ska) (?:göra|ha för mig)",
                                                                  q, re.I)):
        return "kalender_visa"
    if OTHER.search(q):
        return "annat"
    return ""


# ── The local model, with a locked answer form ─────────────────────────────────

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


# ── The whole way ───────────────────────────────────────────────────────────────

def log(entry):
    try:
        LOG.parent.mkdir(parents=True, exist_ok=True)
        lines = LOG.read_text().splitlines()[-(KEEP - 1):] if LOG.exists() else []
        LOG.write_text("\n".join(lines + [json.dumps(entry, ensure_ascii=False)]) + "\n")
    except OSError:
        pass


def handle(question, model=None, conversation="", before=""):
    """The answer for the calendar and reminder kinds, or None = the old way. before = her last answer in the chat (a follow-up to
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
        again = agenda.reply(question, before, model)
        answer = again[1] if again else agenda.change(question, before)
        if again:
            found, how = again[0], "följdsvar"
        elif answer:
            found, how = "kalender_" + ("bort" if agenda.REMOVE.search(question) else "flytta"), "mönster"
        else:
            found, how = kind(question, model)
        if answer:
            pass
        elif found == "kalender_visa":
            answer = agenda.show(question) + "\n\n**Hämtat från:** kalendern"
        elif found == "kalender_lagg" and how == "modell" and (agenda.REMOVE.search(question) or agenda.MOVE.search(question)):
            # "avboka tandläkaren" when there is none: say so – not a card that puts it in (22 Dec)
            answer = agenda.change(question, before, sure=True)
        elif found == "kalender_lagg":
            answer = agenda.add(question, model, sure=how == "mönster" and bool(SURE_ADD.search(question)))
        elif found == "paminn":
            answer = agenda.remind(question, model)
        elif found == "paminnelser" and not agenda.REMOVE.search(question):
            answer = agenda.reminders_list() + "\n\n**Hämtat från:** dina påminnelser"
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
