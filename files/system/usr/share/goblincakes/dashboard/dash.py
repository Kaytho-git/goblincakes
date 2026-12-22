"""GOBLINCAKES Dashboard – what the window shows, read without Qt (so it can be tried from a terminal):

    python3 dash.py apps|system|top|player|quota|projects|project <mapp>|browse [mapp]|tray <namn>|notices|recorder|bottom|views|config
    python3 dash.py save < {"views": [...], "apps": [...]}

apps()         the programs in the menu (the same folders as Goblin AI's `program`), with icon and group
System         CPU/GPU/temperature/RAM/disk now, with the history since the window was opened
player()       what is playing (MPRIS): playing, then the last one that played, then music programs; control() = previous/play-pause/next
quota()        what the quota widget saved (~/.cache/goblincakes/quota.json)
projects()     the folders in Goblin AI's PROJEKT → MAPPAR (~/.config/goblincakes/ai-mappar.json – one list)
browse(path)   the dashboard's own folder chooser (+ in PROJEKT); power() = the logout screen
tray(name)     the rows behind a system tray icon: nätverk, ljud, bluetooth, notiser, urklipp, enheter
notices()      the notifications (goblincakes-notifications) and how many are unread – the NOTISER icon's number
recorder()     GoblinRecorder's checks (OBS, WoW, the combat log, recording) – the GOBLINRECORDER frame
views()        the views (SPEL, JOBB, …) and which frames each shows – chosen in Config → Dashboard
Only the standard library; every command has a short timeout and a missing program gives an empty answer.
"""
import json
import os
import re
import shutil
import subprocess
import sys
import time
from pathlib import Path

sys.path.insert(1, str(Path(__file__).resolve().parent.parent / "ai"))
import ainame  # noqa: E402 – the AI's name (Goblin AI, or the one chosen)

HOME = Path.home()
CONFIG = Path(os.environ.get("XDG_CONFIG_HOME") or HOME / ".config") / "goblincakes"
CACHE = Path(os.environ.get("XDG_CACHE_HOME") or HOME / ".cache") / "goblincakes"
FOLDERS = CONFIG / "ai-mappar.json"       # shared with Goblin AI (PROJEKT → MAPPAR)
SETTINGS = CONFIG / "dashboard.json"      # {"views", "view"} – the programs at the bottom are the dock's (shared)
QUOTA = CACHE / "quota.json"
QUOTA_HELPER = Path(__file__).resolve().parents[3] / "libexec/goblincakes-quota"
BATTERY_HELPER = Path(__file__).resolve().parents[3] / "libexec/goblincakes-device-battery"
# Written by goblincakes-notifications (a user service listening on the session bus) – Plasma's own history
# can't be read from outside plasmashell
NOTICES = Path(os.environ.get("XDG_STATE_HOME") or HOME / ".local/state") / "goblincakes/notiser.json"
# Written every few seconds by GoblinRecorder's service (libexec/goblincakes-recorder) – the GOBLINRECORDER frame
RECORDER_STATUS = CACHE / "recorder-status.json"
OBS_APP = "com.obsproject.Studio"

DATA_DIRS = [Path(p) for p in os.environ.get("GOBLINCAKES_DASHBOARD_APPS", "").split(":") if p] or [
    Path("/usr/share/applications"), Path("/var/lib/flatpak/exports/share/applications"),
    HOME / ".local/share/flatpak/exports/share/applications", HOME / ".local/share/applications"]
GROUPS = (("Game", "Spel"), ("AudioVideo", "Ljud och video"), ("Graphics", "Bild"), ("Network", "Internet"),
          ("Office", "Kontor"), ("Development", "Utveckling"), ("Settings", "Inställningar"),
          ("System", "System"), ("Utility", "Verktyg"))
# At the bottom when neither dashboard.json nor the dock says anything
STANDARD_APPS = ["com.mitchellh.ghostty.desktop", "org.mozilla.firefox.desktop", "org.kde.dolphin.desktop",
                 "steam.desktop", "goblin-ai.desktop", "goblincakes-config.desktop"]
MPRIS = "org.mpris.MediaPlayer2."
PLAYER = "org.mpris.MediaPlayer2.Player"
MUSIC_APPS = ("goblinamp", "spotify", "elisa", "strawberry", "audacious", "rhythmbox", "lollypop", "amberol",
              "clementine", "deadbeef", "tauon", "quodlibet", "cider", "tidal", "deezer", "youtube", "qmmp", "mpd")


def run(cmd, timeout=3):
    """The command's output, or "" (missing program, error, too slow)."""
    try:
        return subprocess.run(cmd, capture_output=True, text=True, timeout=timeout).stdout
    except (OSError, subprocess.SubprocessError):
        return ""


def busctl(*args, timeout=3):
    out = run(["busctl", "--user", "--json=short", *args], timeout)
    try:
        return json.loads(out) if out.strip() else None
    except ValueError:
        return None


# ── The programs ──────────────────────────────────────────────

def _field(text, key):
    m = re.search(rf"^{key}\[sv\]=(.+)$", text, re.M) or re.search(rf"^{key}=(.+)$", text, re.M)
    return m.group(1).strip() if m else ""


def apps():
    """[{id, name, kind, icon, group, words, path}] sorted by name – a hidden copy in the home folder hides
    the image's, and programs meant for another desktop only (OnlyShowIn without KDE) are left out."""
    found = {}
    for folder in DATA_DIRS:
        for f in sorted(folder.glob("*.desktop")):
            try:
                text = f.read_text(errors="replace").split("\n[Desktop Action", 1)[0]
            except OSError:
                continue
            only = _field(text, "OnlyShowIn")
            if (re.search(r"^(NoDisplay|Hidden)=true", text, re.M) or not _field(text, "Name")
                    or "Type=Application" not in text or (only and "KDE" not in only.split(";"))
                    or "KDE" in _field(text, "NotShowIn").split(";")):
                found.pop(f.name, None)
                continue
            cats = _field(text, "Categories").split(";")
            found[f.name] = {
                "id": f.name, "name": _field(text, "Name"), "kind": _field(text, "GenericName"),
                "icon": _field(text, "Icon"), "path": str(f),
                "group": next((sv for en, sv in GROUPS if en in cats), "Övrigt"),
                "words": " ".join(re.findall(r"^(?:Keywords|GenericName|Name|Comment)(?:\[[\w@]+\])?=(.+)$",
                                             text, re.M)).lower() + " " + f.stem.lower()}
    return sorted(found.values(), key=lambda a: a["name"].lower())


# NOTISER (14 Nov, the user: "Kakan skulle kolla vad notisen innebar"): a notice from a program with a window of its
# own (Discord, ChatGPT, Steam – a shown desktop entry) opens that program; every other one (Goblin AI's builds and
# reminders, crashes, Flatpak, kded6's system notices) goes to Kakan as a question – goblin-ai --ask.
# The senders whose notices the map, the build status and the computer's logs can say something about
OURS = re.compile(r"goblin|kde|plasma|system|krasch|flatpak|discover|kwin|^$", re.I)


def notice_question(app, summary, body, when):
    text = " – ".join(x for x in (summary, body) if x)
    if not OURS.search(app or ""):
        # 22 Dec: Discord's "7.16.2 is now available" was looked up in the map and called a GOBLINCAKES version
        return (f"Jag tryckte på en notis i dashboarden (från {app}, {when}):\n\"{text}\"\n\n"
                f"Den kommer från programmet {app}, inte från GOBLINCAKES. Förklara kort på vanlig svenska vad den betyder "
                "och om jag behöver göra något. Säg bara det som står i den eller som du vet om programmet – framgår det "
                "inte vad den syftar på: säg det.")
    return (f"Jag tryckte på en notis i dashboarden (från {app or 'okänt program'}, {when}):\n\"{text}\"\n\n"
            "Kolla vad den innebär med dina verktyg (kartan goblincakes först om det gäller GOBLINCAKES egna delar – där "
            "står kända fel och vad man gör, byggstatus för byggen, systemfel och loggen för krascher och "
            "systemmeddelanden) och förklara kort på vanlig svenska vad den betyder och om jag behöver göra något.")


def start(cmd, name, cwd=None):
    """Starts a program detached in a systemd unit of its own (P8, 13 Nov): started straight from the dashboard it
    stayed in the dashboard's unit (dbus-…-org.goblincakes.dashboard@0.service) – Goblin AI, GoblinAmp, terminals
    counted as the dashboard in CPU/memory, and the memory guard (systemd-oomd) saw them as one. A scope keeps the
    dashboard's environment (as before); app-<name>-<random>.scope like KDE's own. OSError as before.
    Our own programs' output goes to the journal (21 Dec: Goblin AI's glass log was lost in /dev/null)."""
    if name.startswith("goblin") and shutil.which("systemd-cat"):
        cmd = ["systemd-cat", f"--identifier={name}", *cmd]
    if shutil.which("systemd-run"):
        unit = "app-goblincakes-" + re.sub(r"[^A-Za-z0-9_.-]", "_", name)[:60] + "-" + os.urandom(4).hex()
        cmd = ["systemd-run", "--user", "--scope", "--quiet", "--collect", "--slice=app.slice",
               f"--unit={unit}", "--", *cmd]
    subprocess.Popen(cmd, cwd=cwd, start_new_session=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)


