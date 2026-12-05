"""Offscreen pictures of the repo's Goblin AI (Goblin AI v2, 5 Dec – the recipe docs/ux/v2-recept.md): it runs on copies of
your settings and chats, never the real ones (the other data folders are links – don't click in Lär dig koda's code box).

    python3 tools/shoot-ai.py <out-dir> [--quick] <step> …

Steps (in order, ~1 s apart): view:<name>  set:<prop>=<json>  call:<function>=<text>  click:x,y  move:x,y  drag:x1,y1,x2,y2
  conv:<chat id>  bcall:<backend slot>=<text>  sock:<message>  wait:<ms>  wfile:<file in ~/.config/goblincakes>=<text>  cfg:<file> (print it)  shot:<name>
  qshot:<name> / qset:<prop>=<json> (the quick box, with --quick)  @<ms>:<step> = the step, then <ms> instead of its own wait
Env: LOOK=platt|levande (Stil), AILOOK=v2|klassisk (GOBLIN_AI_LOOK; anything else = the file ai-utseende decides),
     SCREEN=<w>x<h> (the fake screen, default 1920x1080), W/H the window's size.
Klassisk unchanged? Take the same pictures, `git stash`, again, `git stash pop`, and compare them (PIL ImageChops) –
only the caret's blink and the "Repo <hash>" lines may differ. A see-through web view (the terminal) is black
offscreen when something under it paints black – it is not the offscreen screen."""
import importlib.machinery, importlib.util, json, os, sys, shutil
from pathlib import Path
REPO = Path(__file__).resolve().parents[1] / "files/system"
HERE = Path(os.environ.get("XDG_CACHE_HOME") or Path.home() / ".cache") / "goblincakes/shoot-ai"
HERE.mkdir(parents=True, exist_ok=True)
_w, _h = (int(v) for v in os.environ.get("SCREEN", "1920x1080").split("x"))
(HERE / "screen.json").write_text(json.dumps({"screens": [{"name": "s1", "x": 0, "y": 0, "width": _w, "height": _h,
                                                           "logicalDpi": 96, "logicalBaseDpi": 96, "dpr": 1}]}))
os.environ["QT_QPA_PLATFORM"] = "offscreen:configfile=" + str(HERE / "screen.json")
os.environ["GOBLIN_AI_SHARE"] = str(REPO / "usr/share/goblincakes/ai")
os.environ["GOBLIN_AI_LOOK"] = os.environ.get("AILOOK", "klassisk")
CFG = HERE / "aicfg"
DAT = HERE / "aidata"
shutil.rmtree(CFG, ignore_errors=True)
shutil.copytree(Path.home() / ".config/goblincakes", CFG / "goblincakes", symlinks=True)
for f in ("plasma-org.kde.plasma.desktop-appletsrc", "kdeglobals"):
    if (Path.home() / ".config" / f).exists():
        shutil.copy(Path.home() / ".config" / f, CFG / f)
(CFG / "goblincakes/utseende").write_text(os.environ.get("LOOK", "levande") + "\n")
shutil.rmtree(DAT, ignore_errors=True)
(DAT / "goblincakes").mkdir(parents=True)
shutil.copytree(Path.home() / ".local/share/goblincakes/ai", DAT / "goblincakes/ai", symlinks=True)
for d in (Path.home() / ".local/share/goblincakes").iterdir():
    if d.name not in ("ai",):
        (DAT / "goblincakes" / d.name).symlink_to(d)
