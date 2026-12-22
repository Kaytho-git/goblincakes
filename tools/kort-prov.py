#!/usr/bin/env python3
"""Kortprovet (22 dec 2026) – goblin-ai's own code without a window: do the command cards tell the truth?

What went wrong 16 Dec and in the review 22 Dec, played again: Moonbyte started without a terminal and nobody could turn
it off, a running card offered Tillåt again when the chat was reopened, the output landed on another chat's card, and a
command that got ready while she was answering started a second answer. Everything is in a temp folder: its own chats,
log and runtime folder, a terminal that is only a script, a "goblin" and a "btop" that only sleep (nothing sounds).

    python3 tools/kort-prov.py          every part at the same time, a few seconds; run by tools/check.py where PySide6 is
    python3 tools/kort-prov.py two      one part
"""
import json
import os
import shutil
import stat
import subprocess
import sys
import tempfile
import time
from importlib.machinery import SourceFileLoader
from importlib.util import module_from_spec, spec_from_loader
from pathlib import Path

PARTS = ("running_card", "other_chat", "busy", "stop_button", "moonbyte", "two", "voice", "terminal", "restarted")
if len(sys.argv) < 2:  # each part in a process of its own, with its own folders
    try:
        import PySide6  # noqa: F401
    except ImportError:
        print("Kortprovet: hoppas över (PySide6 saknas)")
        sys.exit(0)
    procs = [subprocess.Popen([sys.executable, __file__, part], stdout=subprocess.PIPE, stderr=subprocess.PIPE, text=True) for part in PARTS]
    ok = every = 0
    lines = []
    for name, proc in zip(PARTS, procs):
        try:
            out, err = proc.communicate(timeout=90)
        except subprocess.TimeoutExpired:
            proc.kill()
            out, err = "", "tog över 90 s"
        rows = out.splitlines()
        if not rows or not rows[0].startswith("RESULTAT "):
            lines.append(f"{name}: inget resultat – {' | '.join(err.strip().splitlines()[-3:])}")
            continue
        good, count = map(int, rows[0].split()[1:])
        ok, every, lines = ok + good, every + count, lines + rows[1:]
    print(f"Kortprovet: {ok} av {every} som väntat")
    print("\n".join("  FEL " + ln for ln in lines), end="\n" if lines else "")
    sys.exit(1 if lines else 0)

SLEEP = f"61.{os.getpid()}"  # the mark this process finds its own sleepers by
TMP = Path(tempfile.mkdtemp(prefix="kort-prov-"))
USR = Path(__file__).resolve().parents[1] / "files/system/usr"
for var in ("DATA", "STATE", "CONFIG", "CACHE"):
    os.environ[f"XDG_{var}_HOME"] = str(TMP / var.lower())
(TMP / "run").mkdir(mode=0o700)
(TMP / "bin").mkdir()
os.environ.update(XDG_RUNTIME_DIR=str(TMP / "run"), QT_QPA_PLATFORM="offscreen", GOBLIN_AI_SHARE=str(USR / "share/goblincakes/ai"),
                  GOBLIN_AI_TERMINAL=str(TMP / "bin/terminal"), PATH=f"{TMP / 'bin'}:{os.environ['PATH']}")
for name, body in (("terminal", 'shift; exec setsid "$@"'), ("goblin", f"sleep {SLEEP}"), ("btop", f"sleep {SLEEP}")):
    p = TMP / "bin" / name
    p.write_text(f"#!/bin/bash\n{body}\n")
    p.chmod(p.stat().st_mode | stat.S_IXUSR)

from PySide6.QtCore import QEventLoop, QTimer  # noqa: E402
from PySide6.QtWidgets import QApplication  # noqa: E402

loader = SourceFileLoader("goblin_ai_prov", str(USR / "bin/goblin-ai"))
sys.dont_write_bytecode = True
gai = module_from_spec(spec_from_loader("goblin_ai_prov", loader))
sys.modules["goblin_ai_prov"] = gai
loader.exec_module(gai)
import jobs  # noqa: E402

app = QApplication(["goblin-ai"])
wrong, total = [], 0
asked, said = [], []      # what went to the model; every answer shown


def check(what, got, want=True):
    global total
    total += 1
    if got != want:
        wrong.append(f"{what}: {got!r} (ska vara {want!r})")


def wait(until=lambda: False, most=6.0):
    end = time.monotonic() + most
    while time.monotonic() < end and not until():
        loop = QEventLoop()
        QTimer.singleShot(30, loop.quit)
        loop.exec()
    return until()


gai.goblinai.game_running = lambda *a, **k: False


class Prov(gai.Backend):
    def _ask(self):
        if self._direct_next:
            text, self._direct_next = self._direct_next, ""
            return self._ask_direct(text)
        asked.append(self._api[-1]["content"])


def fresh():
    b = Prov()
    asked.clear()
    b._directMissed.connect(lambda: asked.append("TILL KAKAN"))
    return b