def launch(path_or_id):
    """Starts a program from its desktop file (detached). "" or why not."""
    stem = Path(path_or_id).stem if path_or_id.endswith(".desktop") else path_or_id
    cmd = ["gtk-launch", stem] if shutil.which("gtk-launch") else ["gio", "launch", path_or_id]
    try:
        start(cmd, stem)
    except OSError as e:
        return f"Kunde inte starta: {e}"
    return ""


def settings():
    try:
        data = json.loads(SETTINGS.read_text())
        return data if isinstance(data, dict) else {}
    except (OSError, ValueError):
        return {}


def save_settings(data):
    """Whole or not at all (a reading at the same moment – NOTISER is marked read in a thread – must never see half
    a file, take it for empty and write the views away)."""
    SETTINGS.parent.mkdir(parents=True, exist_ok=True)
    tmp = SETTINGS.with_name(f".{SETTINGS.name}.{os.getpid()}")
    tmp.write_text(json.dumps(data, ensure_ascii=False, indent=1))
    os.replace(tmp, SETTINGS)


# ── The views (step 3): which frames each view shows, chosen in GOBLINCAKES Config → Dashboard ──

FRAMES = [("projects", "Projekt", "dina mappar – öppna i VS Code, Claude Code"),
          ("system", "System", "CPU, GPU, temperatur, RAM, disk"),
          ("wow", "WoW Stats", "karaktärer och senaste raiden (Warcraft Logs; bild, M+ och PvP med Blizzard-nyckeln)"),
          ("cs2", "CS2 Stats", "de senaste matcherna och kartorna"),
          ("builds", "Byggen", "Byggen på GitHub – dina repon (välj under GITHUB nedan)"),
          ("reports", ainame.name(), ainame.gen() + " rapporter"),
          ("claude", "AI-kartan", "vad Claude Code, Codex eller " + ainame.name() + " gör just nu – kartan i mitten"),
          ("addons", "Tillägg", "WoW-tilläggen i WowUp – uppdateringar, GoblinUp i mitten (när WowUp finns)"),
          ("wowinfo", "WoW-läget", "WoW Token (Köp token), veckoreset och realmstatus – med Blizzard-nyckeln nedan")]
SIDES = {"left": 3, "right": 2}           # at most this many frames on each side
MAX_VIEWS = 6
DEFAULT_VIEWS = [{"name": "SPEL", "left": ["projects", "system"], "right": ["wow", "cs2"]},
                 {"name": "JOBB", "left": ["projects", "system", "claude"], "right": ["builds", "reports"]}]
# Which frame a middle belongs to: a middle whose frame is not in the view opens as the programs
MID_FRAME = {"system": "system", "project": "projects", "raid": "wow", "char": "wow", "mplus": "wow", "cs2": "cs2",
             "builds": "builds", "reports": "reports", "claude": "claude"}


# What the middle shows when the dashboard opens (Meta) – Config → Dashboard (13 Nov, the user: the AI map as standard,
# "låt användaren bestämma i config"). "last" = where it was left, per view (as before 13 Nov).
STARTS = [("claude", "AI-kartan", "vad Claude Code, Codex eller " + ainame.name() + " gör – VILANDE när ingen jobbar"),
          ("apps", "Program", "alla program och sökningen"),
          ("last", "Där du var senast", "det du tittade på sist i vyn")]


# How the dashboard looks – Config → Dashboard (Dashboard v2, 5 Dec): Klassisk stays the standard
LOOKS = [("klassisk", "Klassisk", "ramar till vänster och höger, vyer att bläddra mellan"),
         ("v2", "v2 – Panelen", "meny till vänster, mitten byts – under uppbyggnad")]


def look(saved=None):
    saved = settings() if saved is None else saved
    chosen = saved.get("look")
    return chosen if chosen in {s[0] for s in LOOKS} else "klassisk"


def end_running_dashboard():
    """After a new look: the dashboard waiting hidden ends, so the next Meta starts it with the other window."""
    for exe in (Path(__file__).resolve().parents[3] / "bin/goblin-dashboard", Path("/usr/bin/goblin-dashboard")):
        if exe.exists():
            try:
                subprocess.run([sys.executable, str(exe), "--quit"], capture_output=True, timeout=10)
            except (OSError, subprocess.SubprocessError):
                pass
            return


def start_mid(saved=None):
    saved = settings() if saved is None else saved
    start = saved.get("start")
    return start if start in {s[0] for s in STARTS} else "claude"


def mid_fits(mid, view):
    if mid == "claude":                   # the AI map is there in every view (it may be where it opens)
        return True
    if mid == "goblinup":                 # GoblinUp (18 Nov): in every view – as long as WowUp is there
        return wowup_installed()
    frame = MID_FRAME.get(str(mid).split(":", 1)[0])
    return mid == "apps" or bool(frame and frame in view.get("left", []) + view.get("right", []))


def views(saved=None):
    """The views, cleaned: [{name, left, right, mid}] – known frames only, each at most once per view."""
    saved = settings() if saved is None else saved
    rows = saved.get("views")
    if not isinstance(rows, list) or not rows:
        rows = [dict(v, mid=saved.get("mid") or "apps") if i == 0 else dict(v) for i, v in enumerate(DEFAULT_VIEWS)]
    known = {f[0] for f in FRAMES}
    out = []
    for row in rows[:MAX_VIEWS]:
        if not isinstance(row, dict):
            continue
        seen, view = set(), {"name": (str(row.get("name") or "").strip() or f"VY {len(out) + 1}")[:16]}
        for side, most in SIDES.items():
            ids = [i for i in row.get(side) or [] if isinstance(i, str) and i in known and i not in seen][:most]
            seen.update(ids)
            view[side] = ids
        mid = row.get("mid") if isinstance(row.get("mid"), str) else "apps"
        view["mid"] = mid if mid_fits(mid, view) else "apps"
        out.append(view)
    return out or [dict(v, mid="apps") for v in DEFAULT_VIEWS]


def claude_frame_once(saved):
    """CLAUDE CODE (13 Nov) into an existing JOBB view once – where there is room (Config → Dashboard moves it).
    Returns True when the views were changed (and saved)."""
    if saved.get("claudeFrame") or not isinstance(saved.get("views"), list):
        return False
    saved["claudeFrame"] = True
    rows = views(saved)
    if not any("claude" in v["left"] + v["right"] for v in rows):
        work = [v for v in rows if v["name"] == "JOBB"] + [v for v in rows if v["name"] != "JOBB"]
        for v in work:
            side = next((k for k in ("left", "right") if len(v[k]) < SIDES[k]), None)
            if side:
                v[side].append("claude")
                break
        saved["views"] = rows
    try:
        save_settings(saved)
    except OSError:
        pass
    return True


# ── GoblinUp (18 Nov, the user): WowUp's add-ons in the middle, a view of its own and TILLÄGG in SPEL where SYSTEM
# was – only while WowUp is installed (the user: "ska bara kopplas in om wowup är installerat") ──
WOWUP_APPIMAGE = Path(os.environ.get("GOBLINCAKES_WOWUP_APPIMAGE", Path.home() / "AppImages/WowUp.AppImage"))
WOWUP_HELPER = os.environ.get("GOBLINCAKES_WOWUP", "/usr/libexec/goblincakes-wowup")
GOBLINUP_VIEW = "GOBLINUP"


def wowup_installed():
    return WOWUP_APPIMAGE.is_file()


def goblinup_views(saved):
    """WowUp installed → once: the GOBLINUP view (the frames of SPEL as they were, GoblinUp in the middle) and TILLÄGG
    in SPEL instead of SYSTEM. WowUp gone → both out again (SYSTEM back). Returns True when the views were changed."""
    on = wowup_installed()
    if bool(saved.get("goblinup")) == on:
        return False
    rows = views(saved)
    if on:
        spel = next((v for v in rows if v["name"] == "SPEL"), None) or next(
            (v for v in rows if "wow" in v["left"] + v["right"]), None)
        if not any(v["name"] == GOBLINUP_VIEW for v in rows) and len(rows) < MAX_VIEWS:
            base = spel or DEFAULT_VIEWS[0]
            rows.append({"name": GOBLINUP_VIEW, "left": list(base["left"]), "right": list(base["right"]),
                         "mid": "goblinup"})
        if spel and "addons" not in spel["left"] + spel["right"]:
            for side in ("left", "right"):
                if "system" in spel[side]:
                    spel[side][spel[side].index("system")] = "addons"
                    break
            else:
                side = next((k for k in ("left", "right") if len(spel[k]) < SIDES[k]), None)
                if side:
                    spel[side].append("addons")
    else:
        rows = [v for v in rows if not (v["name"] == GOBLINUP_VIEW and v.get("mid") in ("goblinup", "apps"))] or rows
        for v in rows:
            for side in ("left", "right"):
                if "addons" in v[side]:
                    i = v[side].index("addons")
                    if "system" in v["left"] + v["right"]:
                        v[side].pop(i)
                    else:
                        v[side][i] = "system"
    saved["views"] = rows
    saved["view"] = min(view_index(saved, rows), len(rows) - 1)
    saved["goblinup"] = on
    try:
        save_settings(saved)
    except OSError:
        pass
    return True


