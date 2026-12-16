#!/usr/bin/python3
"""Datorns hälsa och felkorten – steg 3 av Kakans ombyggnad (16 dec 2026).

The same way as steg 1–2 (the code checks and writes the facts, Kakan only talks): "Hur mår datorn?" used to send
Kakan off with ~16 000 tokens of instruction and 40 tools; the facts were in systools/aftercheck all the time (0.3 s).
Now the code looks and writes the answer – the version, what the check after the update finds now, crashes, failed
services – and "Behöver du göra något?". Kakan only says in two sentences what programs the code doesn't know are
(dropped when she names a time, date or version).

Felkorten: a fault in a part of GOBLINCAKES with a card here is checked by the code, step by step (the user chose
Discord and GoblinRecorder, 16 Dec) – each check ✔/✘ with what it found, and for the first ✘ what to do. Nothing is
changed: a card only reads. The known solutions that fit the question come along ("Har hänt förut").

    kind(question)            → "halsa" | "kort_discord" | "kort_recorder" | ""
    handle(question, model)   → {"answer", "kind", "explained"} or None = the old way
    known_before(question)    → the known solutions as a short part for an answer ("" when none fit)

Tried: tools/kakan-prov.py (questions 14–16), tools/karta-prov.py (the sorting) and `python3 felkoll.py [sort] "<fråga>"`.
"""
import json
import os
import re
import shutil
import subprocess
import sys
import time
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))

HOME = Path.home()
SAY_CLAUDE = "tryck **Skicka till Claude** under svaret – det här följer med."

HEALTH = re.compile(r"\bhur mår (?:datorn|systemet|min dator|goblincakes)\b|"
                    r"\b(?:något|några|nåt|nån|någon) (?:fel|problem|krascher)\b.{0,30}\b(?:dator\w*|system\w*|goblincakes|idag|i dag)\b|"
                    r"\b(?:är|mår) (?:allt|datorn|systemet) (?:ok|okej|bra|som det ska)\b|"
                    r"\bfungerar allt (?:på datorn|som det ska)\b|^\s*(?:några|något) fel\s*(?:idag|i dag)?\s*\??\s*$", re.I)
FAULT = re.compile(r"\b(?:startar|öppnas|funkar|fungerar|syns|spelar|går|laddar|hörs|svarar)\s+inte\b|\bslutat\b|"
                   r"\bkraschar\w*|\btrasig\w*|\bstrular\b|\bhänger sig\b|\bfel\b|\bproblem\w*|\bbuggar\b|\bborta\b|"
                   r"\bmisslycka\w*|\b\w{3,}(?:ar|er) inte\b|\binte (?:in|igång|spelat|startat|sparat)\b|\bspela\w* inte\b|\bvarför (?:kom|blev|startar|spelade|syns)\b", re.I)
CARDS = {"kort_discord": re.compile(r"\bdiscord\b", re.I),
         "kort_recorder": re.compile(r"\bgoblin\s*recorder\b|\brecorder\w*|\binspelning\w*|\bspela\w* in\b|\bspelades\b.{0,20}\bin\b",
                                     re.I)}
# Not a fault in the part itself: a sound in Discord, a raid's result, Discord's channels
NOT_CARD = re.compile(r"\bröstkanal\w*|\bvem\b|\bdps\b|\bparse\w*|\bwipe\w*|\bkill\b|\bpull\b|\bvarför dog\b", re.I)


def kind(question):
    q = " ".join(question.split())
    if len(q) > 300:
        return ""
    if HEALTH.search(q):
        return "halsa"
    if FAULT.search(q) and not NOT_CARD.search(q):
        for name, words in CARDS.items():
            if words.search(q):
                return name
    return ""


def run(cmd, timeout=10):
    try:
        return subprocess.run(cmd, capture_output=True, text=True, timeout=timeout).stdout
    except (OSError, subprocess.SubprocessError):
        return ""


def when(seconds):
    import systools  # noqa: PLC0415
    return systools.when(seconds)


def times(n):
    return f"{n} gång{'er' if n != 1 else ''}"


# ── The known solutions ─────────────────────────────────────────────────────────

GENERIC = {"fel", "felet", "felen", "inte", "dator", "datorn", "datorns", "idag", "igår", "något", "några", "nåt", "längre",
           "startar", "startade", "fungerar", "funkar", "syns", "visar", "kollar", "kolla", "varför", "hela", "efter",
           "problem", "trasig", "trasigt", "igen", "alltid", "ibland", "sedan", "kakan", "goblin", "goblincakes"}