def answer(b, question, text):
    """The user's question and Kakan's answer, as the window gets it."""
    b._display.append({"role": "user", "text": question, "segments": [], "service": "", "file": ""})
    b._api.append({"role": "user", "content": question})
    b._pending_tools, b._pending_done, b._pending_report_done = [], [], []
    b._set_busy(True)
    b._answered.emit(text, "prov")
    return len(b._display) - 1


def bash(code):
    return f"Klart – jag gör det.\n\n```bash\n{code}\n```"


def card(b, i):
    return next(s for s in b._display[i]["segments"] if s["type"] == "command")


def seg(b, i):
    return b._display[i]["segments"].index(card(b, i))


def disk(conv, i):
    return next(s for s in json.loads((gai.DATA / f"{conv}.json").read_text())["display"][i]["segments"] if s["type"] == "command")


def last(b):
    return next((m["text"] for m in reversed(b._display) if m["role"] == "assistant"), "")


def sleepers(mark=SLEEP):
    out = []
    for p in jobs._stats():
        try:
            if mark in Path(f"/proc/{p}/cmdline").read_text() and "sleep" in Path(f"/proc/{p}/comm").read_text():
                out.append(p)
        except OSError:
            pass
    return out


def running_card():
    b = fresh()
    i = answer(b, "gör det", bash("mkdir -p x-prov; sleep 1.2; echo hej"))
    b.runCommand(i, seg(b, i))
    check("kör – på disken", disk(b._id, i)["state"], "running")
    b.skipCommand(i, seg(b, i))
    check("kör – Nej gör inget", card(b, i)["state"], "running")
    b.openConversation(b._id)
    check("kör – chatten öppnad igen", card(b, i)["state"], "running")
    check("kör – kvittot", "kör fortfarande" in (gai.goblinai.receipt(b._display, i) or {}).get("verdict", ""))
    wait(lambda: card(b, i)["state"] == "done")
    check("klart – utdata", (card(b, i)["output"], card(b, i)["code_result"], disk(b._id, i)["state"]), ("hej", 0, "done"))
    check("klart – hon får veta en gång", len(asked), 1)


def other_chat():
    b = fresh()
    i = answer(b, "chatt A", bash("mkdir -p x-prov; sleep 0.8; echo fran-A"))
    a = b._id
    b.runCommand(i, seg(b, i))
    time.sleep(1.1)  # the chats' ids are seconds
    b.newConversation()
    k = answer(b, "chatt B", bash("mkdir -p y-prov; echo B"))
    wait(lambda: disk(a, i)["state"] == "done")
    check("andra chatten – A har svaret", (disk(a, i)["state"], disk(a, i).get("output")), ("done", "fran-A"))
    check("andra chatten – B är orörd", (card(b, k)["state"], card(b, k)["output"]), ("new", ""))
    check("andra chatten – inget skickat", asked, [])
    b.openConversation(a)
    check("andra chatten – hon vet det sen", "fran-A" in json.dumps(b._api, ensure_ascii=False))


def busy():
    b = fresh()
    i = answer(b, "kör", bash("mkdir -p x-prov; sleep 0.5; echo klar"))
    b.runCommand(i, seg(b, i))
    b._set_busy(True, "Tänker…")
    wait(lambda: card(b, i)["state"] == "done")
    check("hon svarar redan – väntar", (card(b, i)["state"], asked), ("done", []))
    b._set_busy(False)
    wait(lambda: asked, 1)
    check("hon är ledig – en gång", (len(asked), "klar" in asked[0] if asked else ""), (1, True))


def stop_button():
    b = fresh()
    i = answer(b, "kör", bash(f"mkdir -p x-prov; sleep {SLEEP} & (sleep {SLEEP}); wait"))
    b.runCommand(i, seg(b, i))
    check("Stoppa – båda är igång", wait(lambda: len(sleepers()) == 2, 3))
    b.stopCommand(i, seg(b, i))
    wait(lambda: card(b, i)["state"] == "stopped")
    check("Stoppa – läget och processerna", (card(b, i)["state"], sleepers(), disk(b._id, i)["state"]), ("stopped", [], "stopped"))
    check("Stoppa – hon frågas inte", asked, [])
    check("Stoppa – kvittot", (gai.goblinai.receipt(b._display, i) or {}).get("verdict"), "")


def moonbyte():
    b = fresh()
    i = answer(b, "starta den i terminalen då", "Klart – jag startar Moonbyte åt dig.\n\n```bash\ngoblin moonbyte\n```")
    check("Moonbyte – direkt, i en terminal", wait(lambda: len(sleepers()) == 1 and jobs.runs(), 3) and len(sleepers()), 1)
    check("Moonbyte – kortet", (card(b, i)["state"], card(b, i)["terminal"]), ("running", "direct"))
    check("Moonbyte – kvittot", (gai.goblinai.receipt(b._display, i) or {}).get("state"), "ok")
    check("Moonbyte – hon vet att den kör", "Moonbyte" in b._running_note())
    b.send("du kan stänga av den nu", "")
    wait(lambda: not b._busy and not sleepers())
    check("Moonbyte – av", (sleepers(), last(b)), ([], "Klart – **Moonbyte** är avstängt."))
    wait(lambda: card(b, i)["state"] == "stopped", 3)
    check("Moonbyte – kortet efteråt", card(b, i)["state"], "stopped")
    check("Moonbyte – utan modellen", asked, [])
    b.send("stäng av den", "")  # nothing runs now: an ordinary question
    wait(lambda: asked, 3)
    check("inget kör – till Kakan", "TILL KAKAN" in asked)