def wowup(timeout=8):
    """GoblinUp's list: goblincakes-wowup status (WowUp's own file; the port only answers whether it can be steered)."""
    if not wowup_installed():
        return {"installed": False}
    try:
        out = subprocess.run([WOWUP_HELPER, "status"], capture_output=True, text=True, timeout=timeout).stdout
        return json.loads(out)
    except (OSError, ValueError, subprocess.SubprocessError):
        return {"installed": True, "clients": [], "error": True}


def wowup_act(*args, timeout=420):
    """A GoblinUp button: goblincakes-wowup <args> – {ok, why, …}."""
    try:
        out = subprocess.run([WOWUP_HELPER, *args], capture_output=True, text=True, timeout=timeout).stdout
        return json.loads(out)
    except subprocess.TimeoutExpired:
        return {"ok": False, "why": "WowUp blev inte klart i tid – titta i WowUp."}
    except (OSError, ValueError, subprocess.SubprocessError):
        return {"ok": False, "why": "GoblinUp kom inte åt WowUp."}


def view_index(saved=None, rows=None):
    saved = settings() if saved is None else saved
    rows = views(saved) if rows is None else rows
    try:
        return max(0, min(len(rows) - 1, int(saved.get("view") or 0)))
    except (TypeError, ValueError):
        return 0


def save_views(rows, apps_ids=None, start=None, chosen_look=None):
    """From Config: the views, and (when they were changed) the programs at the bottom – shared with the dock, so
    they are written there. The dashboard reads them the next time it is shown."""
    saved = settings()
    saved["views"] = views({"views": rows})
    saved["view"] = view_index(saved, saved["views"])
    saved.pop("mid", None)                # from step 1–2: now one per view
    saved.pop("apps", None)               # until 10 Nov an own list for the dashboard: now shared with the dock
    if start in {s[0] for s in STARTS}:
        saved["start"] = start
    if chosen_look in {s[0] for s in LOOKS}:
        saved["look"] = chosen_look
    save_settings(saved)
    if apps_ids is not None:
        return save_shared_apps([a for a in apps_ids if isinstance(a, str)])
    return True


LAYOUT = CONFIG / "desktop-layout.json"   # goblincakes-desktop-layout: the dock's apps, saved while it is gone

# GOBLINCAKES' own programs, small above the programs at the bottom (10 Nov, the user's choice: only these five;
# 13 Nov, the user: Barnläge too)
OWN_APPS = ["goblincakes-config.desktop", "goblin-ai.desktop", "goblin-recorder.desktop", "goblin-amp.desktop",
            "goblin-share.desktop", "goblin-kids.desktop"]


def own_apps(all_apps=None):
    """GOBLINCAKES' own programs shown small above the programs at the bottom in every view (OWN_APPS, in that order)."""
    by_id = {a["id"]: a for a in (all_apps if all_apps is not None else apps())}
    return [by_id[i] for i in OWN_APPS if i in by_id]


def saved_dock_apps():
    """The layout "Dashboard" has no dock: the apps it had, saved by goblincakes-desktop-layout."""
    try:
        data = json.loads(LAYOUT.read_text())
    except (OSError, ValueError):
        return []
    if data.get("layout") != "dashboard":
        return []
    rows = (data.get("dock") or {}).get("launchers") or []
    return [r.split(":", 1)[1] for r in rows if isinstance(r, str) and r.startswith("applications:")]


DOCK_JS = ('panels().forEach(function (p) { if (p.location !== "bottom") return; '
           'p.widgets().forEach(function (w) { if (w.type !== "org.goblincakes.dock" && '
           'w.type !== "org.kde.plasma.icontasks") return; w.currentConfigGroup = ["General"]; %s }); });')


def save_shared_apps(ids):
    """The programs at the bottom = the dock's pinned apps (10 Nov, the user: the dock and the dashboard share them).
    Written into the dock (other kinds of launchers in it are kept, last); in the layout "Dashboard", where there is
    no dock, into the list goblincakes-desktop-layout puts back in the dock. True when it was saved."""
    try:
        data = json.loads(LAYOUT.read_text())
    except (OSError, ValueError):
        data = {}
    if data.get("layout") == "dashboard":
        dock = data.get("dock") if isinstance(data.get("dock"), dict) else {}
        other = [r for r in dock.get("launchers") or [] if isinstance(r, str) and not r.startswith("applications:")]
        dock["launchers"] = ["applications:" + i for i in ids] + other
        data["dock"] = dock
        tmp = LAYOUT.with_suffix(".tmp")
        tmp.write_text(json.dumps(data, indent=2, ensure_ascii=False) + "\n")
        tmp.replace(LAYOUT)
        return True
    wanted = json.dumps(["applications:" + i for i in ids])
    js = ('var done = false; ' + DOCK_JS % (
        'var l = w.readConfig("launchers", []); if (typeof l === "string") l = l ? l.split(",") : []; '
        'var keep = l.filter(function (x) { return x.indexOf("applications:") !== 0; }); '
        'w.writeConfig("launchers", ' + wanted + '.concat(keep)); w.reloadConfig(); done = true;')
        + ' print(done ? "done" : "none");')
    answer = busctl("call", "org.kde.plasmashell", "/PlasmaShell", "org.kde.PlasmaShell", "evaluateScript", "s", js)
    try:
        return (answer or {}).get("data", [""])[0] == "done"
    except (IndexError, TypeError, AttributeError):
        return False


def dock_apps():
    """The desktop files pinned in the GOBLINCAKES dock (asked from plasmashell) – in the layout "Dashboard" the
    ones the dock had when it was taken away; [] when there is none."""
    saved = saved_dock_apps()
    if saved:
        return saved
    js = ('var r = []; panels().forEach(function (p) { if (p.location !== "bottom") return; '
          'p.widgets().forEach(function (w) { if (w.type !== "org.goblincakes.dock" && '
          'w.type !== "org.kde.plasma.icontasks") return; w.currentConfigGroup = ["General"]; '
          'var l = w.readConfig("launchers", []); if (typeof l === "string") l = l ? l.split(",") : []; '
          'r = r.concat(l); }); }); print(JSON.stringify(r));')
    answer = busctl("call", "org.kde.plasmashell", "/PlasmaShell", "org.kde.PlasmaShell", "evaluateScript", "s", js)
    try:
        rows = json.loads((answer or {}).get("data", ["[]"])[0])
    except (ValueError, IndexError, TypeError):
        return []
    return [r.split(":", 1)[1] for r in rows if isinstance(r, str) and r.startswith("applications:")]


def current_dock_answers():
    """Plasma answers and there is a dock (or the layout "Dashboard"): an empty list is then really empty."""
    try:
        if json.loads(LAYOUT.read_text()).get("layout") == "dashboard":
            return True
    except (OSError, ValueError, AttributeError):
        pass
    answer = busctl("call", "org.kde.plasmashell", "/PlasmaShell", "org.kde.PlasmaShell", "evaluateScript", "s",
                    'var n = 0; ' + DOCK_JS % 'n++;' + ' print(n);')
    try:
        return (answer or {}).get("data", ["0"])[0] not in ("", "0")
    except (IndexError, TypeError, AttributeError):
        return False


def bottom_apps(all_apps=None):
    """The programs along the bottom: the dock's (shared with it), else a standard row."""
    by_id = {a["id"]: a for a in (all_apps if all_apps is not None else apps())}
    for ids in (dock_apps(), STANDARD_APPS):
        rows = [by_id[i] for i in ids if i in by_id]
        if rows:
            return rows[:14]
    return []


# ── The system ────────────────────────────────────────────────

def _read(path):
    try:
        return Path(path).read_text().strip()
    except OSError:
        return ""


def _cpu_times():
    parts = _read("/proc/stat").split("\n", 1)[0].split()[1:]
    nums = [int(p) for p in parts] if parts else [0] * 5
    return sum(nums), nums[3] + (nums[4] if len(nums) > 4 else 0)


def memory():
    """(used GB, total GB, swap used GB)."""
    info = dict(re.findall(r"^(\w+):\s+(\d+)", _read("/proc/meminfo"), re.M))
    kb = lambda k: int(info.get(k, 0))  # noqa: E731
    gb = 1024 * 1024
    return ((kb("MemTotal") - kb("MemAvailable")) / gb, kb("MemTotal") / gb, (kb("SwapTotal") - kb("SwapFree")) / gb)


