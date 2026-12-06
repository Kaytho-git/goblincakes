"""Offscreen pictures of the repo's GoblinRecorder (GoblinRecorder v2, 6 Dec – the recipe docs/ux/v2-recept.md).
Made-up recordings and status: your real films, your history (wow-history.json, cs2-history.json) and the service are
not read or asked – the stats pages show empty unless a step gives them something.

    python3 tools/shoot-recorder.py <out-dir> <step> …

Steps (in order, ~1 s apart): set:<prop>=<json>  click:x,y  move:x,y  wheel:x,y,dy (dy < 0 = down)  wait:<ms>  shot:<name>
  status:<json> (the service's status, default: running, OBS ready, WoW running)  videos:<json> (the recordings list,
  default: a raid kill, a Mythic+ key and a CS2 match)  tab:<videos|wowstats|cs2stats|settings>
Env: LOOK=platt|levande (Stil), RECLOOK=v2|klassisk, SCREEN=<w>x<h> (default 1920x1080), W/H the window's size.
Klassisk unchanged? The same pictures, `git stash`, again, `git stash pop`, compare them (PIL ImageChops)."""
import importlib.machinery, importlib.util, json, os, sys, shutil, time
from pathlib import Path
REPO = Path(__file__).resolve().parents[1] / "files/system"
HERE = Path(os.environ.get("XDG_CACHE_HOME") or Path.home() / ".cache") / "goblincakes/shoot-recorder"
HERE.mkdir(parents=True, exist_ok=True)
_w, _h = (int(v) for v in os.environ.get("SCREEN", "1920x1080").split("x"))
(HERE / "screen.json").write_text(json.dumps({"screens": [{"name": "s1", "x": 0, "y": 0, "width": _w, "height": _h,
                                                           "logicalDpi": 96, "logicalBaseDpi": 96, "dpr": 1}]}))
os.environ["QT_QPA_PLATFORM"] = "offscreen:configfile=" + str(HERE / "screen.json")
os.environ["GOBLIN_RECORDER_LOOK"] = os.environ.get("RECLOOK", "klassisk")
os.environ["GOBLINCAKES_RECORDER_SHARE"] = str(REPO / "usr/share/goblincakes/recorder")
# the look (Stil) from a copy of the settings: utseende = levande/platt; an empty data folder (no history)
CFG = HERE / "cfg"
shutil.rmtree(CFG, ignore_errors=True)
shutil.copytree(Path.home() / ".config/goblincakes", CFG / "goblincakes", symlinks=True)
for f in ("plasma-org.kde.plasma.desktop-appletsrc", "kdeglobals"):
    if (Path.home() / ".config" / f).exists():
        shutil.copy(Path.home() / ".config" / f, CFG / f)
(CFG / "goblincakes/utseende").write_text(os.environ.get("LOOK", "levande") + "\n")
os.environ["XDG_CONFIG_HOME"] = str(CFG)
DATA = HERE / "data"
shutil.rmtree(DATA, ignore_errors=True)
DATA.mkdir()
os.environ["XDG_DATA_HOME"] = str(DATA)
# a made-up WoW history (the WoW Stats page): one character, a few raid pulls and keys this week
_t0 = 1796554800   # 6 Dec 2026 12:00 – as NOW below
_hist = {}
for i, (kind, name, diff, res, parse, dps) in enumerate([
        ("raid", "Fyrakkens skugga", "Heroic", "kill", 87, 912000), ("raid", "Fyrakkens skugga", "Heroic", "wipe", 64, 845000),
        ("raid", "Isdrottningen", "Heroic", "kill", 72, 880000), ("raid", "Isdrottningen", "Mythic", "wipe", 41, 790000),
        ("mplus", "Grottan", "Mythic+", "timed", 91, 640000), ("mplus", "Tornet", "Mythic+", "depleted", 55, 590000)]):
    started = _t0 - 3600 * (i + 1)
    _hist[f"Goblin-Draenor|{started}"] = {
        "player": "Goblin-Draenor", "kind": kind, "name": name, "difficulty": diff, "level": 12 if kind == "mplus" else None,
        "result": res, "started": started, "fight": 300 + 20 * i, "class": "Mage", "spec": "Fire" if i == 5 else "Frost", "role": "dps",
        "dps": dps, "parse": parse, "ilvlParse": parse, "deaths": i % 2, "ilvl": 678}
