#!/usr/bin/python3
"""The user's own words, and what a text is about – Kakan runda 2, steg 3 (22 Dec 2026).

Goblin AI and the dashboard put text of their own around a question: a notice's "Kolla vad den innebär med dina
verktyg … kända fel … byggstatus … krascher", a saved button's "Det här är en sparad knapp …", the lesson behind
"Förklara felet". The code that sorts, fetches and picks lessons read those words as the user's: a notice about a CS2
demo got the advice for a Discord crash and was sent to the build status (2 min 17 s), and the Ducks button got the
keyboard's. And the picking counted every shared word – "finns", "senaste", "kolla": 57 of the user's 81 questions
brought lessons, one lesson went along 237 times.

    own(text)      → what the user wrote; for a notice pressed in the dashboard: what the notice says
    topics(text)   → the words that name something ("discord", "bygg", "wow"), Swedish endings off
    pick(text, items, signs, more) → [(points, item)] the items about the same thing, best first

Tried by tools/ord-prov.py (in check.py).
"""
import re
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import knowledge  # noqa: E402 – norm() and hits(), the map's word matching

# dash.notice_question's text – notiser.py reads the same
NOTICE = re.compile(r"^Jag tryckte på en notis i dashboarden \(från (?P<app>[^,]*), (?P<when>[^)]*)\):\n\"(?P<text>.*?)\"\n",
                    re.S)
BUTTON = "\n\n(Det här är en sparad knapp"          # goblinai.DAILY_PROMPT
LESSON = "\n\n(Underlag från lärläget"               # bin/goblin-ai, the learn mode's questions
NOTE = "\n\n[Goblin AI"                              # what Goblin AI adds under a question
FILE = re.compile(r"\n\nBifogad (?:fil|PDF): [^\n]*.*\Z|\n\nUrklipp:\n```.*\Z|```.*?(?:```|\Z)", re.S)


def lesson(text):
    """A question from the learn mode: its material is right there – nothing on the computer is meant."""
    return isinstance(text, str) and LESSON in text


def button(text):
    """A saved button: always about how it is now."""
    return isinstance(text, str) and BUTTON in text


def own(text):
    if not isinstance(text, str):
        return ""
    m = NOTICE.match(text)
    if m:
        return m.group("text")
    for mark in (BUTTON, LESSON, NOTE):
        text = text.split(mark, 1)[0]
    return text


# Words that say nothing about the subject. With any ending: the verbs of asking and doing …
VERBS = re.compile(r"(?:kolla|titta|visa|hitta|leta|sök|hämta|läs|skriv|svar|fråg|berätt|förklar|presenter|sammanfatt|"
                   r"analys(?:er)|jämför|gissa|använd|försök|hjälp|gör|gjor|göra|gick|går|gått|gå|kom|kör|körd|start|stoppa|"
                   r"stäng|öppna|fung|funk|syns|synt|finn|fann|ligg|låg|stå|står|stod|heter|het|behöv|vill|ville|ska|skul|kan|"
                   r"kund|vet|veta|visst|tro|tyck|gill|verka|känn|tänk|säg|säga|sade|sagt|pratar?|bli|blev|blir|blivit|få|får|"
                   r"fick|fått|ge|ger|gav|gett|ta|tar|tog|tagit|lägg|lade|lagt|sätt|satt|spela|spelade|spelar|spelat|"
                   r"ändra?|grund|byt|fixa|laga|rätta|stämm|hände|hänt|händer|misslyck|lyck|krasch|sluta|försv|"
                   r"identifier|kontroller|verifier|undersök|undvik|förstå|förstod|test|prov|installer|ladda)"
                   r"(?:a|ar|r|er|te|de|ade|at|t|s|as|ats|ades|en|et|n|na|or|ande|n?ing(?:en|ar|arna)?)?")
