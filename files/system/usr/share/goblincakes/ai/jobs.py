#!/usr/bin/python3
"""The commands Goblin AI has running (22 Dec 2026): which need a real terminal, what runs now, and stopping them.

The user, 16 Dec: "goblin moonbyte" was started without a terminal, the song played, the card said nothing, and neither
Kakan nor the user could turn it off – the computer was restarted. Now a program that draws in the terminal gets one,
everything that runs has Stoppa on its card, and "stäng av den" / "stoppa musiken" is done by the code (goblin-ai).

    needs_terminal(code)   "" | "ask" (sudo, an editor …: Tillåt as before) | "direct" (only shows or plays: at once)
    Run                    a command in a terminal window: a folder in $XDG_RUNTIME_DIR with pid, exit, cwd, meta.json
    stop(pids) / alive()   the whole tree, not only its bash
    wish(text, running)    is the message "stäng av den"? → which ones

No Qt here; tried by tools/kort-prov.py. The folder is what lets the voice (another process) stop the music too.
"""
import json
import os
import re
import shlex
import shutil
import signal
import subprocess
import time
import uuid
from pathlib import Path

RUNS = Path(os.environ.get("XDG_RUNTIME_DIR") or f"/tmp/goblin-ai-{os.getuid()}") / "goblincakes-ai-korningar"
TERMINAL = os.environ.get("GOBLIN_AI_TERMINAL", "/usr/libexec/goblincakes-terminal")
OPEN_WAIT = 12  # seconds the terminal window has to come up

# Draws in the terminal and only shows or plays – started at once, the user closes it (q) or says "stäng av den"
LOOKERS = {"btop": "btop", "htop": "htop", "nvtop": "nvtop", "top": "top", "cava": "cava", "less": "less", "man": "man"}
GOBLIN = {"moonbyte": "Moonbyte", "moonlit": "Moonlit Pixel Drift"}
SONGS = set(GOBLIN.values())
# Needs a terminal too, but does what the user asks it to: Tillåt first
OTHERS = {"nano", "vim", "vi", "nvim", "micro", "emacs", "mc", "ranger", "yazi", "ncdu", "tig", "lazygit", "ssh", "watch", "more"}


def _program(code):
    """(program, its words) when the block is one single command without pipes – else ("", [])."""
    import cmdlevel  # noqa: PLC0415
    try:
        commands = cmdlevel.split_commands(code)
    except cmdlevel.Unsure:
        return "", []
    if len(commands) != 1 or commands[0][1]:
        return "", []
    said = [w["t"] for w in commands[0][0]]
    return (os.path.basename(said[0]), said) if said else ("", [])


def needs_terminal(code):
    """"direct" = opens in a terminal at once, "ask" = in a terminal after Tillåt, "" = no terminal."""
    if re.search(r"\bsudo\b|(?:^|[;&|\n(]|\b(?:do|then|else))\s*read\s", code):
        return "ask"
    program, said = _program(code)
    if program == "goblin" and len(said) > 1 and said[1] in GOBLIN:
        return "direct"
    if program == "top" and any(re.match(r"-\w*b", w) for w in said[1:]):
        return ""
    if program in LOOKERS:
        import cmdlevel  # noqa: PLC0415 – a file with keys is never shown without asking
        return "ask" if any(cmdlevel.key_file(w) for w in said[1:]) else "direct"
    return "ask" if program in OTHERS else ""


def name_of(code):
    """What the user calls it: "Moonbyte", "btop", else the start of the command."""
    program, said = _program(code)
    if program == "goblin" and len(said) > 1:
        return GOBLIN.get(said[1], f"goblin {said[1]}")
    first = next((ln.strip() for ln in code.splitlines() if ln.strip()), "")
    return LOOKERS.get(program) or (first if len(first) <= 60 else first[:59] + "…")


# ── Processes ──────────────────────────────────────────────────────────────────

def _stats():
    """{pid: (parent, session, state, start time)} of the user's own processes."""
    out = {}
    for d in Path("/proc").iterdir():
        if d.name.isdigit():
            try:
                if d.stat().st_uid != os.getuid():
                    continue
                rest = (d / "stat").read_text().rpartition(")")[2].split()
                out[int(d.name)] = (int(rest[1]), int(rest[3]), rest[0], rest[19])
            except (OSError, IndexError, ValueError):
                continue
    return out


def tree(pid, session=False):
    """pid and everything under it; session = also what has left the tree but is in its session (a program put in the
    background). Only for a pid that is a session of its own – never the terminal's or the desktop's."""
    stats = _stats()
    found, look = [], [pid]
    while look:
        p = look.pop()
        if p in found:
            continue
        found.append(p)
        look += [k for k, v in stats.items() if v[0] == p]
    if session:
        found += [k for k, v in stats.items() if v[1] == pid and k not in found]
    return [p for p in found if p in stats and p != os.getpid()]


