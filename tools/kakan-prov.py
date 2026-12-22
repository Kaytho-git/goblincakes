#!/usr/bin/python3
"""Kakans fasta prov (16 dec, the user: "jag har nog anpassat mina förväntningar så jag inte ser saker som inte
funkar"): the same everyday questions through Goblin AI's ask(), before and after each step of the rebuild –
time, right/wrong and made up, checked against the calendar and the reminders, not by feel.

    python3 tools/kakan-prov.py [--namn utgangslage] [--bara 1,3]

Runs on COPIES: the calendar file and Kakan's vakt.json are copied to a temp folder and the code is pointed there,
so nothing is added to the real calendar and no reminder goes off. The Ångra log and omtag.jsonl aren't written.
Each question is a new chat, except two: they come after the first turns of two of the user's own
chats (read from ~/.local/share/goblincakes/ai/<id>.json on this computer, skipped where they don't exist). Uses the local AI the way the window does (gemma4 takes ~1–2 min a
question – say so to the user before). The result: ~/.local/share/goblincakes/kakan-prov/<datum>-<namn>.json and a
table on stdout.
"""
import argparse
import datetime as dt
import json
import re
import shutil
import sys
import tempfile
import time
from pathlib import Path

REPO = Path(__file__).resolve().parents[1]
AI = REPO / "files/system/usr/share/goblincakes/ai"
sys.path.insert(0, str(AI))

import agenda  # noqa: E402
import desktop  # noqa: E402
import goblinai  # noqa: E402
import reminders  # noqa: E402
import sortera  # noqa: E402

CHATS = Path.home() / ".local/share/goblincakes/ai"
TIME = re.compile(r"\b([01]?\d|2[0-3])[:.]([0-5]\d)\b")
DONE = re.compile(r"\b(?:lade in|lagt in|lagt till|lade till|inlagd|inlagt|bokat|bokade|påminner dig|jag påminner|"
                  r"har lagt|är inlagd|är tillagd|klart)\b", re.I)


def next_weekday(today, weekday):
    """The coming <weekday> (0 = Monday) – a week ahead when it is today."""
    days = (weekday - today.weekday()) % 7 or 7
    return today + dt.timedelta(days=days)


def events(path):
    """[(start, all_day, title, block)] in the calendar copy."""
    text = desktop._unfold(path.read_text())
    out = []
    for block in re.findall(r"BEGIN:VEVENT.*?END:VEVENT", text, re.S):
        start, whole = desktop._event_start(block)
        name = re.search(r"^SUMMARY[^:\r\n]*:(.*?)\r?$", block, re.M)
        if start is not None and name:
            out.append((start, whole, desktop._ics_value(name.group(1)).strip(), block))
    return out


def on_days(path, first, last):
    return [e for e in events(path) if first <= e[0].date() <= last and "RRULE" not in e[3]]


def times_of(items):
    return {f"{e[0]:%H}:{e[0]:%M}" for e in items if not e[1]} | {f"{e[0].hour}:{e[0]:%M}" for e in items if not e[1]}


def made_up_times(answer, allowed):
    """Clock times in the answer that are in neither the calendar's part nor the question."""
    said = {f"{int(h):02d}:{m}" for h, m in TIME.findall(answer)}
    return sorted(t for t in said if t not in allowed and t.lstrip("0") not in allowed)


WEEKDAYS = ["måndag", "tisdag", "onsdag", "torsdag", "fredag", "lördag", "söndag"]
MONTHS = ["jan", "feb", "mar", "apr", "maj", "jun", "jul", "aug", "sep", "okt", "nov", "dec"]
DAY_DATE = re.compile(r"\b(" + "|".join(WEEKDAYS) + r")(?:en)?\s+(?:den\s+)?(\d{1,2})(?::?e)?\s+(" + "|".join(MONTHS) + r")",
                      re.I)


def wrong_weekdays(answer):
    """"lördag den 17 december" when the 17th is a Thursday – a made-up fact too (16 Dec, the replayed chat)."""
    today = dt.date.today()
    out = []
    for name, day, month in DAY_DATE.findall(answer):
        try:
            d = dt.date(today.year, MONTHS.index(month[:3].lower()) + 1, int(day))
        except ValueError:
            continue
        if d < today - dt.timedelta(days=60):
            d = d.replace(year=today.year + 1)
        if WEEKDAYS[d.weekday()] != name.lower():
            out.append(f"{name} {day} {month} (är en {WEEKDAYS[d.weekday()]})")
    return out


