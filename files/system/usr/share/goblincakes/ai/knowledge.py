"""Goblin AI's ```goblincakes tool (point 11 of Kakan's plan, 25 Oct): how GOBLINCAKES' parts hang together, so the
AI troubleshoots from facts instead of guessing (the first test: the mouse battery was gone from the top bar and
it looked for a service that never existed, never reading the widget). The user's choice: the map shipped with
the image (karta.md, written for the AI) – and on a computer with the repo also its notes (docs/anteckningar.md),
CLAUDE.md, plus the news. Only reads.

Steg 3 of Kakan's rebuild (16 Dec 2026): the lookup always gave ~10 000 characters, cut in the middle – "GoblinRecorder
spelar inte in" got the 29 KB Goblin AI part ("goblinrecorder" and "goblinai" were both the stem "goblin"), "ljudet är
borta" the dashboard ("ljudet" never met "ljud"). Now: whole words with Swedish endings taken off, met by prefix
(`norm`, `hits`); the big parts in pieces of whole bullets (`pieces`); a piece wins on its title/Ord words, ties on
size, not on where it stands in the file; nothing is cut in the middle (a part that doesn't fit is left out); the known
solutions that fit come first; the troubleshooting part only for a fault question. Tried: tools/karta-prov.py (in
tools/check.py)."""

import os
import re
import subprocess
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
KARTA = HERE / "karta.md"
NEWS = HERE.parent / "nyheter.txt"
CACHE = Path(os.environ.get("XDG_CACHE_HOME", Path.home() / ".cache")) / "goblincakes/repo-path"
GENERAL = "Allmänt"  # the map's troubleshooting part: along with fault questions
REPO_CHUNK = 1800  # characters per piece of the notes (their lines are long)
LIMIT = 6000  # characters to the AI – whole parts only (10 000 cut in the middle before 16 Dec)
PIECE = 3000  # a part bigger than this is looked up in pieces of whole bullets
ENDINGS = ("arnas", "ernas", "ornas", "arna", "erna", "orna", "ande", "ende", "heten", "ens", "ets", "het", "are", "ast",
           "en", "et", "er", "ar", "or", "na", "an", "de", "te", "s", "a", "e")

STOP = {"och", "att", "det", "som", "för", "med", "har", "inte", "den", "jag", "min", "mitt", "mina", "kan", "du",
        "är", "på", "en", "ett", "av", "till", "om", "vad", "hur", "var", "när", "nu", "längre", "syns", "funkar",
        "fungerar", "kolla", "fixa", "varför", "ska", "the", "goblincakes", "gör", "vill", "får", "efter", "från"}


def stems(text):
    """The words of a text as short stems ("toppfältet" and "toppfält" meet), without the small words."""
    out = set()
    for w in re.findall(r"[a-zåäöé0-9+#'.-]{3,}", text.lower()):
        w = w.strip(".-'")
        if len(w) >= 3 and w not in STOP:
            out.add(w[:6])
    return out


def sections(text):
    """The map's parts: [(title, keywords, body)]."""
    out = []
    for part in re.split(r"^## ", text, flags=re.M)[1:]:
        title, _, body = part.partition("\n")
        m = re.search(r"^Ord:\s*(.*)$", body, re.M)
        out.append((title.strip(), m.group(1) if m else "", body.strip()))
    return out


CHECK_TIMEOUT = 10
OWN_PATH = re.compile(r"(?:/usr/libexec/goblincakes-[\w.-]+|/usr/bin/goblin[\w.-]*|/usr/share/goblincakes/[\w./-]+)")


def run_checks(body):
    """The part's `Kontroll:` commands run now (only ones cmdlevel calls reading), with their output – and every
    GOBLINCAKES path in it that doesn't exist marked (25 Oct: gemma4 skipped "compare the path in the widget's
    code" and suggested a restart; a check that is always run doesn't get skipped)."""
    import cmdlevel  # noqa: PLC0415 – next to this file
    out = []
    for cmd in re.findall(r"^Kontroll:\s*`(.+)`\s*$", body, re.M):
        if cmdlevel.level(cmd)[0] != "read":
            continue
        try:
            proc = subprocess.run(["bash", "-c", cmd], capture_output=True, text=True, timeout=CHECK_TIMEOUT)
            text = (proc.stdout + proc.stderr).strip() or "(inget)"
        except (OSError, subprocess.TimeoutExpired) as e:
            text = f"(gick inte: {e})"
        text = text.replace(str(Path.home()), "~")
        missing = sorted({p.rstrip(".,:;\"'") for p in OWN_PATH.findall(text)
                          if not Path(p.rstrip(".,:;\"'")).exists()})
        if len(text) > 1500:
            text = text[:1500] + "…"
        out.append(f"$ {cmd}\n{text}" + "".join(f"\nFINNS INTE: {m}" for m in missing))
    return out