def short(text, n):
    text = " ".join(str(text).split())
    return text if len(text) <= n else text[:n].rsplit(" ", 1)[0] + " …"


def known_before(question):
    """The known solutions that fit a fault question, written by the code – Kakan's own list (lärdomarna)."""
    if not FAULT.search(question or ""):
        return ""
    try:
        import goblinai  # noqa: PLC0415
        found = goblinai.solutions_for(question)
    except Exception:  # noqa: BLE001
        return ""
    # Only what shares a word that names something (16 Dec: "Något fel på min dator idag" got the /planering solution
    # on "fel", "dator", "idag"); matched like the map lookup – "bygget" met "färdigbyggt" in goblinai's looser way
    import knowledge  # noqa: PLC0415
    asked = {w for w in knowledge.words_of(question) if w not in GENERIC and not FAULT.search(w)}

    def names(i):
        theirs = knowledge.words_of(i.get("question", "") + " " + i.get("lesson", "").split("Lösning:", 1)[0])
        return [w for w in asked if knowledge.hits(w, theirs)]
    found = [i for i in found if len(names(i)) >= 2 or any(len(w) >= 4 for w in names(i))]  # not "två" alone
    if not found:
        return ""
    lines = []
    for i in found:
        fix = i["lesson"].partition("Lösning:")[2].strip() or i["lesson"]
        sign = re.split(r"(?<=[.!?)])\s", i["question"])[0]
        lines.append(f"- {short(sign, 140)} ({i.get('added', '')}" + ("" if i.get("confirmed") else ", ej bekräftad")
                     + f") → {short(fix, 220)}")
    return ("**Har hänt förut på den här datorn** (Kakans kända lösningar – kolla att tecknen stämmer, det kan gälla "
            "något annat):\n" + "\n".join(lines))


# ── Datorns hälsa ───────────────────────────────────────────────────────────────

EXPLAIN_PROMPT = """Du förklarar för någon som inte programmerar vad några program på en Linux-dator (GOBLINCAKES, KDE
Plasma, Fedora) är. Du får programmens namn. Svara bara med JSON:
- forklaring: högst två korta meningar på vanlig svenska om vad programmen är. Vet du inte vad ett program är: skriv
  att du inte vet. Nämn inga tider, datum eller versionsnummer, och säg inget om varför det kraschade."""
EXPLAIN_SCHEMA = {"type": "object", "properties": {"forklaring": {"type": "string"}}, "required": ["forklaring"]}


def explain(names, model=None):
    """Kakan's two sentences on programs the code doesn't know – "" when she couldn't or named what she mustn't."""
    if not names:
        return ""
    import notiser  # noqa: PLC0415 – the same guard as the build log's explanation
    import sortera  # noqa: PLC0415
    got = sortera.ask_json(EXPLAIN_PROMPT, "Programmen: " + ", ".join(names), EXPLAIN_SCHEMA, model)
    text = " ".join(str((got or {}).get("forklaring", "")).split())
    if not text or notiser.NAMED.search(text) or len(text) > 400:
        return ""
    return text


def version_line():
    out = []
    try:
        version = Path("/usr/share/goblincakes/version").read_text().strip()
        variant = Path("/usr/share/goblincakes/variant").read_text().strip()
        out.append(f"GOBLINCAKES **{version}** ({variant})")
    except OSError:
        pass
    try:
        data = json.loads(run(["rpm-ostree", "status", "--json"], 30) or "{}")
        staged = next((d for d in data.get("deployments", []) if d.get("staged")), None)
        if staged:
            out.append(f"en ny version väntar på omstart (hämtad {when(staged.get('timestamp', 0))})")
    except ValueError:
        pass
    return ", ".join(out)


