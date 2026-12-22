#!/usr/bin/python3
"""Områdena – steg 4 av Kakans ombyggnad (16 dec 2026).

Every question that wasn't sorted out by steg 1–3 got the same package: the whole instruction (~24 800 characters –
the goblin commands, how to write scripts, the computer's facts) and 39 functions (~26 500 characters), ~15 000
tokens, whether it was about Frölunda, the weather or a wipe on Ula'tek. Small models pick tools worse the more they
get. Now the code sorts the question into an area first (patterns, 0 s) and the local AI gets a short instruction –
a shared core (who she is, how to answer, never guess, the memory) and the area's own part – and only the area's
tools. The user's choices (16 Dec): all four areas at once, an unsure question goes as before (the whole package).

    area(messages)         → "wow" | "sport" | "natet" | "datorn" | "" (= unsure: as before)
    prompt(area)           → the area's instruction (the same every time – Ollama reuses what it read)
    TOOLS[area]            → the tool words (tools_for's keys) the area keeps

A question that matches more than one area, or none, is unsure. A short follow-up ("vem tog mest skada?") without
an area of its own takes the area of the user's question before. The cloud services, projects with their own
instruction, /commands and pictures are never sorted (goblinai.ask decides). Tried: tools/karta-prov.py (the
sorting, no model) and tools/kakan-prov.py (the information questions).
"""
import re
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))

NAMES = {"wow": "WoW", "sport": "sport", "natet": "nätet", "datorn": "datorn"}

PATTERNS = {
    "wow": re.compile(r"warcraft ?logs|\bwcl\b|\bpull(?:en|ar|arna|s)?\b|\bwipe\w*|\bbossen?\b|\bbossar\w*|"
                      r"\bdog (?:vi|jag|du|han|hon|hen)\b|\bdps\b|\bhps\b|\bparse\w*|\bnyckel(?:n|ns)?\b|\bnycklar\w*|"
                      r"\bm\+|\bmythic\b|\braid\w*|\btillägg\w*|\baddons?\b|\.lua\b|\.toc\b|\bbugsack\b|\blua-?fel\b|"
                      r"\bwow ?stats\b|\bspelade jag wow\b|\bwow senast\b|\b(?:analys|analysera)\b.{0,40}\+\d{1,2}\b|"
                      r"\btog mest skada\b|\bmest (?:dps|healing|skada)\b|\binterrupt\w*|\bkicks?\b", re.I),
    "sport": re.compile(r"\bnhl\b|\bshl\b|\bnba\b|\bnfl\b|\bmlb\b|\ballsvensk\w*|\bpremier league\b|\bla liga\b|"
                        r"\bserie a\b|\bbundesliga\b|\bchampions league\b|\btabell\w*|\btabbel\w*|\bställning\w*|"
                        r"\bfrölunda\b|\bducks\b|\bjets\b|\bhockey\w*|\bfotboll\w*|\bnästa match\b|"
                        r"\b(?:senaste|förra|gårdagens) match(?:en)?\b|\bvann (?:de|vi|dom) (?:igår|matchen)\b", re.I),
    "natet": re.compile(r"\bsök (?:upp|på nätet)\b|\bkolla upp\b|\bvem (?:vann|var|är|uppfann|skrev)\b|"
                        r"\bnär (?:grundades|föddes|dog|hände|byggdes|gick|startade|kom)\b|\bnyheter\w*|\bwikipedia\b|"
                        r"\bvad hände\b|\bskadad\b|\bvärldsrekord\w*|\bolympi\w*|\b(?:os|vm|em) i\b|\bväder\w*|"
                        r"\bhuvudstad\w*|\bhur många (?:invånare|bor)\b|\bvad kostar\b|\bpriset på\b", re.I),
    "datorn": re.compile(r"\bfil(?:en|er|erna)?\b|\bmapp(?:en|ar|arna)?\b|\bloggen\b|\bloggar(?:na)?\b|\bjournal\w*|"
                         r"\btjänst(?:en|er|erna)?\b|\bkrasch\w*|\bdisk(?:en|ar|arna)?\b|\bplats kvar\b|\butrymme\b|"
                         r"\bgoblincakes\b|\bconfig\b|\bdashboard\w*|\bwidget\w*|\btoppfält\w*|\bbygg(?:et|en|status)\b|"
                         r"\bflatpak\w*|\bterminal\w*|\bdatorn\b|\bsystemet\b|\blagg\w*|\bfps\b|\bgrafikkort\w*|"
                         r"\bdrivrutin\w*|\bollama\b", re.I),
}
# The desktop, the memory, pictures and the calendar: the whole package as before (their tools are spread out)
NOT_SORTED = re.compile(r"\bspela (?!in\b)|\bpausa\b|\bvolym\w*|\böppna\b|\bstäng\w*|\bstarta (?!om\b)|\bmusik\w*|"
                        r"\bkalender\w*|\bpåminn\w*|\bkom ihåg\b|\bglöm\b|\bspara\b|\brita\b|\bmåla\b|\bbilden\b|"
                        r"\b(?:skapa|gör|generera)\b[^.?!]{0,20}\bbild\w*|\burklipp\w*|\bfönst\w*|\bnotis\w*|"
                        r"\buppdater\w*|\binstaller\w*", re.I)
FOLLOW_UP_MAX = 90  # a follow-up without an area of its own: this short or shorter

TOOLS = {
    "wow": {"warcraftlogs", "wowstats", "wowfel", "wowapi", "leta", "byt"},
    "sport": {"sport", "sök", "sida"},
    "natet": {"sök", "sida", "wiki", "kunskap"},
    "datorn": {"leta", "systemfel", "goblincakes", "byggstatus", "lagg", "byt"},
}


