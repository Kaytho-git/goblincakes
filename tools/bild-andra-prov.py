#!/usr/bin/python3
"""Prov (23 dec): ändra en befintlig bild lokalt med FLUX.2 klein (sd-cli -r). Kör: /usr/bin/python3 tools/bild-andra-prov.py
Planen: grep "Kakan ändrar samma bild" i docs/anteckningar.md. Originalet rörs inte."""
import os, subprocess as sp, sys, time
from importlib.machinery import SourceFileLoader
from pathlib import Path
from PySide6.QtGui import QImage
import importlib.util as u
sys.dont_write_bytecode = True
l = SourceFileLoader("gbild", os.environ.get("HJ", "/usr/libexec/goblincakes-image"))
B = u.module_from_spec(u.spec_from_loader("gbild", l)); l.exec_module(B)
d = B.load()
m = next((x for x in ("flux2-klein-9b", "flux2-klein-4b") if B.model_ready(x, d)), None)
if not m: sys.exit("FLUX.2 klein är inte hämtad – hämta den först.")
if B.game_running(): sys.exit("Ett spel kör – stäng det först.")
def ask(*a): return sp.run(["kdialog", *a], capture_output=True, text=True).stdout.strip()
src = ask("--title", "Välj bilden som ska ändras", "--getopenfilename", str(Path.home()), "Bilder (*.png *.jpg *.jpeg *.webp)")
if not src: sys.exit("Ingen bild vald.")
txt = ask("--title", "Vad ska ändras? (engelska)", "--inputbox", "Skriv bara ändringen:", "Give him a red hat. Keep everything else exactly the same.")
if not txt: sys.exit("Ingen ändring skriven.")
q = QImage(src)
if q.isNull(): sys.exit("Bilden gick inte att läsa.")
k = min(1, (1048576 / (q.width() * q.height())) ** .5)
w, h = (max(16, round(x * k / 16) * 16) for x in (q.width(), q.height()))
s = Path(src); out = s.with_name(f"{s.stem} ändrad {time.strftime('%H.%M.%S')}.png")
tmp = Path(os.environ.get("XDG_RUNTIME_DIR", "/tmp")) / "goblin-prov.png"; q.save(str(tmp))
if B.O: B.O.unload()
f = [str(B.base(d) / "models" / B.local_name(x[1])) for x in B.model_files(m, d)]
print("Ändrar med", B.MODELS[m]["name"], f"{w}x{h} …", flush=True); t = time.time()
r = sp.run([str(B.cli(d)), "--diffusion-model", f[0], "--llm", f[1], "--vae", f[2], "-r", str(tmp), "-p", txt,
  "--cfg-scale", "1.0", "--steps", "4", "-W", str(w), "-H", str(h), "-s", "42", "-o", str(out)],
  env=dict(os.environ, LD_LIBRARY_PATH=str(B.cli(d).parent)))
tmp.unlink(missing_ok=True)
if r.returncode or not out.is_file(): sys.exit("Det gick inte – kopiera raderna ovan till Claude.")
print(f"Klart på {time.time() - t:.0f} s: {out}"); sp.run(["xdg-open", str(out)])