def norm(word):
    """A word without its Swedish ending ("ljudet" → "ljud", "inspelningar" → "inspelning") – one ending, ≥ 4 left."""
    for end in ENDINGS:
        if word.endswith(end) and len(word) - len(end) >= 4:
            return word[:-len(end)]
    return word


# Fault words say that something is wrong, not where – the lookup leaves them out (felkoll.FAULT decides the
# troubleshooting part)
FAULT_WORDS = {"fel", "felet", "felen", "startar", "startade", "öppnas", "visar", "problem", "problemet", "trasig",
               "trasigt", "borta", "slutat", "längre", "igen", "några", "något", "idag", "kraschar", "strular", "hänger"}


def words_of(text):
    return {norm(w.strip(".-'")) for w in re.findall(r"[a-zåäöé0-9+#'.-]{3,}", text.lower())
            if len(w.strip(".-'")) >= 3 and w.strip(".-'") not in STOP and w.strip(".-'") not in FAULT_WORDS}


def phrase_bonus(query, title, keywords):
    """6 for each phrase of two or more words from Ord (or the title after its colon) that is in the question:
    "spelas nu", "spel startar inte"."""
    q = " ".join(re.findall(r"[a-zåäöé0-9+#]+", query.lower()))
    phrases = [k.strip().lower() for k in keywords.split(",")] + [title.split(":", 1)[-1].strip().lower()]
    return sum(6 for k in set(phrases) if " " in k and re.search(r"(?<!\w)" + re.escape(k) + r"(?!\w)", q))


def hits(word, words):
    """The word is among the words – the same, a longer form of it ("spel" meets "spelläget"), or it with a few more
    letters ("ljudet" meets "ljud"); "goblinrecorder" never meets "goblin" or "goblinamp", "uppdateringspil" not
    "uppdatera"."""
    if word in words:
        return True
    return len(word) >= 4 and any(len(w) >= 4 and (w.startswith(word) or (word.startswith(w) and len(word) - len(w) <= 2))
                                  for w in words)


def ranked(query, items):
    """[((points, title points), piece)] best first. A word in the title/Ord gives 3, in the text 1 – times how rare
    it is among the pieces (16 Dec: "spel" is in many, "discord" in few), +2 when it is a word of the title itself.
    Ties: more title points, then the earlier piece of a big part (del 1 has its basics), then the smaller."""
    import math  # noqa: PLC0415
    q = words_of(query)
    seen = [(words_of(p[0]), words_of(p[0]) | words_of(p[1]), words_of(p[2])) for p in items]
    n = max(1, len(items))
    out = []
    weight = {}
    for w in q:
        df_head = sum(1 for _, head, _ in seen if hits(w, head)) or n
        df_text = sum(1 for _, head, text in seen if hits(w, head) or hits(w, text)) or n
        weight[w] = (1 + math.log(n / df_head), 1 + math.log(n / df_text))
    for (title, head, text), p in zip(seen, items):
        top = sum(3 * weight[w][0] + (2 if hits(w, title) else 0) for w in q if hits(w, head)) + phrase_bonus(query, p[0], p[1])
        rest = sum(weight[w][1] for w in q if not hits(w, head) and hits(w, text))
        out.append(((round(top + rest, 2), round(top, 2)), p))
    def nr(p):
        m = re.search(r"\(del (\d+) av \d+\)$", p[0])
        return int(m.group(1)) if m else 1
    return sorted(out, key=lambda r: (-r[0][0], -r[0][1], nr(r[1]), len(r[1][2])))


def pieces(parts):
    """The parts to rank: a small one whole, a big one in pieces of whole bullets ("- " lines with what follows them),
    each piece with the part's title and Ord. [(title, keywords, body, part's title, part's body)]"""
    out = []
    for title, keywords, body in parts:
        text = re.sub(r"^(?:Ord|Kontroll):.*\n?", "", body, flags=re.M).strip()
        if len(text) <= PIECE:
            out.append((title, keywords, text, title, body))
            continue
        chunks, current = [], ""
        for bullet in re.split(r"\n(?=- )", text):
            if current and len(current) + len(bullet) > PIECE:
                chunks.append(current)
                current = ""
            current = (current + "\n" + bullet).strip()
        if current:
            chunks.append(current)
        for n, chunk in enumerate(chunks, 1):
            out.append((f"{title} (del {n} av {len(chunks)})", keywords, chunk, title, body))
    return out


def find_repo():
    """A clone of the GOBLINCAKES repo on this computer (its docs/anteckningar.md), or None. Found once, remembered."""
    def ok(p):
        return p and (p / "docs/anteckningar.md").is_file() and (p / "recipes").is_dir()
    env = os.environ.get("GOBLINCAKES_REPO")
    if env and ok(Path(env)):
        return Path(env)
    try:
        cached = Path(CACHE.read_text().strip())
        if ok(cached):
            return cached
    except OSError:
        pass
    user = os.environ.get("USER", "")
    roots = [Path.home()] + sorted(Path(f"/run/media/{user}").glob("*"))
    for root in roots:
        for depth in range(1, 5):
            for p in root.glob("/".join(["*"] * (depth - 1) + ["goblincakes"])):
                if ok(p):
                    try:
                        CACHE.parent.mkdir(parents=True, exist_ok=True)
                        CACHE.write_text(str(p))
                    except OSError:
                        pass
                    return p
    return None


