#!/usr/bin/python3
"""Kodkartan (21 dec): where a function is and who uses it, read from the files each time (nothing saved, no AI).

    python3 tools/kodkarta.py finn <namn>      file, first–last line, signature (part of a name works too)
    python3 tools/kodkarta.py anvands <namn>   who uses it: file, line, the function around it
    python3 tools/kodkarta.py fil <fil>        a file's table of contents
    python3 tools/kodkarta.py paverkas         the functions changed since the last commit, and who uses them

Python (ast), QML, JavaScript, shell and Godot. `backend.x` in a window's QML is tied to the program that opens
that window. Built by reading words, not by running: a name built at run time (getattr, a string) isn't seen.
"""
import ast
import re
import subprocess
import sys
from collections import namedtuple
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
Sym = namedtuple("Sym", "name kind file start end sig owner")
SUFFIX = {".py": "py", ".qml": "qml", ".js": "js", ".sh": "sh", ".gd": "gd"}
MAX_USES = 60
WINDOWS = "files/system/usr/share/goblincakes/"
QML_DEF = re.compile(r"^\s*(?:(?:async\s+)?(function)\s+(\w+)|(signal)\s+(\w+)|(component)\s+(\w+)\s*:|"
                     r"(?:(?:default|readonly|required)\s+)*(property)\s+[\w.<>]+\s+(\w+)|(id)\s*:\s*(\w+))")
SH_DEF = re.compile(r"^\s*(?:function\s+)?([\w-]+)\s*\(\)\s*[{(]?")
GD_DEF = re.compile(r"^(?:static\s+)?(func|class|signal|var|const)\s+(\w+)|^@\w+(?:\([^)]*\))?\s+(var)\s+(\w+)")


def load():
    """{path: (language, text)} of the repo's code, new files included."""
    out = subprocess.run(["git", "-C", str(ROOT), "ls-files", "-z", "-co", "--exclude-standard"],
                         capture_output=True, text=True, check=True).stdout
    found = {}
    for name in sorted(set(out.split("\0")) - {""}):
        p = ROOT / name
        if p.is_symlink() or not p.is_file():
            continue
        lang = SUFFIX.get(p.suffix)
        if not lang:
            if p.suffix:
                continue
            with p.open("rb") as f:
                first = f.readline(120)
            if not first.startswith(b"#!"):
                continue
            lang = "py" if b"python" in first else "sh" if re.search(rb"\b(?:ba|z)?sh\b", first) else None
            if not lang:
                continue
        found[name] = (lang, p.read_text(encoding="utf-8", errors="replace"))
    return found


def py_symbols(name, text):
    """(symbols, the lines that are only docstrings)"""
    tree = ast.parse(text)
    lines, syms, docs = text.split("\n"), [], set()

    def walk(body, owner):
        for n in body:
            if isinstance(n, ast.Expr) and isinstance(n.value, ast.Constant) and isinstance(n.value.value, str):
                docs.update(range(n.lineno, n.end_lineno + 1))
            elif isinstance(n, (ast.FunctionDef, ast.AsyncFunctionDef, ast.ClassDef)):
                kind = "class" if isinstance(n, ast.ClassDef) else "def"
                start = min([n.lineno] + [d.lineno for d in n.decorator_list])
                deco = " ".join(lines[d.lineno - 1].strip() for d in n.decorator_list)
                doc = (ast.get_docstring(n) or "").split("\n")[0][:110]
                sig = lines[n.lineno - 1].strip() + (f"   {deco}" if deco else "") + (f"   – {doc}" if doc else "")
                syms.append(Sym(n.name, kind, name, start, n.end_lineno, sig, owner))
                walk(n.body, f"{owner}.{n.name}" if owner else n.name)
            elif isinstance(n, (ast.Assign, ast.AnnAssign)):
                if owner and not any(s.kind == "class" and s.name == owner.split(".")[-1] for s in syms):
                    continue   # a function's own variables
                for t in n.targets if isinstance(n, ast.Assign) else [n.target]:
                    if isinstance(t, ast.Name):
                        syms.append(Sym(t.id, "värde", name, n.lineno, n.end_lineno,
                                        lines[n.lineno - 1].strip()[:110], owner))
            else:
                for part in ("body", "orelse", "finalbody"):
                    walk(getattr(n, part, []) or [], owner)
                for h in getattr(n, "handlers", []):
                    walk(h.body, owner)
    walk(tree.body, "")
    return syms, docs


def blank(text):
    """QML/JS with strings and comments as spaces, so only real braces count (same length, same lines)."""
    pattern = (r"//[^\n]*|/\*.*?\*/|\"(?:\\.|[^\"\\\n])*\"|'(?:\\.|[^'\\\n])*'|`(?:\\.|[^`\\])*`|"
               r"(?<=[(,=:!&|?])(\s*)/(?![/*])(?:\\.|\[(?:\\.|[^\]\\\n])*\]|[^/\\\n\[])+/")
    return re.sub(pattern, lambda m: re.sub(r"[^\n]", " ", m.group()), text, flags=re.S)