def temperatures():
    """{"cpu": °C, "gpu": °C} from hwmon (k10temp/coretemp/zenpower, amdgpu/nouveau) – missing ones left out."""
    found = {}
    for hw in sorted(Path("/sys/class/hwmon").glob("hwmon*")):
        name = _read(hw / "name")
        kind = ("cpu" if name in ("k10temp", "coretemp", "zenpower", "cpu_thermal") else
                "gpu" if name in ("amdgpu", "nouveau", "xe", "i915") else "")
        value = _read(hw / "temp1_input")
        if kind and value.isdigit() and kind not in found:
            found[kind] = int(value) / 1000
    return found


def gpu():
    """{"percent", "temp", "name"} – AMD/Intel from sysfs, Nvidia from nvidia-smi; {} when unknown."""
    for busy in sorted(Path("/sys/class/drm").glob("card*/device/gpu_busy_percent")):
        value = _read(busy)
        if value.isdigit():
            return {"percent": int(value), "name": ""}
    if shutil.which("nvidia-smi"):
        out = run(["nvidia-smi", "--query-gpu=utilization.gpu,temperature.gpu,name", "--format=csv,noheader,nounits"])
        parts = [p.strip() for p in out.split("\n", 1)[0].split(",")]
        if len(parts) >= 3 and parts[0].isdigit():
            return {"percent": int(parts[0]), "temp": float(parts[1]) if parts[1].isdigit() else None, "name": parts[2]}
    return {}


def disks():
    """[{name, path, free GB, total GB, percent used}] – the home disk first, then the mounted extra disks."""
    rows, seen = [], set()
    places = [("Hemmappen", str(HOME))]
    for line in _read("/proc/mounts").splitlines():
        parts = line.split()
        if len(parts) > 2 and re.match(r"/(run/media|mnt|var/mnt|media)/", parts[1]) and parts[2] not in (
                "tmpfs", "overlay", "squashfs", "fuse.portal"):
            places.append((Path(parts[1].replace("\\040", " ")).name, parts[1].replace("\\040", " ")))
    for name, path in places:
        try:
            use = shutil.disk_usage(path)
            dev = os.stat(path).st_dev
        except OSError:
            continue
        if dev in seen or not use.total:
            continue
        seen.add(dev)
        rows.append({"name": name, "path": path, "free": use.free / 1e9, "total": use.total / 1e9,
                     "percent": round((use.total - use.free) * 100 / use.total)})
    return rows


def top_processes(count=5):
    """[{name, cpu %}] – what takes the processor now (one core = 100 %)."""
    rows = []
    for line in run(["ps", "-eo", "pcpu,comm", "--sort=-pcpu", "--no-headers"]).splitlines()[:count + 3]:
        parts = line.split(None, 1)
        if len(parts) == 2 and parts[1] != "ps":
            try:
                rows.append({"name": parts[1], "cpu": float(parts[0])})
            except ValueError:
                pass
    return rows[:count]


def gb(value):
    return (f"{value / 1000:.1f} TB" if value >= 1000 else f"{value:.0f} GB").replace(".", ",")


class System:
    """sample() = the rows of the SYSTEM frame + the history (the newest last, `keep` samples)."""

    def __init__(self, keep=40):
        self.keep = keep
        self.last = _cpu_times()
        self.history = {k: [] for k in ("cpu", "gpu", "temp", "ram", "disk")}

    def _push(self, key, value):
        row = self.history[key]
        row.append(round(value))
        del row[:-self.keep]

    def sample(self):
        total, idle = _cpu_times()
        d_total, d_idle = total - self.last[0], idle - self.last[1]
        self.last = (total, idle)
        cpu = max(0.0, min(100.0, (d_total - d_idle) * 100 / d_total)) if d_total > 0 else 0.0
        used, ram_total, swap = memory()
        g, temps, ds = gpu(), temperatures(), disks()
        if g.get("temp") is not None:
            temps.setdefault("gpu", g["temp"])
        hot = max(temps.values()) if temps else None
        home = ds[0] if ds else None
        rows = [{"id": "cpu", "k": "CPU", "v": f"{cpu:.0f} %", "p": cpu, "note": ""}]
        if g:
            rows.append({"id": "gpu", "k": "GPU", "v": f"{g['percent']} %", "p": g["percent"], "note": g.get("name", "")})
        if hot is not None:
            rows.append({"id": "temp", "k": "TEMP", "v": f"{hot:.0f} °C", "p": min(100, hot), "warn": hot >= 85,
                         "note": " · ".join(f"{n.upper()} {v:.0f} °C" for n, v in sorted(temps.items()))})
        if ram_total:
            rows.append({"id": "ram", "k": "RAM", "v": f"{used:.0f}/{ram_total:.0f} GB", "p": used * 100 / ram_total,
                         "note": f"swap {swap:.1f} GB".replace(".", ",") if swap >= 0.1 else "swap används inte"})
        if home:
            rows.append({"id": "disk", "k": "DISK", "v": gb(home["free"]), "p": home["percent"], "warn": home["percent"] >= 90,
                         "note": " · ".join(f"{d['name']}: {gb(d['free'])} kvar" for d in ds[1:]) or "ledigt i hemmappen"})
        for r in rows:
            r["p"] = round(r["p"])
            r.setdefault("warn", r["p"] >= 90)
            self._push(r["id"], r["p"])
            r["bars"] = list(self.history[r["id"]])
        return {"rows": rows, "disks": ds}


# ── What is playing ───────────────────────────────────────────

def _prop(name, prop):
    return (busctl("get-property", name, "/org/mpris/MediaPlayer2", PLAYER, prop, timeout=2) or {}).get("data")


_last_playing = ""  # the player that played last: a paused YouTube video stays shown instead of a paused music program


def player():
    """{name, app, status, title, artist, album, art, length s, position s} of the player to show, or {}.
    Playing first; when nothing plays, the one that played last (while it is still there), then music programs."""
    global _last_playing
    names = [n.get("name", "") for n in busctl("list") or [] if n.get("name", "").startswith(MPRIS)]
    found = []
    for name in names:
        app = name[len(MPRIS):].split(".")[0]
        if app.startswith("kdeconnect") or app == "plasma-browser-integration":
            continue
        found.append((name, app, _prop(name, "PlaybackStatus") or "Stopped"))
    if not found:
        return {}
    music = lambda app: any(a in app.lower() for a in MUSIC_APPS)  # noqa: E731
    name, app, status = sorted(found, key=lambda p: (p[2] != "Playing", not (p[0] == _last_playing and p[2] == "Paused"),
                                                     not music(p[1]), p[2] != "Paused"))[0]
    if status == "Playing":
        _last_playing = name
    meta = _prop(name, "Metadata") or {}
    get = lambda key: (meta.get(key) or {}).get("data")  # noqa: E731
    artists = get("xesam:artist") or []
    position = _prop(name, "Position")
    return {"name": name, "app": app, "status": status, "title": get("xesam:title") or "",
            "artist": ", ".join(artists) if isinstance(artists, list) else str(artists),
            "album": get("xesam:album") or "", "art": get("mpris:artUrl") or "",
            "length": (get("mpris:length") or 0) / 1e6,
            "position": (position or 0) / 1e6 if isinstance(position, (int, float)) else 0}


def music_queue(app):
    """MUSIK in v2 (5 Dec): what plays and what comes next – {source, rows [{title, artist, seconds, now}]}.
    GoblinAmp's own music: its "Nu spelas" list (amp/local.py); Spotify (also steered from GoblinAmp): Spotify's queue
    through GoblinAmp's Spotify sign-in (amp/spotifyweb.py – MPRIS tells only the song playing). {} otherwise."""
    amp_dir = Path(__file__).resolve().parents[1] / "amp"
    if str(amp_dir) not in sys.path:
        sys.path.append(str(amp_dir))
    try:
        if app.lower().startswith("goblinamp"):
            import local  # noqa: PLC0415
            rows = [local.row_for(str(p)) for p in local.read_list(local.NOW)[:200]]
            return {"source": "GoblinAmp · Nu spelas", "rows": [{"title": r.get("title") or "", "artist": r.get("artist") or "",
                                                                 "seconds": r.get("seconds") or 0} for r in rows]}
        if "spotify" in app.lower():
            import spotifyweb  # noqa: PLC0415
            if not spotifyweb.load().get("refreshToken"):
                return {"source": "Spotify", "rows": [], "why": "Logga in på Spotify i GoblinAmp för att se kön här."}
            rows = spotifyweb.Library().tracks({"id": spotifyweb.QUEUE})[:30]
            return {"source": "Spotify · kön", "rows": [{"title": r.get("title") or "", "artist": r.get("artist") or "",
                                                          "seconds": r.get("seconds") or 0, "now": i == 0}
                                                         for i, r in enumerate(rows)]}
    except Exception as e:  # noqa: BLE001 – no network, Spotify's limits: the page says why
        return {"source": "", "rows": [], "why": str(e)}
    return {}


