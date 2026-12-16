#!/usr/bin/env python3
"""Kartuppslagets prov (steg 3 av Kakans ombyggnad, 16 dec 2026) – no model, nothing run: does a question find the
right part of karta.md (knowledge.ranked/pieces), and does felkoll sort the computer questions right? Before 16 Dec
"GoblinRecorder spelar inte in" found the Goblin AI part and "ljudet är borta" the dashboard. Runs in tools/check.py
(and first in the build). A new question the lookup missed = a new line here. Steg 4: omraden.area on the user's kinds
of questions (AREAS), follow-ups included.

    python3 tools/karta-prov.py
"""
import sys
from pathlib import Path

AI = Path(__file__).resolve().parents[1] / "files/system/usr/share/goblincakes/ai"
sys.path.insert(0, str(AI))

import felkoll  # noqa: E402
import knowledge  # noqa: E402
import omraden  # noqa: E402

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


# questions (a follow-up: the questions before it, oldest first) → omraden.area ("" = the whole package as before)
AREAS = [
    (["Hur gick det för Frölunda igår?"], "sport"),
    (["Winnipeg Jets blir svåra att slå, kan du kolla upp vart dom ligger i tabbelen?"], "sport"),
    (["Kan jag få den totala ställningen, inte uppdelat i divisions?"], "sport"),
    (["Varför dog vi på Ula'tek?"], "wow"),
    (["Varför dog vi på Ula'tek?", "Vem tog mest skada?"], "wow"),
    (["Kan du ge mig analys på Altar of Fangs +17?"], "wow"),
    (["Laga mitt WoW-tillägg gear"], "wow"),
    (["Vilken var min senaste Mythic+-nyckel och hur gick den?"], "wow"),
    (["Vem vann damernas individuella i bågskytte vid OS i Paris 2024?"], "natet"),
    (["Är Leo Carlsson skadad?"], "natet"),
    (["vad blir det för väder imorgon i Mjölby?"], "natet"),
    (["Kan du kolla upp när norges huvudstad Oslo grundades åt mig?"], "natet"),
    (["läs hela journalen från igår kväll – när kraschade Discord?"], "datorn"),
    (["Hur mycket plats finns kvar på disken?"], "datorn"),
    (["Vad finns i mappen Bilder?"], "datorn"),
    (["Hej Kakan!"], ""),
    (["spela lite musik"], ""),
    (["Rita en katt"], ""),
    (["uppdatera tilläggen"], ""),
    (["Kom ihåg att jag gillar kaffe"], ""),
    (["Hur funkar en Linux Kernel?"], ""),
    (["/laga"], ""),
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
    for said, want in AREAS:
        msgs = []
        for q in said:
            msgs += [{"role": "user", "content": q}, {"role": "assistant", "content": "…"}]
        got = omraden.area(msgs[:-1])
        if got != want:
            wrong.append(f"\"{said[-1]}\" får området {got or 'som förut'} (ska vara {want or 'som förut'})")
    for line in wrong:
        print("FEL: " + line)
    print(f"kartuppslaget {len(LOOKUP) - sum('→' in w for w in wrong)}/{len(LOOKUP)}, "
          f"sorteringen {len(SORTING) - sum('sorteras' in w for w in wrong)}/{len(SORTING)}, "
          f"områdena {len(AREAS) - sum('området' in w for w in wrong)}/{len(AREAS)}")
    return 1 if wrong else 0


if __name__ == "__main__":
    sys.exit(main())