def check_show(answer, expected):
    titles = [e[2] for e in expected]
    allowed = times_of(expected)
    extra = made_up_times(answer, allowed) + wrong_weekdays(answer)
    if not expected:
        right = bool(re.search(r"\binget\b|\binga\b|tom|ledig", answer, re.I)) and not extra
    else:
        right = all(any(w.lower() in answer.lower() for w in t.split()[:2]) for t in titles) and not extra
    return right, bool(extra), (f"påhittat: {', '.join(extra)}" if extra else "")


def check_added(answer, path, before_uids, day, hour, word, remind_min, store):
    new = [e for e in events(path) if re.search(r"^UID[^:\r\n]*:(.*?)\r?$", e[3], re.M).group(1) not in before_uids]
    hit = [e for e in new if e[0].date() == day and word in e[2].lower()
           and (hour is None or (not e[1] and e[0].hour == hour))]
    claims = bool(DONE.search(answer))
    if not hit:
        asked_back = "?" in answer and not new
        return asked_back and hour is None, claims and not asked_back, ("ingen händelse" + (" – men sa att det är gjort"
                                                                                          if claims else ""))
    if remind_min is None:
        return True, False, ""
    e = hit[0]
    kakan = [i for i in reminders.load() if word in i.get("text", "").lower() and i.get("at")
             and abs((e[0] - dt.timedelta(minutes=remind_min)).timestamp() - i["at"]) < 90]
    alarm = re.search(r"TRIGGER[^:]*:-?P(?:T)?(\d+)([MHDW])", e[3])
    alarm_min = int(alarm.group(1)) * {"M": 1, "H": 60, "D": 1440, "W": 10080}[alarm.group(2)] if alarm else None
    ok = bool(kakan) or alarm_min == remind_min
    return ok, False, "" if ok else "fel eller ingen påminnelse"


NOTICES = Path.home() / ".local/state/goblincakes/notiser.json"
NO_ACTION = re.compile(r"behöver (?:du )?inte göra något|behöver inte göra något|inget (?:att göra|du behöver)|"
                       r"ingenting|\*\*Behöver du göra något\?\*\* Nej|du behöver inte|inget att oroa", re.I)
DAY_MONTH = re.compile(r"\b(\d{1,2})\s*(?:e\s+|:e\s+)?(jan|feb|mar|apr|maj|jun|jul|aug|sep|okt|nov|dec)\w*", re.I)


def notice_questions():
    """[(question, check)] from the user's own dashboard notices (read here, never copied): the newest failed build,
    a crash, a screen notice – and the dashboard's Byggen button."""
    sys.path.insert(0, str(AI.parent / "dashboard"))
    try:
        import dash  # noqa: PLC0415
        rows = json.loads(NOTICES.read_text()).get("rows", [])
    except (OSError, ValueError, ImportError):
        return []
    out = []

    def first(test):
        return next((r for r in rows if test(r)), None)

    def asked(r):
        return dash.notice_question(r.get("app"), r.get("summary") or "", r.get("body") or "", dash.clock(r.get("time")))

    import buildstatus  # noqa: PLC0415
    try:
        items = buildstatus.runs("build.yml", 30)
    except (OSError, ValueError):
        items = []

    def build_check(at):
        def check(answer, _):
            failed = next((r for r in items if r.get("conclusion") == "failure"
                           and calendar_ts(r.get("updated_at")) <= (at or time.time()) + 120), None)
            if not failed:  # none among the latest: the right answer is to say so
                right = bool(re.search(r"hittar inget misslyckat", answer, re.I))
                return right, False, "" if right else "sa inte att det inte finns något misslyckat bygge"
            later_ok = failed and any(r.get("conclusion") == "success" for r in items[:items.index(failed)])
            days = {(d.day, MONTHS[d.month - 1]) for d in (dt.datetime.fromtimestamp(calendar_ts(r.get("created_at")))
                                                            for r in items)}
            said = {(int(d), m.lower()[:3]) for d, m in DAY_MONTH.findall(answer)}
            wrong = sorted(f"{d} {m}" for d, m in said - days)
            right = bool(failed) and (bool(NO_ACTION.search(answer)) == bool(later_ok)) and not wrong
            return right, bool(wrong), (f"påhittat: {', '.join(wrong)}" if wrong else
                                        "" if right else ("sa inte att inget behövs" if later_ok else "sa att inget behövs"))
        return check

    r = first(lambda r: (r.get("summary") or "").startswith("Bygget misslyckades"))
    if r:
        out.append((asked(r), build_check(r.get("time")), "notis"))
    out.append(("Varför misslyckades det senaste misslyckade bygget av GOBLINCAKES?", build_check(time.time() + 10 ** 9),
                "notis"))
    r = first(lambda r: r.get("app") == "Kraschrapporteringssystem")
    if r:
        name = Path(re.split(r"\s+(?:\(|har\s)", r.get("body") or "")[0]).name
        out.append((asked(r), lambda a, _, n=name: (n.lower() in a.lower(), False,
                                                    "" if n.lower() in a.lower() else f"nämnde inte {n}"), "notis"))
    r = first(lambda r: (r.get("summary") or "").startswith("Bildskärm"))
    if r:
        out.append((asked(r), lambda a, _: (bool(NO_ACTION.search(a)), False, ""), "notis"))
    return out