# … and the small words, times, greetings, and what every question here is about
COMMON = set("""
och att det som en ett är för på med till av den har hade haft inte jag du vi ni de dom om vad hur var vart när så men
eller från mig dig min din mitt ditt mina dina sin sitt sina vår vårt våra er alla allt all något några någon nåt nåra
inget inga ingen någonsin the and for you are what how this that with vilken vilket vilka vem vems varför därför detta
dessa denna där här dit hit nu då sen sedan redan igen ännu längre alltid aldrig ibland ofta snart strax tidigare efter
före innan under över mellan utan genom mot hos vid upp ner ned in ut bort fram tillbaka hem runt samma annan annat andra
första sista nästa förra senaste senast nyss nyaste nya ny nytt gammal gamla bra bättre bäst dålig dåligt sämre stor stort
stora liten litet små mycket mer mest lite mindre minst många få fler flest hel hela helt halv varje båda bägge också även
bara endast just ganska väldigt verkligen kanske nog väl ju precis exakt snabb snabbt kort enkel enkelt enklare rätt fel
felet felen felaktig problem problemet trasig trasigt sönder borta aktuell aktuella svår svåra lätt möjligt viktig total
totala olika egen eget egna sak saker saken grej grejer sätt gång gånger antal del delar början slut slutet exempel typ
idag igår imorgon ikväll dag dagen dagar dagens natt vecka veckan veckor månad månaden år året åren timme timmar minut
minuter sekund sekunder klockan klocka tid tiden måndag tisdag onsdag torsdag fredag lördag söndag helgen januari februari
mars april maj juni juli augusti september oktober november december
hej hallå tjena tack snälla kakan kakans goblin goblincakes dator datorn datorns linux system systemet program programmet
programmen användaren användarens ja nej okej alltså ungefär faktiskt specifik specifika tydlig tydliga direkt verktyg
verktyget information informationen uppgifter resultat resultatet frågan svaret källa källan källor källorna notis notisen notiser dashboarden lista
listan fråga två tre fyra fem sex sju åtta nio tio punkter skillnad skillnaden http https www com org
""".split())
COMMON |= {knowledge.norm(w) for w in COMMON}
RARE = 0.08  # a word in at most this part of the items says by itself what the question is about


def topics(text):
    text = FILE.sub(" ", own(text)).lower()
    text = re.sub(r"https?://(?:www\.)?([\w-]+)\S*", r"\1", text)
    out = set()
    for w in re.findall(r"[a-zåäöé][a-zåäöé0-9+#'.-]*|\d+[a-zåäöé]+\w*", text):
        w = w.strip(".-'+#")
        if len(w) >= 2 and w not in COMMON and not VERBS.fullmatch(w):
            n = knowledge.norm(w)
            if len(n) >= 3 and n not in COMMON:
                out.add(n)
    return out


def _shared(asked, theirs):
    return {w for w in asked if knowledge.hits(w, theirs)}


def pick(text, items, signs, more=lambda i: "", loose=lambda i: False, among=None, one=True):
    """The items about what the text is about. signs(item) = the text that says what it is about (one word must be
    there), more(item) = further words that count. Two shared topic words – or one, when it is rare among the items
    and a good part of what was asked (one=False: never one alone). loose(item): one word is enough (the same project).
    among: the texts that say how rare a word is (else the items' own signs)."""
    asked = topics(text)
    if not asked:
        return []
    sets = [(topics(signs(i)), topics(more(i)), i) for i in items]
    different = list({frozenset(s) for s in ([topics(t) for t in among] if among else [s for s, _, _ in sets]) if s})
    few = max(2, RARE * len(different))
    seen = {w: sum(1 for s in different if knowledge.hits(w, s)) for w in asked}
    out = []
    for sign, extra, item in sets:
        named = _shared(asked, sign)
        both = named | (_shared(asked, extra) if named else set())
        rare = [w for w in named if seen[w] <= few]
        part = len(both) / len(asked)
        if (len(both) >= 2 and (part >= 0.2 or len(both) >= 3)) or (one and rare and part >= 0.3) or (named and loose(item)):
            out.append((sum(2 if w in rare else 1 for w in both), item))
    out.sort(key=lambda p: -p[0])
    return out


if __name__ == "__main__":
    print("egna ord:", own(" ".join(sys.argv[1:])))
    print("ämnet:   ", ", ".join(sorted(topics(" ".join(sys.argv[1:])))))
