"""The shared start of GOBLINCAKES' own windows (P17 in docs/optimering/granskning.md, UX step C 22 Nov).

Before, every window program had its own copy of these (Config, Goblin AI, Dashboard, GoblinShare, GoblinRecorder,
goblin graph, GoblinAmp, Avinstallera, the lag meter, the voice box). A window imports them like this:

    sys.path.append(str(next((d for d in (Path(__file__).resolve().parents[1] / "share/goblincakes",
                                          Path("/usr/share/goblincakes")) if (d / "goblinapp.py").exists()),
                             "/usr/share/goblincakes")))
    from goblinapp import cached_qml, season_logo, use_accent  # noqa: E402

The scale is not here: it is G.Zoom in the QML (qml/Goblin/Zoom.qml, docs/ux/norm.md 2) – no QT_SCALE_FACTOR.
"One window at a time" (QLocalServer) stays in each window, as the user decided (it differs per window).
"""
import importlib.util
import os
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
LOGO = "/usr/share/icons/hicolor/scalable/apps/goblincakes.svg"
FALLBACK_ACCENT = {"color": "#2F6FED", "hover": "#4A82F0", "on": "#E6ECF5", "text": "#2F6FED",
                   "dim": "#1B3A78", "error": "#A4262C", "errorBright": "#E5484D"}


def cached_qml(path):
    """The window's QML from a copy Qt's QML cache works for (share/goblincakes/qmlcache.py, P23 12 Nov:
    image files are dated 1970 and were compiled again at every start) – or the file itself."""
    try:
        spec = importlib.util.spec_from_file_location("qmlcache", Path(path).resolve().parents[1] / "qmlcache.py")
        module = importlib.util.module_from_spec(spec)
        spec.loader.exec_module(module)
        return module.local(path)
    except Exception:  # noqa: BLE001 – anything wrong: load the file as before
        return str(path)


def use_accent(engine, share=None):
    """GOBLINCAKES' accent colour (Config → Utseende) as the QML property "accent", followed live: accent.py next
    to the window's QML (share = that folder's parent, when started from the repo), here, or in /usr.
    Without it: the standard blue."""
    for d in ([Path(share)] if share else []) + [HERE, Path("/usr/share/goblincakes")]:
        if (d / "accent.py").exists():
            if str(d) not in sys.path:
                sys.path.insert(0, str(d))
            break
    try:
        import accent  # noqa: PLC0415
        accent.install(engine)
    except Exception:  # noqa: BLE001 – an old or broken file must not stop the window
        engine.rootContext().setContextProperty("accent", dict(FALLBACK_ACCENT))


def season_logo():
    """The logo – in its look for the time of year when there is one."""
    try:
        sys.path.insert(0, "/usr/share/goblincakes/seasons")
        import season  # noqa: PLC0415
        return season.asset("logo.svg", LOGO)
    except Exception:  # noqa: BLE001
        return LOGO


def sharp_text():
    """After a file dialog: Qt's own text again (KDE's dialog style switches to native text – CLAUDE.md)."""
    from PySide6.QtQuick import QQuickWindow  # noqa: PLC0415
    QQuickWindow.setTextRenderType(QQuickWindow.TextRenderType.QtTextRendering)


def ui_look(file_name, env_name):
    """v2 or Klassisk for a Goblin program (docs/ux/v2-recept.md – GoblinShare v2 5 Dec): one line in
    ~/.config/goblincakes/<file_name> that Config → Utseende writes; the env (e.g. GOBLIN_SHARE_LOOK=v2) tries it
    without changing the choice. Klassisk is the default."""
    import os  # noqa: PLC0415
    tried = os.environ.get(env_name, "")
    if tried in ("v2", "klassisk"):
        return tried
    cfg = Path(os.environ.get("XDG_CONFIG_HOME") or Path.home() / ".config")
    try:
        return "v2" if (cfg / "goblincakes" / file_name).read_text().strip() == "v2" else "klassisk"
    except OSError:
        return "klassisk"


def restart_self(args=None):
    """v2's glass after a switch (6 Dec, the user switched GoblinRecorder to v2 in Config while it lay in the tray and
    got only the picture glass): a window is see-through only if it was made so at the start, so the program starts
    again. A small shell waits until this process has ended (the one-window lock, the tray icon and D-Bus names are
    free then – at most 10 s) and starts the same program with the same arguments (or args); this one quits now."""
    import subprocess  # noqa: PLC0415
    from PySide6.QtCore import QCoreApplication  # noqa: PLC0415
    argv = [sys.executable, os.path.abspath(sys.argv[0])] + list(sys.argv[1:] if args is None else args)
    wait = 'i=0; while kill -0 "$1" 2>/dev/null && [ $i -lt 100 ]; do sleep 0.1; i=$((i+1)); done; shift; exec "$@"'
    subprocess.Popen(["sh", "-c", wait, "sh", str(os.getpid()), *argv], start_new_session=True,
                     stdin=subprocess.DEVNULL)   # the output where this one's goes (the journal – the glass log)
    QCoreApplication.quit()


_KWIN_FX = None


def _kwin_effects():
    """KDE's KWindowEffects (libKF6WindowSystem, in the image): (isEffectAvailable, enableBlurBehind) – no Python
    binding exists, so its two C++ functions by name; None without the library."""
    global _KWIN_FX
    if _KWIN_FX is None:
        try:
            import ctypes  # noqa: PLC0415
            lib = ctypes.CDLL("libKF6WindowSystem.so.6")
            avail = lib._ZN14KWindowEffects17isEffectAvailableENS_6EffectE
            avail.argtypes, avail.restype = [ctypes.c_int], ctypes.c_bool
            blur = lib._ZN14KWindowEffects16enableBlurBehindEP7QWindowbRK7QRegion
            blur.argtypes, blur.restype = [ctypes.c_void_p, ctypes.c_bool, ctypes.c_void_p], None
            _KWIN_FX = (avail, blur)
        except (OSError, AttributeError):
            _KWIN_FX = False
    return _KWIN_FX or None


