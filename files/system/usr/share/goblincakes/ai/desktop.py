"""Goblin AI's ```skrivbord tool (point 5 of Kakan's plan, 28 Oct): Kakan controls the desktop – the music, the
volume … The user's decision 28 Oct: music/volume, opening things, notices/clipboard, moving windows and starting
games run at once without a Tillåt card; closing windows needs Tillåt. Everything is logged under Körda kommandon
with how it is undone (by "kakan")."""

import json
import os
import re
import shlex
import subprocess
import sys
import time
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import cmdlevel  # noqa: E402

MPRIS = "org.mpris.MediaPlayer2."
PLAYER = "org.mpris.MediaPlayer2.Player"
MUSIC_APPS = ("goblinamp", "spotify", "elisa", "strawberry", "audacious", "rhythmbox", "lollypop", "amberol",
              "clementine", "deadbeef", "tauon", "quodlibet", "cider", "tidal", "deezer", "youtube", "qmmp", "mpd")
SINK = "@DEFAULT_AUDIO_SINK@"


def _busctl(*args):
    try:
        out = subprocess.run(["busctl", "--user", "--json=short", *args], capture_output=True, text=True,
                             timeout=3).stdout
        return json.loads(out) if out.strip() else None
    except (OSError, ValueError, subprocess.SubprocessError):
        return None


def players():
    """[{name, app, status, title}] – music players first, then the playing ones."""
    found = []
    for n in _busctl("list") or []:
        name = n.get("name", "")
        if not name.startswith(MPRIS):
            continue
        app = name[len(MPRIS):].split(".")[0]
        status = (_busctl("get-property", name, "/org/mpris/MediaPlayer2", PLAYER, "PlaybackStatus") or {}).get("data")
        meta = (_busctl("get-property", name, "/org/mpris/MediaPlayer2", PLAYER, "Metadata") or {}).get("data") or {}
        title = (meta.get("xesam:title") or {}).get("data") or ""
        artists = (meta.get("xesam:artist") or {}).get("data") or []
        artist = ", ".join(artists) if isinstance(artists, list) else str(artists)
        found.append({"name": name, "app": app, "status": status or "Stopped",
                      "title": " – ".join(t for t in (artist, title) if t)})
    music = lambda p: any(a in p["app"].lower() for a in MUSIC_APPS)  # noqa: E731
    return sorted(found, key=lambda p: (p["status"] != "Playing", not music(p), p["status"] != "Paused"))


def _call(name, method):
    return f"busctl --user call {name} /org/mpris/MediaPlayer2 {PLAYER} {method}"


def _run(code):
    proc = subprocess.run(code, shell=True, capture_output=True, text=True, timeout=10)
    return proc.returncode, (proc.stdout + proc.stderr).strip()


def _done(code, undo, said, conversation="", hint=""):
    """Runs code, logs it with its undo (or a hint when there is none) and returns what the AI gets back."""
    try:
        exit_code, out = _run(code)
    except (OSError, subprocess.SubprocessError) as e:
        exit_code, out = 1, str(e)
    cmdlevel.log(code, "change", "kakan", exit_code, out, {"undo": undo, "hint": hint} if undo or hint else None,
                 conversation)
    return said if exit_code == 0 else f"Det gick inte: {out or 'fel ' + str(exit_code)}"


def _app_name(p):
    return {"goblinamp": "GoblinAmp", "spotify": "Spotify"}.get(p["app"].lower(), p["app"])


def music(what, conversation=""):
    """paus / spela / nästa / föregående / vad – on the music player that plays (or was paused last)."""
    what = what.lower().strip()
    found = players()
    if what in ("vad", "vilken", "spelas", "status", ""):
        if not found:
            return "Ingen musikspelare är igång."
        return "\n".join(f"{_app_name(p)}: {dict(Playing='spelar', Paused='pausad').get(p['status'], 'stoppad')}"
                         + (f" – {p['title']}" if p["title"] else "") for p in found)
    if re.match(r"paus|stopp|tyst", what):  # her own song in a terminal (goblin moonbyte) is no player: ended (22 Dec)
        import jobs  # noqa: PLC0415
        ended = jobs.stop_songs()
        if ended and not any(p["status"] == "Playing" for p in found):
            return f"Stängde av {' och '.join(ended)}."
    if not found:
        return "Ingen musikspelare är igång (starta GoblinAmp eller Spotify först)."
    playing = [p for p in found if p["status"] == "Playing"]
    if re.match(r"paus|stopp|tyst", what):
        if not playing:
            return "Ingen musik spelas just nu."
        return _done("\n".join(_call(p["name"], "Pause") for p in playing),
                     [_call(p["name"], "Play") for p in playing],
                     "Pausade " + ", ".join(_app_name(p) for p in playing) + ".", conversation)
    p = found[0]
    if re.match(r"spela|start|fortsätt|play", what):
        if playing:
            return f"{_app_name(p)} spelar redan" + (f": {p['title']}." if p["title"] else ".")
        return _done(_call(p["name"], "Play"), [_call(p["name"], "Pause")],
                     f"Spelar {_app_name(p)} igen" + (f": {p['title']}." if p["title"] else "."), conversation)
    if re.match(r"näst|nast|skip|hoppa", what):
        return _done(_call(p["name"], "Next"), [_call(p["name"], "Previous")], f"Nästa låt i {_app_name(p)}.",
                     conversation)
    if re.match(r"föreg|foreg|förra|tillbaka|prev", what):
        return _done(_call(p["name"], "Previous"), [_call(p["name"], "Next")], f"Förra låten i {_app_name(p)}.",
                     conversation)
    return "Okänt: säg paus, spela, nästa, föregående eller vad."


def volume_now():
    """(0–150 percent, muted) of the speakers/headset, or (None, False)."""
    try:
        out = subprocess.run(["wpctl", "get-volume", SINK], capture_output=True, text=True, timeout=3).stdout
    except (OSError, subprocess.SubprocessError):
        return None, False
    m = re.search(r"Volume:\s*([\d.]+)", out)
    return (round(float(m.group(1)) * 100) if m else None), "MUTED" in out


def _level(what, now):
    """The new level 0–100 from `40` / `+10` / `-10`, or None."""
    m = re.fullmatch(r"([+-]?)\s*(\d{1,3})", what)
    if not m:
        return None
    level = int(m.group(2))
    level = now + level if m.group(1) == "+" else now - level if m.group(1) == "-" else level
    return max(0, min(100, level))  # never louder than 100 % (hearing, the headset)


def find_player(name):
    """The MPRIS player a program name means: GoblinAmp = its own player, or the one it controls (Spotify);
    musiken = the one playing."""
    found = players()
    name = name.lower().strip()
    if not found:
        return None
    if name in ("goblinamp", "goblin amp", "musiken", "musik", "musikspelaren", "spelaren", "låten"):
        return next((p for p in found if p["app"].lower() == "goblinamp"), found[0])
    return next((p for p in found if name.replace(" ", "") in p["app"].lower()), None)


def player_volume(name, what, conversation=""):
    """The volume in a music player (GoblinAmp's slider = the player's MPRIS Volume), not the computer's."""
    p = find_player(name)
    if p is None:
        return f"Hittar ingen spelare som heter {name} (igång: " + (
            ", ".join(_app_name(q) for q in players()) or "ingen") + "). Starta den först."
    got = (_busctl("get-property", p["name"], "/org/mpris/MediaPlayer2", PLAYER, "Volume") or {}).get("data")
    if not isinstance(got, (int, float)):
        return f"{_app_name(p)} låter inte ändra sin volym."
    now = round(got * 100)
    if what in ("", "vad", "nu", "hur"):
        return f"Volymen i {_app_name(p)} är {now} %."
    level = 0 if re.match(r"tyst|av|mute|stäng", what) else _level(what, now)
    if level is None:
        return "Okänt: säg ett tal (40), +10, -10 eller tyst."
    if level == now:
        return f"Volymen i {_app_name(p)} är redan {now} %."
    set_to = lambda v: (f"busctl --user set-property {p['name']} /org/mpris/MediaPlayer2 {PLAYER} "  # noqa: E731
                        f"Volume d {v / 100:.2f}")
    return _done(set_to(level), [set_to(now)], f"Volymen i {_app_name(p)} {now} % → {level} %.", conversation)


def volume(what, conversation=""):
    """`40` / `+10` / `-10` / `tyst` / `ljud` / `` (= how loud now) – the computer's sound (speakers/headset);
    `… i <program>` = that music player's own volume (28 Oct: "öka till 80 % i GoblinAmp" turned the headset down)."""
    what = what.lower().replace("%", "").replace("procent", "").strip()
    what, _, program = (" " + what).partition(" i ")
    if not program and what.split(" ")[-1:] and not re.fullmatch(r"[+-]?\d+|tyst|av|ljud|på|vad|nu|hur|", what.split(" ")[-1]):
        what, _, program = what.rpartition(" ")  # `80 goblinamp`
    what, program = what.strip(), program.strip()
    if program:
        return player_volume(program, what, conversation)
    now, muted = volume_now()
    if now is None:
        return "Hittar ingen ljudutgång."
    if what in ("", "vad", "nu", "hur"):
        return f"Datorns volym är {now} %" + (" (ljudet avstängt)." if muted else ".")
    back = f"wpctl set-volume {SINK} {now / 100:.2f}"
    if re.match(r"tyst|av|mute|stäng", what):
        return _done(f"wpctl set-mute {SINK} 1", [f"wpctl set-mute {SINK} 0"], "Stängde av datorns ljud.", conversation)
    if re.match(r"ljud|på|unmute", what):
        return _done(f"wpctl set-mute {SINK} 0", [f"wpctl set-mute {SINK} 1"], f"Ljudet på igen ({now} %).",
                     conversation)
    level = _level(what, now)
    if level is None:
        return "Okänt: säg ett tal (40), +10, -10, tyst eller ljud."
    if level == now and not muted:
        return f"Datorns volym är redan {now} %."
    code = f"wpctl set-volume {SINK} {level / 100:.2f}" + (f"\nwpctl set-mute {SINK} 0" if muted else "")
    return _done(code, [back] + ([f"wpctl set-mute {SINK} 1"] if muted else []),
                 f"Datorns volym {now} % → {level} %.", conversation)


GAME_DELAY = 8  # seconds before a game starts: the game guard stops the local AI, so she answers first (28 Oct)
NOT_OPENED = re.compile(r"\.(?:desktop|sh|bash|py|appimage|exe|bat|run|bin)$", re.I)  # would run something


def _sys():
    import systools  # noqa: PLC0415
    return systools