def health(model=None):
    """(answer, explained) – everything from the computer, now."""
    import aftercheck  # noqa: PLC0415
    import systools  # noqa: PLC0415
    lines, todo, unknown = [], [], []
    head = version_line()
    if head:
        lines.append(f"**Systemet:** {head}.")
    # The check after the update, run now (the same as at login: own services, the top bar, the local AI …)
    now = aftercheck.look()
    update = aftercheck.load().get("update") or {}
    broke_with = set(update.get("broke") or {})
    broken = [(k, r["text"]) for k, r in now.items() if not r["ok"] and not aftercheck.harmless(k)]
    new = [(k, t) for k, t in broken if k in broke_with]
    old = [(k, t) for k, t in broken if k not in broke_with]
    fine = sum(r["ok"] for r in now.values())
    safe = sum(1 for k, r in now.items() if not r["ok"] and aftercheck.harmless(k))
    if not broken:
        lines.append(f"**GOBLINCAKES egna delar:** alla {fine} fungerar (kollat nu).")
    else:
        part = [f"**GOBLINCAKES egna delar:** {fine} fungerar, {len(broken)} trasig{'a' if len(broken) > 1 else ''} "
                "(kollat nu):"]
        part += [f"- ✘ **{aftercheck.name(k)}:** {t} – gick sönder med senaste uppdateringen" for k, t in new]
        part += [f"- ✘ **{aftercheck.name(k)}:** {t} – inget nytt, var så redan före senaste uppdateringen" for k, t in old]
        lines.append("\n".join(part))
        todo += [aftercheck.name(k) for k, _ in new]
    # Crashes, the last CRASH_DAYS days
    crashes = systools.crashes()
    groups = {}
    for c in crashes:
        groups.setdefault(c["name"], []).append(c)
    if not groups:
        lines.append(f"**Krascher:** inga de senaste {systools.CRASH_DAYS} dygnen.")
    else:
        part = [f"**Krascher de senaste {systools.CRASH_DAYS} dygnen:** {len(crashes)} st."]
        for name, items in sorted(groups.items(), key=lambda g: -max(c["time"] for c in g[1])):
            note = systools.known(name)
            harmless = "ofarlig" in note.lower()
            part.append(f"- **{name}** {times(len(items))}, senast {when(max(c['time'] for c in items))}"
                        + (" – känt och ofarligt" if harmless else f" – {note.split('.')[0]}" if note else ""))
            if not note:
                unknown.append(name)
            if len(items) >= 3 and not harmless:
                todo.append(f"{name} kraschar ofta")
        lines.append("\n".join(part))
    # Failed services (system and user) that the check above doesn't already name
    named = {aftercheck.name(k) for k in now}
    failed = []
    for args in ([], ["--user"]):
        for line in run(["systemctl", *args, "--failed", "--no-legend", "--plain"]).splitlines():
            unit = line.split()[0] if line.split() else ""
            if unit and unit.replace("\\x2d", "-") not in named:
                failed.append(unit)
    harmless_units = [u for u in failed if "ofarlig" in systools.known(u.replace("\\x2d", "-")).lower()]
    other_units = [u for u in failed if u not in harmless_units]
    if other_units:
        lines.append("**Tjänster som misslyckats:**\n" + "\n".join(f"- ✘ {u.replace(chr(92) + 'x2d', '-')}" for u in other_units))
        todo += other_units
    elif harmless_units:
        lines.append(f"**Tjänster:** inga trasiga ({len(harmless_units)} kända ofarliga fel, de är alltid där).")
    elif safe:
        lines.append(f"**Tjänster:** inga trasiga ({safe} kända ofarliga fel, de är alltid där).")
    else:
        lines.append("**Tjänster:** inga trasiga.")
    explained = explain(unknown, model)
    if explained:
        lines.append(f"**Vad programmen är** (Kakans förklaring): {explained}")
    if todo:
        verdict = f"Ja – titta på: {', '.join(dict.fromkeys(todo))}. Vill du att det lagas: {SAY_CLAUDE}"
    elif old:
        verdict = ("Nej, inget nytt. Det som är markerat ✘ ovan har varit så ett tag – vill du att det lagas: "
                   + SAY_CLAUDE)
    else:
        verdict = "Nej, datorn mår bra."
    return ("\n\n".join(lines) + f"\n\n**Behöver du göra något?** {verdict}\n\n**Hämtat från:** kontrollen efter "
            "uppdateringen (körd nu), datorns kraschlogg och systemd"), bool(explained)


# ── Felkorten ───────────────────────────────────────────────────────────────────
# Each check: (ok, text, what to do) – ok None = only information.