os.environ["XDG_CONFIG_HOME"] = str(CFG)
os.environ["XDG_DATA_HOME"] = str(DAT)
loader = importlib.machinery.SourceFileLoader("gai", str(REPO / "usr/bin/goblin-ai"))
m = importlib.util.module_from_spec(importlib.util.spec_from_loader("gai", loader)); loader.exec_module(m)
m.SOCKET_NAME = "goblin-ai-shoot"
from PySide6.QtCore import QTimer, Qt, QPoint
from PySide6.QtGui import QWindow
from PySide6.QtWidgets import QApplication
out = Path(sys.argv[1]); out.mkdir(parents=True, exist_ok=True)
args = sys.argv[2:]
quick = "--quick" in args
steps = [a for a in args if a != "--quick"]
class Eng(m.QQmlApplicationEngine):
    def load(self, url):
        super().load(url)
        if not self.rootObjects():
            return
        win = self.rootObjects()[0]
        if os.environ.get("W"):
            win.setWidth(int(os.environ["W"])); win.setHeight(int(os.environ["H"]))
        def quickwin():
            for w in QApplication.instance().topLevelWindows():
                if w.title().endswith("snabbfråga"):
                    return w
        todo = list(steps)
        def nxt():
            if not todo:
                QApplication.instance().quit(); return
            p = todo.pop(0)
            after = None
            if p.startswith("@") and ":" in p:
                after, p = p[1:].split(":", 1); after = int(after)
            delay = 900
            if p.startswith("view:"):
                win.setProperty("view", p[5:]); delay = 1500
            elif p.startswith("set:"):
                k, v = p[4:].split("=", 1); win.setProperty(k, json.loads(v))
            elif p.startswith("click:"):
                from PySide6.QtTest import QTest
                x, y = (int(v) for v in p[6:].split(","))
                QTest.mouseClick(win, Qt.LeftButton, Qt.NoModifier, QPoint(x, y))
            elif p.startswith("move:"):
                from PySide6.QtTest import QTest
                x, y = (int(v) for v in p[5:].split(","))
                QTest.mouseMove(win, QPoint(x, y))
            elif p.startswith("drag:"):
                from PySide6.QtTest import QTest
                x1, y1, x2, y2 = (int(v) for v in p[5:].split(","))
                QTest.mousePress(win, Qt.LeftButton, Qt.NoModifier, QPoint(x1, y1))
                for k in range(1, 11):
                    QTest.mouseMove(win, QPoint(x1, y1 + (y2 - y1) * k // 10), 20)
                QTest.mouseRelease(win, Qt.LeftButton, Qt.NoModifier, QPoint(x2, y2))
            elif p.startswith("qset:"):
                k, v = p[5:].split("=", 1); quickwin().setProperty(k, json.loads(v))
            elif p.startswith("wfile:"):
                k, v = p[6:].split("=", 1); (CFG / "goblincakes" / k).write_text(v + "\n"); delay = 4000
            elif p.startswith("sock:"):   # a message as another goblin-ai would send it (claude:<folder>, codex:<folder> …)
                from PySide6.QtNetwork import QLocalSocket
                sk = QLocalSocket(); sk.connectToServer(m.SOCKET_NAME); sk.waitForConnected(500)
                sk.write(p[5:].encode()); sk.waitForBytesWritten(500); sk.disconnectFromServer(); delay = 3000
            elif p.startswith("cfg:"):
                print(open(CFG / "goblincakes" / p[4:]).read()[:400])
            elif p.startswith("bcall:"):   # a backend slot with one text (bcall:addFolder=/path)
                k, v = p[6:].split("=", 1); getattr(self.rootContext().contextProperty("backend"), k)(v)
            elif p.startswith("conv:"):
                self.rootContext().contextProperty("backend").openConversation(p[5:]); delay = 2000
            elif p.startswith("call:"):
                from PySide6.QtCore import QMetaObject, Q_ARG
                fn, a = p[5:].split("=", 1)
                QMetaObject.invokeMethod(win, fn, Q_ARG("QVariant", a)); delay = 2500
            elif p.startswith("wait:"):
                delay = int(p[5:])
            elif p.startswith("shot:"):
                win.grabWindow().save(str(out / f"{p[5:]}.png")); delay = 200
            elif p.startswith("qshot:"):
                quickwin().grabWindow().save(str(out / f"{p[6:]}.png")); delay = 200
            QTimer.singleShot(delay if after is None else after, nxt)
        QTimer.singleShot(4000, nxt)
m.QQmlApplicationEngine = Eng
sys.argv = ["goblin-ai"] + (["--quick"] if quick else [])
sys.exit(m.main())
