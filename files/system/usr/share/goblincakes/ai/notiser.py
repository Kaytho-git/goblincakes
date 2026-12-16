#!/usr/bin/python3
"""Dashboardens notiser – steg 2 av Kakans ombyggnad (16 dec 2026).

A notice pressed in the dashboard (both views, parts/TrayPanel.qml → goblin-ai --ask with dash.notice_question's
text) used to send Kakan off with all her tools; 16 Dec she read the dashboard's log instead of the build status and
missed that the failed build was four days old. Now the code knows the notice's kind from its sender and title, finds
the facts itself and writes "Behöver du göra något?" – Kakan only puts a failed build's reason in plain Swedish (two
sentences at most, dropped when she names a time, date or commit). The dashboard's Byggen button ("Varför
misslyckades det senaste misslyckade bygget …") goes the same way.

    handle(question, model)  → {"answer", "kind", "explained"} or None = the old way (a kind not known here)

Kinds: bygge_fel (Bygget/ISO-bygget misslyckades, the Byggen button), bygge_klart, efter_uppdatering, rost, krasch,
ny_version, paminnelse, bildskarm, flatpak. Tried: tools/kakan-prov.py (the notice questions) and
`python3 notiser.py "<the question>"`.
"""
import calendar
import json
import re
import shutil
import subprocess
import sys
import time
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))

NOTICE = re.compile(r"^Jag tryckte på en notis i dashboarden \(från (?P<app>[^,]*), (?P<when>[^)]*)\):\n\"(?P<text>.*?)\"\n",
                    re.S)
BUILD_BUTTON = re.compile(r"^Varför misslyckades det senaste misslyckade bygget av GOBLINCAKES\?$")
NOTICES = Path.home() / ".local/state/goblincakes/notiser.json"
SAY_CLAUDE = "Tryck **Skicka till Claude** under svaret – det här följer med, så Claude ser samma sak."
LONG_AGO = 6 * 3600  # a failure this much older than its notice was old news when it came


def parse(question):
    """(app, summary, body, notice time) – the time from the dashboard's own list when the notice is still in it."""
    m = NOTICE.match(question)
    if not m:
        return None
    text = m.group("text")
    summary, _, body = text.partition(" – ")
    at = None
    try:
        for row in json.loads(NOTICES.read_text()).get("rows", []):
            if (row.get("summary") or "") == summary and (row.get("body") or "")[:40] == body[:40]:
                at = row.get("time")
                break
    except (OSError, ValueError):
        pass
    return m.group("app").strip(), summary.strip(), body.strip(), at


def kind(app, summary, body):
    low = f"{summary} {body}".lower()
    if re.match(r"(?:iso-)?bygget misslyckades", summary, re.I):
        return "bygge_fel"
    if summary == "Bygget är klart":
        return "bygge_klart"
    if summary.startswith("Efter uppdateringen"):
        return "efter_uppdatering"
    if re.search(r"röst", summary, re.I) and app == "Goblin AI":
        return "rost"
    if app == "Kraschrapporteringssystem" or re.search(r"\b(?:program|tjänst)krasch", low):
        return "krasch"
    if summary.startswith("Ny GOBLINCAKES-version"):
        return "ny_version"
    if app == "Goblin AI" and (summary == "Påminnelse" or summary.startswith("Säg till när")):
        return "paminnelse"
    if re.match(r"Bildskärm (?:detekterad|borttagen)", summary):
        return "bildskarm"
    if "flatpak" in app.lower():
        return "flatpak"
    return ""


def stamp(text):
    try:
        return calendar.timegm(time.strptime(text or "", "%Y-%m-%dT%H:%M:%SZ"))
    except (TypeError, ValueError):
        return None


def when(seconds):
    import systools  # noqa: PLC0415
    return systools.when(seconds)