(DATA / "goblincakes").mkdir(parents=True, exist_ok=True)
(DATA / "goblincakes/wow-history.json").write_text(json.dumps(_hist))
# a made-up CS2 history (the CS2 Stats page): ten Premier matches
_cs2 = {}
for i in range(10):
    started = _t0 - 86400 * (i + 1)
    k, d = 14 + i % 7, 12 + (i * 3) % 6
    _cs2[str(started)] = {
        "file": "", "name": ["Dust II", "Mirage", "Inferno"][i % 3], "difficulty": "Premier", "mode": "premier",
        "map": ["de_dust2", "de_mirage", "de_inferno"][i % 3], "score": f"13–{6 + i % 6}", "result": "win" if i % 3 else "loss",
        "started": started, "server": "Valve Stockholm", "stats": {"kills": k, "deaths": d, "assists": 4, "kd": round(k / d, 2), "adr": 70 + i * 2,
                                      "hs": 40 + i, "kast": 70, "kpr": 0.7, "dpr": 0.6, "aces": 0}}
(DATA / "goblincakes/cs2-history.json").write_text(json.dumps(_cs2))
# the recordings folder: an empty one (CS2 Stats reads the folder's films – not the real ones)
FILMS = HERE / "films"
shutil.rmtree(FILMS, ignore_errors=True)
FILMS.mkdir()
_rc = CFG / "goblincakes/recorder.json"
_rcd = json.loads(_rc.read_text()) if _rc.exists() else {}
_rcd["folder"] = str(FILMS)
_rc.write_text(json.dumps(_rcd))

loader = importlib.machinery.SourceFileLoader("goblin_recorder", str(REPO / "usr/bin/goblin-recorder"))
spec = importlib.util.spec_from_loader("goblin_recorder", loader)
gr = importlib.util.module_from_spec(spec)
loader.exec_module(gr)

from PySide6.QtCore import QTimer, QUrl, QPointF, Qt, QEvent  # noqa: E402
from PySide6.QtGui import QMouseEvent, QWheelEvent  # noqa: E402
from PySide6.QtCore import QPoint  # noqa: E402
from PySide6.QtQml import QQmlApplicationEngine  # noqa: E402
from PySide6.QtQuick import QQuickWindow  # noqa: E402,F401 – the window comes as QQuickWindow (grabWindow)
from PySide6.QtWidgets import QApplication  # noqa: E402

NOW = time.mktime((2026, 12, 6, 12, 0, 0, 0, 0, -1))   # fixed: the same pictures before and after
STATUS = {"time": NOW, "wow": True, "logging": True, "logDelay": 2, "obs": "connected", "screen": True,
          "audioPlugin": True, "cs2": False}
VIDEOS = [
    {"path": "/nonexistent/raid.mp4", "kind": "raid", "name": "Fyrakkens skugga", "difficulty": "Heroic",
     "result": "kill", "started": NOW - 3600, "fight": 312, "duration": 330, "size": 512 * 2**20, "thumb": "", "player": "Goblin", "file": "raid.mp4",
     "fightStart": 18, "markers": [{"t": 95, "kind": "death", "text": "Goblin"}, {"t": 300, "kind": "kill", "text": "Kill"}]},
    {"path": "/nonexistent/key.mp4", "kind": "mplus", "name": "Grottan", "level": 12, "result": "timed",
     "difficulty": "Mythic+", "started": NOW - 7200, "fight": 1790, "duration": 1810, "size": 2100 * 2**20, "thumb": "", "player": "Goblin",
     "file": "key.mp4", "fightStart": 10, "markers": []},
    {"path": "/nonexistent/cs2.mp4", "kind": "cs2", "name": "Dust II", "score": "13–9", "result": "win",
     "difficulty": "Premier", "started": NOW - 86400, "fight": 2380, "duration": 2400, "size": 3000 * 2**20, "thumb": "",
     "file": "cs2.mp4", "fightStart": 5, "markers": [], "demo": "done",
     # a read demo (the fold-out: the numbers, the rounds, the guns) and two clips
     "demoStats": {"kills": 16, "deaths": 13, "assists": 3, "kd": 1.23, "adr": 78.3, "kast": 71, "hs": 44, "entryWon": 3,
                   "entryLost": 2, "trades": 2, "clutchWon": 1, "clutches": 4, "ttd": 703, "cp": 9.6, "reaction": 422,
                   "firstShot": 32, "spray": 44, "strafe": 72, "avgEquip": 4331,
                   "buys": {"full": {"rounds": 13, "won": 8, "kills": 7}, "eco": {"rounds": 3, "won": 0, "kills": 1}},
                   "thrown": {"flash": 6, "smoke": 17, "he": 9, "molotov": 6}, "flashed": 2, "heDmg": 8, "fireDmg": 79,
                   "weapons": [{"name": "AK-47", "kills": 6, "hs": 3, "acc": 24, "shots": 74},
                               {"name": "AWP", "kills": 3, "hs": 0, "acc": 50, "shots": 6}]},
     "demoRounds": [{"r": i + 1, "won": i % 3 != 0, "k": [0, 1, 0, 2, 1, 3][i % 6], "dmg": 80, "died": i % 2 == 0,
                     "equip": 4000, "clutch": 1 if i == 9 else 0} for i in range(24)],
     "clips": [{"path": "/nonexistent/cs2-all.mp4", "clip": "Alla kills", "markers": [{"t": 10}] * 16, "duration": 78,
                "size": 223 * 2**20, "kind": "cs2", "parent": "cs2.mp4"},
               {"path": "/nonexistent/cs2-3k.mp4", "clip": "3K", "round": 10, "markers": [], "duration": 14,
                "size": 40 * 2**20, "kind": "cs2", "parent": "cs2.mp4"}]},
]

