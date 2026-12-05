"""Offscreen pictures of the repo's GoblinShare (GoblinShare v2, 5 Dec – the recipe docs/ux/v2-recept.md). The window
reads the running GoblinShare service (your real devices) – the steps only look: don't click buttons that send.

    python3 tools/shoot-share.py <out-dir> <step> …

Steps (in order, ~1 s apart): set:<prop>=<json>  click:x,y  move:x,y  wait:<ms>  chat:<fingerprint>  cset:<prop>=<json> (the chat window)  shot:<name>
  cshot:<name> (the chat window)  status:<json> (a fake service status in place of the real one, from then on)
Env: LOOK=platt|levande (Stil), SHARELOOK=v2|klassisk, SCREEN=<w>x<h> (default 1920x1080), W/H the window's size.
Klassisk unchanged? The same pictures, `git stash`, again, `git stash pop`, compare them (PIL ImageChops)."""
import importlib.machinery, importlib.util, json, os, sys, shutil
from pathlib import Path
REPO = Path(__file__).resolve().parents[1] / "files/system"
HERE = Path(os.environ.get("XDG_CACHE_HOME") or Path.home() / ".cache") / "goblincakes/shoot-share"
HERE.mkdir(parents=True, exist_ok=True)
_w, _h = (int(v) for v in os.environ.get("SCREEN", "1920x1080").split("x"))
(HERE / "screen.json").write_text(json.dumps({"screens": [{"name": "s1", "x": 0, "y": 0, "width": _w, "height": _h,
                                                           "logicalDpi": 96, "logicalBaseDpi": 96, "dpr": 1}]}))
os.environ["QT_QPA_PLATFORM"] = "offscreen:configfile=" + str(HERE / "screen.json")
os.environ["GOBLIN_SHARE_LOOK"] = os.environ.get("SHARELOOK", "klassisk")
os.environ["GOBLINCAKES_SHARE_INSTANCE"] = f"goblin-share-shoot-{os.getpid()}"
# the look (Stil) from a copy of the settings: utseende = levande/platt
CFG = HERE / "cfg"
shutil.rmtree(CFG, ignore_errors=True)
shutil.copytree(Path.home() / ".config/goblincakes", CFG / "goblincakes", symlinks=True)
for f in ("plasma-org.kde.plasma.desktop-appletsrc", "kdeglobals"):
    if (Path.home() / ".config" / f).exists():
        shutil.copy(Path.home() / ".config" / f, CFG / f)
(CFG / "goblincakes/utseende").write_text(os.environ.get("LOOK", "levande") + "\n")
os.environ["XDG_CONFIG_HOME"] = str(CFG)

loader = importlib.machinery.SourceFileLoader("goblin_share", str(REPO / "usr/bin/goblin-share"))
spec = importlib.util.spec_from_loader("goblin_share", loader)
gs = importlib.util.module_from_spec(spec)
loader.exec_module(gs)

from PySide6.QtCore import QTimer, QUrl, QPointF, Qt, QEvent  # noqa: E402
from PySide6.QtGui import QMouseEvent  # noqa: E402
from PySide6.QtQml import QQmlApplicationEngine  # noqa: E402
from PySide6.QtQuick import QQuickWindow  # noqa: E402,F401 – the windows come as QQuickWindow (grabWindow)
from PySide6.QtWidgets import QApplication  # noqa: E402

out = Path(sys.argv[1])
out.mkdir(parents=True, exist_ok=True)
steps = sys.argv[2:]
app = QApplication(sys.argv[:1])
backend = gs.Backend([])
fake = {}
_poll = backend.poll


def poll():
    if fake.get("st") is None:
        return _poll()
    st = json.dumps(fake["st"])
    if st != backend._status:
        backend._status = st
        backend.statusChanged.emit()


backend.poll = poll
backend.timer.timeout.disconnect()
backend.timer.timeout.connect(poll)
engine = QQmlApplicationEngine()
engine.rootContext().setContextProperty("backend", backend)
engine.rootContext().setContextProperty("chatOnly", False)
engine.rootContext().setContextProperty("iconUrl", QUrl.fromLocalFile(
    str(REPO / "usr/share/icons/hicolor/scalable/apps/goblincakes-share.svg")))
gs.use_accent(engine)
engine.load(QUrl.fromLocalFile(str(REPO / "usr/share/goblincakes/share/Main.qml")))
win = engine.rootObjects()[0]
if os.environ.get("W"):
    win.setWidth(int(os.environ["W"]))
if os.environ.get("H"):
    win.setHeight(int(os.environ["H"]))
win.show()


def chat_window():
    for w in app.topLevelWindows():
        if w is not win and w.isVisible() and hasattr(w, "grabWindow"):
            return w
    return None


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
    elif kind == "status":
        fake["st"] = json.loads(arg)
        poll()
    elif kind == "wait":
        wait = int(arg)
    elif kind in ("click", "move"):
        x, y = (float(v) for v in arg.split(","))
        mouse(x, y, kind)
    elif kind == "cset":
        k, _, v = arg.partition("=")
        w = chat_window()
        if w:
            w.setProperty(k, json.loads(v))
    elif kind == "chat":
        backend.chatRequested.emit(arg)
    elif kind == "shot":
        win.grabWindow().save(str(out / f"{arg}.png"))
    elif kind == "cshot":
        w = chat_window()
        if w:
            w.grabWindow().save(str(out / f"{arg}.png"))
    QTimer.singleShot(wait, lambda: run(i + 1))


QTimer.singleShot(2500, run)
sys.exit(app.exec())