def ago(seconds):
    days = int(seconds // 86400)
    if days >= 1:
        return f"{days} dag{'ar' if days > 1 else ''}"
    hours = int(seconds // 3600)
    return f"{hours} timm{'ar' if hours != 1 else 'e'}" if hours >= 1 else f"{max(1, int(seconds // 60))} min"


# ── The builds ──────────────────────────────────────────────────────────────────

EXPLAIN_PROMPT = """Du förklarar varför ett bygge av GOBLINCAKES (en Linux-distribution som byggs på GitHub) misslyckades,
för någon som inte programmerar. Du får raderna ur byggloggen. Svara bara med JSON:
- forklaring: högst två korta meningar på vanlig svenska om vad som gick fel. Nämn inga tider, datum, commits eller
  versionsnummer. Gissa inte – står orsaken inte i raderna, skriv att loggen inte säger det tydligt."""
EXPLAIN_SCHEMA = {"type": "object", "properties": {"forklaring": {"type": "string"}}, "required": ["forklaring"]}
NAMED = re.compile(r"\b[0-9a-f]{7,40}\b|\d{1,2}[:.]\d{2}|\b\d{4}-\d{2}-\d{2}\b|\b\d+(?:\.\d+){1,}\b|"
                   r"\b(?:måndag|tisdag|onsdag|torsdag|fredag|lördag|söndag|igår|i går|idag|i dag|imorgon)\b|"
                   r"\b\d{1,2}\s*(?:jan|feb|mar|apr|maj|jun|jul|aug|sep|okt|nov|dec)", re.I)


def explain(reason, model=None):
    """Kakan's two sentences on a build log's lines – "" when she couldn't, or named something she mustn't."""
    if not reason.strip():
        return ""
    import sortera  # noqa: PLC0415
    got = sortera.ask_json(EXPLAIN_PROMPT, reason[-2500:], EXPLAIN_SCHEMA, model)
    text = " ".join(str((got or {}).get("forklaring", "")).split())
    if not text or NAMED.search(text) or len(text) > 400:
        return ""
    return text


def build_failed(summary, at, model=None, button=False):
    import buildstatus  # noqa: PLC0415
    workflow = "build-iso.yml" if summary.lower().startswith("iso") else "build.yml"
    title = buildstatus.WORKFLOWS[workflow]
    items = buildstatus.runs(workflow, 30)
    at = at or time.time()
    failed = next((r for r in items if r.get("conclusion") == "failure"
                   and (button or (stamp(r.get("updated_at")) or 0) <= at + 120)), None)
    if not failed:
        return (f"Jag hittar inget misslyckat {title.lower()} på GitHub bland de {len(items)} senaste – notisen "
                "kan gälla ett som inte listas längre.\n\n**Behöver du göra något?** Nej, inte så länge byggena "
                "lyckas nu.\n\n**Hämtat från:** GitHub (byggen)"), False
    done = stamp(failed.get("updated_at")) or at
    later = [r for r in items[:items.index(failed)] if r.get("status") == "completed" and r.get("conclusion") != "cancelled"]
    later_ok = [r for r in later if r.get("conclusion") == "success"]
    fails = buildstatus.failure(failed)
    variants = ", ".join(f["variant"] for f in fails) or "?"
    step = fails[0]["step"] if fails else "?"
    head = f"Det senaste misslyckade {title.lower()} var" if button else f"Notisen gäller {title.lower()}"
    lines = [f"{head} **{when(stamp(failed.get('created_at')) or done)}** "
             f"(commit {failed.get('head_sha', '')[:7]} \"{failed.get('display_title', '')[:70]}\"): "
             f"{variants} – steget \"{step}\"."]
    if not button and at - done > LONG_AGO:
        lines.append(f"Det var redan **{ago(at - done)} gammalt** när notisen kom – inget nytt fel.")
    if later_ok:
        lines.append(f"Senare byggen: {len(later_ok)} av {len(later)} lyckades, senast **{when(stamp(later_ok[0].get('created_at')))}** "
                     f"(commit {later_ok[0].get('head_sha', '')[:7]}).")
    elif later:
        lines.append(f"Inget av de {len(later)} byggena efter det har lyckats.")
    else:
        lines.append("Inget nyare bygge har gått än.")
    explained = ""
    if not later_ok or button:
        reason = "\n".join(f["reason"] for f in fails if f.get("reason"))
        explained = explain(reason, model)
        if explained:
            lines.append(f"**Vad som gick fel** (Kakans förklaring av byggloggen): {explained}")
        elif reason:
            lines.append("Byggloggens sista rader:\n```\n" + reason[-1200:] + "\n```")
    if later_ok:
        verdict = "**Behöver du göra något?** Nej – ett senare bygge lyckades, så felet är rättat eller gick över av sig självt."
    else:
        verdict = (f"**Behöver du göra något?** Ja – bygget är fortfarande trasigt, och den nya versionen kommer inte "
                   f"förrän det är lagat. {SAY_CLAUDE}")
    links = " · ".join(dict.fromkeys(f"[byggloggen ({f['variant']})]({f['url']})" for f in fails if f.get("url")))
    return ("\n\n".join(lines + [verdict]) + "\n\n**Hämtat från:** GitHub (byggen och byggloggen)"
            + (f"\n**Källor:** {links}" if links else "")), bool(explained)


def build_done(body):
    import buildstatus  # noqa: PLC0415
    m = re.search(r"\bCommit ([0-9a-f]{7})", body)
    items = buildstatus.runs("build.yml", 10)
    run = next((r for r in items if m and r.get("head_sha", "").startswith(m.group(1))), None)
    newest = next((r for r in items if r.get("status") == "completed" and r.get("conclusion") != "cancelled"), None)
    lines = []
    if run:
        lines.append(f"Bygget av commit {run['head_sha'][:7]} \"{run.get('display_title', '')[:70]}\" lyckades "
                     f"({when(stamp(run.get('created_at')))}). Den nya versionen finns att hämta.")
        if newest and newest is not run and newest.get("conclusion") == "failure":
            lines.append(f"Obs: ett nyare bygge ({when(stamp(newest.get('created_at')))}) misslyckades – det du hämtar "
                         "är det här, som lyckades.")
    else:
        lines.append("Bygget lyckades – den nya versionen finns att hämta.")
    lines.append("**Behöver du göra något?** Bara om du vill ha den nu: kör `goblin update` (eller tryck pilen i "
                 "toppfältet). Annars hämtas den av sig själv.")
    return "\n\n".join(lines) + "\n\n**Hämtat från:** GitHub (byggen)"


# ── The computer ────────────────────────────────────────────────────────────────

def after_update():
    import aftercheck  # noqa: PLC0415
    now = aftercheck.look()
    broken = [f"- **{aftercheck.name(k)}:** {r['text']}" for k, r in now.items()
              if not r["ok"] and not aftercheck.harmless(k)]
    if not broken:
        return ("Goblin AI körde kontrollen efter uppdateringen igen nu: **inget är trasigt just nu** – det som "
                "notisen nämnde fungerar igen.\n\n**Behöver du göra något?** Nej.\n\n**Hämtat från:** kontrollen "
                "efter uppdateringen (körd nu)")
    return ("Goblin AI körde kontrollen efter uppdateringen igen nu. Fortfarande trasigt:\n" + "\n".join(broken)
            + f"\n\n**Behöver du göra något?** Ja – {SAY_CLAUDE}\n\n**Hämtat från:** kontrollen efter uppdateringen "
              "(körd nu)")


def voice():
    helper = HERE.parents[2] / "libexec/goblincakes-voice"
    helper = helper if helper.is_file() else Path("/usr/libexec/goblincakes-voice")
    try:
        state = json.loads(subprocess.run([str(helper), "status"], capture_output=True, text=True, timeout=20).stdout)
        active = subprocess.run(["systemctl", "--user", "is-active", "goblincakes-voice"], capture_output=True,
                                text=True, timeout=10).stdout.strip()
    except (OSError, ValueError, subprocess.SubprocessError):
        return None
    if not state.get("installed"):
        text, verdict = "Rösten är inte påslagen.", "Nej – det finns inget att laga (slå på den under Inställningar → Röst)."
    elif state.get("stale"):
        text, verdict = ("Rösten behöver lagas: den är gjord för en äldre Python.",
                         "Ja – kör `goblin update --only voice`, eller tryck Laga nu i röstens notis.")
    elif active == "active":
        text, verdict = "Rösten fungerar nu – den är installerad och tjänsten kör.", "Nej – det notisen gällde är redan lagat."
    else:
        text, verdict = (f"Rösten är installerad, men tjänsten goblincakes-voice är {active or 'okänd'}.",
                         f"Ja – {SAY_CLAUDE}")
    return f"{text}\n\n**Behöver du göra något?** {verdict}\n\n**Hämtat från:** röstens status (kollad nu)"


def crash(body, at):
    m = re.match(r"(.+?)\s+(?:\(.*?\)\s+)?har\s+st[öo]tt?e?\s+på", body)
    exe = m.group(1).strip() if m else ""
    if not exe:
        return None
    name = Path(exe).name
    count, last = 0, None
    if shutil.which("coredumpctl"):
        try:
            out = subprocess.run(["coredumpctl", "list", "--no-pager", "--json=short", "--since=-7d"],
                                 capture_output=True, text=True, timeout=20).stdout
            for d in json.loads(out or "[]"):
                if d.get("exe") == exe or Path(str(d.get("exe", ""))).name == name:
                    count += 1
                    last = max(last or 0, (d.get("time") or 0) / 1e6)
        except (OSError, ValueError, subprocess.SubprocessError):
            pass
    try:
        running = subprocess.run(["pgrep", "-f", "--", exe], capture_output=True, timeout=5).returncode == 0
    except (OSError, subprocess.SubprocessError):
        running = False
    lines = [f"Det var **{name}** som kraschade" + (f" ({when(at)})" if at else "") + "."]
    if count:
        lines.append(f"Den har kraschat **{count} gång{'er' if count > 1 else ''}** de senaste 7 dagarna"
                     + (f", senast {when(last)}" if last else "") + ".")
    lines.append("Den kör just nu." if running else "Den kör inte just nu.")
    if count >= 3:
        verdict = f"Ja – den kraschar ofta. {SAY_CLAUDE}"
    else:
        verdict = "Nej, inte om den fungerar när du startar den igen. Händer det fler gånger: säg till."
    return "\n\n".join([" ".join(lines), f"**Behöver du göra något?** {verdict}"]) + \
        "\n\n**Hämtat från:** datorns kraschlogg (coredumpctl, 7 dagar)"


DATED = re.compile(r"^\d{4}-\d{2}-\d{2}\s+")


def new_version():
    """What the downloaded version brings: its nyheter.txt lines that the running one doesn't have."""
    lines, staged = [], None
    try:
        data = json.loads(subprocess.run(["rpm-ostree", "status", "--json"], capture_output=True, text=True,
                                         timeout=30).stdout)
        staged = next((d for d in data.get("deployments", []) if d.get("staged")), None)
        if staged:
            path = Path(f"/ostree/deploy/{staged['osname']}/deploy/{staged['checksum']}.{staged.get('serial', 0)}"
                        "/usr/share/goblincakes/nyheter.txt")
            have = set(Path("/usr/share/goblincakes/nyheter.txt").read_text().splitlines())
            lines = [x for x in path.read_text().splitlines() if x.strip() and x not in have]
    except (OSError, ValueError, KeyError, subprocess.SubprocessError):
        pass
    news = ("Det nya i den:\n" + "\n".join(f"- {DATED.sub('', x)}" for x in lines[:12])
            + (f"\n- … och {len(lines) - 12} till (`goblin nyheter` efter omstarten)" if len(lines) > 12 else "")
            if lines else "Den har inga nya rader i nyheterna – bara Fedoras uppdateringar och rättelser som inte märks."
            if staged else "Vad som är nytt syns med `goblin nyheter` efter omstarten.")
    return ("En ny GOBLINCAKES-version är hämtad och väntar. Den används nästa gång du startar om datorn – fram till "
            f"dess kör du den gamla som vanligt.\n\n{news}\n\n**Behöver du göra något?** Bara starta om datorn när "
            "det passar.\n\n**Hämtat från:** rpm-ostree och den nya versionens nyhetslista")


FIXED = {
    "bildskarm": ("Plasma märkte att en skärm kopplades in eller ur. Det händer när en skärm stängs av eller väcks, "
                  "byter ingång eller när sladden glappar.\n\n**Behöver du göra något?** Nej – bara om skärmen "
                  "faktiskt slocknade av sig själv. Händer det ofta: kolla sladden."),
    "flatpak": ("Det var GOBLINCAKES som installerade programmen som följer med som Flatpak (t.ex. Firefox) från "
                "Flathub – det görs av sig självt efter en ny installation eller när listan ändrats.\n\n**Behöver du "
                "göra något?** Nej."),
}


def handle(question, model=None):
    """The answer for a known notice (or the Byggen button), or None = the old way. Never raises."""
    try:
        if BUILD_BUTTON.match(question.strip()):
            answer, explained = build_failed("Bygget", None, model, button=True)
            return {"answer": answer, "kind": "bygge_fel", "explained": explained}
        found = parse(question)
        if not found:
            return None
        app, summary, body, at = found
        sort = kind(app, summary, body)
        explained = False
        if sort == "bygge_fel":
            answer, explained = build_failed(summary, at, model)
        elif sort == "bygge_klart":
            answer = build_done(body)
        elif sort == "efter_uppdatering":
            answer = after_update()
        elif sort == "rost":
            answer = voice()
        elif sort == "krasch":
            answer = crash(body, at)
        elif sort == "ny_version":
            answer = new_version()
        elif sort == "paminnelse":
            answer = (f"Det var en påminnelse du själv bad om: **{body or summary}**"
                      + (f" ({when(at)})" if at else "") + ".\n\n**Behöver du göra något?** Bara det påminnelsen säger.")
        elif sort in FIXED:
            answer = FIXED[sort]
        else:
            return None
        return {"answer": answer, "kind": sort, "explained": explained} if answer else None
    except Exception:  # noqa: BLE001 – GitHub unreachable, a tool missing: the old way
        return None


if __name__ == "__main__":
    print(json.dumps(handle(" ".join(sys.argv[1:]).replace("\\n", "\n")), ensure_ascii=False, indent=1))