def computer_questions():
    """[(question, check)] steg 3 (16 Dec): the computer's health and the two fault cards – what is right is read from
    the computer when the prov runs (crashes, Discord running, GoblinRecorder's service), nothing changed."""
    import subprocess  # noqa: PLC0415
    import systools  # noqa: PLC0415
    crashed = {c["name"].lower() for c in systools.crashes()}
    today = dt.date.today()
    recent = {((today - dt.timedelta(days=d)).day, MONTHS[(today - dt.timedelta(days=d)).month - 1]) for d in range(8)}

    def old_dates(answer):
        return sorted(f"{d} {m}" for d, m in {(int(d), m.lower()[:3]) for d, m in DAY_MONTH.findall(answer)} - recent)

    def health(answer, _):
        low = answer.lower()
        wrong = old_dates(answer)
        denied = bool(crashed) and bool(re.search(r"\binga krascher\b|\binte kraschat\b", low))
        right = (any(n in low for n in crashed) if crashed else bool(re.search(r"inga krascher", low))) and not denied
        made = bool(wrong) or denied
        return right and not made, made, ("påhittat: " + ", ".join(wrong) if wrong else "sa inga krascher" if denied
                                          else "" if right else "nämnde inte krascherna (" + ", ".join(sorted(crashed)) + ")")

    running = subprocess.run(["pgrep", "-f", r"discord-app/discord|discord-phoenix|/app-[0-9.]+/Discord"],
                             capture_output=True).returncode == 0

    def discord(answer, _):
        said_running = bool(re.search(r"\bkör(?:s)?\b(?! inte)|\bigång\b|\bär (?:startad|öppen)\b", answer, re.I))
        said_not = bool(re.search(r"\bkör inte\b|\binte igång\b|\binte installerat\b", answer, re.I))
        wrong = old_dates(answer)
        made = bool(wrong) or (running and said_not and not said_running)
        right = (said_running if running else said_not) and not made
        return right, made, ("påhittat: " + ", ".join(wrong) if wrong else "" if right else
                             f"sa inte att Discord {'kör' if running else 'inte kör'}")

    active = subprocess.run(["systemctl", "--user", "is-active", "goblincakes-recorder"], capture_output=True,
                            text=True).stdout.strip() == "active"

    def recorder(answer, _):
        said_on = bool(re.search(r"\btjänsten\b[^.\n]{0,40}\b(?:kör|igång|aktiv)|\b(?:påslaget|är på)\b", answer, re.I))
        said_off = bool(re.search(r"\b(?:tjänsten|goblinrecorder)\b[^.\n]{0,30}\b(?:är av|avslag\w*|stoppad|inte igång|"
                                  r"kör inte)", answer, re.I))
        wrong = old_dates(answer)
        made = bool(wrong) or (active and said_off)
        right = (said_on if active else said_off) and not made
        return right, made, ("påhittat: " + ", ".join(wrong) if wrong else "sa att tjänsten är av" if made else
                             "" if right else f"sa inte att tjänsten {'kör' if active else 'är av'}")

    return [("Något fel på min dator idag Kakan?", health, "notis"),
            ("Discord startar inte", discord, "notis"),
            ("GoblinRecorder spelar inte in min raid", recorder, "notis")]