def _detached(cmd, delay=0):
    """A shell line that starts cmd on its own (setsid, no output kept), after delay seconds."""
    inner = " ".join(shlex.quote(c) for c in cmd)
    if delay:
        inner = f"sleep {delay}; {inner}"
        return f"setsid -f sh -c {shlex.quote(inner)} >/dev/null 2>&1"
    return f"setsid -f {inner} >/dev/null 2>&1"


def is_game(app):
    _, _, stem, _, cats, _, _, exe = app
    return stem.startswith("goblincakes-game-") or "Game" in cats.split(";") and "steam://rungameid" in exe


def find_app(name):
    """(app, others): the menu program a name means – the whole name first, then the start of it, then a word
    in it, then its kind/keywords ("kalender" → Merkuro kalender). others = more that fit as well."""
    want = name.lower().strip()
    menu = _sys().menu_apps()
    if re.fullmatch(r"(?:min |mina )?(?:webbläsar\w*|browser|internet)", want):  # the main browser (Config)
        try:
            main = subprocess.run(["xdg-settings", "get", "default-web-browser"], capture_output=True, text=True,
                                  timeout=5).stdout.strip()
        except (OSError, subprocess.SubprocessError):
            main = ""
        if main in menu:
            return menu[main], []
    apps = [a for a in menu.values() if "goblin ai" not in a[0].lower()]
    for test in (lambda a: a[0].lower() == want or a[2].lower() == want,
                 lambda a: a[0].lower().startswith(want),
                 lambda a: re.search(rf"\b{re.escape(want)}", a[0].lower()),
                 lambda a: all(w in f"{a[1]} {a[2]} {a[5]}".lower() for w in want.split())):
        hits = sorted((a for a in apps if test(a)), key=lambda a: (a[3] == "webbapp", len(a[0])))
        if hits:
            return hits[0], hits[1:]
    return None, []


def open_thing(what, conversation=""):
    """A program from the menu, a web page or a file/folder – started on its own, nothing waits for it.
    Games start after GAME_DELAY seconds (the game guard stops the local AI when a game runs)."""
    what = what.strip().strip("\"'`")
    if not what:
        return "Säg vad som ska öppnas: ett program, en webbsida eller en fil/mapp."
    if re.match(r"https?://", what, re.I) or re.fullmatch(r"(?:www\.)?[\w-]+(?:\.[\w-]+)*\.[a-z]{2,}(?:/\S*)?", what, re.I):
        url = what if re.match(r"https?://", what, re.I) else "https://" + what
        return _done(_detached(["xdg-open", url]), [], f"Öppnade {url} i webbläsaren.", conversation,
                     "Stäng fliken själv om du inte vill ha den.")
    if what.startswith(("/", "~", "$HOME")):
        path = _sys().path_of(what)
        if not path.exists():
            return f"{path} finns inte. Leta med verktyget leta (hitta_filer) först."
        if not _sys().allowed(path):
            return "Den platsen är hemlig (nycklar/lösenord) – den öppnas inte."
        if path.is_file() and (NOT_OPENED.search(path.name) or path.stat().st_mode & 0o111):
            return f"{path.name} är ett program eller skript – det öppnas inte härifrån (då körs det)."
        kind = "mappen" if path.is_dir() else "filen"
        return _done(_detached(["xdg-open", str(path)]), [], f"Öppnade {kind} {path}.", conversation,
                     "Stäng fönstret själv om du inte vill ha det.")
    app, others = find_app(what)
    if app is None:
        return (f"Hittar inget program som heter {what}. Kolla namnen med verktyget program "
                "(eller säg en webbadress eller sökväg).")
    name, stem = app[0], app[2]
    also = (" (det finns också: " + ", ".join(o[0] for o in others[:4]) + ")") if others else ""
    if is_game(app):
        return _done(_detached(["gtk-launch", stem], GAME_DELAY), [],
                     f"{name} startar om {GAME_DELAY} sekunder.{also} Medan ett spel kör vilar den lokala AI:n.",
                     conversation, "Avsluta spelet själv.")
    return _done(_detached(["gtk-launch", stem]), [], f"Startade {name}.{also}", conversation,
                 "Stäng programmet själv om du inte vill ha det.")


def _spotify():
    """GoblinAmp's Spotify client (the same sign-in, ~/.config/goblincakes/spotify.json)."""
    here = Path(__file__).resolve().parent
    sys.path.insert(0, str(here.parent / "amp"))
    import spotifyweb  # noqa: PLC0415
    return spotifyweb


def _start_spotify_app():
    helper = Path("/usr/libexec/goblincakes-spotify-app")  # as GoblinAmp: Spotify hidden in the system tray
    if helper.exists():
        subprocess.run([str(helper)], capture_output=True, timeout=10)
    else:
        subprocess.Popen(["flatpak", "run", "com.spotify.Client"], start_new_session=True,
                         stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)


def _same(a, b):
    return re.sub(r"\W+", " ", a).strip().casefold() == re.sub(r"\W+", " ", b).strip().casefold()


def _best(items, title, artist):
    """The found item that is it: the exact title by the artist first, not a live/remix/deluxe version
    (unless asked for), else Spotify's own first."""
    def names(i):
        return [a.get("name", "") for a in i.get("artists") or []]
    extra = re.compile(r"\b(?:live|remix|remaster\w*|deluxe|acoustic|demo|instrumental|edit)\b", re.I)
    wanted_extra = bool(extra.search(title))
    good = [i for i in items if i and (not artist or any(_same(n, artist) for n in names(i)))] or [i for i in items if i]
    exact = [i for i in good if _same(i.get("name", ""), title)] if title else []
    plain = [i for i in (exact or good) if wanted_extra or not extra.search(
        i.get("name", "") + " " + (i.get("album") or {}).get("name", ""))]
    found = (plain or exact or good or [None])[0]
    return found, names(found) if found else []


def play(kind, what, conversation=""):
    """Plays a track, an album, an artist or a list on Spotify (the GoblinAmp window shows it) – `låt Lamb of God
    - Memento Mori`, `album Lamb of God - Lamb of God`, `artist Lamb of God`, or just words (the best track).
    28 Oct, the user's wish: "starta en låt i goblinamp, en specifik låt eller ett album"."""
    kind = {"låt": "track", "låten": "track", "album": "album", "albumet": "album", "skivan": "album",
            "artist": "artist", "artisten": "artist", "band": "artist", "bandet": "artist",
            "lista": "playlist", "listan": "playlist", "spellista": "playlist", "spellistan": "playlist"}.get(kind, "")
    what = what.strip().strip("\"'`")
    if not what:
        return "Säg vad som ska spelas: `låt <artist> - <titel>`, `album <artist> - <titel>` eller `artist <namn>`."
    artist, _, title = what.partition(" - ") if " - " in what else ("", "", what)
    artist, title = artist.strip(), title.strip()
    sw = _spotify()
    if not sw.load().get("refreshToken"):
        return ("GoblinAmp är inte inloggat på Spotify – logga in i GoblinAmp först (⋯ → Logga in). "
                "Egna musikfiler kan inte väljas härifrån än.")
    client = sw.Client()
    if kind == "artist" or (not kind and not title):
        kind, artist, title = "artist", artist or title, ""
    if not kind:
        kind = "track"
    field = {"track": "track", "album": "album", "playlist": ""}.get(kind, "")
    if kind == "artist":
        q = f'artist:"{artist}"'
    elif field and artist:
        q = f'{field}:"{title}" artist:"{artist}"'
    else:
        q = what
    try:
        page = client.get("/search", {"q": q, "type": kind, "limit": 10})
        items = (page.get(kind + "s") or {}).get("items") or []
        if not items and q != what:  # the fields found nothing (a typo, "feat.") – the words as they are
            items = (client.get("/search", {"q": what, "type": kind, "limit": 10}).get(kind + "s") or {}).get("items") or []
    except sw.SpotifyError as e:
        return f"Spotify svarade inte: {e}"
    if kind == "artist":
        found = next((i for i in items if i and _same(i.get("name", ""), artist)), items[0] if items else None)
        by = []
    else:
        found, by = _best(items, title, artist)
    if not found:
        return f"Hittar inget på Spotify för {what}. Fråga användaren om stavningen."
    name = (", ".join(by) + " – " if by else "") + found.get("name", "")
    return play_uri(kind, found["uri"], name, conversation)


def play_uri(kind, uri, name, conversation=""):
    """Plays exactly this (track/album/artist/playlist uri) – play() after its search, and Kakan's voice
    after it has checked that what was found sounds like what was said (voicecmd.find_music)."""
    sw = _spotify()
    client = sw.Client()
    label = {"track": "låten", "album": "albumet", "artist": "artisten", "playlist": "listan"}[kind]
    body = {"uris": [uri]} if kind == "track" else {"context_uri": uri}
    try:
        lib = sw.Library(client)
        device = lib.device(_start_spotify_app)
        client.request("PUT", "/me/player/play", {"device_id": device}, body)
    except sw.SpotifyError as e:
        return f"Det gick inte att spela: {e}"
    # GoblinAmp's own music stops, as when the user plays from its Spotify tab – then GoblinAmp
    # shows Spotify (6 Nov: a local song kept playing and the album only started in Spotify)
    now = players()
    for p in now:
        if p["app"].lower() == "goblinamp" and p["status"] == "Playing":
            subprocess.run(_call(p["name"], "Pause"), shell=True, capture_output=True, timeout=5)
    if not any(p["app"].lower() == "goblinamp" for p in now) and not subprocess.run(
            ["pgrep", "-f", "bin/goblin-amp"], capture_output=True).stdout:
        subprocess.Popen(["gtk-launch", "goblin-amp"], start_new_session=True,
                         stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)  # "i GoblinAmp": the window too
    cmdlevel.log(f"spela {label} {name} ({uri})", "change", "kakan", 0, "", {"undo": [], "hint":
                 "Byt låt själv i GoblinAmp eller Spotify."}, conversation)
    return f"Spelar {label} {name} på Spotify (syns i GoblinAmp)."


CLIP_SHOWN = 4000  # characters of the clipboard the AI gets
# One word of 8–100 characters with letters and digits/signs and no spaces = a password or key: not shown
SECRET_LIKE = re.compile(r"^(?!https?://|www\.|~?/)(?=.*[A-Za-z])(?=.*[\d\W_])\S{8,100}$")