def control(name, what):
    """what = Previous | PlayPause | Next."""
    if name.startswith(MPRIS) and what in ("Previous", "PlayPause", "Next"):
        run(["busctl", "--user", "call", name, "/org/mpris/MediaPlayer2", PLAYER, what])


# ── The quota ─────────────────────────────────────────────────

def quota(refresh_after=600, wait=False, now=False, connect=False):
    """The quota widget's file as it is; older than `refresh_after` s (the widget is not running – the dashboard
    layout has no top bar) → the helper fetches anew. `wait` (the dashboard, which reads in a thread): wait for it
    and return the new values at once; otherwise it runs in the background and the next reading has them.
    `now` = KVOT was pressed: the helper's --now. `connect` = Koppla Claude: the helper's --connect."""
    def load():
        try:
            return json.loads(QUOTA.read_text())
        except (OSError, ValueError):
            return {}
    data = load()
    if (now or connect or time.time() - float(data.get("updated") or 0) > refresh_after) and QUOTA_HELPER.exists():
        try:
            if wait:
                subprocess.run([str(QUOTA_HELPER)] + (["--connect"] if connect else ["--now"] if now else []), stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, timeout=40)
                data = load()
            else:
                subprocess.Popen([str(QUOTA_HELPER)], start_new_session=True,
                                 stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        except (OSError, subprocess.TimeoutExpired):
            pass
    return data


# ── The projects ──────────────────────────────────────────────

def folders():
    try:
        return [str(p) for p in json.loads(FOLDERS.read_text()) if isinstance(p, str)]
    except (OSError, ValueError, TypeError):
        return []


def save_folders(rows):
    FOLDERS.parent.mkdir(parents=True, exist_ok=True)
    FOLDERS.write_text(json.dumps(rows, ensure_ascii=False, indent=1))


def short_path(path):
    home = str(HOME)
    return "~" + path[len(home):] if path == home or path.startswith(home + "/") else path


def _git(path, *args):
    return run(["git", "-C", path, *args], timeout=4).strip()


def ago(stamp):
    """A Unix time as "för 3 timmar sedan"."""
    try:
        seconds = max(0, time.time() - float(stamp))
    except ValueError:
        return ""
    for size, one, many in ((86400 * 365, "år", "år"), (86400 * 30, "månad", "månader"), (86400 * 7, "vecka", "veckor"),
                            (86400, "dag", "dagar"), (3600, "timme", "timmar"), (60, "minut", "minuter")):
        if seconds >= size:
            n = int(seconds // size)
            return f"för {n} {one if n == 1 else many} sedan"
    return "nyss"


def projects():
    """[{path, name, short, exists, branch, changed}] – the folders, with the branch when it is a Git folder."""
    rows = []
    for p in folders():
        exists = Path(p).is_dir()
        branch = _git(p, "rev-parse", "--abbrev-ref", "HEAD") if exists and (Path(p) / ".git").exists() else ""
        changed = len(_git(p, "status", "--porcelain").splitlines()) if branch else 0
        rows.append({"path": p, "name": Path(p).name or p, "short": short_path(p), "exists": exists,
                     "branch": branch, "changed": changed})
    return rows


def project(path, count=8):
    """One project for the middle: {path, name, short, remote, branch, changed, waiting, commits: [{hash, msg, when}]}."""
    info = {"path": path, "name": Path(path).name or path, "short": short_path(path), "remote": "", "branch": "",
            "changed": 0, "waiting": 0, "commits": [], "git": False}
    if not (Path(path) / ".git").exists():
        return info
    info["git"] = True
    info["branch"] = _git(path, "rev-parse", "--abbrev-ref", "HEAD")
    remote = _git(path, "remote", "get-url", "origin")
    info["remote"] = re.sub(r"^(https?://|git@)|\.git$", "", remote).replace(":", "/", 1) if remote else ""
    info["changed"] = len(_git(path, "status", "--porcelain").splitlines())
    waiting = _git(path, "rev-list", "--count", "@{u}..HEAD")
    info["waiting"] = int(waiting) if waiting.isdigit() else 0
    for line in _git(path, "log", f"-{count}", "--format=%h\x1f%s\x1f%ct").splitlines():
        parts = line.split("\x1f")
        if len(parts) == 3:
            info["commits"].append({"hash": parts[0], "msg": parts[1], "when": ago(parts[2])})
    return info


def open_project(path, how):
    """how = code (VS Code) | claude | codex (in the chosen terminal) | ai-claude | ai-codex (in Goblin AI's TERMINAL
    tab, as its folder menu – 5 Dec, the user: "samma möjligheter i dashboard") | folder (the file manager). "" or why not."""
    if not Path(path).is_dir():
        return "Mappen finns inte längre"
    if how in ("ai-claude", "ai-codex"):
        exe = Path("/usr/bin/goblin-ai")
        try:
            start([str(exe) if exe.exists() else "goblin-ai", "--" + how[3:], path], "goblin-ai")
        except OSError as e:
            return f"Kunde inte starta Goblin AI: {e}"
        return ""
    if how == "code":
        code = next((c for c in (str(HOME / ".local/share/vscode/bin/code"), shutil.which("code") or "")
                     if c and Path(c).is_file()), None)
        if not code:
            return "VS Code finns inte – installera det i GOBLINCAKES Config → Program"
        cmd = [code, path]
    elif how == "folder":
        cmd = ["xdg-open", path]
    else:
        tool = shutil.which(how) or str(HOME / ".local/bin" / how)
        if not Path(tool).is_file():
            name = "Codex" if how == "codex" else "Claude Code"
            return f"{name} finns inte – installera det i GOBLINCAKES Config → Program"
        quote = lambda s: "'" + s.replace("'", "'\\''") + "'"  # noqa: E731
        cmd = ["/usr/libexec/goblincakes-terminal", "run", "bash", "-c", f"cd {quote(path)} && {quote(tool)}; exec bash"]
    try:
        start(cmd, how, cwd=path)
    except OSError as e:
        return f"Kunde inte starta: {e}"
    return ""


def browse(path=""):
    """The dashboard's own folder chooser (+ in PROJEKT; 11 Nov – the system's folder dialog over the full-screen
    dashboard added nothing): {path, short, parent, dirs: [{name, path, git}], added, suggest: [{name, path, short}]}.
    Hidden folders are left out; suggest (in the home folder) = Git folders two levels down not yet in the list."""
    target = Path(path).expanduser() if path else HOME
    if not target.is_dir():
        target = HOME
    target = target.resolve()
    rows = folders()
    dirs = []
    try:
        for child in sorted(target.iterdir(), key=lambda c: c.name.lower()):
            if child.name.startswith(".") or not child.is_dir():
                continue
            dirs.append({"name": child.name, "path": str(child), "git": (child / ".git").exists()})
    except OSError:
        pass
    suggest = []
    if target == HOME.resolve():
        seen = set(rows)
        for depth in ("*/.git", "*/*/.git"):
            for git in sorted(HOME.glob(depth)):
                folder = str(git.parent)
                if folder not in seen and not any(part.startswith(".") for part in git.parent.relative_to(HOME).parts):
                    seen.add(folder)
                    suggest.append({"name": git.parent.name, "path": folder, "short": short_path(folder)})
                if len(suggest) >= 8:
                    break
    return {"path": str(target), "short": short_path(str(target)),
            "parent": str(target.parent) if target != target.parent else "",
            "dirs": dirs[:300], "added": str(target) in rows, "suggest": suggest}


def add_folder(path):
    """Into PROJEKT (the same list as Goblin AI's PROJEKT → MAPPAR). "" or why not."""
    path = str(Path(path).expanduser()).rstrip("/") or "/"
    if not path.startswith("/") or not Path(path).is_dir():
        return "Mappen finns inte"
    rows = folders()
    if path not in rows:
        save_folders(rows + [path])
    return ""


def power():
    """The power button: Plasma's logout screen (GOBLINCAKES' own – Logga ut, Starta om, Stäng av, Avbryt).
    "" or why not."""
    for cmd in (["qdbus6", "org.kde.LogoutPrompt", "/LogoutPrompt", "org.kde.LogoutPrompt.promptAll"],
                ["gdbus", "call", "--session", "--dest", "org.kde.LogoutPrompt", "--object-path", "/LogoutPrompt",
                 "--method", "org.kde.LogoutPrompt.promptAll"]):
        try:
            if subprocess.run(cmd, capture_output=True, timeout=5).returncode == 0:
                return ""
        except (OSError, subprocess.SubprocessError):
            continue
    return "Avstängningsrutan gick inte att öppna"


def project_tools():
    """Which of the ways to open a project exist here."""
    has = lambda n: bool(shutil.which(n)) or (HOME / ".local/bin" / n).is_file()  # noqa: E731
    return {"code": (HOME / ".local/share/vscode/bin/code").is_file() or bool(shutil.which("code")),
            "claude": has("claude"), "codex": has("codex")}


# ── The system tray's icons ───────────────────────────────────

TRAY = [("nätverk", "Nätverk"), ("ljud", "Ljud"), ("bluetooth", "Bluetooth"), ("notiser", "Notiser"),
        ("urklipp", "Urklipp"), ("enheter", "Enheter")]
NM_STATES = {"connected": "ansluten", "disconnected": "inte ansluten", "unavailable": "av", "unmanaged": "sköts inte",
             "connecting": "ansluter …"}
NM_TYPES = {"ethernet": "Ethernet", "wifi": "Wi-Fi", "bluetooth": "Bluetooth", "wireguard": "VPN", "tun": "VPN"}


def volume():
    """{"percent", "muted", "name"} of the default output (wpctl), {} without PipeWire."""
    out = run(["wpctl", "get-volume", "@DEFAULT_AUDIO_SINK@"])
    m = re.search(r"Volume:\s*([\d.]+)", out)
    if not m:
        return {}
    name = re.search(r'node\.description = "([^"]+)"', run(["wpctl", "inspect", "@DEFAULT_AUDIO_SINK@"]))
    return {"percent": round(float(m.group(1)) * 100), "muted": "MUTED" in out, "name": name.group(1) if name else ""}


def set_volume(percent=None, mute=None):
    if percent is not None:
        run(["wpctl", "set-volume", "@DEFAULT_AUDIO_SINK@", f"{max(0, min(100, int(percent))) / 100:.2f}"])
    if mute is not None:
        run(["wpctl", "set-mute", "@DEFAULT_AUDIO_SINK@", "toggle" if mute == "toggle" else ("1" if mute else "0")])


# ── v2 Översikt (Dashboard v2 step 2, 5 Dec): SNABBREGLAGE – Spelläge, Bluetooth, Stör ej, volume, microphone ──
GAMEGUARD = Path(__file__).resolve().parents[3] / "libexec/goblincakes-gameguard"
NOTIFY_RC = Path(os.environ.get("XDG_CONFIG_HOME") or HOME / ".config") / "plasmanotifyrc"


def _bluez_adapter():
    """The first Bluetooth adapter's object path, or "" (no adapter, or bluetoothd not running – then it is hidden).
    BlueZ over D-Bus: `bluetoothctl show` waits forever without bluetoothd."""
    out = run(["busctl", "--system", "--json=short", "call", "org.bluez", "/", "org.freedesktop.DBus.ObjectManager",
               "GetManagedObjects"], timeout=2)
    try:
        objects = json.loads(out)["data"][0] if out.strip() else {}
    except (ValueError, KeyError, IndexError):
        return ""
    return next((path for path, ifaces in sorted(objects.items()) if "org.bluez.Adapter1" in ifaces), "")


def _source_volume():
    out = run(["wpctl", "get-volume", "@DEFAULT_AUDIO_SOURCE@"])
    m = re.search(r"Volume:\s*([\d.]+)", out)
    return {"percent": round(float(m.group(1)) * 100), "muted": "MUTED" in out} if m else {}


def dnd_until():
    """Plasma's Stör ej: [DoNotDisturb] Until in plasmanotifyrc (KConfig's date "Y,M,D,h,m,s") – the epoch, or 0."""
    try:
        m = re.search(r"^\[DoNotDisturb\][^\[]*?^Until=([\d,.]+)", NOTIFY_RC.read_text(), re.M | re.S)
    except OSError:
        return 0
    if not m:
        return 0
    try:
        y, mo, d, h, mi, sec = (int(float(x)) for x in (m.group(1).split(",") + ["0"] * 6)[:6])
        return time.mktime((y, mo, d, h, mi, sec, 0, 0, -1))
    except (ValueError, OverflowError):
        return 0


def quick():
    """{gaming, bluetooth (null = no adapter), dnd, volume {percent, muted}, mic {percent, muted}}."""
    adapter = _bluez_adapter()
    bt = None
    if adapter:
        out = run(["busctl", "--system", "--json=short", "get-property", "org.bluez", adapter, "org.bluez.Adapter1",
                   "Powered"], timeout=2)
        try:
            bt = bool(json.loads(out)["data"])
        except (ValueError, KeyError):
            bt = None
    v = volume()
    return {"gaming": not (CONFIG / "gameguard-off").exists(), "bluetooth": bt, "dnd": dnd_until() > time.time(),
            "volume": {"percent": v.get("percent", 0), "muted": v.get("muted", False)} if v else None,
            "mic": _source_volume() or None}


def set_quick(what, value):
    """A switch or a slider in SNABBREGLAGE. value: "on"/"off", or a percent for volume/mic."""
    on = value == "on"
    if what == "gaming":
        run([str(GAMEGUARD) if GAMEGUARD.exists() else "goblincakes-gameguard", "set", "on" if on else "off"], timeout=10)
    elif what == "bluetooth":
        adapter = _bluez_adapter()
        if adapter:
            run(["busctl", "--system", "set-property", "org.bluez", adapter, "org.bluez.Adapter1", "Powered", "b",
                 "true" if on else "false"], timeout=5)
    elif what == "dnd":
        # What Plasma's own Stör ej writes (until turned off = a year ahead); --notify = plasmashell reads it again
        if on:
            t = time.localtime(time.time() + 365 * 86400)
            run(["kwriteconfig6", "--file", "plasmanotifyrc", "--group", "DoNotDisturb", "--key", "Until", "--notify",
                 f"{t.tm_year},{t.tm_mon},{t.tm_mday},{t.tm_hour},{t.tm_min},{t.tm_sec}"])
        else:
            run(["kwriteconfig6", "--file", "plasmanotifyrc", "--group", "DoNotDisturb", "--key", "Until", "--notify",
                 "--delete", ""])
    elif what in ("volume", "mic"):
        node = "@DEFAULT_AUDIO_SINK@" if what == "volume" else "@DEFAULT_AUDIO_SOURCE@"
        if value in ("mute", "unmute"):
            run(["wpctl", "set-mute", node, "1" if value == "mute" else "0"])
        else:
            run(["wpctl", "set-volume", node, f"{max(0, min(100, int(float(value)))) / 100:.2f}"])


# ── v2: the profile without WoW (or without a Blizzard key) – the computer's user ──
def profile():
    """{user, picture, system, built, uptime, apps}."""
    import pwd  # noqa: PLC0415
    try:
        pw = pwd.getpwuid(os.getuid())
        user = (pw.pw_gecos or "").split(",")[0].strip() or pw.pw_name
        login = pw.pw_name
    except KeyError:
        user = login = os.environ.get("USER", "")
    picture = next((str(p) for p in (HOME / ".face.icon", HOME / ".face", Path("/var/lib/AccountsService/icons") / login)
                    if p.is_file() and os.access(p, os.R_OK)), "")
    fedora = ""
    try:
        fedora = next((l.split("=", 1)[1].strip('"') for l in Path("/etc/os-release").read_text().splitlines()
                       if l.startswith("VERSION_ID=")), "")
    except OSError:
        pass
    built = ""
    try:   # the running image's build day ("4 dec") – rpm-ostree, as Config's version line (files in /usr are 1970)
        booted = next((d for d in json.loads(run(["rpm-ostree", "status", "--json", "--booted"], timeout=10) or "{}")
                       .get("deployments", []) if d.get("booted")), {})
        if booted.get("timestamp"):
            t = time.localtime(booted["timestamp"])
            months = ["jan", "feb", "mar", "apr", "maj", "jun", "jul", "aug", "sep", "okt", "nov", "dec"]
            built = f"{t.tm_mday} {months[t.tm_mon - 1]}"
    except ValueError:
        pass
    try:
        up = float(Path("/proc/uptime").read_text().split()[0])
    except (OSError, ValueError, IndexError):
        up = 0
    uptime = f"{int(up // 86400)} d" if up >= 86400 else f"{int(up // 3600)} h" if up >= 3600 else f"{int(up // 60)} min"
    return {"wallpaper": glass_picture(wallpaper()), "user": user, "picture": picture, "system": "GOBLINCAKES · Fedora " + fedora if fedora else "GOBLINCAKES",
            "built": built, "uptime": uptime, "apps": len(apps())}


# ── v2 Levande (step 3, 5 Dec): the glass – the desktop's picture (the main screen's), drawn blurred behind ──
def wallpaper(screen=0):
    """The desktop's picture as a file path, or "" (a slideshow, a colour, another plugin → no glass). screen = Plasma's
    number (0 = the main screen; goblinapp.screen_index(window)) – the picture glass on the window's own screen (the
    user 6 Dec); that screen without a picture → the main screen's."""
    rc = Path(os.environ.get("XDG_CONFIG_HOME") or HOME / ".config") / "plasma-org.kde.plasma.desktop-appletsrc"
    try:
        text = rc.read_text(errors="replace")
    except OSError:
        return ""
    groups, name = {}, None
    for line in text.splitlines():
        if line.startswith("["):
            name = line.strip()
            groups.setdefault(name, {})
        elif name and "=" in line:
            k, v = line.split("=", 1)
            groups[name][k.strip()] = v.strip()
    found = []
    for g, keys in groups.items():
        m = re.fullmatch(r"\[Containments\]\[(\d+)\]", g)
        if not m or keys.get("plugin") != "org.kde.plasma.folder" or keys.get("wallpaperplugin") != "org.kde.image":
            continue
        image = groups.get(f"{g}[Wallpaper][org.kde.image][General]", {}).get("Image", "")
        if image:
            last = keys.get("lastScreen", "9")
            found.append((last != str(screen), last != "0", image))   # the asked screen first, then the main screen
    for *_, image in sorted(found):
        path = Path(image[7:] if image.startswith("file://") else image)
        if path.is_dir():   # a wallpaper package: its biggest picture
            pics = sorted((path / "contents/images").glob("*.*"), key=lambda p: p.stat().st_size if p.exists() else 0)
            path = pics[-1] if pics else path
        if path.is_file():
            return str(path)
    return ""


def _box_blur(px, w, h, r, passes=3):
    """A box blur on RGB bytes (w × h, 3 per pixel), `passes` times both ways (≈ a gaussian)."""
    def line(src, start, step, n):
        out = [0] * n
        acc = [0, 0, 0]
        idx = [start + min(max(i, 0), n - 1) * step for i in range(-r, r + 1)]
        for k in idx:
            acc[0] += src[k]; acc[1] += src[k + 1]; acc[2] += src[k + 2]
        size = 2 * r + 1
        res = []
        for i in range(n):
            res.append((acc[0] // size, acc[1] // size, acc[2] // size))
            out_k = start + min(max(i - r, 0), n - 1) * step
            in_k = start + min(max(i + r + 1, 0), n - 1) * step
            for c in range(3):
                acc[c] += src[in_k + c] - src[out_k + c]
        return res
    px = bytearray(px)
    for _ in range(passes):
        for y in range(h):
            for x, v in enumerate(line(px, y * w * 3, 3, w)):
                px[(y * w + x) * 3:(y * w + x) * 3 + 3] = bytes(v)
        for x in range(w):
            for y, v in enumerate(line(px, x * 3, w * 3, h)):
                px[(y * w + x) * 3:(y * w + x) * 3 + 3] = bytes(v)
    return px


def glass_picture(path):
    """The desktop's picture made small and blurred once (cached per picture and change): the dashboard draws it
    stretched and soft behind the glass – no shader (a MultiEffect drew nothing in the dashboard window, 5 Dec)."""
    if not path:
        return ""
    try:
        st = Path(path).stat()
    except OSError:
        return ""
    import hashlib   # (not hash(): it differs between runs)
    key = hashlib.sha1(f"{path}|{int(st.st_mtime)}|{st.st_size}".encode()).hexdigest()[:12]
    out = CACHE / "dashboard" / f"glass-{key}.png"
    if out.exists():
        return str(out)
    try:
        from PySide6.QtGui import QImage
        from PySide6.QtCore import Qt
    except ImportError:
        return ""
    img = QImage(path)
    if img.isNull():
        return ""
    w, h = 160, 90
    img = img.scaled(w, h, Qt.KeepAspectRatioByExpanding, Qt.SmoothTransformation)
    img = img.copy((img.width() - w) // 2, (img.height() - h) // 2, w, h).convertToFormat(QImage.Format_RGB888)
    stride = img.bytesPerLine()
    raw = bytes(img.constBits())
    px = b"".join(raw[y * stride:y * stride + w * 3] for y in range(h))
    px = _box_blur(px, w, h, 3)
    blurred = QImage(bytes(px), w, h, w * 3, QImage.Format_RGB888).copy()
    out.parent.mkdir(parents=True, exist_ok=True)
    # the four newest copies are kept (6 Dec): one per screen – keeping only the newest, a window on the other screen
    # lost its picture (GoblinAmp went dark) when another program made the copy for its own screen
    def made(f):
        try:
            return f.stat().st_mtime
        except OSError:   # another program removed it just now
            return 0
    olds = sorted(out.parent.glob("glass-*.png"), key=made, reverse=True)
    for old in olds[3:]:
        old.unlink(missing_ok=True)
    tmp = out.with_suffix(".tmp.png")
    if not blurred.save(str(tmp)):
        return ""
    tmp.replace(out)
    return str(out)


# ── v2: what is installed – WoW/CS2 (the menu and the instructions when there are no stats yet), an AI for the map ──
def installed():
    wow = any((HOME / "Games/WoW").glob("*/AddOns"))   # goblincakes-wow-links: one folder per WoW version
    roots = [HOME / ".local/share/Steam", HOME / ".steam/steam", HOME / ".var/app/com.valvesoftware.Steam/.local/share/Steam"]
    libraries = list(roots)
    for root in roots:
        try:
            text = (root / "steamapps/libraryfolders.vdf").read_text(errors="replace")
        except OSError:
            continue
        libraries += [Path(p.replace("\\\\", "\\")) for p in re.findall(r'"path"\s+"([^"]+)"', text)]
    cs2 = any((lib / "steamapps/common/Counter-Strike Global Offensive").is_dir() for lib in libraries)
    # an AI on the map: Claude Code or Codex has written sessions, or Kakan (Ollama) – else Översikt shows the system
    ai = (HOME / ".claude/projects").is_dir() or (HOME / ".codex/sessions").is_dir() or bool(shutil.which("ollama"))
    return {"wow": wow, "cs2": cs2, "ai": ai}


def character(saved=None):
    """The character chosen for v2's profile (dashboard.json "character", a WoW Stats player) – "" = the last played."""
    saved = settings() if saved is None else saved
    return saved.get("character") or ""


def set_character(player):
    saved = settings()
    saved["character"] = player
    save_settings(saved)


def specs(saved=None):
    """The spec chosen per character in v2 (dashboard.json "specs" {player: spec}, 5 Dec – the user: "låt mig välja
    vilken spec ska visas", that spec's numbers) – a character not in it shows every spec together."""
    saved = settings() if saved is None else saved
    got = saved.get("specs")
    return {k: v for k, v in got.items() if isinstance(k, str) and isinstance(v, str)} if isinstance(got, dict) else {}


def set_spec(player, spec):
    saved = settings()
    chosen = specs(saved)
    if spec:
        chosen[player] = spec
    else:
        chosen.pop(player, None)
    saved["specs"] = chosen
    save_settings(saved)


def clipboard():
    """The clipboard history (Klipper), newest first – long texts on one line."""
    answer = busctl("call", "org.kde.klipper", "/klipper", "org.kde.klipper.klipper", "getClipboardHistoryMenu")
    rows = (answer or {}).get("data", [[]])[0] if answer else []
    return [r for r in rows if isinstance(r, str) and r.strip()][:12]


def set_clipboard(text):
    run(["busctl", "--user", "call", "org.kde.klipper", "/klipper", "org.kde.klipper.klipper",
         "setClipboardContents", "s", text])


def _notice_rows():
    """The notifications still in Plasma's list (not dismissed or closed by the program), after Rensa."""
    try:
        rows = json.loads(NOTICES.read_text()).get("rows", [])
    except (OSError, ValueError, AttributeError):
        return []
    cleared = float(settings().get("noticesCleared") or 0)
    return [r for r in rows if isinstance(r, dict) and r.get("closed", 0) in (0, 1) and float(r.get("time") or 0) > cleared]


def recorder():
    """GOBLINRECORDER above SPELAS NU (11 Nov, the user's wish): GoblinRecorder's own checks – OBS, WoW, the
    combat log and whether something is being recorded – read from the service's status file, the same as the
    recorder window's chips. The service not running → OBS from pgrep/the Flatpak folders, the rest unknown."""
    try:
        st = json.loads(RECORDER_STATUS.read_text())
    except (OSError, ValueError):
        st = {}
    alive = bool(st) and time.time() - float(st.get("time") or 0) < 10
    if alive:
        obs = st.get("obs") or ""
    elif not any((d / OBS_APP).is_dir() for d in (Path("/var/lib/flatpak/app"), HOME / ".local/share/flatpak/app")):
        obs = "missing"
    else:
        obs = "running" if run(["pgrep", "-x", "obs"]).strip() else "stopped"
    current = (st.get("current") or {}) if alive else {}
    what = current.get("name") or ""
    if what and current.get("difficulty"):
        what += f" ({current['difficulty']})"
    return {"service": alive, "obs": obs, "wow": bool(st.get("wow")) if alive else None,
            "logging": bool(st.get("logging")) if alive else None,
            "logDelay": st.get("logDelay") if alive else None,
            "recording": bool(st.get("recording")) if alive else False, "what": what,
            "cs2": bool(st.get("cs2")) if alive else False, "cs2Map": st.get("cs2Map") or "" if alive else ""}


def notices():
    """{"unread", "running"} – unread = newer than the last time NOTISER was opened (11 Nov). running false = the
    listener has never written anything (the service isn't running), so the box says so."""
    seen = float(settings().get("noticesSeen") or 0)
    return {"unread": sum(1 for r in _notice_rows() if float(r.get("time") or 0) > seen), "running": NOTICES.exists()}


def mark_notices(clear=False):
    """NOTISER opened: all are read. Rensa: the box is emptied (the listener's file is left alone – it's its)."""
    saved = settings()
    saved["noticesSeen"] = time.time()
    if clear:
        saved["noticesCleared"] = time.time()
    save_settings(saved)


def clock(stamp):
    """A notification's time: 14:32 today, igår 14:32, 9 nov."""
    t = time.localtime(float(stamp or 0))
    now = time.localtime()
    if t[:3] == now[:3]:
        return time.strftime("%H:%M", t)
    if time.strftime("%Y%m%d", t) == time.strftime("%Y%m%d", time.localtime(time.time() - 86400)):
        return time.strftime("igår %H:%M", t)
    months = ("jan", "feb", "mar", "apr", "maj", "jun", "jul", "aug", "sep", "okt", "nov", "dec")
    return f"{t.tm_mday} {months[t.tm_mon - 1]}"


def batteries():
    """The wireless mouse's, keyboard's, controller's and headset's battery (goblincakes-device-battery, like the
    desktop row and the top bar): [{kind, name, percent, charging}] – [] without any (11 Nov, the user: the mouse's
    battery visible in the dashboard too)."""
    try:
        rows = json.loads(run([str(BATTERY_HELPER)], timeout=5) or "[]")
    except ValueError:
        return []
    return [d for d in rows if isinstance(d, dict) and isinstance(d.get("percent"), (int, float))]


SHOWN = Path(os.environ.get("XDG_STATE_HOME") or HOME / ".local/state") / "goblincakes/dashboard-shown"


def count_shown():
    """The dashboard was shown once more – the desktop's Meta hint (org.goblincakes.metahint) stops after 3."""
    try:
        n = int(SHOWN.read_text().strip() or 0)
    except (OSError, ValueError):
        n = 0
    if n >= 99:
        return
    try:
        SHOWN.parent.mkdir(parents=True, exist_ok=True)
        SHOWN.write_text(f"{n + 1}\n")
    except OSError:
        pass


def tray(name):
    """{"title", "rows": [{a, b, act?}], "volume"?} – the small box under the icons."""
    rows = []
    if name == "nätverk":
        for line in run(["nmcli", "-t", "-f", "DEVICE,TYPE,STATE,CONNECTION", "device"]).splitlines():
            dev, kind, state, conn = (line.split(":") + ["", "", ""])[:4]
            if kind in ("loopback", "bridge", "wifi-p2p") or state == "unmanaged":
                continue
            rows.append({"a": NM_TYPES.get(kind, kind) + (f" · {conn}" if conn else f" · {dev}"),
                         "b": NM_STATES.get(state.split(" ")[0], state)})
        rows = rows or [{"a": "Inget nätverk hittades", "b": ""}]
    elif name == "ljud":
        v = volume()
        if not v:
            return {"title": "LJUD", "rows": [{"a": "Ljudet gick inte att läsa", "b": ""}]}
        return {"title": "LJUD", "volume": v, "rows": [{"a": v["name"] or "Utgång", "b": "tyst" if v["muted"] else f"{v['percent']} %"}]}
    elif name == "bluetooth":
        powered = "Powered: yes" in run(["bluetoothctl", "show"])
        for line in run(["bluetoothctl", "devices", "Connected"]).splitlines():
            parts = line.split(" ", 2)
            if len(parts) == 3 and parts[0] == "Device":
                rows.append({"a": parts[2], "b": "ansluten"})
        rows = rows or [{"a": "Bluetooth", "b": "på – inget anslutet" if powered else "av"}]
    elif name == "notiser":
        shown = {a["id"] for a in apps()}
        for r in _notice_rows()[:12]:
            entry = r.get("entry") or ""
            app = r.get("app") or entry
            app = app[:1].upper() + app[1:]
            body = r.get("body") or ""
            own = entry + ".desktop" in shown
            rows.append({"a": r.get("summary") or body or app, "b": clock(r.get("time")),
                         "c": " · ".join(x for x in (app, body if r.get("summary") else "") if x),
                         "act": "open" if own else "ask",
                         "text": entry if own else notice_question(app, r.get("summary") or "", body, clock(r.get("time")))})
        if not rows:
            rows = [{"a": "Inga notiser", "b": ""}] if NOTICES.exists() else [
                {"a": "Notiserna läses inte", "b": "", "c": "Tjänsten goblincakes-notifications kör inte"}]
        return {"title": "NOTISER", "notices": True, "rows": rows}
    elif name == "urklipp":
        rows = [{"a": " ".join(t.split())[:60], "b": "", "act": "copy", "text": t} for t in clipboard()]
        rows = rows or [{"a": "Urklippet är tomt", "b": ""}]
    elif name == "enheter":
        try:
            for d in json.loads(run([str(BATTERY_HELPER)], timeout=5) or "[]"):
                rows.append({"a": d.get("name") or d.get("kind", ""), "b": f"{d.get('percent', '?')} %" + (" · laddar" if d.get("charging") else "")})
        except ValueError:
            pass
        try:
            for dev in json.loads(run(["lsblk", "-J", "-o", "NAME,LABEL,SIZE,HOTPLUG,MOUNTPOINT,TYPE"]) or "{}").get("blockdevices", []):
                for part in dev.get("children") or []:
                    if dev.get("hotplug") in (True, "1") and part.get("type") == "part":
                        rows.append({"a": part.get("label") or part.get("name", ""), "b": f"{part.get('size', '')} · "
                                     + ("monterad" if part.get("mountpoint") else "inte monterad")})
        except ValueError:
            pass
        rows = rows or [{"a": "Inga trådlösa enheter eller USB-diskar", "b": ""}]
    return {"title": dict(TRAY).get(name, name).upper(), "rows": rows}


if __name__ == "__main__":
    what = sys.argv[1] if len(sys.argv) > 1 else "system"
    if what == "apps":
        result = [f"{a['name']} ({a['group']}) – {a['id']}" for a in apps()]
    elif what == "system":
        s = System()
        time.sleep(0.5)
        result = s.sample()
    elif what == "top":
        result = top_processes()
    elif what == "player":
        result = player()
    elif what == "quota":
        result = quota(refresh_after=1e12)
    elif what == "projects":
        result = projects()
    elif what == "project":
        result = project(sys.argv[2] if len(sys.argv) > 2 else os.getcwd())
    elif what == "browse":
        result = browse(sys.argv[2] if len(sys.argv) > 2 else "")
    elif what == "batteries":
        result = batteries()
    elif what == "notices":
        result = notices()
    elif what == "recorder":
        result = recorder()
    elif what == "tray":
        result = tray(sys.argv[2] if len(sys.argv) > 2 else "nätverk")
    elif what == "bottom":
        result = [a["id"] for a in bottom_apps()]
    elif what == "views":
        result = {"view": view_index(), "views": views()}
    elif what == "wowup":
        result = wowup()
    elif what == "config":       # GOBLINCAKES Config → Dashboard: everything the page shows
        saved = settings()
        rows = apps()
        result = {"views": views(saved), "view": view_index(saved), "maxViews": MAX_VIEWS, "sides": SIDES,
                  "start": start_mid(saved), "starts": [{"id": i, "name": n, "note": t} for i, n, t in STARTS],
                  "look": look(saved), "looks": [{"id": i, "name": n, "note": t} for i, n, t in LOOKS],
                  "frames": [{"id": i, "name": n, "note": t} for i, n, t in FRAMES],
                  "apps": [{k: a[k] for k in ("id", "name", "icon", "group")} for a in rows],
                  # the programs at the bottom = the dock's pinned apps (shared); dockOk false = Plasma didn't answer
                  "chosen": dock_apps(), "dock": []}
        result["dockOk"] = bool(result["chosen"]) or current_dock_answers()
        import blizzard  # noqa: PLC0415 – Blizzard's API (18 Nov): only whether the key is there
        result["blizzard"] = {"configured": blizzard.configured(), "clients": blizzard.CLIENTS_PAGE}
        import github  # noqa: PLC0415 – BYGGEN's repos (18 Nov)
        result["github"] = github.status()
    elif what == "save":         # from Config: {"views": [...], "apps": [...] only when changed} on stdin
        data = json.loads(sys.stdin.read() or "{}")
        before = look()
        ok = save_views(data.get("views") or [], data.get("apps"), data.get("start"), data.get("look"))
        if look() != before:
            end_running_dashboard()
        result = {"views": views(), "view": view_index(), "appsSaved": ok}
    else:
        sys.exit(__doc__)
    print(json.dumps(result, ensure_ascii=False, indent=1))
