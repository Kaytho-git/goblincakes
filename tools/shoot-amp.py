"""Offscreen pictures of the repo's GoblinAmp (GoblinAmp v2, 6 Dec – the recipe docs/ux/v2-recept.md). Nothing real is
read or steered: no music players (MPRIS), no Spotify, no sound reading, no goblin graph – the state is made up.

    python3 tools/shoot-amp.py <out-dir> <step> …

Steps (in order, ~1 s apart):
  play:<json>   a made-up player state (as goblin-amp's Watcher gives it), e.g.
                play:{"service":"x","player":"Spotify","status":"Playing","artist":"A","title":"B","length":200,"position":61,"volume":0.6}
  levels:<n>    the bars at a made-up height (0–1)
  graph:on|off  the GRAF panel (only here – the flag file and goblin graph aren't touched)
  pl:<json>     the playlist's state (amp._pl_update(**json)), e.g. pl:{"open":true}
  set:<prop>=<json>  a property on the window (shade, remaining …)   amp:<slot>=<json>  a call on amp (no Spotify)
  click:x,y  move:x,y  rclick:x,y  wait:<ms>  shot:<name>  pshot:<name> (the playlist's own window)
For a pixel comparison use "status":"Stopped" (Playing counts on, Paused blinks).
Env: LOOK=platt|levande (Stil), AMPLOOK=v2|klassisk.
Klassisk unchanged? The same pictures, `git stash`, again, `git stash pop`, compare them (PIL ImageChops)."""
import importlib.machinery, importlib.util, json, os, sys, shutil, threading, time
from pathlib import Path
REPO = Path(__file__).resolve().parents[1] / "files/system"
HERE = Path(os.environ.get("XDG_CACHE_HOME") or Path.home() / ".cache") / "goblincakes/shoot-amp"
HERE.mkdir(parents=True, exist_ok=True)
(HERE / "screen.json").write_text(json.dumps({"screens": [{"name": "s1", "x": 0, "y": 0, "width": 1920, "height": 1080,
                                                           "logicalDpi": 96, "logicalBaseDpi": 96, "dpr": 1}]}))
os.environ["QT_QPA_PLATFORM"] = "offscreen:configfile=" + str(HERE / "screen.json")
os.environ["GOBLIN_AMP_LOOK"] = os.environ.get("AMPLOOK", "klassisk")
# a copy of the settings (amp.json, the accent, Stil) – saving goes there, not to the real ones
CFG = HERE / "cfg"
shutil.rmtree(CFG, ignore_errors=True)
shutil.copytree(Path.home() / ".config/goblincakes", CFG / "goblincakes", symlinks=True,
                ignore=shutil.ignore_patterns("*.sock", "*.lock"))
for f in ("plasma-org.kde.plasma.desktop-appletsrc", "kdeglobals"):
    if (Path.home() / ".config" / f).exists():
        shutil.copy(Path.home() / ".config" / f, CFG / f)
(CFG / "goblincakes/utseende").write_text(os.environ.get("LOOK", "levande") + "\n")
os.environ["XDG_CONFIG_HOME"] = str(CFG)

loader = importlib.machinery.SourceFileLoader("goblin_amp", str(REPO / "usr/bin/goblin-amp"))
spec = importlib.util.spec_from_loader("goblin_amp", loader)
ga = importlib.util.module_from_spec(spec)
loader.exec_module(ga)


class NoWatcher(threading.Thread):   # no MPRIS: the state comes from play:
    def __init__(self, amp):
        super().__init__(daemon=True)
        self.wake = threading.Event()

    def run(self):
        pass


ga.Watcher = NoWatcher
ga.G.Listener.start = lambda self: None          # no pw-record
ga.M = None                                      # no own MPRIS service
ga.Amp.refreshLists = lambda self: None          # no Spotify
ga.Amp.showGraph = lambda self, on, remember=True: None   # no flag file, no message to goblin graph

from PySide6.QtCore import QTimer, QUrl, QPointF, Qt, QEvent  # noqa: E402
from PySide6.QtGui import QMouseEvent  # noqa: E402
from PySide6.QtQml import QQmlApplicationEngine  # noqa: E402
from PySide6.QtQuick import QQuickWindow, QSGRendererInterface  # noqa: E402
from PySide6.QtWidgets import QApplication  # noqa: E402

out = Path(sys.argv[1])
out.mkdir(parents=True, exist_ok=True)
steps = sys.argv[2:]
QQuickWindow.setGraphicsApi(QSGRendererInterface.GraphicsApi.Software)   # as goblin-amp itself
app = QApplication(sys.argv[:1])
amp = ga.Amp()
amp.timer.stop()   # the bars stay where levels: puts them
engine = QQmlApplicationEngine()
engine.rootContext().setContextProperty("amp", amp)
engine.rootContext().setContextProperty("graph", amp.graph)
engine.rootContext().setContextProperty("hasTray", True)
engine.rootContext().setContextProperty("iconUrl", QUrl.fromLocalFile(
    str(REPO / "usr/share/icons/hicolor/scalable/apps/goblincakes-amp.svg")))
ga.G.use_accent(engine)   # as goblin-amp's main()
amp.engine = engine
amp.applyAccent()
engine.load(QUrl.fromLocalFile(str(REPO / "usr/share/goblincakes/amp/Main.qml")))
win = engine.rootObjects()[0]
win.show()


def pl_window():
    for w in app.topLevelWindows():
        if w is not win and w.isVisible() and hasattr(w, "grabWindow"):
            return w
    return None


def mouse(x, y, kind):
    pos = QPointF(x, y)
    if kind == "move":
        events = [(QEvent.MouseMove, Qt.NoButton)]
    else:
        b = Qt.RightButton if kind == "rclick" else Qt.LeftButton
        events = [(QEvent.MouseButtonPress, b), (QEvent.MouseButtonRelease, b)]
    for t, b in events:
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
    kind, _, arg = steps[i].partition(":")
    wait = 1000
    if kind == "play":
        amp._external = dict({"readAt": time.time() * 1000}, **json.loads(arg))   # Playing counts on from now
        amp._compose()
    elif kind == "levels":
        n = float(arg)
        amp._levels = [max(0.0, min(1.0, n * (0.4 + 0.6 * abs(((k * 7) % 11) - 5) / 5))) for k in range(ga.BARS)]
        amp.levelsChanged.emit()
    elif kind == "graph":
        amp._graph_on = arg == "on"
        amp.graphChanged.emit()
    elif kind == "pl":
        amp._pl_update(**json.loads(arg))
    elif kind == "set":
        k, _, v = arg.partition("=")
        win.setProperty(k, json.loads(v))
    elif kind == "amp":
        k, _, v = arg.partition("=")
        getattr(amp, k)(*([json.loads(v)] if v else []))
    elif kind == "wait":
        wait = int(arg)
    elif kind in ("click", "move", "rclick"):
        x, y = (float(v) for v in arg.split(","))
        mouse(x, y, kind)
    elif kind == "shot":
        win.grabWindow().save(str(out / f"{arg}.png"))
    elif kind == "pshot":
        w = pl_window()
        if w:
            w.grabWindow().save(str(out / f"{arg}.png"))
    QTimer.singleShot(wait, lambda: run(i + 1))


QTimer.singleShot(2000, run)
sys.exit(app.exec())
