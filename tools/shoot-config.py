"""Offscreen pictures of the repo's GOBLINCAKES Config (Config v2, 11 Dec – the recipe docs/ux/v2-recept.md).
Config installs, updates and changes the computer for real – here it can't: every other program it would start is
caught (FakeProcess) and only a short list of plain reads (READS below: is it installed, which browser, the
graphics card …) runs for real; everything else answers from FAKE (or "nothing") and is written to calls.log next to
the pictures. Python's subprocess and the restart are caught too, and the window lives in its own home folder (a copy
of ~/.config/goblincakes) – a click in a picture changes nothing on the computer.

    python3 tools/shoot-config.py <out-dir> <step> …

Steps (in order, ~1 s apart): set:<prop>=<json>  tab:<apps|system|tweaks|windows|dashboard|kids|graphics|update>
  click:x,y  move:x,y  wheel:x,y,dy (dy < 0 = down)  wait:<ms>  shot:<name>  print:<prop>,…  file:<name>=<text> (into the copy's
  ~/.config/goblincakes)  fake:<program> <first arg>=<json output> (an answer for a caught call, e.g. the GPU page)
Env: LOOK=platt|levande (Stil), CFGLOOK=v2|klassisk, SCREEN=<w>x<h> (default 1920x1080), W/H the window's size.
Klassisk unchanged? The same pictures, `git stash`, again, `git stash pop`, compare them (PIL ImageChops)."""
import importlib.machinery, importlib.util, json, os, sys, shutil
from pathlib import Path
REPO = Path(__file__).resolve().parents[1] / "files/system"
REAL_HOME = Path.home()
HERE = Path(os.environ.get("XDG_CACHE_HOME") or REAL_HOME / ".cache") / "goblincakes/shoot-config"
HERE.mkdir(parents=True, exist_ok=True)
_w, _h = (int(v) for v in os.environ.get("SCREEN", "1920x1080").split("x"))
(HERE / "screen.json").write_text(json.dumps({"screens": [{"name": "s1", "x": 0, "y": 0, "width": _w, "height": _h,
                                                           "logicalDpi": 96, "logicalBaseDpi": 96, "dpr": 1}]}))
os.environ["QT_QPA_PLATFORM"] = "offscreen:configfile=" + str(HERE / "screen.json")
os.environ["GOBLIN_CONFIG_LOOK"] = os.environ.get("CFGLOOK", "klassisk")
os.environ["GOBLINCAKES_CONFIG_SHARE"] = str(REPO / "usr/share/goblincakes/config")
os.environ["GOBLINCAKES_CONFIG_DASH"] = str(REPO / "usr/share/goblincakes/dashboard/dash.py")
os.environ["GOBLINCAKES_KIDS_DIR"] = str(REPO / "usr/share/goblincakes/kids")
os.environ["GOBLINCAKES_CONFIG_TWEAK"] = str(REPO / "usr/libexec/goblincakes-tweak")   # the repo's rows (status only – set is caught)
# Its own home: a copy of the settings (the look: utseende = levande/platt), empty data, state and cache
HOME = HERE / "home"
shutil.rmtree(HOME, ignore_errors=True)
CFG = HOME / ".config"
shutil.copytree(REAL_HOME / ".config/goblincakes", CFG / "goblincakes", symlinks=True)
for f in ("plasma-org.kde.plasma.desktop-appletsrc", "kdeglobals"):
    if (REAL_HOME / ".config" / f).exists():
        shutil.copy(REAL_HOME / ".config" / f, CFG / f)
(CFG / "goblincakes/utseende").write_text(os.environ.get("LOOK", "levande") + "\n")
REAL_ENV = dict(os.environ)   # the reads below see the real settings (what is installed, which browser …)
os.environ.update(HOME=str(HOME), XDG_CONFIG_HOME=str(CFG), XDG_DATA_HOME=str(HOME / ".local/share"),
                  XDG_STATE_HOME=str(HOME / ".local/state"), XDG_CACHE_HOME=str(HOME / ".cache"))
for d in (".local/share", ".local/state", ".cache"):
    (HOME / d).mkdir(parents=True, exist_ok=True)

out = Path(sys.argv[1])
out.mkdir(parents=True, exist_ok=True)
LOG = out / "calls.log"
LOG.write_text("")

loader = importlib.machinery.SourceFileLoader("goblincakes_config", str(REPO / "usr/bin/goblincakes-config"))
spec = importlib.util.spec_from_loader("goblincakes_config", loader)
gc = importlib.util.module_from_spec(spec)
loader.exec_module(gc)

from PySide6.QtCore import QByteArray, QEvent, QPoint, QPointF, QProcess, QProcessEnvironment, Qt, QTimer, QUrl  # noqa: E402
from PySide6.QtGui import QGuiApplication, QMouseEvent, QWheelEvent  # noqa: E402
from PySide6.QtQml import QQmlApplicationEngine  # noqa: E402

# Plain reads that may run for real (program's name, first argument) – they look, they change nothing
READS = {("goblincakes-config-install", "check"), ("goblincakes-config-install", "webapp-list"),
         ("goblincakes-browser", "status"), ("goblincakes-terminal", "status"), ("goblincakes-gpu", "hw"),
         ("goblincakes-gpu", "status"), ("goblincakes-accent", "list"), ("goblincakes-desktop-layout", "status"),
         ("goblincakes-firefox-terminal", "status"), ("goblincakes-dock", "get"), ("goblincakes-tweak", "status"),
         ("goblincakes-apps", "list"), ("goblincakes-tile", "json"),
         ("dash.py", "config")}