out = Path(sys.argv[1])
out.mkdir(parents=True, exist_ok=True)
steps = sys.argv[2:]
app = QApplication(sys.argv[:1])
backend = gr.Backend()
fake = {"st": STATUS}


def poll():
    st = dict(fake["st"], time=time.time())
    st.setdefault("service", True)
    text = json.dumps(st)
    if text != backend._status:
        backend._status = text
        backend.statusChanged.emit()


def set_videos(vids):
    backend._videos = json.dumps(vids, ensure_ascii=False)
    backend.videosChanged.emit()


backend.poll = poll
backend.timer.timeout.disconnect()
backend.timer.timeout.connect(poll)
backend.refreshVideos = lambda: None   # not the real folder
backend.shown = lambda visible: None   # no Warcraft Logs ask to the service
poll()
set_videos(VIDEOS)
engine = QQmlApplicationEngine()
engine.rootContext().setContextProperty("backend", backend)
engine.rootContext().setContextProperty("logoUrl", QUrl.fromLocalFile(gr.season_logo()))
engine.rootContext().setContextProperty("hasTray", True)
engine.rootContext().setContextProperty("appIconUrl", QUrl.fromLocalFile(
    str(REPO / "usr/share/icons/hicolor/scalable/apps/goblincakes-recorder.svg")))
gr.use_accent(engine)
engine.load(QUrl.fromLocalFile(str(REPO / "usr/share/goblincakes/recorder/Main.qml")))
win = engine.rootObjects()[0]
backend.win = win
if os.environ.get("W"):
    win.setWidth(int(os.environ["W"]))
if os.environ.get("H"):
    win.setHeight(int(os.environ["H"]))
win.show()


def mouse(x, y, kind):
    pos = QPointF(x, y)
    for t in ([QEvent.MouseButtonPress, QEvent.MouseButtonRelease] if kind == "click" else [QEvent.MouseMove]):
        b = Qt.LeftButton if kind == "click" else Qt.NoButton
        app.sendEvent(win, QMouseEvent(t, pos, pos, pos, b, b if t == QEvent.MouseButtonPress else Qt.NoButton,
                                       Qt.NoModifier))


def run(i=0):
    try:
        step_run(i)
    except Exception:  # noqa: BLE001 – a broken step: say it and stop, don't hang
        import traceback
        traceback.print_exc()
        app.quit()


def step_run(i):
    if i >= len(steps):
        app.quit()
        return
    step = steps[i]
    kind, _, arg = step.partition(":")
    wait = 1000
    if kind == "set":
        k, _, v = arg.partition("=")
        win.setProperty(k, json.loads(v))
    elif kind == "tab":
        win.setProperty("tab", arg)
    elif kind == "status":
        fake["st"] = json.loads(arg)
        poll()
    elif kind == "videos":
        set_videos(json.loads(arg))
    elif kind == "wait":
        wait = int(arg)
    elif kind == "wheel":
        x, y, dy = (float(v) for v in arg.split(","))
        pos = QPointF(x, y)
        app.sendEvent(win, QWheelEvent(pos, pos, QPoint(0, 0), QPoint(0, int(dy)), Qt.NoButton, Qt.NoModifier,
                                       Qt.NoScrollPhase, False))
    elif kind in ("click", "move"):
        x, y = (float(v) for v in arg.split(","))
        mouse(x, y, kind)
    elif kind == "shot":
        win.grabWindow().save(str(out / f"{arg}.png"))
    QTimer.singleShot(wait, lambda: run(i + 1))


QTimer.singleShot(2500, run)
sys.exit(app.exec())