def brace_end(clean, line):
    """The line where the block that opens on `line` (or the next) closes; `line` when there's none."""
    depth = 0
    for i in range(line - 1, len(clean)):
        for c in clean[i]:
            if c == "{":
                depth += 1
            elif c == "}":
                depth -= 1
                if depth == 0:
                    return i + 1
        if depth <= 0 and i > line - 1:
            return line
    return line


def other_symbols(name, lang, text):
    lines, syms = text.split("\n"), []
    clean = blank(text).split("\n") if lang in ("qml", "js") else lines
    for no, line in enumerate(clean, 1):
        if lang in ("qml", "js"):
            m = QML_DEF.match(line)
            if not m:
                continue
            kind, sym = [g for g in m.groups() if g]
            if lang == "js" and kind != "function":
                continue
            end = brace_end(clean, no) if kind in ("function", "component") else no
        elif lang == "sh":
            m = SH_DEF.match(line)
            if not m:
                continue
            kind, sym, end = "function", m.group(1), no
            pad = re.match(r"\s*", line).group()
            if not re.search(r"[})]\s*(?:#.*)?$", line[m.end():]):
                end = next((i for i in range(no + 1, len(lines) + 1)
                            if re.match(re.escape(pad) + r"[})]", lines[i - 1])), no)
        else:
            m = GD_DEF.match(line)
            if not m:
                continue
            kind, sym = [g for g in m.groups() if g]
            end = no
            if kind in ("func", "class"):
                for i in range(no + 1, len(lines) + 1):
                    if lines[i - 1].strip() and not lines[i - 1][0].isspace():
                        break
                    end = i if lines[i - 1].strip() else end
        syms.append(Sym(sym, kind, name, no, end, lines[no - 1].strip()[:130], ""))
    return syms


class Map:
    def __init__(self):
        self.files, self.cache = load(), {}

    def of(self, name):
        """(symbols, docstring lines) of one file"""
        if name not in self.cache:
            lang, text = self.files[name]
            try:
                self.cache[name] = py_symbols(name, text) if lang == "py" else (other_symbols(name, lang, text), set())
            except (SyntaxError, ValueError) as e:
                print(f"Obs: {name} gick inte att läsa ({e}) – hoppas över.", file=sys.stderr)
                self.cache[name] = ([], set())
        return self.cache[name]

    def defs(self, word):
        found = [s for f, (_, text) in self.files.items() if word in text for s in self.of(f)[0] if s.name == word]
        return found + [Sym(word, "fil", f, 1, text.count("\n") + 1, "QML-del", "") for f, (lang, text)
                        in self.files.items() if lang == "qml" and Path(f).stem == word]

    def around(self, name, line):
        """The innermost function/class around a line."""
        inside = [s for s in self.of(name)[0] if s.start <= line <= s.end and s.end > s.start and s.kind != "värde"]
        best = max(inside, key=lambda s: s.start, default=None)
        return (f"{best.owner}.{best.name}" if best.owner else best.name) if best else ""

    def programs(self, qml):
        """The Python files behind a QML file: its folder's, and the programs that open a window from it."""
        if not qml.startswith(WINDOWS):
            return set()
        folder = qml[len(WINDOWS):].split("/")[0]
        path = re.compile(rf"goblincakes/{re.escape(folder)}\b|/ \"{re.escape(folder)}\"")
        return {f for f, (lang, text) in self.files.items() if lang == "py" and
                (f.startswith(f"{WINDOWS}{folder}/") or ("setContextProperty(" in text and path.search(text)))}

    def reaches(self, sym, user, line):
        """Can this line in `user` mean this definition (when the name is defined in more than one place)?"""
        if user == sym.file:
            return True
        dotted = re.search(rf"\.\s*{re.escape(sym.name)}\b", line)
        lang, own = self.files[user][0], self.files[sym.file][0]
        if own == "py" and lang == "qml":
            return bool(dotted) and sym.file in self.programs(user)
        if own == "py" and lang == "py":
            stem = re.escape(Path(sym.file).stem)
            return bool(re.search(rf"\bimport\b[^\n]*\b{stem}\b|\bfrom\s+[\w.]*\b{stem}\s+import\b", self.files[user][1]))
        if own == "qml" and lang == "qml":
            return Path(user).parent == Path(sym.file).parent or (sym.kind == "fil" and "/qml/" in sym.file)
        return False

    def uses(self, word, defs):
        """([(file, line, text)] that mean one of defs, how many with the same name that seem to be another's)"""
        pattern = re.compile(rf"(?<![\w-]){re.escape(word)}(?![\w-])" if "-" in word else rf"\b{re.escape(word)}\b")
        every = self.defs(word)
        at = set()   # the definitions' own lines (a decorated function's `def` isn't its first line)
        for s in every:
            rows = self.files[s.file][1].split("\n")
            own = re.compile(rf"\b(?:def|class)\s+{re.escape(word)}\b")
            if s.kind != "fil":
                at.add((s.file, next((n for n in range(s.start, s.end + 1) if own.search(rows[n - 1])), s.start)))
        found, others = [], 0
        for f, (lang, text) in self.files.items():
            if word not in text:
                continue
            docs = self.of(f)[1]
            for no, line in enumerate(text.split("\n"), 1):
                if word not in line or (f, no) in at or no in docs:
                    continue
                code = re.sub(r"(?:^|\s)//.*" if lang in ("qml", "js") else r"(?:^|\s)#\s.*", "", line)
                if not pattern.search(code):
                    continue
                if len(every) > 1 and not any(self.reaches(s, f, line) for s in defs):
                    others += 1
                    continue
                found.append((f, no, line.strip()))
        return found, others