def start_of(pid):
    got = _stats().get(pid)
    return got[3] if got else ""


def signal_all(pids, sig):
    for p in pids:
        try:
            os.kill(p, sig)
        except (ProcessLookupError, PermissionError):
            pass


def alive(pids):
    stats = _stats()
    return [p for p in pids if p in stats and stats[p][2] not in "ZX"]


def stop(pids, patience=2.5):
    """Ends them: asks first, takes them down after `patience` seconds → True when all are gone."""
    signal_all(pids, signal.SIGTERM)
    until = time.monotonic() + patience
    while time.monotonic() < until:
        if not alive(pids):
            return True
        time.sleep(0.05)
    signal_all(alive(pids), signal.SIGKILL)
    time.sleep(0.2)
    return not alive(pids)


# ── A command in a terminal window ─────────────────────────────────────────────

class Run:
    """One command in a terminal: started detached, followed through its folder – also after Goblin AI was restarted."""

    def __init__(self, folder):
        self.dir = Path(folder)
        try:
            self.meta = json.loads((self.dir / "meta.json").read_text())
        except (OSError, ValueError):
            self.meta = {}

    @classmethod
    def start(cls, code, script, name, keep_open):
        """script = goblinai.command_script. keep_open = the window waits for Enter afterwards (its text is worth reading)."""
        folder = RUNS / uuid.uuid4().hex[:12]
        folder.mkdir(parents=True, mode=0o700)
        (folder / "meta.json").write_text(json.dumps({"code": code, "name": name, "t": time.time()}, ensure_ascii=False))
        (folder / "script").write_text(script)
        d = shlex.quote(str(folder))
        body = (f"echo $$ > {d}/pid; export GOBLIN_CWD_FILE={d}/cwd; bash {d}/script; c=$?; echo $c > {d}/exit.tmp; "
                f"mv {d}/exit.tmp {d}/exit"
                + ("; echo; read -rp 'Klart – tryck Enter för att stänga… ' _" if keep_open else ""))
        run = cls(folder)
        try:
            subprocess.Popen([TERMINAL, "run", "bash", "-c", body], stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL,
                             stderr=subprocess.DEVNULL, start_new_session=True)
        except OSError as e:
            (folder / "exit").write_text("127")
            (folder / "error").write_text(str(e))
        return run

    def _read(self, name):
        try:
            return (self.dir / name).read_text().strip()
        except OSError:
            return ""

    @property
    def pid(self):
        text = self._read("pid")
        if not text.isdigit():
            return 0
        pid, known = int(text), self._read("start")
        now = start_of(pid)
        if now and not known:  # noted once: the same number later is another program
            (self.dir / "start").write_text(now)
            return pid
        return pid if now and now == known else 0

    def state(self):
        """("opening" | "running" | "done" | "failed" | "closed", exit code or None)."""
        code = self._read("exit")
        if code:
            return ("failed" if self._read("error") else "done"), int(code) if code.isdigit() else None
        if self.pid:
            return "running", None
        if (self.dir / "pid").exists():
            return "closed", None  # the window was closed
        late = time.time() - self.meta.get("t", 0) > OPEN_WAIT
        return ("failed", None) if late or not self.meta else ("opening", None)

    def pids(self):
        return tree(self.pid) if self.pid else []

    def cwd(self):
        return self._read("cwd")

    def forget(self):
        if self.dir.parent == RUNS:
            shutil.rmtree(self.dir, ignore_errors=True)


def runs():
    """What runs in a terminal now, from any of our programs."""
    found = [Run(d) for d in sorted(RUNS.iterdir())] if RUNS.exists() else []
    return [r for r in found if r.state()[0] == "running"]


def stop_songs():
    """"stoppa musiken", from the voice or Kakan's music tool: her own songs in the terminal → the names."""
    out = []
    for r in runs():
        if r.meta.get("name") in SONGS and stop(r.pids()):
            out.append(r.meta["name"])
    return out


# ── "Stäng av den" ─────────────────────────────────────────────────────────────

POLITE = r"(?:(?:kan|skulle|vill)\s+du(?:\s+inte)?|du\s+kan(?:\s+inte)?|snälla|kakan|hej|och|men|ok|okej|då|nu|bara|gärna|goblin ai)"
OFF = re.compile(rf"^\W*(?:{POLITE}[\s,]+)*(?:"
                 r"(?:stäng|stänga|slå|slå)\s+(?:av|ner|ned)\s*(?P<a>.*)|(?:stäng|stänga|stoppa|stopp|stop|avsluta|avbryt|döda)\s*(?P<b>.*)|"
                 r"sluta\s+(?:spela|köra)\s*(?P<c>.*))$", re.I)