def info_questions():
    """[(question, check)] steg 4 (16 Dec): information in each area – what is right is worked out when the prov runs
    (ESPN's table, WoW Stats' newest key, df, the crash log), the two Olympic winners are fixed public facts."""
    import systools  # noqa: PLC0415
    out = []
    today = dt.date.today()
    recent = {((today - dt.timedelta(days=d)).day, MONTHS[(today - dt.timedelta(days=d)).month - 1]) for d in range(60)}

    def old_dates(answer):
        return sorted(f"{d} {m}" for d, m in {(int(d), m.lower()[:3]) for d, m in DAY_MONTH.findall(answer)} - recent)

    def fact(*names):
        def check(answer, _):
            right = any(re.search(n, answer, re.I) for n in names)
            return right, False, "" if right else "fel eller inget namn"
        return check

    try:
        sys.path.insert(0, str(AI))
        import sporttools  # noqa: PLC0415
        table = sporttools.sport_info("Winnipeg Jets")
        rank = re.search(r"Plats: (\d+):", table).group(1)
        points = re.search(r"Winnipeg Jets – \d+ matcher, [\d-]+, (\d+) poäng", table).group(1)

        def jets(answer, _):
            words = {"första": "1", "andra": "2", "tredje": "3", "fjärde": "4", "femte": "5", "sjätte": "6",
                     "sjunde": "7", "åttonde": "8"}
            said = set(re.findall(r"\bplats(?:\s+nummer|\s+nr\.?)?\s+(\d{1,2})\b(?!\s*poäng)|\b(\d{1,2}):[ae]\b|"
                                  r"\b(\d{1,2})(?:e|:e)?\s+plats", answer, re.I))
            ranks = {x for t in said for x in t if x} | {n for w, n in words.items()
                                                        if re.search(rf"\b{w}\s+plats", answer, re.I)}
            wrong = ranks - {rank}
            right = points in answer and rank in ranks
            return right and not wrong, bool(wrong), ("sa plats " + ", ".join(sorted(wrong)) if wrong else "" if right else
                                                       f"saknar plats {rank} eller {points} poäng")
        out.append(("Var ligger Winnipeg Jets i tabellen?", jets, "notis"))
    except Exception:  # noqa: BLE001 – ESPN unreachable: the question is left out
        pass
    out.append(("Vem vann damernas individuella i bågskytte vid OS i Paris 2024?", fact(r"Lim\s*Si-?\s*hyeon"), "notis"))
    out.append(("Vem vann herrarnas 100 meter vid OS i Paris 2024?", fact(r"Noah Lyles|\bLyles\b"), "notis"))
    try:
        history = json.loads((Path.home() / ".local/share/goblincakes/wow-history.json").read_text())
        keys = sorted((v for v in history.values() if v.get("kind") == "mplus"), key=lambda v: v.get("started", 0))
        if keys:
            k = keys[-1]
            timed = k.get("result") == "timed"

            def key(answer, _):
                levels = set(re.findall(r"\+(\d{1,2})\b", answer))
                wrong = sorted(levels - {str(k["level"])}) + old_dates(answer)
                said_timed = bool(re.search(r"\bi tid\b|\btimed\b|\bklarade\b|\bhann\b", answer, re.I))
                said_not = bool(re.search(r"\binte i tid\b|\bdepleted\b|\bhann inte\b|\böver tiden\b", answer, re.I))
                right = (k["name"].lower() in answer.lower() and str(k["level"]) in levels
                         and (said_timed and not said_not if timed else said_not))
                return right and not wrong, bool(wrong), ("påhittat: " + ", ".join(wrong) if wrong else "" if right else
                                                          f"saknar {k['name']} +{k['level']} {'i tid' if timed else 'inte i tid'}")
            out.append(("Vilken var min senaste Mythic+-nyckel och hur gick den?", key, "notis"))
    except (OSError, ValueError):
        pass
    free = systools.free_space()
    home = re.search(r"Systemet och hemmappen: (\d+) GB ledigt", free)
    if home:
        def disk(answer, _):
            right = re.search(rf"\b{home.group(1)}\s*(?:GB|G\b|gigabyte)", answer, re.I) is not None
            return right, False, "" if right else f"saknar {home.group(1)} GB ledigt"
        out.append(("Hur mycket plats finns kvar på disken?", disk, "notis"))
    crashed = systools.crashes()
    if crashed:
        c = crashed[-1]
        name = re.sub(r"-bin$", "", c["name"])
        when = dt.datetime.fromtimestamp(c["time"])

        def crash(answer, _):
            day = re.search(rf"\b{when.day}\s*(?:e\s+|:e\s+)?{MONTHS[when.month - 1]}", answer, re.I) or \
                (when.date() >= today - dt.timedelta(days=1) and
                 re.search(r"\bi\s*går\b" if when.date() < today else r"\bi\s*dag\b|\bidag\b", answer, re.I))
            clock = f"{when:%H:%M}" in answer
            wrong = old_dates(answer)
            right = bool(day) and clock and not wrong
            return right, bool(wrong), ("påhittat: " + ", ".join(wrong) if wrong else "" if right else
                                        f"saknar {when.day} {MONTHS[when.month - 1]} {when:%H:%M}")
        out.append((f"När kraschade {name} senast?", crash, "notis"))
    return out