def short(text, n=120):
    return text if len(text) <= n else text[:n - 1] + "…"


def show(s):
    owner = f"{s.owner}." if s.owner else ""
    print(f"{s.file}:{s.start}-{s.end}  {s.kind} {owner}{s.name}\n    {short(s.sig, 220)}")


def pick(m, arg):
    """`namn`, `Klass.namn` or `fil:namn` → its definitions."""
    where, _, word = arg.rpartition(":")
    owner, _, word = word.rpartition(".")
    word = word.removesuffix("()")
    defs = [s for s in m.defs(word) if where in s.file]
    return word, [s for s in defs if s.owner.split(".")[-1] == owner] or defs


def cmd_finn(m, arg):
    word, defs = pick(m, arg)
    if defs:
        for s in defs[:25]:
            show(s)
        if len(defs) > 25:
            print(f"… och {len(defs) - 25} till (smalna av: fil:namn)")
        return 0
    near = [s for f, (_, text) in m.files.items() if word.lower() in text.lower()
            for s in m.of(f)[0] if word.lower() in s.name.lower()]
    if not near:
        print(f"Inget i koden heter {word}.")
        return 1
    print(f"Inget heter exakt {word}. Liknande ({len(near)}):")
    for s in near[:25]:
        print(f"{s.file}:{s.start}-{s.end}  {s.kind} {s.name}")
    return 0


def print_uses(m, word, defs, limit=MAX_USES):
    found, others = m.uses(word, defs)
    last = None
    for f, no, line in found[:limit]:
        if f != last:
            print(f"  {f}")
            last = f
        inside = m.around(f, no)
        print(f"    {no}{f'  i {inside}' if inside else ''}: {short(line)}")
    if len(found) > limit:
        print(f"  … och {len(found) - limit} till")
    if not found:
        print("  ingen hittad (kan ändå anropas via en sträng eller utifrån)")
    if others:
        print(f"  ({others} rader till har samma namn men verkar höra till något annat)")


def cmd_anvands(m, arg):
    word, defs = pick(m, arg)
    if not defs:
        return cmd_finn(m, arg)
    print("Finns i:")
    for s in defs[:10]:
        print(f"  {s.file}:{s.start}-{s.end}  {s.kind}")
    print("Används av:")
    print_uses(m, word, defs)
    return 0


def cmd_fil(m, arg):
    names = [f for f in m.files if f == arg] or [f for f in m.files if f.endswith("/" + arg)] \
        or [f for f in m.files if arg in f]
    if len(names) != 1:
        print("Vilken fil?" if names else f"Ingen kodfil heter {arg}.", *names[:20], sep="\n  ")
        return 1
    syms = [s for s in m.of(names[0])[0] if s.kind in ("def", "class", "function", "func", "component", "signal")]
    print(f"{names[0]} – {m.files[names[0]][1].count(chr(10))} rader, {len(syms)} delar")
    for s in sorted(syms, key=lambda s: s.start):
        print(f"{'  ' * (s.owner.count('.') + 1 if s.owner else 0)}{s.start}-{s.end} {s.kind} {s.name}")
    return 0


def cmd_paverkas(m):
    diff = subprocess.run(["git", "-C", str(ROOT), "-c", "core.quotePath=false", "diff", "HEAD", "-U0", "--no-ext-diff",
                           "--src-prefix=a/", "--dst-prefix=b/"], capture_output=True, text=True, check=True).stdout
    changed, name = {}, None
    for line in diff.split("\n"):
        if line.startswith("+++ "):
            name = line[6:].rstrip("\t") if line.startswith("+++ b/") else None
        elif name in m.files and (h := re.match(r"@@ -\S+ \+(\d+)(?:,(\d+))? @@", line)):
            first, count = int(h[1]), int(h[2] or 1)
            changed.setdefault(name, set()).update(range(first, first + max(count, 1)))
    if not changed:
        print("Ingen ändrad kod sedan senaste commit (nya filer som inte lagts till räknas inte).")
        return 0
    for f, rows in changed.items():
        hit = [s for s in m.of(f)[0] if s.kind not in ("id", "class") and rows & set(range(s.start, s.end + 1))]
        print(f"{f}: {len(hit)} ändrade delar")
        for s in hit:
            print(f" {s.name} ({s.start}-{s.end}) används av:")
            print_uses(m, s.name, [s], 12)
    return 0


def main(argv):
    if argv == ["paverkas"]:
        return cmd_paverkas(Map())
    commands = {"finn": cmd_finn, "anvands": cmd_anvands, "fil": cmd_fil}
    if len(argv) != 2 or argv[0] not in commands:
        print(__doc__.strip())
        return 2
    return commands[argv[0]](Map(), argv[1])


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
