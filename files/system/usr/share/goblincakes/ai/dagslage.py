"""Kakan's dagsläget (step 2b of "Kakan pratar som en människa", 30 Nov – the user: "hej idag har du detta i din
kalender, loggarna från raidet igår är klara, vill du ha en analys? …"): what is new since she last said it, as short
finished lines for the small talk's greeting. She mentions at most three and offers the next step as a question –
she does nothing until the user says yes.

    python3 dagslage.py          collect now and print the lines (nothing is marked as said)

Each source checks its own conditions and stays quiet without them (the user: no WoW = no raids offered, but CS2 if
there is CS2): the calendar (Merkuro's file), Kakan's reminders today, WoW (GoblinRecorder's wow-history.json – no
calls), CS2 (GoblinRecorder's matches with a read demo, only with CS2 on), the GOBLINCAKES builds (GitHub – only with
a GitHub key, i.e. the user's own computer). All but the builds are local files; the whole thing is collected in the
background (when Goblin AI starts, and at a greeting when it is older than STALE – that greeting gets what is there).

Said = its key in SEEN: a raid evening is not offered again at the next greeting. Calendar and reminder keys carry
the date, so today's come back at the first greeting of each day.
"""
import json
import os
import sys
import time
from datetime import datetime, timedelta
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))

CACHE = Path(os.environ.get("XDG_CACHE_HOME") or Path.home() / ".cache") / "goblincakes" / "dagslage.json"
SEEN = Path(os.environ.get("XDG_DATA_HOME") or Path.home() / ".local/share") / "goblincakes" / "ai" / "dagslage-sett.json"
STALE = 15 * 60
DAYS_BACK = 7  # a raid, match or build older than this is not news
MONTHS = ["jan", "feb", "mar", "apr", "maj", "jun", "jul", "aug", "sep", "okt", "nov", "dec"]


def _day(ts):
    d = datetime.fromtimestamp(ts)
    today = datetime.now().date()
    if d.date() == today:
        return "idag"
    if d.date() == today - timedelta(days=1):
        return "igår"
    return f"{d.day} {MONTHS[d.month - 1]}"


def _item(key, text, offer="", when=0.0):
    return {"key": key, "text": text, "offer": offer, "when": when}


# ── The sources ─────────────────────────────────────────────────────────────────

def calendar_items():
    """Today's and tomorrow's events in Merkuro's file (only "Personlig kalender" – what Kakan and the clock box use)."""
    import re  # noqa: PLC0415
    import desktop  # noqa: PLC0415
    try:
        text = desktop._unfold(desktop.cal_file().read_text())
    except OSError:
        return []
    now = datetime.now()
    today = now.date()
    out = []
    for block in re.findall(r"BEGIN:VEVENT.*?END:VEVENT", text, re.S):
        start, all_day = desktop._event_start(block)
        title = re.search(r"^SUMMARY[^:\r\n]*:(.*?)\r?$", block, re.M)
        uid = re.search(r"^UID[^:\r\n]*:(.*?)\r?$", block, re.M)
        if start is None or not title or "RRULE" in block:
            continue
        if start.date() not in (today, today + timedelta(days=1)) or (not all_day and start < now):
            continue
        word = "Idag" if start.date() == today else "Imorgon"
        when = "" if all_day else f" {start:%H:%M}"
        name = desktop._ics_value(title.group(1)).strip()
        out.append(_item(f"kal:{(uid.group(1) if uid else name).strip()}:{start:%Y-%m-%d}",
                         f"{word}{when} i kalendern: {name}", "", start.timestamp()))
    return sorted(out, key=lambda i: i["when"])


def reminder_items():
    """Kakan's reminders at a time later today."""
    import reminders  # noqa: PLC0415
    now = time.time()
    end = datetime.combine(datetime.now().date() + timedelta(days=1), datetime.min.time()).timestamp()
    out = []
    for i in reminders.load():
        if i.get("kind") == "tid" and now < (i.get("at") or 0) < end:
            out.append(_item(f"pam:{i.get('id')}", f"Påminnelse idag {datetime.fromtimestamp(i['at']):%H:%M}: {i.get('text', '')}",
                             "", i["at"]))
    return out


def wow_items():
    """New raid evenings and keys in GoblinRecorder's WoW history (no calls) – one line per day and kind."""
    path = Path(os.environ.get("XDG_DATA_HOME") or Path.home() / ".local/share") / "goblincakes" / "wow-history.json"
    try:
        history = json.loads(path.read_text())
    except (OSError, ValueError):
        return []
    since = time.time() - DAYS_BACK * 86400
    days = {}
    for v in history.values():
        if not isinstance(v, dict) or (v.get("started") or 0) < since:
            continue
        kind = "mplus" if v.get("kind") == "mplus" else "raid" if v.get("kind") == "raid" else ""
        if not kind:
            continue
        day = datetime.fromtimestamp(v["started"]).strftime("%Y-%m-%d")
        days.setdefault((day, kind), []).append(v)
    out = []
    for (day, kind), runs in days.items():
        runs.sort(key=lambda v: v["started"])
        last = runs[-1]["started"]
        if kind == "raid":
            kills = sum(v.get("result") == "kill" for v in runs)
            diff = runs[-1].get("difficulty") or ""
            out.append(_item(f"wow:{day}:raid", f"Raidkvällen {_day(last)}{' (' + diff + ')' if diff else ''}: {kills} kills av "
                             f"{len(runs)} pulls, loggen finns", "vill du ha en analys av raidkvällen?", last))
        else:
            keys = ", ".join(f"{v.get('name', '?')} +{v.get('level')} ({'i tid' if v.get('result') in ('timed', 'kill') else 'inte i tid'})"
                             for v in runs[-3:])
            out.append(_item(f"wow:{day}:mplus", f"{_day(last).capitalize()} körde användaren {keys}", "vill du ha en analys av nyckeln?", last))
    return out