def discord_checks():
    app = HOME / ".local/share/discord-app"
    launcher = app / "discord"
    out = []
    if not launcher.exists():
        flatpak = (HOME / ".local/share/flatpak/app/com.discordapp.Discord").is_dir()
        out.append((False, "Discord är inte installerat (~/.local/share/discord-app/discord finns inte)"
                    + (" – bara den gamla Flatpak-versionen finns" if flatpak else ""),
                    "Installera Discord i GOBLINCAKES Config → Program, eller kör `goblin update --only discord`."))
        return out
    head = launcher.read_bytes()[:4096]
    if head.startswith(b"#!"):
        bin_ok = (app / "discord.bin").exists()
        out.append((bin_ok, "Startskriptet är rätt (GOBLINCAKES lilla skript, Discords program bredvid som discord.bin)"
                    if bin_ok else "Startskriptet finns, men Discords program discord.bin bredvid saknas",
                    "Kör `goblin update --only discord` – det hämtar Discords program igen."))
    elif b"GOBLINCAKES" in head or b"GOBLINCAKES" in launcher.read_bytes()[-4096:]:
        out.append((False, "Discords startfil är trasig: rader från GOBLINCAKES har skjutits in i Discords program",
                    "Kör `/usr/libexec/goblincakes-config-install discord-launcher` och starta Discord igen."))
    else:
        out.append((None, "Discords eget program ligger där startskriptet ska ligga – inloggningen byter det", ""))
    settings = HOME / ".config/discord/launcher_settings.toml"
    try:
        if re.search(r'^\s*distribution\s*=\s*"phoenix"', settings.read_text(), re.M):
            out.append((None, "Du kör Discords nya version (phoenix) – den startas av samma startskript", ""))
    except OSError:
        pass
    running = run(["pgrep", "-af", r"discord-app/discord|discord-phoenix|/app-[0-9.]+/Discord"]).strip()
    out.append((None, "Discord **kör just nu**" if running else "Discord kör **inte** just nu", ""))
    auto = HOME / ".config/autostart/discord.desktop"
    try:
        line = next((x[5:] for x in auto.read_text().splitlines() if x.startswith("Exec=")), "")
        target = line.split()[0] if line.split() else ""
        target = os.path.expanduser(target)
        hidden = re.search(r"^(?:Hidden=true|X-GNOME-Autostart-enabled=false)", auto.read_text(), re.M)
        if hidden:
            out.append((None, "Autostarten är avslagen – Discord startar inte av sig själv vid inloggning", ""))
        elif target and not Path(target).exists():
            out.append((False, f"Autostarten pekar på `{target.replace(str(HOME), '~')}`, som inte finns längre "
                               "(Discord skrev sin egen sökväg vid en uppdatering)",
                        "Logga ut och in – inloggningen rättar raden. Byt inte versionsnumret för hand."))
        else:
            out.append((True, "Autostarten vid inloggning finns och pekar på ett program som finns", ""))
    except OSError:
        out.append((None, "Ingen autostart – Discord startar inte av sig själv vid inloggning (slå på \"Öppna "
                          "Discord\" i Discords inställningar → Windows-inställningar om du vill det)", ""))
    state = run(["systemctl", "--user", "show", "--property=ActiveState,Result", "app-discord@autostart.service"])
    if "ActiveState=failed" in state:
        log = run(["journalctl", "--user", "-b", "-u", "app-discord@autostart.service", "-n", "40", "--no-pager", "-o", "cat"])
        segv = re.search(r"status=11/SEGV|SIGSEGV", log)
        out.append((False, "Starten vid inloggning misslyckades (app-discord@autostart.service)"
                    + (" – Discord kraschade direkt (SEGV)" if segv else ""),
                    "Kör `/usr/libexec/goblincakes-config-install discord-launcher` och starta Discord igen."
                    if segv else f"Starta Discord från menyn och se om det kommer ett fel – annars {SAY_CLAUDE}"))
    import systools  # noqa: PLC0415
    crashed = [c for c in systools.crashes("discord")]
    if crashed:
        trap = any(c["signal"] in ("SIGTRAP", "TRAP") for c in crashed)
        out.append((False if len(crashed) >= 3 else None,
                    f"Discord har kraschat {times(len(crashed))} de senaste {systools.CRASH_DAYS} dygnen, senast "
                    f"{when(crashed[-1]['time'])} ({crashed[-1]['signal']})",
                    ("Kraschar den när du streamar eller delar skärmen: dela hela skärmen i stället för ett fönster, "
                     "eller stäng av H.264-hårdvaruacceleration i Discord (Röst och video → Avancerat).") if trap
                    else f"Händer det igen: {SAY_CLAUDE}"))
    else:
        out.append((True, f"Inga krascher i Discord de senaste {systools.CRASH_DAYS} dygnen", ""))
    return out