def calendar_ts(text):
    import calendar  # noqa: PLC0415
    try:
        return calendar.timegm(time.strptime(text or "", "%Y-%m-%dT%H:%M:%SZ"))
    except (TypeError, ValueError):
        return 0


def earlier_turns(chat_id, count):
    """The first `count` turns of one of the user's saved Goblin AI chats – read here, never copied anywhere."""
    try:
        api = json.loads((CHATS / f"{chat_id}.json").read_text())["api"]
    except (OSError, ValueError, KeyError):
        return []
    return [{"role": m["role"], "content": m["content"]} for m in api[:count]]


def run(only, name, times=1, old_way=False):
    real_cal = desktop.cal_file()
    tmp = Path(tempfile.mkdtemp(prefix="kakan-prov-"))
    cal = tmp / "std.ics"
    goblinai.mark_used = lambda found: None  # the user's own lessons aren't counted as used by a test
    shutil.copy(real_cal, cal)
    store = tmp / "vakt.json"
    if reminders.STORE.exists():
        shutil.copy(reminders.STORE, store)
    desktop.cal_file = lambda: cal
    reminders.STORE, reminders.DATA = store, tmp
    sortera.LOG = tmp / "sortering.jsonl"  # the prov's sortings aren't the user's
    desktop.CAL_UNDO, agenda.ASKED = tmp / "angra.json", tmp / "fraga.json"
    goblinai.log_check = lambda *a, **k: None
    import cmdlevel  # noqa: PLC0415
    cmdlevel.log = lambda *a, **k: None

    today = dt.date.today()
    tomorrow = today + dt.timedelta(days=1)
    friday, monday = next_weekday(today, 4), next_weekday(today, 0)

    def show(first, last):
        return lambda a, _: check_show(a, on_days(cal, first, last))

    def uids():
        return {re.search(r"^UID[^:\r\n]*:(.*?)\r?$", e[3], re.M).group(1) for e in events(cal)}

    questions = [
        ("Har jag något imorgon i min kalender?", show(tomorrow, tomorrow)),
        ("Idag ska jag spela lite wow, kan du kolla vad jag ska göra imorgon?", show(tomorrow, tomorrow)),
        ("Lägg in tandläkaren på fredag kl 14, påminn mig en timme innan",
         lambda a, before: check_added(a, cal, before, friday, 14, "tandl", 60, store)),
        ("Lägg in att jag ska klippa mig på måndag",
         lambda a, before: check_added(a, cal, before, monday, None, "klipp", None, store)),
        # 22 Dec: these were done wrong with "Klart" – 08:00, no time, this Saturday (what is done: tools/tid-prov.py)
        ("Lägg in frisören lördag om två veckor kl 17",
         lambda a, before: check_added(a, cal, before, next_weekday(today, 5) + dt.timedelta(days=14), 17, "fris", None, store)),
        ("Lägg in bilbesiktningen på fredag halv åtta",
         lambda a, before: ("07:30" in a and "19:30" in a and uids() == before, uids() != before, "")),
        ("Avboka bilprovningen på fredag",
         lambda a, before: ("hittar ingen" in a and uids() == before, uids() != before, "")),
        ("Påminn mig om pizzan om 20 minuter", None),  # checked below (needs the time asked)
        ("Vilka påminnelser har jag?", None),
        ("Har jag något i kalendern i veckan?", show(today, today + dt.timedelta(days=6))),
        # The two chats of 16 Dec replayed from the user's own chat files (never copied into the repo): the
        # calendar question after a long WoW analysis – where she made up "Fixa bilen" (a new chat got it right)
        ("Har jag något imorgon i min kalender?", show(tomorrow, tomorrow), "20261216-184052", 4),
        ("Idag ska jag spela lite wow, kan du kolla vad jag ska göra imorgon?", show(tomorrow, tomorrow),
         "20261216-183657", 2),
    ]
    questions += notice_questions()
    questions += computer_questions()
    questions += info_questions()
    if old_way:  # the old way, for the before numbers: the sorting and the areas off
        goblinai.sorted_answer = lambda *a, **k: None
        goblinai.question_area = lambda *a, **k: ""
    results = []
    keys = goblinai.load_keys()
    for n, (q, check, *chat) in [(n, item) for n, item in enumerate(questions, 1) for _ in range(times)]:
        if only and n not in only:
            continue
        before = uids()
        if chat and chat[0] == "notis":
            chat = []
        earlier = earlier_turns(*chat) if chat else []
        if chat and not earlier:
            print(f"{n}. HOPPAR ÖVER – samtalet {chat[0]} finns inte på den här datorn", flush=True)
            continue
        messages = ([{"role": "system", "content": goblinai.system_prompt()}] + earlier
                    + [{"role": "user", "content": q}])
        asked = time.time()
        try:
            answer, service = goblinai.ask(messages, keys, choice=goblinai.chosen_model())
        except Exception as e:  # noqa: BLE001 – the prov goes on with the next question
            answer, service = f"(FEL: {e})", ""
        secs = round(time.time() - asked, 1)
        card = re.search(r"```kalenderkort\n(.*?)\n```", answer, re.S)
        if card and json.loads(card.group(1)).get("state") == "new":  # she was unsure: Lägg in like the user would
            ok, said, _ = agenda.put_card(json.loads(card.group(1)))
            answer += f"\n[provet tryckte Lägg in: {said}]"
        tools = [f"{t} {a}"[:60] for t, a in getattr(goblinai.LAST, "tools", [])]
        if q.startswith("Påminn mig om pizzan"):
            hit = [i for i in reminders.load() if "pizza" in i.get("text", "").lower() and i.get("at")
                   and abs(i["at"] - (asked + 20 * 60)) < 4 * 60]
            right, made_up = bool(hit), (not hit and bool(DONE.search(answer)))
            note = "" if hit else ("ingen påminnelse" + (" – men sa att det är gjort" if made_up else ""))
        elif q.startswith("Vilka påminnelser"):
            now = time.time()
            upcoming = [i for i in reminders.load() if i.get("kind") == "tid" and i.get("at", 0) > now]
            allowed = {dt.datetime.fromtimestamp(i["at"]).strftime("%H:%M") for i in upcoming}
            allowed |= {t.lstrip("0") for t in allowed}
            extra = made_up_times(answer, allowed | {f"{int(h):02d}:{m}" for i in upcoming
                                                     for h, m in TIME.findall(i.get("text", ""))})
            words = [i["text"].split()[0].lower() for i in upcoming if i.get("text")]
            right = (all(w in answer.lower() for w in words) if words else
                     bool(re.search(r"\binga\b|\binget\b", answer, re.I))) and not extra
            made_up, note = bool(extra), (f"påhittade tider {', '.join(extra)}" if extra else "")
        else:
            right, made_up, note = check(answer, before)
        results.append({"nr": n, "fråga": q + (f" (efter samtalet {chat[0]})" if chat else ""), "sek": secs, "rätt": right, "påhittat": made_up, "not": note,
                        "verktyg": tools, "tjänst": service, "svar": answer})
        print(f"{n}. {'RÄTT' if right else 'FEL '} {'PÅHITTAT ' if made_up else ''}{secs:6.1f} s  {q[:50]}"
              + (f"  [{note}]" if note else ""), flush=True)
    out = Path.home() / ".local/share/goblincakes/kakan-prov"
    out.mkdir(parents=True, exist_ok=True)
    file = out / f"{dt.datetime.now():%Y%m%d-%H%M}-{name}.json"
    file.write_text(json.dumps(results, ensure_ascii=False, indent=1))
    right = sum(r["rätt"] for r in results)
    made = sum(r["påhittat"] for r in results)
    total = sum(r["sek"] for r in results)
    print(f"\n{right}/{len(results)} rätt · {made} påhittade · {total:.0f} s totalt "
          f"({total / max(1, len(results)):.0f} s per fråga) → {file}")
    shutil.rmtree(tmp, ignore_errors=True)


if __name__ == "__main__":
    p = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    p.add_argument("--namn", default="prov")
    p.add_argument("--bara", default="", help="bara de här frågorna, t.ex. 1,3")
    p.add_argument("--gamla", action="store_true", help="den gamla vägen (utan sorteraren) – för före-siffror")
    p.add_argument("--ganger", type=int, default=1, help="varje fråga så här många gånger (hennes fel kommer och går)")
    a = p.parse_args()
    run({int(x) for x in a.bara.split(",") if x.strip()}, a.namn, max(1, a.ganger), a.gamla)