TAIL = re.compile(r"[\s,.!]*\b(?:nu|tack|igen|då|direkt|snälla|är du snäll|för mig|åt mig|kakan)\b[\s.!]*$", re.I)
IT = re.compile(r"^(?:den|det|dem|de|den där|det där|den här|programmet|kommandot|terminalen|allt|alla|båda)$", re.I)
EVERY = re.compile(r"^(?:allt|alla|båda|dem|de)$", re.I)
SOUND = re.compile(r"^(?:musik\w*|låt\w*|sång\w*|ljudet|spelandet)$", re.I)


def wish(text, running):
    """Which of the running ones the message wants off. running = [{"name", "code"}], newest last.
    → None = not such a message (or nothing that fits), else a list of indexes; several = ask which."""
    t = " ".join((text or "").split())
    if not running or not t or len(t) > 90 or "?" in t and not re.match(r"\W*(?:och\s+|men\s+)?(?:(?:kan|skulle|vill)\s+du|du\s+kan)\b", t, re.I):
        return None
    m = OFF.match(t.rstrip("?"))
    if not m:
        return None
    thing = next((g for g in m.groups() if g), "").strip(" .!,?")
    while TAIL.search(thing) or re.fullmatch(r"(?:nu|tack|då)", thing, re.I):
        thing = TAIL.sub("", thing).strip() if TAIL.search(thing) else ""
    songs = [i for i, r in enumerate(running) if r["name"] in SONGS]
    every = list(range(len(running)))
    if SOUND.match(thing):
        return songs or None
    if not thing:  # "stopp" alone has always meant the music
        return songs or (every if len(every) == 1 else None)
    if IT.match(thing):
        return every
    low = thing.lower()
    low = re.sub(r"^(?:programmet|låten|kommandot)\s+", "", low)
    low = re.sub(r"\s+i\s+terminalen$", "", low)
    named = [i for i, r in enumerate(running) if low == r["name"].lower() or low == r["code"].strip().lower()
             or (len(low) >= 3 and low in re.findall(r"[\w+.-]+", (r["name"] + " " + r["code"]).lower()))]
    return named or None


def sound_off(text):
    """"stäng av musiken": the players, when none of her own songs is on."""
    m = OFF.match(" ".join((text or "").split()))
    thing = next((g for g in (m.groups() if m else ()) if g), "")
    return bool(SOUND.match(TAIL.sub("", thing).strip(" .!,?")))


START = re.compile(rf"^\W*(?:{POLITE}[\s,]+)*(?:starta|öppna|kör|spela|sätt\s+på)\s+(?:goblin\s+)?(moonbyte|moonlit)(?:\s+(?:pixel\s+)?drift)?"
                   r"(?:\s+i\s+(?:en\s+|ett\s+)?terminal\w*)?(?:\s+(?:tack|då|nu))?[\s.!?]*$", re.I)


def start_wish(text):
    """"starta moonbyte (i terminalen)" → the command, "" = something else."""
    m = START.match(" ".join((text or "").split()))
    return f"goblin {m.group(1).lower()}" if m else ""


def every(text):
    m = OFF.match(" ".join((text or "").split()).rstrip("?"))
    thing = next((g for g in (m.groups() if m else ()) if g), "")
    return bool(EVERY.match(TAIL.sub("", thing).strip(" .!,?")))


def pick(text, names):
    """"2", "den första", "moonbyte", "alla" after "Vilken ska jag stänga av?" → indexes, None = not an answer."""
    t = " ".join((text or "").lower().split()).strip(" .!")
    if re.fullmatch(r"(?:alla|allt|båda|bägge)(?:\s+två)?", t):
        return list(range(len(names)))
    m = re.fullmatch(r"(?:nummer|nr|den)?\s*(\d)(?::?[ae]n?)?", t)
    if m:
        return [int(m.group(1)) - 1] if 1 <= int(m.group(1)) <= len(names) else None
    order = {"första": 0, "andra": 1, "tredje": 2, "fjärde": 3, "sista": len(names) - 1}
    m = re.fullmatch(r"(?:den\s+)?(första|andra|tredje|fjärde|sista)", t)
    if m:
        return [order[m.group(1)]] if order[m.group(1)] < len(names) else None
    hit = [i for i, n in enumerate(names) if len(t) >= 3 and t in n.lower()]
    return hit if len(hit) == 1 else None
