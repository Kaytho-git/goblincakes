"""Pusha – the folder menu's push (5 Dec, the user: the quota ran out after Claude's work and the commits could not be
pushed: "ett verktyg i goblin ai där jag kan pusha opushade saker i mina projekt … utan hjälp från dig").

    info(folder) -> {"ahead": n, "branch", "upstream", "commits": [subjects], "dirty": n} ({"ahead": 0} outside Git)
    push(folder) -> {"ok": bool, "text": what happened in plain Swedish, "head": the pushed commit or ""}

The same steps as Claude Code's: `git pull --rebase --autostash`, then `git push`, with no password box (the user's
rule after a box in the children's mode 16 Nov). Never a commit of its own, never --force; a clash in the rebase is
undone (`git rebase --abort`) so all is as before."""
import os
import subprocess
from pathlib import Path

QUIET = {"GIT_TERMINAL_PROMPT": "0", "GIT_ASKPASS": "", "SSH_ASKPASS": "", "LC_ALL": "C"}
GOBLINCAKES = "kaytho-git/goblincakes"   # this repo: Kakan watches the build after the push


def _git(folder, *args, timeout=20):
    env = dict(os.environ, **QUIET)
    try:
        r = subprocess.run(["git", "-C", str(folder), *args], capture_output=True, text=True, timeout=timeout, env=env)
    except subprocess.TimeoutExpired:
        return 124, "", "tog för lång tid"
    except OSError as e:
        return 127, "", str(e)
    return r.returncode, r.stdout.strip(), r.stderr.strip()


def info(folder):
    folder = Path(folder).expanduser()
    if not (folder / ".git").exists():
        return {"ahead": 0}
    code, upstream, _ = _git(folder, "rev-parse", "--abbrev-ref", "--symbolic-full-name", "@{u}", timeout=5)
    _, branch, _ = _git(folder, "branch", "--show-current", timeout=5)
    _, dirty, _ = _git(folder, "status", "--porcelain", "--untracked-files=no", timeout=5)
    if code != 0:
        return {"ahead": 0, "branch": branch, "upstream": "", "commits": [], "dirty": len(dirty.splitlines())}
    _, log, _ = _git(folder, "log", "--format=%s", "@{u}..HEAD", timeout=5)
    commits = [line for line in log.splitlines() if line]
    return {"ahead": len(commits), "branch": branch, "upstream": upstream, "commits": commits,
            "dirty": len(dirty.splitlines())}


def _first(text):
    lines = [line.strip() for line in text.splitlines() if line.strip() and not line.startswith("hint:")]
    return lines[0] if lines else "okänt fel"


def push(folder):
    folder = Path(folder).expanduser()
    before = info(folder)
    if not before.get("upstream"):
        return {"ok": False, "head": "", "text": "Grenen har ingen motsvarighet på GitHub – det får Claude sätta upp."}
    if before["ahead"] == 0:
        return {"ok": True, "head": "", "text": "Inget att pusha – allt finns redan på GitHub."}
    code, out, err = _git(folder, "pull", "--rebase", "--autostash", timeout=90)
    if code != 0:
        _git(folder, "rebase", "--abort", timeout=20)   # as before the pull (no-op when the rebase never started)
        if "conflict" in (out + err).lower():
            return {"ok": False, "head": "", "text": "Krock med något nytt på GitHub – inget är ändrat. Vänta tills Claude kan titta."}
        return {"ok": False, "head": "", "text": "Kunde inte hämta det nya från GitHub: " + _first(err or out)}
    after = info(folder)
    code, out, err = _git(folder, "push", timeout=90)
    if code != 0:
        return {"ok": False, "head": "", "text": "Pushen gick inte: " + _first(err or out)}
    _, head, _ = _git(folder, "rev-parse", "HEAD", timeout=5)
    n = after.get("ahead") or before["ahead"]
    return {"ok": True, "head": head,
            "text": f"Pushat {n} commit{'s' if n != 1 else ''} till {before['upstream']}."}


def is_goblincakes(folder):
    _, url, _ = _git(Path(folder).expanduser(), "remote", "get-url", "origin", timeout=5)
    return GOBLINCAKES in url.lower()