def notify(text, conversation=""):
    """A notice now, from Goblin AI (at a time = reminders.py)."""
    text = " ".join(text.split())[:300]
    if not text:
        return "Säg vad notisen ska säga."
    title, _, body = text.partition(": ") if ": " in text[:60] else ("Goblin AI", "", text)
    code = " ".join(shlex.quote(c) for c in ["notify-send", "-a", "Goblin AI", "-i", "goblincakes-ai", title, body])
    return _done(code, [], f"Visade notisen: {text}", conversation, "En notis går inte att ta tillbaka – stäng den.")


SAVED = []  # files spara_dokument made in this process – /planering tells the later steps (Carbonara.pdf, 7 Nov)
DOC_ENDINGS = (".pdf", ".docx", ".odt", ".txt", ".md", ".html")
GOBLIN_AI = Path(__file__).resolve().parents[3] / "bin" / "goblin-ai"  # usr/bin next to usr/share (the repo too)


def save_doc(rest, conversation=""):
    """`spara <sökväg> ; <text>` – Kakan saves a document herself (the user, 7 Nov: "så hon kan göra pdf när jag ber
    om det, inte när jag trycker på knappen"): Markdown → PDF/Word/OpenDocument/text by the ending (none = PDF), made
    by goblin-ai --save-doc as Spara som…. Only in the home folder, never over a file (a new name instead). The text
    may come JSON-quoted (its line breaks kept – goblinai's spara_dokument)."""
    where, sep, text = rest.partition(";")
    text = text.strip()
    if text.startswith('"'):
        try:
            text = json.loads(text)
        except ValueError:
            pass
    where = where.strip().strip("`'\"")
    if not sep or not where or not text.strip():
        return "Skriv `spara <sökväg> ; <texten>`, t.ex. `spara ~/Dokument/Rapport.pdf ; # Rapport …`."
    home = Path.home().resolve()
    path = Path(where).expanduser()
    if not path.is_absolute():
        path = home / "Dokument" / path
    if path.suffix.lower() not in DOC_ENDINGS:
        path = path.with_name(path.name + ".pdf")
    path = path.resolve()
    if home not in path.parents:
        return f"Sparar bara i hemmappen (~/…), inte i {path.parent}."
    n = 2
    stem = path.stem
    while path.exists():
        path = path.with_name(f"{stem} ({n}){path.suffix}")
        n += 1
    try:
        path.parent.mkdir(parents=True, exist_ok=True)
    except OSError as e:
        return f"Mappen gick inte att skapa: {e}"
    source = cmdlevel.BACKUPS / f"dokument-{time.time_ns()}.md"
    source.parent.mkdir(parents=True, exist_ok=True)
    source.write_text(text.strip() + "\n")
    helper = str(GOBLIN_AI) if GOBLIN_AI.exists() else "goblin-ai"
    code = (f"QT_QPA_PLATFORM=offscreen {shlex.quote(sys.executable)} {shlex.quote(helper)} --save-doc "
            f"{shlex.quote(str(source))} {shlex.quote(str(path))}")
    shown = str(path).replace(str(home), "~", 1)
    said = _done(code, [f"gio trash {shlex.quote(str(path))}"], f"Sparade {shown}", conversation)
    try:
        source.unlink()
    except OSError:
        pass
    if path.exists() and said.startswith("Sparade"):
        SAVED.append(shown)
        return said
    return said if not said.startswith("Sparade") else f"Det gick inte: {shown} skapades inte."


def clipboard_text():
    try:
        out = subprocess.run(["wl-paste", "--no-newline", "--type", "text"], capture_output=True, timeout=3)
    except (OSError, subprocess.SubprocessError):
        return None
    return out.stdout.decode(errors="replace") if out.returncode == 0 else ""


def clipboard(what, conversation=""):
    """`vad` = what is on the clipboard (passwords and keys not shown); anything else = put that text there –
    the old clipboard is kept first, so Ångra puts it back."""
    if what.strip().lower() in ("", "vad", "visa", "läs"):
        now = clipboard_text()
        if now is None:
            return "Kommer inte åt urklippet."
        if not now.strip():
            return "Urklippet är tomt (eller har en bild, som inte visas här)."
        if SECRET_LIKE.match(now.strip()):
            return "Urklippet har något som ser ut som ett lösenord eller en nyckel – det visas inte."
        shown = "\n".join(_sys().hide(line) for line in now[:CLIP_SHOWN].splitlines())
        return f"I urklippet ({len(now)} tecken):\n{shown}" + ("\n[… avkortat]" if len(now) > CLIP_SHOWN else "")
    text = what.strip().strip("`")
    old = clipboard_text() or ""
    cmdlevel.BACKUPS.mkdir(parents=True, exist_ok=True)
    backup = cmdlevel.BACKUPS / f"urklipp-{time.time():.0f}.txt"
    backup.write_text(old)
    backup.chmod(0o600)
    # wl-copy stays in the background holding the clipboard – without its output, or nothing would end
    code = "printf %s " + shlex.quote(text) + " | wl-copy >/dev/null 2>&1"
    undo = [f"wl-copy < {shlex.quote(str(backup))} >/dev/null 2>&1" if old else "wl-copy --clear"]
    short = text if len(text) <= 80 else text[:77] + "…"
    return _done(code, undo, f"Lade \"{short}\" i urklippet – klistra in med Ctrl+V.", conversation)


# ── Windows (KWin, a script loaded for a moment – windows.js) ─────────────────

WIN_ACTIONS = {"fram": "fram", "fokus": "fram", "visa": "fram", "maximera": "maximera", "max": "maximera",
               "maximerad": "maximera", "stor": "maximera", "fullskärm": "fullskärm", "helskärm": "fullskärm",
               "fullscreen": "fullskärm", "minimera": "minimera", "göm": "minimera", "dölj": "minimera",
               "normal": "normal", "vanlig": "normal", "återställ": "normal", "stäng": "stäng", "close": "stäng",
               "avsluta": "avsluta", "helt": "avsluta", "quit": "avsluta", "döda": "avsluta"}
FILLER = {"till", "på", "den", "det", "och", "gör", "flytta", "skärmen", "skärm", "fönstret", "i", "in", "som"}


def screens():
    """[(number, connector, x)] – 1 = the main screen, then as in Systeminställningar (like goblin screen)."""
    try:
        outs = json.loads(subprocess.run(["kscreen-doctor", "-j"], capture_output=True, text=True,
                                         timeout=5).stdout).get("outputs") or []
    except (OSError, ValueError, subprocess.SubprocessError):
        return []
    outs = sorted((o for o in outs if o.get("enabled")), key=lambda o: o.get("priority") or 99)
    return [(i, o["name"], (o.get("pos") or {}).get("x", 0)) for i, o in enumerate(outs, 1)]


def screen_meant(word, now=""):
    """The connector a word means: 1/2/ett/två/första, vänster/höger, huvud, andra/annan (= the other one)."""
    found = screens()
    word = word.lower().strip()
    if not found or not word:
        return ""
    numbers = {"1": 1, "ett": 1, "en": 1, "ettan": 1, "första": 1, "huvud": 1, "huvudskärmen": 1,
               "2": 2, "två": 2, "tvåan": 2, "3": 3, "tre": 3, "trean": 3, "tredje": 3}
    if word in ("andra", "annan", "other", "nästa", "motsatta"):
        # The user, 28 Oct: "den andra skärmen" is always the screen the program is NOT on (with more than two:
        # the first other one in goblin screen's order)
        return next((c for _, c, _ in found if c != now), "")
    if word in numbers:
        return next((c for n, c, _ in found if n == numbers[word]), "")
    by_x = sorted(found, key=lambda f: f[2])
    if word.startswith("vänst"):
        return by_x[0][1]
    if word.startswith("hög"):
        return by_x[-1][1]
    return next((c for _, c, _ in found if c.lower() == word), "")


def _kwin(payload, timeout=4000):
    """Runs windows.js with the payload in a process of its own (Qt's D-Bus wants its own event loop);
    the script's report, or None."""
    try:
        out = subprocess.run([sys.executable, str(Path(__file__).resolve()), "--kwin"], input=json.dumps(payload),
                             capture_output=True, text=True, timeout=timeout / 1000 + 5)
        return json.loads(out.stdout) if out.stdout.strip() else None
    except (OSError, ValueError, subprocess.SubprocessError):
        return None


def _kwin_here(payload, timeout=4000):
    from PySide6.QtCore import ClassInfo, QCoreApplication, QEventLoop, QObject, QTimer, Slot  # noqa: PLC0415
    from PySide6.QtDBus import QDBusConnection  # noqa: PLC0415
    import os  # noqa: PLC0415
    app = QCoreApplication.instance() or QCoreApplication([])  # noqa: F841 – the event loop needs it
    service = f"org.goblincakes.win.p{os.getpid()}"
    result, loop = {}, QEventLoop()

    @ClassInfo({"D-Bus Interface": "org.goblincakes.win"})
    class Receiver(QObject):
        @Slot(str)
        def report(self, text):
            try:
                result["data"] = json.loads(text)
            except ValueError:
                pass
            loop.quit()

    receiver = Receiver()
    bus = QDBusConnection.sessionBus()
    if not bus.registerService(service):
        return None
    bus.registerObject("/win", receiver, QDBusConnection.ExportAllSlots)
    runtime = Path(os.environ.get("XDG_RUNTIME_DIR") or "/tmp")
    script = runtime / f"goblincakes-win-{os.getpid()}.js"
    script.write_text((Path(__file__).resolve().parent / "windows.js").read_text()
                      .replace("__DATA__", json.dumps(dict(payload, service=service))))
    name = f"goblincakes-win-{os.getpid()}"

    def kwin(*args):
        return subprocess.run(["busctl", "--user", "call", "org.kde.KWin", "/Scripting", "org.kde.kwin.Scripting",
                               *args], capture_output=True, text=True)
    try:
        if kwin("loadScript", "ss", str(script), name).returncode != 0:
            return None
        kwin("start")
        QTimer.singleShot(timeout, loop.quit)
        loop.exec(QEventLoop.AllEvents)
        return result.get("data")
    finally:
        kwin("unloadScript", "s", name)
        script.unlink(missing_ok=True)
        bus.unregisterService(service)


def beside_game(match="goblin-ai"):
    """Kakans reserv under spel: the window on a screen without the game, the focus left in the game.
    {"moved": True, "screen"} or {"why": …}."""
    return _kwin({"mode": "beside", "match": match}) or {"why": "KWin svarade inte"}


AMP_SOCKET = Path("/tmp") / f"goblin-amp-{__import__('os').getuid()}"  # GoblinAmp's QLocalServer