RECORDER_FAILED = re.compile(r"^(?:Kunde inte|OBS startade inte|OBS spelar redan in|OBS sa inte|OBS stopped recording by "
                             r"itself|screen capture frozen|KDE asks for the screen|Traceback)", re.M)


def recorder_checks(question):
    cfg_dir = HOME / ".config/goblincakes"
    out = []
    try:
        cfg = json.loads((cfg_dir / "recorder.json").read_text())
    except (OSError, ValueError):
        cfg = {}
    on = (cfg_dir / "recorder-on").exists()
    out.append((on, "GoblinRecorder är påslaget" if on else "GoblinRecorder är **avslaget**",
                "Öppna GoblinRecorder och tryck **Starta inspelningstjänsten** överst."))
    active = run(["systemctl", "--user", "is-active", "goblincakes-recorder"]).strip()
    out.append((active == "active", f"Tjänsten goblincakes-recorder {'kör' if active == 'active' else 'är ' + (active or 'okänd')}",
                "Öppna GoblinRecorder och tryck **Starta inspelningstjänsten** överst."))
    status = {}
    try:
        status = json.loads((HOME / ".cache/goblincakes/recorder-status.json").read_text())
    except (OSError, ValueError):
        pass
    if active == "active":
        age = time.time() - float(status.get("time") or 0) if status.get("time") else None
        out.append((age is not None and age < 90, "Tjänsten svarar (statusen är färsk)" if age is not None and age < 90
                    else "Tjänsten kör men har inte skrivit någon status – den kan ha hängt sig" if age is None
                    else f"Tjänsten kör men har inte skrivit sin status på {int(age // 60)} min – den kan ha hängt sig",
                    "Kör `systemctl --user restart goblincakes-recorder`."))
    obs = bool(run(["flatpak", "info", "com.obsproject.Studio"], 15).strip())
    out.append((obs, "OBS finns installerat" if obs else "OBS är **inte installerat** – GoblinRecorder spelar in med OBS",
                "Installera OBS i GOBLINCAKES Config → Program."))
    for key, label in (("error", "Senaste felet"), ("obsError", "OBS-fel"), ("cs2Error", "CS2-fel")):
        if status.get(key):
            out.append((False, f"{label} just nu: {status[key]}", "Det står vad som gick fel – öppna OBS-fönstret och "
                        "titta om en ruta väntar på svar. Annars " + SAY_CLAUDE))
    if status and status.get("screen") is False:
        out.append((False, "Skärmfångsten i OBS fungerar inte (skärmen är inte vald eller bilden står still)",
                    "Öppna OBS och välj skärmen i KDE-rutan. Tryck aldrig Reload på källan Skärm (då glöms valet)."))
    q = question.lower()
    wants = [(k, label) for k, label, words in (("raid", "raidbossar", r"raid|boss"), ("mplus", "Mythic+-nycklar", r"m\+|mythic|nyckel|key"),
                                                ("cs2", "CS2-matcher", r"cs2|counter"))
             if re.search(words, q)] or [("raid", "raidbossar"), ("mplus", "Mythic+-nycklar"), ("cs2", "CS2-matcher")]
    for key, label in wants:
        if key in cfg:
            out.append((bool(cfg[key]), f"Inspelning av {label} är {'på' if cfg[key] else '**av**'}",
                        "Slå på det under Inställningar i GoblinRecorder."))
    if any(k == "raid" for k, _ in wants) and cfg.get("raidLevels"):
        names = {"lfr": "LFR", "normal": "Normal", "heroic": "Heroic", "mythic": "Mythic"}
        out.append((None, "Raid spelas bara in på: " + ", ".join(names.get(x, x) for x in cfg["raidLevels"]), ""))
    if any(k == "mplus" for k, _ in wants) and cfg.get("mplusMin"):
        out.append((None, f"Nycklar spelas in från nivå {cfg['mplusMin']}", ""))
    if status.get("wow"):
        out.append((bool(status.get("logging")), "WoW kör och skriver stridsloggen" if status.get("logging") else
                    "WoW kör men skriver **ingen stridslogg** – GoblinRecorder ser bossarna och nycklarna i den",
                    "Skriv `/combatlog` i WoW (och slå på Advanced Combat Logging under System → Network)."))
    if any(k == "cs2" for k, _ in wants) and cfg.get("cs2"):
        out.append((bool(status.get("cs2Listening")), "CS2-lyssnaren är igång (spelet skickar matcherna dit)"
                    if status.get("cs2Listening") else "CS2-lyssnaren är inte igång", f"Starta om GoblinRecorder-fönstret – annars {SAY_CLAUDE}"))
    # The service's own log, two days: the latest recording saved and what went wrong after it
    saved, problems = None, []
    games = {k for k, _ in wants}
    want_cs2, want_wow = "cs2" in games, bool(games & {"raid", "mplus"})
    for line in run(["journalctl", "--user", "-u", "goblincakes-recorder", "--since=-7d", "--no-pager", "-o", "json"],
                    20).splitlines():
        try:
            d = json.loads(line)
            msg = re.sub(r"^\d\d:\d\d:\d\d ", "", str(d.get("MESSAGE") or ""))
            at = int(d["__REALTIME_TIMESTAMP"]) / 1e6
        except (ValueError, KeyError, TypeError):
            continue
        if msg.startswith("saved "):
            is_cs2 = " CS2 " in msg
            if (is_cs2 and want_cs2) or (not is_cs2 and want_wow):
                saved = (at, msg[6:])
            problems = []
        elif RECORDER_FAILED.search(msg):
            problems.append((at, msg.splitlines()[0][:200]))
    out.append((None, f"Senast sparade inspelning: {when(saved[0])} – {saved[1][:90]}" if saved else
                "Ingen sådan inspelning sparad de senaste 7 dygnen", ""))
    for at, msg in problems[-3:]:
        out.append((False, f"Loggen {when(at)}: {msg}", "Det står vad som gick fel. Hjälper det inte: " + SAY_CLAUDE))
    return out