def repo_pieces(repo, query, count=3):
    """The best-matching lines of the repo's notes and CLAUDE.md, each cut around where the words are."""
    q = stems(query)
    if not q:
        return []
    found = []
    for name in ("docs/anteckningar.md", "CLAUDE.md"):
        try:
            lines = (repo / name).read_text().splitlines()
        except OSError:
            continue
        heading = ""
        for line in lines:
            if line.startswith("#"):
                heading = line.lstrip("# ").strip()
                continue
            if len(line) < 40:
                continue
            s = stems(line)
            points = len(q & s)
            if points >= max(2, min(len(q), 3) - 1):
                found.append((points, name, heading, line))
    found.sort(key=lambda f: -f[0])
    out = []
    for _, name, heading, line in found[:count]:
        if len(line) > REPO_CHUNK:  # the notes' lines are whole stories: the part around the first word
            low = line.lower()
            at = min((low.find(w) for w in q if low.find(w) >= 0), default=0)
            start = max(0, at - REPO_CHUNK // 3)
            line = ("…" if start else "") + line[start:start + REPO_CHUNK] + "…"
        out.append(f"[{name}{' – ' + heading if heading else ''}]\n{line.strip()}")
    return out


def news_lines(query, count=4):
    q = stems(query)
    try:
        lines = NEWS.read_text().splitlines()
    except OSError:
        return []
    hits = [(len(q & stems(line)), line) for line in lines if line.strip()]
    hits = [h for h in hits if h[0] >= 2]
    hits.sort(key=lambda h: -h[0])
    return [line for _, line in hits[:count]]


def lookup(query):
    """The tool's answer: the known solutions that fit, the map's best piece (+ the next if nearly as good, + the
    troubleshooting part for a fault), the repo's notes, the news – whole parts, at most LIMIT characters."""
    query = (query or "").strip()
    try:
        parts = sections(KARTA.read_text())
    except OSError:
        return "Kartan över GOBLINCAKES finns inte här (" + str(KARTA) + ")."
    good = [(s, p) for s, p in ranked(query, pieces(parts)) if s[0] > 0]
    out = ["Kartan över GOBLINCAKES (fakta om systemet – följ den):"]
    if not good:
        out.append("Ingen del passade orden \"" + query + "\". Delarna: " + ", ".join(p[0] for p in parts) + ".")
    try:
        sys.path.insert(0, str(HERE))
        import felkoll  # noqa: PLC0415
        fault = bool(felkoll.FAULT.search(query))
        known = felkoll.known_before(query)
    except Exception:  # noqa: BLE001
        fault, known = False, ""
    wanted = []
    if good:
        (best_score, _), best = good[0]
        checks = run_checks(best[4])
        wanted.append(f"## {best[0]}\n{best[2]}" + (f"\n\nKontrollerat nu ({best[3]}):\n" + "\n\n".join(checks)
                                                    if checks else ""))
        if known:
            wanted.append(known)
        for (points, _), p in good[1:3]:
            if points * 10 >= best_score * 6 and p[0] != best[0]:
                wanted.append(f"## {p[0]}\n{p[2]}")
    elif known:
        wanted.append(known)
    general = next((p for p in parts if p[0].startswith(GENERAL)), None)
    if general and (fault or not good) and not (good and good[0][1][3] == general[0]):
        wanted.append(f"## {general[0]}\n" + re.sub(r"^(?:Ord|Kontroll):.*\n?", "", general[2], flags=re.M).strip())
    repo = find_repo()
    if repo:
        for piece in repo_pieces(repo, query):
            wanted.append(f"Ur projektets egna anteckningar i {repo} (detaljer om hur det byggdes – koden kan ha ändrats "
                          "sedan, kontrollera mot filerna):\n" + piece)
    news = news_lines(query)
    if news:
        wanted.append("Ur nyheterna (vad som ändrats och när):\n" + "\n".join(news))
    size = len("\n\n".join(out))
    left_out = 0
    for part in wanted:
        if size + 2 + len(part) <= LIMIT - 120:  # room for the line about what was left out
            out.append(part)
            size += 2 + len(part)
        else:
            left_out += 1
    if left_out:
        out.append(f"({left_out} del{'ar' if left_out > 1 else ''} till passade men fick inte plats – fråga mer exakt "
                   "för dem.)")
    return "\n\n".join(out)


if __name__ == "__main__":
    import sys
    print(lookup(" ".join(sys.argv[1:])))