def own_words(messages):
    """The user's own messages, newest first (not command output or Goblin AI's turns)."""
    import goblinai  # noqa: PLC0415
    import egnaord  # noqa: PLC0415
    return [egnaord.own(m["content"]) for m in reversed(messages) if m.get("role") == "user" and isinstance(m.get("content"), str)
            and not m["content"].startswith(goblinai.OWN_TURNS + goblinai.REPORT_TURNS) and not m.get("laga")]


def area_of(text):
    """The one area the text's words point at, "" for none or more than one, None when it must go as before."""
    q = " ".join(str(text).split())
    if not q or q.startswith("/") or NOT_SORTED.search(q) or len(q) > 1500:
        return None
    found = [name for name, pattern in PATTERNS.items() if pattern.search(q)]
    if len(found) > 1 and "natet" in found:  # "kolla upp tabellen" = sport: the world's facts are the widest area
        found.remove("natet")
    return found[0] if len(found) == 1 else ""


def area(messages):
    said = own_words(messages)
    if not said:
        return ""
    found = area_of(said[0])
    if found is None:
        return ""
    if found:
        return found
    if len(" ".join(said[0].split())) <= FOLLOW_UP_MAX and len(said) > 1:  # "vem tog mest skada?" after an analysis
        return area_of(said[1]) or ""
    return ""


# ── The instructions ──────────────────────────────────────────────────────────

def paragraphs():
    """SYSTEM_PROMPT in its parts, by how each starts – the same text as before, only fewer parts."""
    import goblinai  # noqa: PLC0415
    parts = goblinai.SYSTEM_PROMPT.split("\n\n")
    find = lambda start: next(p for p in parts if p.startswith(start))  # noqa: E731
    guess = find("Gissa aldrig")
    return {
        "intro": parts[0],
        "datorn": find("Om datorn:"),
        "gora": find("När användaren vill få något gjort"),
        "skriver": find("Förstå hur användaren skriver"),
        "lankar": find("Länkar:"),
        "exakt": find("Gör exakt"),
        "gissa": guess,
        "gissa_kort": "\n".join(guess.split("\n- Ny fil eller nytt skript")[0].split("\n")),
        "bifogat": find("När användaren har bifogat en fil"),
    }


WOW_FACTS = """Om WoW på datorn:
- WoW körs via Battle.net i Lutris. `goblin wow` länkar alla WoW-versioner: ~/Games/WoW/<Retail|Classic|…>/Logs och
  AddOns. Användarens egna tillägg får lagas; andras tillägg och spelets egna filer ändras aldrig.
- GoblinRecorder spelar in raidbossar och Mythic+-nycklar och sparar dem i WoW Stats (verktyget wowstats);
  Warcraft Logs (verktyget warcraftlogs) har pullarna, dödsfallen, tabellerna och parses."""

AREA_TEXT = {
    "wow": ("Just nu gäller frågan World of Warcraft: raidkvällar, pullar, nycklar, användarens egna siffror och "
            "tillägg. Hämta med verktygen – siffror, namn och tider står i deras svar, aldrig ur minnet."),
    "sport": ("Just nu gäller frågan sport: lagens tabeller, ställning och matcher. Exakta siffror kommer från "
              "verktyget sport (ESPN) – sök på nätet bara för det sport inte har (t.ex. skador, transfers)."),
    "natet": ("Just nu gäller frågan något i världen: fakta, nyheter, vädret, resultat. Kunskapsminnet läses först av "
              "sig själv. Räcker det inte: sök, läs den bästa sidan om utdragen inte räcker, eller slå upp på "
              "Wikipedia. Säg varifrån svaret kommer."),
    "datorn": "",
}


def prompt(area_name):
    """The area's instruction: the core + the area's part. The name and the memory as in goblinai.system_prompt."""
    import goblinai  # noqa: PLC0415
    p = paragraphs()
    core = [p["intro"], p["skriver"], p["exakt"]]
    if area_name == "datorn":
        parts = [p["intro"], p["datorn"].format(info=goblinai.system_info()), p["gora"], p["skriver"], p["lankar"],
                 p["exakt"], p["gissa"].replace("{{", "{").replace("}}", "}"), p["bifogat"]]
        text = "\n\n".join(parts) + goblinai.goblin_commands()
    elif area_name == "wow":
        parts = core + [WOW_FACTS, p["gora"], p["lankar"], p["gissa"].replace("{{", "{").replace("}}", "}"),
                        AREA_TEXT["wow"]]
        text = "\n\n".join(parts)
    else:
        text = "\n\n".join(core + [p["gissa_kort"], p["lankar"], AREA_TEXT[area_name]])
    text += goblinai.memory_prompt()
    name = goblinai.ai_name()
    if name:
        text = text.replace("Du är Goblin AI, hjälparen i GOBLINCAKES",
                            f"Du heter {name} – användaren har döpt dig till det, så kalla dig {name} och svara "
                            f"när du blir tilltalad så. Du är hjälparen (Goblin AI) i GOBLINCAKES", 1)
    text += goblinai.self_prompt() + goblinai.DONE_PROMPT
    if area_name in ("datorn", "wow"):
        text += goblinai.SOLVED_PROMPT
    if area_name == "wow":
        text += goblinai.REPORT_PROMPT
    return text


if __name__ == "__main__":
    if sys.argv[1:2] == ["prompt"]:
        print(prompt(sys.argv[2]))
    else:
        q = " ".join(sys.argv[1:])
        print(area([{"role": "user", "content": q}]) or "osäker – som förut")