FAKE = {}   # (program's name, first argument) → output, from the steps (fake:…)


def _key(program, args):
    name = Path(program).name
    if name.startswith("python") and args:   # dash.py: the script's name and its own first argument
        return Path(args[0]).name, (args[1] if len(args) > 1 else "")
    return name, (args[0] if args else "")


class FakeProcess(QProcess):
    """Config's QProcess: a read from READS runs for real (with the real home), anything else is only logged and
    answers FAKE's output (exit 0) or nothing (exit 1)."""
    def start(self, program, args=(), *rest):
        args = list(args)
        key = _key(program, args)
        if key in READS and key not in FAKE:   # a fake: answer goes first (made-up data for a page)
            env = QProcessEnvironment()
            for k, v in REAL_ENV.items():
                env.insert(k, v)
            self.setProcessEnvironment(env)
            return QProcess.start(self, program, args)
        with LOG.open("a") as f:
            f.write(f"caught: {program} {' '.join(args)}\n")
        self._fake = FAKE.get(key)
        self._fake_out = (self._fake or "").encode()
        QTimer.singleShot(0, self._fake_done)

    def _real(self):
        return not hasattr(self, "_fake_out")

    def _fake_done(self):
        if self._fake_out:
            self.readyReadStandardOutput.emit()
        self.finished.emit(self.exitCode(), QProcess.NormalExit)

    def waitForFinished(self, msecs=30000):
        return QProcess.waitForFinished(self, msecs) if self._real() else True

    def readAllStandardOutput(self):
        if self._real():
            return QProcess.readAllStandardOutput(self)
        data, self._fake_out = self._fake_out, b""
        return QByteArray(data)

    def readAllStandardError(self):
        return QProcess.readAllStandardError(self) if self._real() else QByteArray()

    def exitCode(self):
        return QProcess.exitCode(self) if self._real() else (0 if self._fake is not None else 1)

    def exitStatus(self):
        return QProcess.exitStatus(self) if self._real() else QProcess.NormalExit

    def write(self, data):
        return QProcess.write(self, data) if self._real() else len(data)

    def closeWriteChannel(self):
        if self._real():
            QProcess.closeWriteChannel(self)


class _Caught:
    """subprocess for the module: nothing runs, the call is logged."""
    DEVNULL = PIPE = -1

    @staticmethod
    def _log(args, *_, **__):
        with LOG.open("a") as f:
            f.write(f"caught (subprocess): {args}\n")

        class Done:
            returncode, stdout, stderr = 1, "", ""
        return Done()
    run = Popen = call = check_call = _log


gc.QProcess = FakeProcess
gc.ALPHA_WINDOW = os.environ["GOBLIN_CONFIG_LOOK"] == "v2"   # as started in v2 (offscreen: the picture glass)
gc.blur_behind = lambda win, on, done=None: done and done(False)   # no KWin here: the picture glass
gc.subprocess = _Caught
gc.restart_self = lambda args=None: _Caught._log(["restart_self", *(args or [])])
# Barnläge: the repo's kids.py on copies (the sandbox's kids.json, pictures and covers), nothing fetched
for d in (".cache/goblincakes/kids", ".local/share/goblincakes/kids"):
    if (REAL_HOME / d).is_dir():
        shutil.copytree(REAL_HOME / d, HOME / d, symlinks=True)
_real_kids = gc.Config._kids


class _KidsNoDownload:
    def __init__(self, mod):
        self._mod = mod

    def __getattr__(self, name):
        return getattr(self._mod, name)

    def info(self, download=False):   # no covers fetched from the net
        return self._mod.info(download=False)


gc.Config._kids = lambda self: _KidsNoDownload(_real_kids(self))

app = QGuiApplication(sys.argv[:1])
steps = sys.argv[2:]
for step in steps:   # answers wanted before the window starts
    if step.startswith("fake:"):
        k, _, v = step[5:].partition("=")
        FAKE[tuple((k.split(" ", 1) + [""])[:2])] = v
backend = gc.Config()
engine = QQmlApplicationEngine()
engine.addImageProvider("icon", gc.IconProvider())
engine.rootContext().setContextProperty("backend", backend)
engine.rootContext().setContextProperty("startTab", "apps")
engine.rootContext().setContextProperty("logoUrl", QUrl.fromLocalFile(gc.season_logo()))
gc.use_accent(engine)
engine.load(QUrl.fromLocalFile(str(REPO / "usr/share/goblincakes/config/Main.qml")))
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
    kind, _, arg = steps[i].partition(":")
    wait = 1000
    if kind == "set":
        k, _, v = arg.partition("=")
        win.setProperty(k, json.loads(v))
    elif kind == "tab":
        win.setProperty("tab", arg)
    elif kind == "file":
        k, _, v = arg.partition("=")
        (CFG / "goblincakes" / k).write_text(v + "\n")
    elif kind == "fake":
        wait = 0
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
    elif kind == "print":   # print:<prop>,<prop> – the window's values (finding out why something isn't shown)
        print({k: win.property(k) for k in arg.split(",")}, "glass:", backend.glassPicture, "real:", backend.realGlass)
    elif kind == "shot":
        win.grabWindow().save(str(out / f"{arg}.png"))
    QTimer.singleShot(wait, lambda: run(i + 1))


QTimer.singleShot(2500, run)
sys.exit(app.exec())