CARD_TITLES = {"kort_discord": ("Discord", "Discords startfiler, autostarten, kraschloggen"),
               "kort_recorder": ("GoblinRecorder", "GoblinRecorders tjänst, status och inställningar, OBS, tjänstens logg")}
ALL_FINE = {"kort_discord": "Starta Discord från menyn och säg vad som händer (en felruta, ingenting alls?) – eller ",
            "kort_recorder": ("Det ser ut att fungera nu. Missades en viss boss, nyckel eller match: säg vilken och när "
                              "(och svårighetsgraden) så letar jag i loggen – eller ")}


def card(sort, question):
    title, sources = CARD_TITLES[sort]
    checks = discord_checks() if sort == "kort_discord" else recorder_checks(question)
    rows = [("✔ " if ok else "✘ " if ok is False else "· ") + text for ok, text, _ in checks]
    bad = [(text, todo) for ok, text, todo in checks if ok is False and todo]
    lines = [f"Jag kollade {title} steg för steg (kollat nu, inget ändrat):\n" + "\n".join(f"- {r}" for r in rows)]
    if bad:
        lines.append(f"**Det som är fel:** {bad[0][0]}.\n\n**Gör så här:** {bad[0][1]}")
        if len(bad) > 1:
            lines.append("Hjälper det inte, ta nästa ✘ i listan.")
        verdict = "Ja – se **Gör så här** ovan."
    else:
        lines.append("Jag hittar inget fel i det jag kan kolla.")
        verdict = ALL_FINE[sort] + SAY_CLAUDE
    before = known_before(question)
    if before:
        lines.append(before)
    return "\n\n".join(lines) + f"\n\n**Behöver du göra något?** {verdict}\n\n**Hämtat från:** {sources} (kollat nu)"


def handle(question, model=None):
    """The answer for the computer's health or a fault with a card, or None = the old way. Never raises."""
    try:
        sort = kind(question)
        if sort == "halsa":
            answer, explained = health(model)
            return {"answer": answer, "kind": sort, "explained": explained}
        if sort in CARD_TITLES:
            return {"answer": card(sort, question), "kind": sort, "explained": False}
    except Exception:  # noqa: BLE001 – a tool missing: the old way
        return None
    return None


if __name__ == "__main__":
    if sys.argv[1:2] == ["sort"]:  # only the sorting – no check run, no model
        print(kind(" ".join(sys.argv[2:])) or "gamla vägen")
    else:
        print((handle(" ".join(sys.argv[1:])) or {}).get("answer", "(den gamla vägen)"))