def two():
    b = fresh()
    b.send("starta moonbyte", "")
    wait(lambda: len(sleepers()) == 1, 3)
    wait(lambda: not b._busy, 2)
    i = answer(b, "visa btop", bash("btop"))
    wait(lambda: len(sleepers()) == 2, 3)
    check("två – båda igång", len(sleepers()), 2)
    b.send("stäng av den", "")
    wait(lambda: not b._busy, 3)
    check("två – vilken?", last(b).startswith("Vilken ska jag stänga av?\n\n1. **Moonbyte**\n2. **btop**"))
    b.send("2", "")
    wait(lambda: len(sleepers()) == 1 and not b._busy, 4)
    check("två – tvåan", (last(b), [r.meta["name"] for r in jobs.runs()]), ("Klart – **btop** är avstängt.", ["Moonbyte"]))
    b.send("stoppa musiken", "")
    wait(lambda: not sleepers() and not b._busy, 4)
    check("musiken – Moonbyte", (last(b), sleepers()), ("Klart – **Moonbyte** är avstängt.", []))
    wait(lambda: card(b, i)["state"] == "stopped", 3)


def voice():
    b = fresh()
    b.send("starta moonbyte", "")
    wait(lambda: len(sleepers()) == 1 and jobs.runs(), 3)
    import desktop
    desktop.players = lambda: []
    check("rösten stoppar musiken", desktop.music("paus"), "Stängde av Moonbyte.")
    check("rösten – tyst", sleepers(), [])
    wait(lambda: not b._jobs, 3)
    check("rösten – kortet", next(s for m in b._display for s in m["segments"] if s["type"] == "command")["state"], "done")


def terminal():
    b = fresh()
    i = answer(b, "svara", bash("read svar < /dev/null; exit 3"))
    check("frågar – Tillåt kvar", (card(b, i)["state"], card(b, i)["terminal"]), ("new", "ask"))
    b.runCommand(i, seg(b, i))
    wait(lambda: card(b, i)["state"] == "done")
    check("i terminalen – felkoden", (card(b, i)["code_result"], "avslutskod 3" in (asked or [""])[0]), (3, True))
    b = fresh()
    jobs.TERMINAL, jobs.OPEN_WAIT, keep = "/bin/false", 1, (jobs.TERMINAL, jobs.OPEN_WAIT)
    i = answer(b, "starta", bash("goblin moonbyte"))
    wait(lambda: card(b, i)["state"] == "done")
    jobs.TERMINAL, jobs.OPEN_WAIT = keep
    check("terminalen öppnas inte – sägs", (card(b, i)["output"].startswith("Terminalfönstret öppnades inte"), len(asked)), (True, 1))
    check("terminalen öppnas inte – kvittot", (gai.goblinai.receipt(b._display, i) or {}).get("state"), "no")


def restarted():
    b = fresh()
    i = answer(b, "starta", bash("goblin moonbyte"))
    wait(lambda: jobs.runs(), 3)
    conv = b._id
    b._run_timer.stop()
    c = fresh()  # Goblin AI started again: its own list is empty
    c.openConversation(conv)
    check("omstart – den kör än", (card(c, i)["state"], len(c._jobs)), ("running", 1))
    c.stopCommand(i, seg(c, i))
    wait(lambda: card(c, i)["state"] == "stopped", 4)
    check("omstart – Stoppa", (card(c, i)["state"], sleepers()), ("stopped", []))
    b._jobs.clear()
    d = json.loads((gai.DATA / f"{conv}.json").read_text())
    next(s for s in d["display"][i]["segments"] if s["type"] == "command").update(state="running")
    (gai.DATA / f"{conv}.json").write_text(json.dumps(d))
    c.openConversation(conv)
    check("omstart – ett vanligt kommando", card(c, i)["state"], "stopped")


try:
    os.chdir(TMP)
    gai.goblinai.cmd_level().set_autorun(True)
    try:
        globals()[sys.argv[1]]()
    except Exception as e:  # noqa: BLE001
        wrong.append(f"{sys.argv[1]}: {type(e).__name__}: {e} (rad {e.__traceback__.tb_next.tb_lineno if e.__traceback__.tb_next else '?'})")
finally:
    jobs.stop(sleepers())
    shutil.rmtree(TMP, ignore_errors=True)
print(f"RESULTAT {total - len(wrong)} {total}")
for line in wrong:
    print(line)
sys.stdout.flush()
os._exit(1 if wrong else 0)