def cs2_items():
    """New CS2 matches with a read demo – only when CS2 is on in GoblinRecorder."""
    os.environ.setdefault("GOBLINCAKES_RECORDER_SHARE", str(HERE.parent / "recorder"))
    import cs2tools  # noqa: PLC0415
    if not cs2tools.R.load_config().get("cs2"):
        return []
    since = time.time() - DAYS_BACK * 86400
    result = {"win": "vinst", "loss": "förlust", "tie": "oavgjort"}
    out = []
    for v in cs2tools.matches():
        if (v.get("started") or 0) < since:
            continue
        name = (v.get("map") or "?").replace("de_", "").replace("cs_", "").capitalize()
        out.append(_item(f"cs2:{int(v['started'])}", f"{_day(v['started']).capitalize()} spelade användaren CS2 på {name}: "
                         f"{result.get(v.get('result'), '')} {v.get('score') or ''}".rstrip(), "vill du att jag går igenom matchen?", v["started"]))
    return out[-2:]


def build_items():
    """The newest finished GOBLINCAKES build – only with a GitHub key (the user's computer; GitHub over the net). An
    older failure a later build fixed is no news (three lines about one evening, 30 Nov)."""
    import buildstatus  # noqa: PLC0415
    if not buildstatus.token():
        return []
    for r in buildstatus.runs("build.yml", 5):
        if r.get("status") != "completed" or r.get("conclusion") not in ("success", "failure"):
            continue
        ended = datetime.fromisoformat(r["updated_at"].replace("Z", "+00:00")).timestamp()
        if ended < time.time() - DAYS_BACK * 86400:
            return []
        ok = r["conclusion"] == "success"
        return [_item(f"bygge:{r['id']}", f"Senaste GOBLINCAKES-bygget ({_day(ended)}) "
                      f"{'gick igenom' if ok else 'misslyckades'}", "" if ok else "ska jag kolla varför det misslyckades?", ended)]
    return []


SOURCES = (("kalender", calendar_items), ("påminnelser", reminder_items), ("wow", wow_items), ("cs2", cs2_items),
           ("bygge", build_items))


# ── Collect, read, mark as said ─────────────────────────────────────────────────

def collect():
    """Every source now (each quiet on its own errors) → CACHE. Seconds when GitHub answers slowly – background only."""
    items = []
    for _, fn in SOURCES:
        try:
            items += fn()
        except Exception:  # noqa: BLE001 – a source that can't = quiet, the others still come
            pass
    data = {"at": time.time(), "items": items}
    try:
        CACHE.parent.mkdir(parents=True, exist_ok=True)
        tmp = CACHE.with_suffix(".tmp")
        tmp.write_text(json.dumps(data, ensure_ascii=False))
        tmp.replace(CACHE)
    except OSError:
        pass
    return data


def cached():
    try:
        return json.loads(CACHE.read_text())
    except (OSError, ValueError):
        return {"at": 0, "items": []}


def stale():
    return time.time() - (cached().get("at") or 0) > STALE


def _seen():
    try:
        return json.loads(SEEN.read_text())
    except (OSError, ValueError):
        return {}


def new_items():
    """What hasn't been said yet: the calendar and reminders first (they are today), then the rest – offers first."""
    seen = _seen()
    items = [i for i in cached().get("items", []) if i.get("key") not in seen]
    now = [i for i in items if i["key"].startswith(("kal:", "pam:"))]
    # something to offer (a raid, a match, a failed build) before plain news (a build that went fine), newest first
    rest = sorted((i for i in items if not i["key"].startswith(("kal:", "pam:"))),
                  key=lambda i: (not i.get("offer"), -(i.get("when") or 0)))
    return now + rest


def mark_said(keys):
    seen = _seen()
    now = time.time()
    seen.update({k: now for k in keys})
    seen = {k: t for k, t in seen.items() if now - t < 30 * 86400}  # a month is enough
    try:
        SEEN.parent.mkdir(parents=True, exist_ok=True)
        tmp = SEEN.with_suffix(".tmp")
        tmp.write_text(json.dumps(seen, ensure_ascii=False))
        tmp.replace(SEEN)
    except OSError:
        pass


def prompt_lines(limit=3):
    """(text for the small talk's instruction, the keys in it) – "" when nothing is new. Only the three she may
    mention go in, so only those are marked as said (the rest wait for the next greeting)."""
    items = new_items()[:limit]
    if not items:
        return "", []
    lines = "\n".join(f"- {i['text']}" + (f" → erbjud: {i['offer']}" if i.get("offer") else "") for i in items)
    return lines, [i["key"] for i in items]


if __name__ == "__main__":
    data = collect()
    print(f"{len(data['items'])} rader, {len(new_items())} nya:")
    for i in new_items():
        print(f"- {i['text']}" + (f"  → {i['offer']}" if i.get("offer") else "") + f"   [{i['key']}]")