def _glass_stale(window, ask):
    """A waiting retry that no longer counts (21 Dec): a newer ask came, or the window has gone to Platt/Klassisk
    meanwhile (glassWanted in the v2 windows, living in the dashboard; a window without them: still wanted)."""
    try:
        return (window.property("goblincakesGlassAsk") != ask or window.property("glassWanted") is False
                or window.property("living") is False)
    except RuntimeError:   # the window is gone
        return True


def blur_behind(window, on=True, done=None, tries=20, ask=None):
    """v2's real glass (6 Dec, the user: "lite av själva poängen med v2"): KWin blurs what really lies behind the
    window – on the screen it is on. The window must be see-through (QQuickWindow.setDefaultAlphaBuffer(True) before
    it is made, a transparent colour). done(True) when asked for; done(False) without KWin's blur (the effect off, a
    VM, offscreen, GOBLINCAKES_NO_BLUR=1) – then the picture glass as before. Ask again after each show (a hidden
    Wayland window loses it). KWin's blur is bound a moment after the start: tried again for up to 3 s.
    Proved 6 Dec with a test window: the blur comes with the window's next frame (window.update())."""
    from PySide6.QtCore import QTimer  # noqa: PLC0415
    from PySide6.QtGui import QGuiApplication, QRegion  # noqa: PLC0415

    if ask is None:
        ask = (window.property("goblincakesGlassAsk") or 0) + 1
        window.setProperty("goblincakesGlassAsk", ask)
        _glass_watch(window)
        _glass_log(window, "ber om glas" if on else "stänger av glaset")

    def answer(ok, why=""):
        if on or why:
            _glass_log(window, "KWin ombedd (svarar inte om glaset syns)" if ok else f"inget glas ({why or 'avstängt'})")
        if done:
            done(ok)
    fx = _kwin_effects()
    if not fx or os.environ.get("GOBLINCAKES_NO_BLUR") or QGuiApplication.platformName() not in ("wayland", "xcb"):
        answer(False, "KWins sudd finns inte här")
        return
    avail, blur = fx
    if on and not avail(7):   # KWindowEffects::BlurBehind
        if tries > 0:
            QTimer.singleShot(150, lambda: None if _glass_stale(window, ask)
                              else blur_behind(window, on, done, tries - 1, ask))
        else:
            answer(False, "KWin erbjöd inget sudd på 3 s")
        return
    try:
        import shiboken6  # noqa: PLC0415
        region = QRegion()   # empty = the whole window
        blur(shiboken6.getCppPointer(window)[0], bool(on), shiboken6.getCppPointer(region)[0])
        window.update()
    except Exception as e:  # noqa: BLE001 – no real glass: the picture as before
        answer(False, f"fel: {e}")
        return
    answer(bool(on))


def _glass_log(window, text):
    """The glass's log (12 Dec, the user: v2 windows lose KWin's glass when the screen acts up – find out why): one
    line in the journal per ask, answer, show/hide and screen change, e.g. "glas: Goblin AI: ber om glas".
    KWin gives no answer: "KWin ombedd" = we asked, not that the glass is seen (it said "fick glas" until 21 Dec)."""
    try:
        name = window.title() or "fönster"
    except Exception:  # noqa: BLE001 – a window already gone
        name = "fönster"
    try:
        print(f"glas: {name}: {text}", file=sys.stderr, flush=True)
    except (OSError, ValueError, AttributeError):   # nowhere to write – only the log
        pass


def _glass_watch(window):
    """Once per window: log when it is shown/hidden (a hidden Wayland window loses its blur) or moves screen."""
    try:
        if window.property("goblincakesGlassWatch"):
            return
        window.setProperty("goblincakesGlassWatch", True)
        window.visibleChanged.connect(lambda v: _glass_log(window, "visas" if v else "göms"))
        window.screenChanged.connect(lambda s: _glass_log(window, f"bytte skärm till {s.name() if s else '?'}"))
    except Exception:  # noqa: BLE001 – only the log
        pass


def screen_index(window):
    """The window's screen as Plasma counts them (0 = the main screen, then Qt's order) – for dash.wallpaper(n)."""
    from PySide6.QtGui import QGuiApplication  # noqa: PLC0415
    app = QGuiApplication.instance()
    primary = app.primaryScreen()
    order = [primary] + [s for s in app.screens() if s is not primary]
    try:
        return order.index(window.screen())
    except (ValueError, AttributeError):
        return 0


def glass_async(done, screen=0):
    """v2's glass: the desktop's picture small and blurred (Dashboard v2's dash.glass_picture, the same copy in
    ~/.cache/goblincakes/dashboard), made in a thread; done(path) – "" without a picture. screen = Plasma's number
    (screen_index(window)): the picture of the window's own screen."""
    import threading  # noqa: PLC0415

    def work():
        try:
            if str(HERE / "dashboard") not in sys.path:
                sys.path.insert(0, str(HERE / "dashboard"))
            import dash  # noqa: PLC0415
            path = dash.glass_picture(dash.wallpaper(screen))
        except Exception:  # noqa: BLE001 – no glass: the soft background as Klassisk
            path = ""
        done(path or "")
    threading.Thread(target=work, daemon=True).start()
