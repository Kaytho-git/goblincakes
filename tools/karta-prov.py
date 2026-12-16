#!/usr/bin/env python3
"""Kartuppslagets prov (steg 3 av Kakans ombyggnad, 16 dec 2026) – no model, nothing run: does a question find the
right part of karta.md (knowledge.ranked/pieces), and does felkoll sort the computer questions right? Before 16 Dec
"GoblinRecorder spelar inte in" found the Goblin AI part and "ljudet är borta" the dashboard. Runs in tools/check.py
(and first in the build). A new question the lookup missed = a new line here.

    python3 tools/karta-prov.py
"""
import sys
from pathlib import Path

AI = Path(__file__).resolve().parents[1] / "files/system/usr/share/goblincakes/ai"
sys.path.insert(0, str(AI))

import felkoll  # noqa: E402
import knowledge  # noqa: E402

# question → the part (title start) that must come first
LOOKUP = [
    ("Discord startar inte", "Discord"),
    ("mikrofonen hörs inte i discord", ("Ljud", "Discord")),
    ("uppdateringspilen syns inte", "Toppfältet: uppdateringspilen"),
    ("GoblinRecorder spelar inte in", "GoblinRecorder"),
    ("Spelas nu visar fel låt", "Toppfältet: widgeten Spelas nu"),
    ("musens batteri syns inte i toppfältet", "Toppfältet: widgeten Spelas nu"),
    ("ljudet är borta", "Ljud"),
    ("röstknappen funkar inte", "Din röst"),
    ("Config startar inte", "GOBLINCAKES Config"),
    ("dockan minimerar inte", "Dockan och AppGrid"),
    ("spelet startar inte i steam", "Steam och spel"),
    ("wow-tilläggen uppdateras inte", "GoblinUp"),
    ("goblinamp spelar inte spotify", "GoblinAmp"),
    ("lokala ai:n är långsam", "Lokal AI"),
    ("kvoten syns inte", "Toppfältet: kvot-widgeten"),
    ("fönstren hamnar fel på skärmarna", "Skärmar och fönster"),
    ("vad gör spelläget", "Spelläget"),
    ("Hur felsöker man GOBLINCAKES?", "Allmänt"),
    ("bygget misslyckades", "Byggstatus"),
    ("barnläget släpper inte ut mig", "Barnläge"),
]

# question → felkoll.kind ("" = the old way)
SORTING = [
    ("Hur mår systemet idag? några fel?", "halsa"),
    ("Något fel på min dator idag Kakan?", "halsa"),
    ("Är allt ok med datorn?", "halsa"),
    ("Discord startar inte", "kort_discord"),
    ("Discord kraschar när jag streamar", "kort_discord"),
    ("GoblinRecorder spelar inte in min raid", "kort_recorder"),
    ("varför spelades inte nyckeln in?", "kort_recorder"),
    ("vem tog mest skada i discord?", ""),
    ("Varför dog vi på Ula'tek?", ""),
    ("Spela in en film åt mig", ""),
    ("Har jag något imorgon?", ""),
    ("ljudet är borta", ""),
]


def main():
    parts = knowledge.sections((AI / "karta.md").read_text())
    pieces = knowledge.pieces(parts)
    wrong = []
    for question, want in LOOKUP:
        got = knowledge.ranked(question, pieces)[0][1][3]
        if not got.startswith(want if isinstance(want, tuple) else (want,)):
            wrong.append(f"\"{question}\" → {got} (ska vara {want})")
    for question, want in SORTING:
        got = felkoll.kind(question)
        if got != want:
            wrong.append(f"\"{question}\" sorteras som {got or 'gamla vägen'} (ska vara {want or 'gamla vägen'})")
    for line in wrong:
        print("FEL: " + line)
    print(f"kartuppslaget {len(LOOKUP) - sum('→' in w for w in wrong)}/{len(LOOKUP)}, "
          f"sorteringen {len(SORTING) - sum('sorteras' in w for w in wrong)}/{len(SORTING)}")
    return 1 if wrong else 0


if __name__ == "__main__":
    sys.exit(main())