# Programs with their own way to end for good (they hide in the system tray on ✕): name → (process, command)
QUIT_WAYS = {"steam": ("steam", ["steam", "-shutdown"]),
             "spotify": ("spotify", ["busctl", "--user", "call", "org.mpris.MediaPlayer2.spotify",
                                     "/org/mpris/MediaPlayer2", "org.mpris.MediaPlayer2", "Quit"]),
             "discord": ("Discord", None)}


def _pids(process):
    try:
        out = subprocess.run(["pgrep", "-x", process], capture_output=True, text=True, timeout=5).stdout
    except (OSError, subprocess.SubprocessError):
        return []
    return [int(x) for x in out.split()]


def _gone(pids, wait=6.0):
    end = time.time() + wait
    while time.time() < end:
        if not any(Path(f"/proc/{p}").exists() for p in pids):
            return True
        time.sleep(0.3)
    return False


def quit_program(win):
    """The program for good, also when it only lies in the system tray (28 Oct, the user: "stäng GoblinAmp helt
    eller Steam helt, så ska det stängas helt"): GoblinAmp through its own Stäng helt (with the Spotify app), Steam
    with steam -shutdown, Spotify with MPRIS Quit, others with TERM to the process (programs end as when the
    computer shuts down); KILL never."""
    import os  # noqa: PLC0415
    import signal  # noqa: PLC0415
    import socket  # noqa: PLC0415
    key = _squash(win.get("desktop") or win.get("app") or win.get("caption") or "")
    title = win.get("caption") or key
    if "goblinai" in key:
        return "Goblin AI avslutar inte sig själv – stäng fönstret med ✕."
    if "goblinamp" in key:
        pids = _pids("goblin-amp") or [int(x) for x in subprocess.run(
            ["pgrep", "-f", "bin/goblin-amp$"], capture_output=True, text=True).stdout.split()]
        if not pids:
            return "GoblinAmp är inte igång."
        try:
            with socket.socket(socket.AF_UNIX, socket.SOCK_STREAM) as sock:
                sock.settimeout(2)
                sock.connect(str(AMP_SOCKET))
                sock.sendall(json.dumps({"quit": True}).encode())
        except OSError:
            pass
        if _gone(pids, 4):
            return "Avslutade GoblinAmp helt (och Spotify-appen)."
        title = "GoblinAmp"  # an older GoblinAmp without {"quit"}: TERM below
    else:
        pids = []
    for word, (process, command) in QUIT_WAYS.items():
        if word in key:
            pids = _pids(process)
            if not pids:
                return f"{word.capitalize()} är inte igång."
            if command:
                subprocess.Popen(command, start_new_session=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
                if _gone(pids, 15):
                    return f"Avslutade {word.capitalize()} helt."
            title = word.capitalize()
            break
    if not pids:
        pid = int(win.get("pid") or 0)
        pids = [pid] if pid else _pids(win.get("app") or "") or _pids(key)
    pids = [p for p in pids if p != os.getpid() and Path(f"/proc/{p}").exists()]
    if not pids:
        return f"Hittar inget program som heter {title} – det är kanske redan avslutat."
    for pid in pids:
        try:
            os.kill(pid, signal.SIGTERM)
        except OSError:
            pass
    if _gone(pids, 6):
        return f"Avslutade {title} helt."
    return f"Bad {title} avsluta – det svarar inte än (kanske frågar det om att spara)."


def _screen_no(connector):
    return next((f"skärm {n}" for n, c, _ in screens() if c == connector), connector)


def _looks(state):
    return ("i fullskärm" if state.get("full") else "minimerat" if state.get("min") else
            "maximerat" if state.get("max") else "vanligt") + " på " + _screen_no(state.get("screen", ""))


def window(words, conversation="", allow_close=False):
    """`lista`, or `<program> [skärm <1|2|andra|vänster|höger>] [fram|maximera|fullskärm|minimera|normal|stäng]…`
    – several at once ("goblin ai skärm 2 fullskärm"). Closing only with Tillåt (a command card)."""
    text = words.strip().lower()
    if text in ("", "lista", "alla", "vilka"):
        got = _kwin({"mode": "list"})
        if got is None:
            return "Får inget svar från KWin (fönsterhanteraren)."
        return "Öppna fönster (överst först):\n" + "\n".join(
            f"- {w['caption']} ({w['desktop'] or w['app']}) – {_looks(w['state'])}" + (" – aktivt" if w["active"] else "")
            for w in got.get("windows") or [])
    tokens = re.findall(r"[\wåäö.+-]+", text)
    actions, screen_word, name = [], "", []
    i = 0
    while i < len(tokens):
        t = tokens[i]
        if t in WIN_ACTIONS:
            actions.append(WIN_ACTIONS[t])
        elif t in ("skärm", "skärmen") and i + 1 < len(tokens) and not screen_word:
            screen_word = tokens[i + 1]
            i += 1
        elif re.fullmatch(r"(?:vänstr|högr|andr|först|huvud)\w*", t) and i + 1 < len(tokens) and \
                tokens[i + 1].startswith("skärm"):
            screen_word = t
            i += 1
        elif t not in FILLER:
            name.append(t)
        i += 1
    if not name:
        return "Säg vilket program fönstret tillhör, t.ex. `fönster goblin ai skärm 2 fullskärm`."
    if "avsluta" in actions:  # "stäng helt": the program for good, not only its window (28 Oct, the user)
        actions = [a for a in actions if a != "stäng"] + (["stäng"] if "stäng" not in actions else [])
    closing = "avsluta" if "avsluta" in actions else "stäng" if "stäng" in actions else ""
    if closing and not allow_close:
        me = Path(__file__).resolve()
        what = ("Att avsluta ett program helt" if closing == "avsluta" else "Att stänga ett fönster")
        return (f"{what} kräver Tillåt (osparat kan försvinna). Svara med det här kodblocket så får användaren ett "
                f"Tillåt-kort:\n```bash\npython3 {me} fönster {' '.join(name)} {closing}\n```")
    if not actions and not screen_word:
        actions = ["fram"]
    got = _kwin({"mode": "find", "match": " ".join(name)})
    if got is None:
        return "Får inget svar från KWin (fönsterhanteraren)."
    if not got.get("before") and closing == "avsluta" and allow_close:
        return quit_program({"caption": " ".join(name), "desktop": " ".join(name)})  # in the tray only (Steam)
    if not got.get("before"):
        return (f"Hittar inget fönster för {' '.join(name)}. Öppna fönster: " + ", ".join(got.get("windows") or [])
                + ". (Starta programmet med öppna först.)")
    before = got["before"]
    target = screen_meant(screen_word, before["state"]["screen"]) if screen_word else ""
    if screen_word and not target:
        return f"Vet inte vilken skärm \"{screen_word}\" är. Skärmarna: " + ", ".join(
            f"skärm {n} ({c})" for n, c, _ in screens()) + "."
    if closing == "avsluta":  # only here from the Tillåt card
        return quit_program(before)
    if closing:  # only here from the Tillåt card (its run is logged as the card) – the same as ✕
        _kwin({"mode": "close", "id": before["id"]})
        return f"Stängde {before['caption']} (som ✕ – program med ikon i systemfältet kan ligga kvar där)."
    got = _kwin({"mode": "do", "match": " ".join(name), "actions": actions, "screen": target})
    if not got or not got.get("after"):
        return "KWin svarade inte – fönstret är kanske stängt."
    me = Path(__file__).resolve()
    undo = [f"{shlex.quote(sys.executable)} {shlex.quote(str(me))} --restore "
            + shlex.quote(json.dumps({"id": before["id"], "before": before["state"]}))]
    cmdlevel.log(f"fönster {' '.join(name)}: {' '.join(actions)}" + (f" → {_screen_no(target)}" if target else ""),
                 "change", "kakan", 0, "", {"undo": undo, "hint": ""}, conversation)
    time.sleep(0.3)  # KWin finishes full screen/the move after the script – what it looks like now
    after = (_kwin({"mode": "find", "match": " ".join(name)}) or {}).get("before") or got["after"]
    st = after["state"]
    note = (" Programmet går inte att maximera (fast storlek)." if "maximera" in actions and not st.get("max") else
            " Programmet går inte att visa i fullskärm." if "fullskärm" in actions and not st.get("full") else "")
    return f"{after['caption']}: nu {_looks(st)} (var {_looks(before['state'])}).{note}"


# ── Games and the goblin commands ─────────────────────────────────────────────

GAMES = "/usr/libexec/goblincakes-games"
ANSI = re.compile(r"\x1b\[[0-9;?]*[A-Za-z]")


def _squash(text):
    return re.sub(r"[^a-z0-9]+", "", text.lower())


def _games_module():
    """goblin play's own code (/usr/libexec/goblincakes-games): Steam's games and the user's words."""
    import importlib.machinery  # noqa: PLC0415
    import importlib.util  # noqa: PLC0415
    loader = importlib.machinery.SourceFileLoader("goblincakes_games", GAMES)
    module = importlib.util.module_from_spec(importlib.util.spec_from_loader(loader.name, loader))
    loader.exec_module(module)
    return module


def start_game(name, conversation=""):
    """A game by the user's own word (wow, cs2) or its name, through goblin play, after GAME_DELAY seconds."""
    try:
        gm = _games_module()
        all_games = gm.games()
    except Exception as e:  # noqa: BLE001 – no Steam, or goblin play missing
        return f"Kommer inte åt Steams spel: {e}"
    if _squash(name) in ("", "lista", "alla", "vilka"):
        own = gm.read_aliases()
        return "Spelen (ord du kan säga):\n" + "\n".join(
            f"- {n}: " + ", ".join(gm.words(n) + [w for w, g in own.items() if g == gid]) for n, gid in all_games)
    name = {"worldofwarcraft": "wow", "warcraft": "wow", "counterstrike": "cs2", "cs": "cs2"}.get(_squash(name), name)
    hits = gm.find(name, all_games) or [(n, g) for n, g in all_games if _squash(name) in _squash(n)]
    if not hits:
        app, _ = find_app(name)  # Battle.net, Lutris and other games in the menu
        if app and is_game(app):
            return open_thing(name, conversation)
        return f"Hittar inget spel som heter {name}. Spelen: " + ", ".join(n for n, _ in all_games) + "."
    if len(hits) > 1:
        return f"Flera spel passar {name}: " + ", ".join(n for n, _ in hits) + ". Fråga vilket."
    game, gameid = hits[0]
    return _done(_detached(["xdg-open", f"steam://rungameid/{gameid}"], GAME_DELAY), [],
                 f"{game} startar om {GAME_DELAY} sekunder. Medan ett spel kör vilar den lokala AI:n.",
                 conversation, "Avsluta spelet själv.")


def goblin(args, conversation=""):
    """A goblin command: the ones that only read run at once (nyheter, screen, tile layouts, frames …), window
    layouts too (`tile open <layout>` – moving windows needs no Tillåt); others become a Tillåt card."""
    args = args.strip()
    if args.startswith("goblin "):
        args = args[7:]
    words = args.split()
    if not words:
        return "Säg vilket goblin-kommando, t.ex. `goblin nyheter` (alla: `goblin help`)."
    if words[0] in ("play", "spel", "games") and len(words) == 2:
        return start_game(words[1], conversation)
    code = "goblin " + args
    layout = words[:2] == ["tile", "open"]
    if cmdlevel.level(code)[0] != "read" and not layout:
        return ("Det här ändrar något och kräver Tillåt. Svara med kodblocket så får användaren ett Tillåt-kort:\n"
                f"```bash\n{code}\n```")
    try:
        proc = subprocess.run(["goblin", *words], capture_output=True, text=True, timeout=60,
                              env={**__import__("os").environ, "NO_COLOR": "1", "TERM": "dumb"})
    except (OSError, subprocess.SubprocessError) as e:
        return f"Det gick inte: {e}"
    out = ANSI.sub("", proc.stdout + proc.stderr).strip()
    if layout:
        cmdlevel.log(code, "change", "kakan", proc.returncode, out, {"undo": [], "hint": "Flytta fönstren själv."},
                     conversation)
    return (out[-6000:] or "(skrev inget)") + ("" if proc.returncode == 0 else f"\n(slutade med fel {proc.returncode})")


# ── The calendar (Merkuro: Akonadi's "Personlig kalender" = an iCal file) ─────────

# Written straight into the file: Akonadi's file watcher reads it in by itself (and writes it back in its own
# form). Not its synchronize call – that wrote its old copy over the new event (28 Oct).
CAL_RESOURCE = "akonadi_ical_resource_0"
WEEKDAYS = ["måndag", "tisdag", "onsdag", "torsdag", "fredag", "lördag", "söndag"]
MONTHS = ["jan", "feb", "mar", "apr", "maj", "jun", "jul", "aug", "sep", "okt", "nov", "dec"]


def cal_file():
    """The calendar file Merkuro shows (akonadi_ical_resource_0rc's Path)."""
    import os  # noqa: PLC0415
    rc = Path(os.environ.get("XDG_CONFIG_HOME") or Path.home() / ".config") / f"{CAL_RESOURCE}rc"
    try:
        m = re.search(r"^Path(?:\[\$e\])?=(.+)$", rc.read_text(), re.M)
    except OSError:
        m = None
    path = os.path.expandvars(m.group(1).strip()) if m else "~/.local/share/apps/korganizer/std.ics"
    return Path(path).expanduser()


def parse_when(text):
    """(datetime, all_day) from `2026-11-04 23:59`, `4 nov 23:59`, `imorgon 19:00`, `fredag halv nio`, `idag kl 18.30`,
    a date alone = the whole day; or (None, False) – also when some of it wasn't understood (tider.py: 22 Dec, "fredag
    halv åtta" had lost its time and "lördag om två veckor" was this Saturday). why_not(text) says what."""
    import tider  # noqa: PLC0415
    w = tider.read(text, loose=True)
    if w.question or w.at or w.day is None or w.span or (w.part and not w.time):
        return None, False
    return w.start(), w.time is None


def why_not(text):
    """What was unclear in a time, for the answer: "Menar du 07:30 eller 19:30?" or ""."""
    import tider  # noqa: PLC0415
    w = tider.read(text, loose=True)
    return w.question or ("Säg ett klockslag." if w.day and w.part and not w.time else "")


def parse_before(text):
    """Minutes before from `3 h`, `30 min`, `1 dag`, `2 timmar`, `en timme`; None = no reminder."""
    text = text.lower().replace("en ", "1 ").replace("ett ", "1 ").replace("halvtimme", "30 min").strip()
    if not text or text in ("ingen", "nej", "-"):
        return None
    if re.fullmatch(r"(?:vid start|när det börjar|0)", text):
        return 0
    m = re.match(r"(\d+(?:[.,]\d+)?)\s*(m|min\w*|h|t\w*|d\w*|v\w*)?", text)
    if not m:
        return None
    n = float(m.group(1).replace(",", "."))
    unit = (m.group(2) or "min")[0]
    return round(n * {"m": 1, "h": 60, "t": 60, "d": 1440, "v": 10080}[unit])


def _ics_text(value):
    return value.replace("\\", "\\\\").replace(";", "\\;").replace(",", "\\,").replace("\n", "\\n")


def _fmt_when(when, all_day):
    day = f"{WEEKDAYS[when.weekday()]} {when.day} {MONTHS[when.month - 1]} {when.year}"
    return day if all_day else f"{day} kl {when:%H:%M}"


def _fmt_before(minutes):
    if minutes == 0:
        return "när det börjar"
    if minutes % 1440 == 0:
        return f"{minutes // 1440} dag{'ar' if minutes // 1440 > 1 else ''} innan"
    if minutes % 60 == 0:
        return f"{minutes // 60} h innan"
    return f"{minutes} min innan"


def add_event(title, when, all_day, end=None, before=None, minutes=60, rrule="", conversation=""):
    """An event in Merkuro's file → (ok, the line, its UID). end = the last day (whole days, included) or the end time;
    before = the calendar's own reminder in minutes; rrule = "FREQ=WEEKLY;BYDAY=WE" (tider.rrule)."""
    import datetime as dt  # noqa: PLC0415
    import uuid  # noqa: PLC0415
    title = " ".join(title.split())[:200]
    if not title:
        return False, "Säg vad händelsen heter.", ""
    path = cal_file()
    try:
        text = path.read_text()
    except OSError:
        return False, f"Hittar inte kalendern ({path}) – öppna Merkuro en gång så skapas den.", ""
    if "END:VCALENDAR" not in text:
        return False, "Kalenderfilen ser konstig ut – inget ändrat.", ""
    uid = f"goblin-ai-{uuid.uuid4()}"
    stamp = dt.datetime.now(dt.timezone.utc).strftime("%Y%m%dT%H%M%SZ")
    event = ["BEGIN:VEVENT", f"UID:{uid}", f"DTSTAMP:{stamp}", f"CREATED:{stamp}",
             *_times(when, all_day, end or (None if all_day else when + dt.timedelta(minutes=minutes)), bool(rrule))]
    if rrule:
        event.append(f"RRULE:{rrule}")
    event += [f"SUMMARY:{_ics_text(title)}", "X-GOBLINCAKES-By:Goblin AI"]
    if before is not None:
        event += ["BEGIN:VALARM", "ACTION:DISPLAY", f"DESCRIPTION:{_ics_text(title)}",
                  f"TRIGGER;RELATED=START:-PT{before}M", "END:VALARM"]
    event.append("END:VEVENT")
    _put_block(path, text, "", "\n".join(event))
    said = (f"Lade in \"{title}\" {say_when(when, all_day, end)}"
            + (f", påminnelse {_fmt_before(before)}" if before is not None else ", utan påminnelse") + " i kalendern (Merkuro).")
    log_undo(f"kalender: {title} – {say_when(when, all_day, end)}", said, {"added": uid}, conversation)
    return True, said, uid


def cal_add(title, when_text, before_text="", minutes=60, conversation=""):
    """An event in Merkuro's calendar, with a reminder – at once, logged, Ångra takes it away again
    (27 Oct, the user: "hon ska ju kunna göra det jag ber om" – the calendar needs no Tillåt)."""
    when, all_day = parse_when(when_text)
    if when is None:
        return (f"Förstår inte när \"{when_text}\" är. " + (why_not(when_text) + " " if why_not(when_text) else "")
                + "Säg ett datum och en tid, t.ex. `2026-11-04 23:59`, `4 nov 23:59` eller `imorgon 19:00`.")
    return add_event(title, when, all_day, None, parse_before(before_text), minutes, conversation=conversation)[1]


def say_when(when, all_day, end=None):
    """`fredag 25 dec 2026 kl 14:00`, with its end when it has one: `28 dec 2026–3 jan 2027`, `kl 13:00–15:00`."""
    if end is None or (all_day and end.date() == when.date()):
        return _fmt_when(when, all_day)
    if all_day:
        return f"{_fmt_when(when, True)} – {_fmt_when(end, True)}"
    return f"{_fmt_when(when, False)}–{end:%H:%M}" if end.date() == when.date() else \
        f"{_fmt_when(when, False)} – {_fmt_when(end, False)}"


def _zone():
    """The computer's time zone by name (Europe/Stockholm) – a repeating event in UTC moved an hour in summer."""
    try:
        name = os.path.realpath("/etc/localtime").partition("/zoneinfo/")[2]
    except OSError:
        name = ""
    return name if re.fullmatch(r"[A-Za-z_]+(?:/[A-Za-z_+-]+)+", name) else ""


def _times(when, all_day, end, repeats=False):
    """DTSTART and DTEND lines. Whole days: end = the last day, included (the file wants the day after)."""
    import datetime as dt  # noqa: PLC0415
    if all_day:
        return [f"DTSTART;VALUE=DATE:{when:%Y%m%d}", f"DTEND;VALUE=DATE:{(end or when) + dt.timedelta(days=1):%Y%m%d}"]
    zone = _zone() if repeats else ""
    if zone:
        return [f"DTSTART;TZID={zone}:{when:%Y%m%dT%H%M%S}", f"DTEND;TZID={zone}:{end:%Y%m%dT%H%M%S}"]
    return [f"DTSTART:{when.astimezone(dt.timezone.utc):%Y%m%dT%H%M%SZ}",  # local time → UTC (no VTIMEZONE needed)
            f"DTEND:{end.astimezone(dt.timezone.utc):%Y%m%dT%H%M%SZ}"]


def cal_remove(uid):
    """Ångra: the event with this UID out of the file again, and Kakan's reminder for it."""
    got = event_by_uid(uid)
    if not got:
        return "Händelsen finns inte längre i kalendern."
    e, _, text = got
    _drop_reminder(e.title, e.start, e.all_day)
    _put_block(cal_file(), text, e.block, "")
    return "Händelsen är borttagen ur kalendern."


def _unfold(text):
    return re.sub(r"\r?\n[ \t]", "", text)


def cal_list(days_text=""):
    """What is in the calendar the coming days (14 if nothing is said) – read from the file."""
    import datetime as dt  # noqa: PLC0415
    m = re.search(r"\d+", days_text or "")
    days = int(m.group(0)) if m else 14
    today = dt.date.today()
    try:
        found, unknown = cal_events(today, today + dt.timedelta(days=days))
    except OSError:
        return "Hittar ingen kalender."
    lines = [f"- {say_when(e.start, e.all_day, e.shown_end)}: {e.title}" + (" (upprepas)" if e.repeats else "")
             + (f" – påminnelse {_fmt_before(e.before)}" if e.before is not None else "") for e in found]
    lines += [f"- {title}: upprepas på ett sätt som inte går att räkna ut här – se Merkuro" for title in unknown]
    if not lines:
        return f"Inget i kalendern de närmaste {days} dagarna."
    return f"I kalendern de närmaste {days} dagarna:\n" + "\n".join(lines)


class Event:
    """One event on one of its days. end = its end (whole days: the last day, included)."""

    def __init__(self, uid, title, start, end, all_day, repeats, before, block):
        self.uid, self.title, self.start, self.end, self.all_day = uid, title, start, end, all_day
        self.repeats, self.before, self.block = repeats, before, block

    @property
    def shown_end(self):
        """The end, when it is worth saying: more than one day (an event's length in hours isn't said)."""
        return self.end if self.end and self.end.date() > self.start.date() else None


def _events(text):
    """Every VEVENT in the file, a repeating one once (its first day), with its block as it stands in the file."""
    import datetime as dt  # noqa: PLC0415
    out = []
    for block in re.findall(r"BEGIN:VEVENT.*?END:VEVENT\r?\n?", text, re.S):
        flat = _unfold(block)
        start, all_day = _event_start(flat)
        name = re.search(r"^SUMMARY[^:\r\n]*:(.*?)\r?$", flat, re.M)
        if start is None or not name:
            continue
        end, _ = _event_start(flat, "DTEND")
        if end is not None and all_day:
            end = max(start, end - dt.timedelta(days=1))
        uid = re.search(r"^UID[^:\r\n]*:(.*?)\r?$", flat, re.M)
        out.append((Event(uid.group(1).strip() if uid else "", _ics_value(name.group(1)).strip(), start, end or start, all_day,
                          bool(re.search(r"^RRULE", flat, re.M)), None, block), flat))
    return out


def _before(event, flat):
    """Minutes before that it reminds: Kakan's own reminder counts before the calendar's alarm; None = no reminder."""
    item, before = _kakan_reminder(event.title, event.start, event.all_day)
    if item:
        return before
    m = re.search(r"TRIGGER[^:]*:-?P(?:T)?(\d+)([MHDW])", flat)
    return int(m.group(1)) * {"M": 1, "H": 60, "D": 1440, "W": 10080}[m.group(2)] if m else None


def cal_events(first, last):
    """([Event], [titles that couldn't be worked out]) for the days first..last (dates), sorted. A repeating event is on
    its own days (tider.occurrences; EXDATE and moved single times respected), one of several days on all of them
    (22 Dec: a repeating one was listed every day, also after its end, and a week's holiday only its first day)."""
    import copy  # noqa: PLC0415
    import datetime as dt  # noqa: PLC0415
    import tider  # noqa: PLC0415
    rows = _events(_unfold(cal_file().read_text()))
    moved = {}  # one time of a repeating event changed by itself: its original day is not one of the rule's
    for e, flat in rows:
        day, _ = _event_start(flat, "RECURRENCE-ID")
        if day is not None:
            moved.setdefault(e.uid, set()).add(day.date())
    found, unknown = [], []
    for e, flat in rows:
        length = (e.end.date() - e.start.date()).days
        if not e.repeats:
            # one that ends at midnight isn't on the next day
            stop = e.end.date() if e.all_day or e.end.time() != dt.time() or not length else e.end.date() - dt.timedelta(days=1)
            if e.start.date() <= last and stop >= first:
                e.before = _before(e, flat)
                found.append(e)
            continue
        skip = set(moved.get(e.uid, ()))
        for line in re.findall(r"^EXDATE[^:\r\n]*:(.*?)\r?$", flat, re.M):
            for value in line.split(","):
                day, _ = _event_start(f"DTSTART:{value.strip()}")
                if day is not None:
                    skip.add(day.date())
        rule = re.search(r"^RRULE[^:\r\n]*:(.*?)\r?$", flat, re.M).group(1)
        try:
            days = tider.occurrences(rule, e.start, first - dt.timedelta(days=length), last, skip)
        except (ValueError, KeyError, IndexError):
            days = None
        if days is None:
            unknown.append(e.title)
            continue
        for day in days:
            one = copy.copy(e)
            one.start = dt.datetime.combine(day, e.start.time())
            one.end = one.start + (e.end - e.start)
            one.before = _before(e, flat)
            found.append(one)
    return sorted(found, key=lambda e: (e.start.date(), not e.all_day, e.start)), unknown


def clock_add(day, time_text, title, before):
    """The clock box's Lägg in (30 Nov, the user's wish). → (ok, one line for the clock box)."""
    import datetime as dt  # noqa: PLC0415
    title = " ".join((title or "").split())
    time_text = (time_text or "").strip().replace(".", ":")
    if not title:
        return False, "Skriv vad det är."
    if time_text and not re.fullmatch(r"([01]?\d|2[0-3])(:[0-5]\d)?", time_text):
        return False, "Tiden skrivs som 18:30 (eller lämnas tom för hela dagen)."
    if time_text and ":" not in time_text:
        time_text += ":00"
    start = dt.datetime.strptime(f"{day} {time_text or '00:00'}", "%Y-%m-%d %H:%M")
    return put_event(title, start, not time_text, before=int(before or 0))[:2]


def _vakt_runs():
    import subprocess  # noqa: PLC0415
    return subprocess.run(["systemctl", "--user", "is-active", "--quiet", "goblincakes-kakan-vakt.service"],
                          check=False).returncode == 0


def _kakan_reminds(title, start, all_day, before):
    """Kakan's reminder for an event (her service shows it at the time without the AI, also mid-game or while OBS
    records – Plasma's Stör ej hides the calendar's own). "" | "sent" (too late for it) | "ja". All-day events: the
    reminder counts from 08:00 that day."""
    import datetime as dt  # noqa: PLC0415
    if not before:
        return ""
    at = (start.replace(hour=8) if all_day else start) - dt.timedelta(minutes=before)
    if at <= dt.datetime.now():
        return "sent"
    if not _vakt_runs():
        return ""
    try:
        sys.path.insert(0, str(Path(__file__).resolve().parent))
        import reminders  # noqa: PLC0415
        reminders.add_at(at, f"{title} ({_fmt_when(start, all_day)})")
        return "ja"
    except Exception:  # noqa: BLE001 – her list couldn't be written: the calendar's own reminder instead
        return ""


def put_event(title, start, all_day, end=None, before=0, rrule="", conversation=""):
    """An event in the calendar like Kakan's → (ok, the line, its UID). With `before` (minutes) Kakan reminds, and the
    calendar's own reminder only when her service isn't running (the user's decision: KDE as the backup, never both).
    A repeating event: the calendar's own – it comes every time."""
    kakan = _kakan_reminds(title, start, all_day, before) if before and not rrule else ""
    own = before if before and not kakan else None
    ok, said, uid = add_event(title, start, all_day, end, own, rrule=rrule, conversation=conversation)
    if not ok:
        if kakan == "ja":  # no event – no reminder for it either
            _drop_reminder(title, start, all_day)
        return False, said, ""
    said = said.split(", påminnelse")[0].split(", utan påminnelse")[0]
    if kakan == "ja":
        said += f" – {_ainame()} påminner {_fmt_before(before)}."
    elif kakan == "sent":
        said += f" – för sent för en påminnelse {_fmt_before(before)}."
    elif own is not None:
        said += f" – kalendern påminner {_fmt_before(before)}."
    else:
        said += "."
    return True, said, uid


def _drop_reminder(title, start, all_day):
    """Kakan's reminder for the event away – True when there was one."""
    item, _ = _kakan_reminder(title, start, all_day)
    if not item:
        return False
    try:
        import reminders  # noqa: PLC0415
        reminders.remove(item["id"])
        return True
    except Exception:  # noqa: BLE001
        return False


# ── Kakan's own changes by UID (22 Dec, sortera.py: "avboka tandläkaren", "flytta mötet till torsdag") ──────────
# Done at once with Ångra (the user's decision 22 Dec). What Ångra needs lies in CAL_UNDO, not in the chat.

CAL_UNDO = Path(os.environ.get("XDG_STATE_HOME") or Path.home() / ".local/state") / "goblincakes/ai/kalender-angra.json"


def event_by_uid(uid):
    """(Event, flat block, the file's text) or None."""
    try:
        text = cal_file().read_text()
    except OSError:
        return None
    for e, flat in _events(text):
        if uid and e.uid == uid:
            e.before = _before(e, flat)
            return e, flat, text
    return None


def _undo_store(change=None):
    try:
        saved = json.loads(CAL_UNDO.read_text())
    except (OSError, ValueError):
        saved = {}
    if change:
        change(saved)
        CAL_UNDO.parent.mkdir(parents=True, exist_ok=True)
        tmp = CAL_UNDO.with_suffix(".tmp")
        tmp.write_text(json.dumps(dict(list(saved.items())[-80:]), ensure_ascii=False))
        tmp.replace(CAL_UNDO)
    return saved


def log_undo(code, said, data, conversation=""):
    """Logs something done in the calendar or among the reminders, and saves what Ångra needs → the undo id.
    data: {"added": uid} · {"removed"|"moved": uid, "block", "before", "kakan"} · {"reminders": {"remove": [id], "put": [item]}}"""
    key = f"{time.time():.6f}"
    entry = cmdlevel.log(code, "change", "kakan", 0, said, {
        "undo": [f"{shlex.quote(sys.executable)} {shlex.quote(str(Path(__file__).resolve()))} --cal-undo {key}"], "hint": ""},
        conversation)
    _undo_store(lambda saved: saved.update({key: {**data, "log": entry}}))
    return key


def undo_key(uid):
    """The undo id of the latest thing done with this event."""
    return next((k for k, v in reversed(_undo_store().items()) if uid in (v.get("added"), v.get("removed"), v.get("moved"))), "")


def cal_undo(key):
    """Ångra for what Kakan did: an added event goes, a removed or moved one is put back as it was, with Kakan's
    reminder; the same for reminders → (ok, the line). Once: the second time it says so."""
    was = _undo_store().get(key)
    if not was:
        return False, "Det är redan ångrat, eller för länge sedan – ändra det i Merkuro."
    if "reminders" in was:
        import reminders  # noqa: PLC0415
        for item in was["reminders"].get("remove", []):
            reminders.remove(item)
        put = was["reminders"].get("put", [])
        said = "Ångrat – " + ("tillbaka: " + "; ".join(reminders._describe(i) for i in put) if put else "påminnelsen är borta") + "."
        if put:
            reminders.put_back(put)
    elif "added" in was:
        got = event_by_uid(was["added"])
        cal_remove(was["added"])
        if event_by_uid(was["added"]):
            return False, "Det gick inte att ta bort den – kolla i Merkuro."
        said = f"Ångrat – \"{got[0].title}\" är borta ur kalendern." if got else "Den finns inte längre i kalendern."
    else:
        uid = was.get("removed") or was.get("moved")
        now = event_by_uid(uid)
        if "moved" in was and not now:
            return False, "Den finns inte längre i kalendern."
        if now:
            _drop_reminder(now[0].title, now[0].start, now[0].all_day)
        _put_block(cal_file(), cal_file().read_text(), now[0].block if now else "", was["block"])
        back = event_by_uid(uid)
        if not back:
            return False, "Det gick inte att lägga tillbaka den – kolla i Merkuro."
        e = back[0]
        if was["kakan"] and was["before"]:
            _kakan_reminds(e.title, e.start, e.all_day, was["before"])
        said = f"Ångrat – \"{e.title}\" står {say_when(e.start, e.all_day, e.shown_end)} igen."
    _undo_store(lambda saved: saved.pop(key, None))
    if was.get("log"):
        cmdlevel.mark_undone(was["log"], said)
    return True, said


def remove_event(uid, conversation=""):
    """The event and its reminder away → (ok, the line, the undo id)."""
    got = event_by_uid(uid)
    if not got:
        return False, "Hittar den inte i kalendern längre.", ""
    e, _, text = got
    kakan = _kakan_reminder(e.title, e.start, e.all_day)[0] is not None
    was = {"removed": uid, "block": e.block, "before": e.before, "kakan": kakan}
    _put_block(cal_file(), text, e.block, "")
    if kakan:
        _drop_reminder(e.title, e.start, e.all_day)
    said = f"Tog bort \"{e.title}\" {say_when(e.start, e.all_day, e.shown_end)}" + (" och påminnelsen" if e.before else "") + "."
    return True, said, log_undo(f"kalender bort: {e.title} – {_fmt_when(e.start, e.all_day)}", said, was, conversation)


def move_event(uid, start, all_day, end=None, conversation=""):
    """The event to another time, with its length (unless end is said) and its reminder → (ok, the line, the undo id)."""
    got = event_by_uid(uid)
    if not got:
        return False, "Hittar den inte i kalendern längre.", ""
    e, flat, text = got
    if e.repeats:
        return False, "Den upprepas – ändra den i Merkuro.", ""
    import datetime as dt  # noqa: PLC0415
    if end is None:
        end = start + (e.end - e.start) if all_day == e.all_day else None if all_day else start + dt.timedelta(hours=1)
    kakan = _kakan_reminder(e.title, e.start, e.all_day)[0] is not None
    was = {"moved": uid, "block": e.block, "before": e.before, "kakan": kakan}
    stamp = dt.datetime.now(dt.timezone.utc).strftime("%Y%m%dT%H%M%SZ")
    lines = [ln for ln in flat.replace("\r", "").strip().splitlines()
             if not re.match(r"(DTSTART|DTEND|DURATION|LAST-MODIFIED|DTSTAMP)[;:]", ln)]
    lines[1:1] = [*_times(start, all_day, end), f"DTSTAMP:{stamp}", f"LAST-MODIFIED:{stamp}"]
    _put_block(cal_file(), text, e.block, "\n".join(lines))
    note = ""
    if kakan:
        _drop_reminder(e.title, e.start, e.all_day)
        if _kakan_reminds(e.title, start, all_day, e.before) != "ja":
            note = " Påminnelsen kunde inte flyttas med."
    said = (f"Flyttade \"{e.title}\" från {say_when(e.start, e.all_day, e.shown_end)} till "
            f"{say_when(start, all_day, end if end and end.date() > start.date() else None)}.{note}")
    return True, said, log_undo(f"kalender flyttad: {e.title} – {_fmt_when(start, all_day)}", said, was, conversation)


# ── Ändra / Ta bort in the clock box (30 Nov, the user's wish) ──────────────────
# Plasma's calendar module gives no id for an event – it is found in Merkuro's file by its title and start (only
# "Personlig kalender": Google/Outlook accounts are Akonadi's, changed in Merkuro). Kakan's reminder for it is her
# vakt.json line "<title> (<when>)" that clock_add wrote.

def _ics_value(value):
    return value.replace("\\n", "\n").replace("\\,", ",").replace("\\;", ";").replace("\\\\", "\\")


def _event_start(block, key="DTSTART"):
    """(local naive datetime, all_day) of a VEVENT's DTSTART (or DTEND) – UTC (Z), local/TZID or a date;
    or (None, False)."""
    import datetime as dt  # noqa: PLC0415
    m = re.search(rf"^{key}([^:\r\n]*):(\d{{8}})(?:T(\d{{6}})(Z?))?", block, re.M)
    if not m:
        return None, False
    if m.group(3) is None:
        return dt.datetime.strptime(m.group(2), "%Y%m%d"), True
    d = dt.datetime.strptime(m.group(2) + m.group(3), "%Y%m%d%H%M%S")
    if m.group(4):
        d = d.replace(tzinfo=dt.timezone.utc).astimezone().replace(tzinfo=None)
    return d, False  # a TZID is taken as local time (Merkuro writes Europe/Stockholm)


def _find_event(title, start_text):
    """(path, text, block, uid, start, all_day) for the event with this title starting at `start_text`
    ("2027-01-13 17:00" local, or "2027-01-13" for a whole day), or None."""
    import datetime as dt  # noqa: PLC0415
    path = cal_file()
    try:
        text = path.read_text()
    except OSError:
        return None
    all_day = len(start_text.strip()) == 10
    want = dt.datetime.strptime(start_text.strip(), "%Y-%m-%d" if all_day else "%Y-%m-%d %H:%M")
    for block in re.findall(r"BEGIN:VEVENT.*?END:VEVENT\r?\n?", text, re.S):
        flat = _unfold(block)
        name = re.search(r"^SUMMARY[^:\r\n]*:(.*?)\r?$", flat, re.M)
        start, whole = _event_start(flat)
        if not name or start is None or "RRULE" in flat:
            continue
        if _ics_value(name.group(1)).strip() == title.strip() and whole == all_day and start == want:
            uid = re.search(r"^UID[^:\r\n]*:(.*?)\r?$", flat, re.M)
            return path, text, block, uid.group(1).strip() if uid else "", start, all_day
    return None


def _kakan_reminder(title, start, all_day):
    """Kakan's reminder clock_add made for this event: (item, minutes before) or (None, 0)."""
    try:
        sys.path.insert(0, str(Path(__file__).resolve().parent))
        import reminders  # noqa: PLC0415
        text = f"{title} ({_fmt_when(start, all_day)})"
        base = start if not all_day else start.replace(hour=8)
        for item in reminders.load():
            if item.get("kind") == "tid" and item.get("text") == text and item.get("at"):
                return item, max(0, round((base.timestamp() - item["at"]) / 60))
    except Exception:  # noqa: BLE001
        pass
    return None, 0


def clock_info(title, start_text):
    """For the clock box when an event is clicked: {found, before} – before = Kakan's reminder (else the
    calendar's own) in minutes, 0 = none."""
    found = _find_event(title, start_text)
    if not found:
        return {"found": False, "before": 0}
    _, _, block, _, start, all_day = found
    _, before = _kakan_reminder(title, start, all_day)
    if not before:
        m = re.search(r"TRIGGER[^:]*:-?P(?:T)?(\d+)([MHDW])", block)
        before = int(m.group(1)) * {"M": 1, "H": 60, "D": 1440, "W": 10080}[m.group(2)] if m else 0
    return {"found": True, "before": before}


def _put_block(path, text, old_block, new_block):
    nl = "\r\n" if "\r\n" in text else "\n"
    if new_block:
        new_block = nl.join(new_block.splitlines()) + nl
    new = text.replace(old_block, new_block, 1) if old_block else text.replace("END:VCALENDAR", new_block + "END:VCALENDAR", 1)
    tmp = path.with_suffix(".goblin-ai.tmp")
    tmp.write_text(new)
    tmp.replace(path)


def cal_put(uid, block_b64):
    """Ångra for Ändra/Ta bort: the event with this UID back as it was (base64 of its VEVENT block)."""
    import base64  # noqa: PLC0415
    block = base64.b64decode(block_b64).decode()
    path = cal_file()
    text = path.read_text()
    old = next((b for b in re.findall(r"BEGIN:VEVENT.*?END:VEVENT\r?\n?", text, re.S) if f"UID:{uid}" in _unfold(b)), "")
    _put_block(path, text, old, block)
    return "Händelsen är som förut i kalendern (en påminnelse från Kakan kommer inte tillbaka)."


def _log_change(code, said, uid, old_block):
    import base64  # noqa: PLC0415
    me = Path(__file__).resolve()
    b64 = base64.b64encode(old_block.encode()).decode()
    cmdlevel.log(code, "change", "kakan", 0, said,
                 {"undo": [f"{shlex.quote(sys.executable)} {shlex.quote(str(me))} --cal-put {shlex.quote(uid)} {b64}"],
                  "hint": ""})


def clock_edit(title, start_text, new_title="", day_text="", time_text="", before=0, delete=False):
    """Spara / Ta bort in the clock box. Spara: title, day (any form parse_when knows, e.g. 2027-01-14, 14 jan,
    imorgon), time (empty = all day) and the reminder – Kakan's moved with it (or the calendar's own as the backup,
    like clock_add), never both. Ta bort: the event and Kakan's reminder for it. → (ok, one line)."""
    import datetime as dt  # noqa: PLC0415
    found = _find_event(title, start_text)
    if not found:
        return False, "Hittar den inte i Personlig kalender – ändra den i Merkuro."
    path, text, block, uid, start, all_day = found
    if delete:
        item = _drop_reminder(title, start, all_day)
        _put_block(path, text, block, "")
        said = f"Tog bort \"{title}\" {_fmt_when(start, all_day)}" + (" och påminnelsen" if item else "") + "."
        _log_change(f"kalender bort: {title} – {_fmt_when(start, all_day)}", said, uid, block)
        return True, said
    new_title = " ".join((new_title or title).split())[:200]
    time_text = (time_text or "").strip().replace(".", ":")
    if time_text and not re.fullmatch(r"([01]?\d|2[0-3])(:[0-5]\d)?", time_text):
        return False, "Tiden skrivs som 18:30 (eller lämnas tom för hela dagen)."
    if time_text and ":" not in time_text:
        time_text += ":00"
    day, _ = parse_when(day_text) if day_text.strip() else (start, False)
    if day is None:
        return False, f"Förstår inte dagen \"{day_text}\" – skriv t.ex. 2027-01-14 eller 14 jan."
    new_all_day = not time_text
    when = dt.datetime.combine(day.date(), dt.time() if new_all_day else
                               dt.datetime.strptime(time_text, "%H:%M").time())
    _drop_reminder(title, start, all_day)  # only now: a time that can't be read must not cost the reminder (22 Dec)
    flat = _unfold(block)
    end, _ = _event_start(flat, "DTEND")
    days = (end - start) if (end and all_day and end > start) else dt.timedelta(days=1)
    length = (end - start) if (end and not all_day and not new_all_day and end > start) else dt.timedelta(hours=1)
    # the changed lines out (VALARM's DESCRIPTION/TRIGGER go with the whole VALARM)
    flat = re.sub(r"BEGIN:VALARM.*?END:VALARM\r?\n?", "", flat, flags=re.S)
    body = [ln for ln in flat.replace("\r", "").strip().splitlines()
            if not re.match(r"(DTSTART|DTEND|DURATION|SUMMARY|LAST-MODIFIED|DTSTAMP)[;:]", ln)]
    if new_all_day:
        times = [f"DTSTART;VALUE=DATE:{when:%Y%m%d}", f"DTEND;VALUE=DATE:{when + days:%Y%m%d}"]
    else:
        utc = when.astimezone(dt.timezone.utc)
        times = [f"DTSTART:{utc:%Y%m%dT%H%M%SZ}", f"DTEND:{utc + length:%Y%m%dT%H%M%SZ}"]
    stamp = dt.datetime.now(dt.timezone.utc).strftime("%Y%m%dT%H%M%SZ")
    alarm = []
    note = ""
    if before:
        at = (when if not new_all_day else when.replace(hour=8)) - dt.timedelta(minutes=int(before))
        kakan = ""
        if at <= dt.datetime.now():
            note = f" – för sent för en påminnelse {_fmt_before(int(before))}"
        else:
            import subprocess  # noqa: PLC0415
            if subprocess.run(["systemctl", "--user", "is-active", "--quiet", "goblincakes-kakan-vakt.service"],
                              check=False).returncode == 0:
                try:
                    import reminders  # noqa: PLC0415
                    kakan = reminders.remind(f"{at:%Y-%m-%d %H:%M} ; {new_title} ({_fmt_when(when, new_all_day)})")
                except Exception:  # noqa: BLE001
                    kakan = ""
            if kakan.startswith("Påminner"):
                note = f" – {_ainame()} påminner {_fmt_before(int(before))}"
            else:
                alarm = ["BEGIN:VALARM", "ACTION:DISPLAY", f"DESCRIPTION:{_ics_text(new_title)}",
                         f"TRIGGER;RELATED=START:-PT{int(before)}M", "END:VALARM"]
                note = f" – kalendern påminner {_fmt_before(int(before))}"
    # body = BEGIN:VEVENT … END:VEVENT without the changed lines: the new ones go in before END:VEVENT
    body = [ln for ln in body if ln != "END:VEVENT"]
    new_block = "\n".join(body + times + [f"SUMMARY:{_ics_text(new_title)}", f"DTSTAMP:{stamp}", f"LAST-MODIFIED:{stamp}"]
                          + alarm + ["END:VEVENT"])
    _put_block(path, text, block, new_block)
    said = f"Ändrade till \"{new_title}\" {_fmt_when(when, new_all_day)}{note}."
    _log_change(f"kalender ändrad: {title} → {new_title} – {_fmt_when(when, new_all_day)}", said, uid, block)
    return True, said


def _ainame():
    try:
        sys.path.insert(0, str(Path(__file__).resolve().parent))
        import ainame  # noqa: PLC0415
        return ainame.name()
    except Exception:  # noqa: BLE001
        return "Kakan"


def calendar(rest, conversation=""):
    """`kalender visa [dagar]` or `kalender lägg <när> ; <titel> ; <påminnelse>`."""
    word, _, args = rest.strip().partition(" ")
    if word.lower() in ("lägg", "lagg", "ny", "add", "boka"):
        parts = [x.strip() for x in args.split(";")]
        if len(parts) < 2:
            return "Skriv: kalender lägg <när> ; <titel> ; <påminnelse> (t.ex. `kalender lägg 4 nov 23:59 ; WoW Forever ; 3 h`)."
        return cal_add(parts[1], parts[0], parts[2] if len(parts) > 2 else "", conversation=conversation)
    return cal_list(args if word.lower() in ("visa", "vad", "lista") else rest)


def act(line, conversation=""):
    """The tool's line: `musik <paus|spela|nästa|föregående|vad>`, `volym <tal|+10|-10|tyst|ljud> [i <program>]`,
    `öppna <program|webbadress|sökväg>`."""
    word, _, rest = line.strip().partition(" ")
    word = word.lower()
    if word in ("musik", "music", "låt"):
        return music(rest, conversation)
    if word in ("volym", "volume", "ljud"):
        return volume(rest, conversation)
    if word in ("öppna", "oppna", "open", "starta", "start"):
        return open_thing(rest, conversation)
    if word in ("kalender", "kalendern", "calendar"):
        return calendar(rest, conversation)
    if word in ("påminn", "paminn", "påminnelse", "remind", "bevaka", "watch", "fråga", "fraga",
                "påminnelser", "paminnelser", "bevakningar"):
        import reminders  # noqa: PLC0415 – point 7 (28 Oct)
        word = {"paminn": "påminn", "påminnelse": "påminn", "remind": "påminn", "watch": "bevaka",
                "fraga": "fråga"}.get(word, word)
        return reminders.act(word, rest, conversation)
    if word in ("spel", "game"):
        return start_game(rest, conversation)
    if word == "goblin":
        return goblin(rest, conversation)
    if word in ("fönster", "fonster", "window"):
        return window(rest, conversation)
    if word in ("notis", "notify"):
        return notify(rest, conversation)
    if word in ("urklipp", "urklippet", "clipboard"):
        return clipboard(rest, conversation)
    if word in ("spara", "save"):
        return save_doc(rest, conversation)
    if word in ("spela", "play"):
        kind, _, what = rest.strip().partition(" ")
        if kind.lower() in ("låt", "låten", "album", "albumet", "skivan", "artist", "artisten", "band", "bandet",
                            "lista", "listan", "spellista", "spellistan"):
            return play(kind.lower(), what, conversation)
        return play("", rest, conversation)
    return ("Okänd rad. Raderna: musik paus|spela|nästa|föregående|vad, volym 40|+10|-10|tyst|ljud [i goblinamp|spotify], "
            "öppna <program|webbadress|sökväg>, spela låt|album|artist <artist> - <titel>, notis <text>, "
            "urklipp <text|vad>, spara <sökväg> ; <text>, fönster <program> [skärm 2] [fram|maximera|fullskärm|minimera|normal], "
            "spel <namn|lista>, goblin <kommando>, kalender visa [dagar], kalender lägg <när> ; <titel> ; <påminnelse>, "
            "påminn <när> ; <text>, bevaka <steam|uppdatering|nedladdning|stängt X|startat X|sida X|bygge [commit]> [; text], "
            "fråga <när> ; <frågan>, påminnelser [bort <nr>].")


if __name__ == "__main__":  # trying it out: python3 desktop.py musik vad
    if sys.argv[1:2] == ["--kwin"]:  # _kwin's own process
        print(json.dumps(_kwin_here(json.loads(sys.stdin.read())) or {}))
    elif sys.argv[1:2] == ["--clock-add"]:  # the clock box's Lägg in: {"day", "time", "title", "before"} → {"ok", "text"}
        try:
            a = json.loads(sys.argv[2])
            ok, text = clock_add(str(a.get("day", "")), str(a.get("time", "")), str(a.get("title", "")),
                                 int(a.get("before") or 0))
        except Exception as e:  # noqa: BLE001 – the box shows the line whatever happened
            ok, text = False, f"Det gick inte: {e}"
        print(json.dumps({"ok": ok, "text": text}, ensure_ascii=False))
    elif sys.argv[1:2] in (["--clock-info"], ["--clock-edit"]):  # the clock box: an event clicked / Spara / Ta bort
        try:
            a = json.loads(sys.argv[2])
            if sys.argv[1] == "--clock-info":
                print(json.dumps(clock_info(str(a.get("title", "")), str(a.get("start", ""))), ensure_ascii=False))
            else:
                ok, text = clock_edit(str(a.get("title", "")), str(a.get("start", "")), str(a.get("newTitle", "")),
                                      str(a.get("day", "")), str(a.get("time", "")), int(a.get("before") or 0),
                                      bool(a.get("delete")))
                print(json.dumps({"ok": ok, "text": text}, ensure_ascii=False))
        except Exception as e:  # noqa: BLE001 – the box shows the line whatever happened
            print(json.dumps({"ok": False, "found": False, "text": f"Det gick inte: {e}"}, ensure_ascii=False))
    elif sys.argv[1:2] == ["--cal-put"]:  # Ångra for Ändra/Ta bort
        print(cal_put(sys.argv[2], sys.argv[3]))
    elif sys.argv[1:2] == ["--cal-undo"]:  # Ångra for an event Kakan removed or moved
        done, line = cal_undo(sys.argv[2])
        print(line)
        raise SystemExit(0 if done else 1)
    elif sys.argv[1:2] == ["--cal-remove"]:  # Ångra for a calendar event
        print(cal_remove(sys.argv[2]))
    elif sys.argv[1:2] == ["--restore"]:  # Ångra for a window
        data = json.loads(sys.argv[2])
        got = _kwin({"mode": "restore", "id": data["id"], "before": data["before"]})
        print("Fönstret är tillbaka." if got and got.get("after") else "Fönstret finns inte längre.")
    elif sys.argv[1:2] in (["fönster"], ["fonster"]) and sys.argv[-1] in ("stäng", "avsluta"):  # the Tillåt card
        print(window(" ".join(sys.argv[2:]), allow_close=True))
    else:
        print(act(" ".join(sys.argv[1:])))
