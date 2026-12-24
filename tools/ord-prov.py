#!/usr/bin/python3
"""The user's own words, the notices, the rounds back and the drafts (Kakan runda 2, steg 3–4, 22 Dec 2026).

Goblin AI's own code with made-up lessons and a scripted model – no Ollama, no network, nothing of the user's read.
python3 tools/ord-prov.py [-v]   (also in tools/check.py)
"""
import sys
import tempfile
import time
from pathlib import Path

SHARE = Path(__file__).resolve().parent.parent / "files/system/usr/share/goblincakes"
sys.path[:0] = [str(SHARE / "ai"), str(SHARE / "dashboard")]
import egnaord  # noqa: E402
import dash  # noqa: E402
import felkoll  # noqa: E402
import goblinai as g  # noqa: E402
import notiser  # noqa: E402
import omraden  # noqa: E402

TMP = Path(tempfile.mkdtemp(prefix="ord-prov-"))
notiser.NOTICES = TMP / "notiser.json"
g.kakan_log = g.activity = g.activity_done = g.log_check = lambda *a, **k: None
g.own_bosses = lambda: ["ragnaros"]
g.last_played_question = lambda q: False
g.cmd_level().missing_programs = lambda block: []  # the build machine has no `goblin`: the cards here must count as real
g.sport_tools = lambda: type("S", (), {"find_teams": staticmethod(lambda t: ["Ducks"] if "ducks" in t.lower() else [])})
right = wrong = 0


def check(what, got, want):
    global right, wrong
    ok = got == want
    right, wrong = right + ok, wrong + (not ok)
    if not ok or "-v" in sys.argv:
        print(("  rätt  " if ok else "  FEL   ") + what + ("" if ok else f": fick {got!r}, väntade {want!r}"))


def notice(app, summary, body):
    return dash.notice_question(app, summary, body, "20:26")


BUTTON = "Senaste nytt om Ducks, ställning och nästa match." + g.DAILY_PROMPT
LESSON = ("Förklara felet.\n\n(Underlag från lärläget – det här skrev inte användaren:)\nNivå: nybörjare. Kod:\n"
          "import spel\nNameError i loggen, tangentbordet svarar inte")
MIRAGE = notice("GoblinRecorder", "Demon för Mirage är läst – 2 clutchar", "Siffrorna finns på matchens kort.")
RAIDER = notice("RaiderIO", "Halls of Prov +12 timed!", "See your time breakdown")

# ── The user's own words ──
check("notisen: bara notisens text", egnaord.own(RAIDER), "Halls of Prov +12 timed! – See your time breakdown")
check("knappen: bara det användaren skrev", egnaord.own(BUTTON), "Senaste nytt om Ducks, ställning och nästa match.")
check("lärläget: bara frågan", egnaord.own(LESSON), "Förklara felet.")
check("vanlig fråga orörd", egnaord.own("Vad är klockan?"), "Vad är klockan?")
check("ingen text", egnaord.own([{"type": "image_url"}]), "")
T = dict.fromkeys(("leta", "systemfel", "skrivbord", "warcraftlogs", "wowstats", "cs2", "sport", "sök", "byggstatus"), {})
for name, q in (("notis", RAIDER), ("knapp", BUTTON), ("lärläge", LESSON)):
    chat = [{"role": "user", "content": q}]
    check(f"{name}: inte en fråga om datorn", g.own_system_question(q, T), False)
    check(f"{name}: inget fel på en del", felkoll.kind(q), "")
    check(f"{name}: ingen begäran om ändring", g.change_allowed(chat), False)
    check(f"{name}: inget skrivbord", bool(g.DESK_ASKED.search(g.user_said(chat))), False)
check("lärlägets fel hör inte till datorn", omraden.area([{"role": "user", "content": LESSON}]), "")
check("en sparad knapp gäller nu", g.fresh_question("Ställningen i serien" + g.DAILY_PROMPT), True)

# ── Buttons: today's date, fresh pages, an answer said to be wrong (24 Dec) ──
check("knappens datum", str(g.date.today()) in g.daily_prompt() and egnaord.own("Ducks" + g.daily_prompt()) == "Ducks", True)
check("tabell under fetstil får en tom rad", g.table_gaps("**X**\n| A | B |\n|---|---|\n| 1 | 2 |"),
      "**X**\n\n| A | B |\n|---|---|\n| 1 | 2 |")
for same in ("Text\n\n| A |\n|---|\n| 1 |", "```\nx\n| A | B |\n|---|---|\n```", "a | b\nc"):
    check("ingen tom rad i onödan", g.table_gaps(same), same)
check("en meny är inget innehåll", g.has_content("Hem\nNyheter\nSlå på JavaScript"), False)
real_page, real_fetch = g.page_text, g.fetch_pages
g.page_text = lambda url: "| Lag | GP | P |\n|---|---|---|\n" + "| Ducks | 39 | 39 |\n" * 4
check("knappens sida läses från sajten, inte Tavily", "39" in g.fetch_pages(["https://x.se/t"], "nyckel", fresh=True)["https://x.se/t"], True)
g.page_text, g.fetch_pages = real_page, lambda urls, key, fresh=False: dict.fromkeys(urls, "sidan nu")
PAGE_Q = {"role": "user", "content": "Tabellen från https://x.se/t" + g.DAILY_PROMPT}


def again(text, *between):
    q = {"role": "user", "content": text}
    return g.read_again([PAGE_Q, *({"role": "user", "content": b} for b in between), q], q, {})[0]


for text in ("Det är inte rätt", "Det är inte heller rätt, du ligger flera spelade matcher efter, kolla ifrån idag",
             "tabellen är gammal", "det stämmer inte", "Det är fel"):
    check(f"läser om: {text}", again(text), ["https://x.se/t"])
check("läser om: andra invändningen", again("inte rätt nu heller, det är fel", "Det är inte rätt"), ["https://x.se/t"])
for text in ("Tack!", "Vem gör störst fel i laget?", "Vad är det för fel på datorn?", "När är nästa match?"):
    check(f"läser inte om: {text}", again(text), [])
check("läser inte om: annat ämne emellan", again("Det är inte rätt", "Hur kokar man ägg?"), [])
g.fetch_pages = real_fetch

# ── Lessons and known solutions ──
def item(kind, question, lesson, **more):
    return {"id": question[:20], "kind": kind, "question": question, "lesson": lesson, "tools": [], "used": 200, **more}


ITEMS = [item("solution", "Discord startar inte efter en uppdatering", "Orsak: genvägen pekade fel. Lösning: byt genväg."),
         item("solution", "Tangentbordet skriver två bokstäver i WoW", "Orsak: Press and Hold. Lösning: stäng av den."),
         item("solution", "Steg 2 i planeringen (spara receptet som pdf) visade fel", "Orsak: kontrollen. Lösning: rättad."),
         item("solution", "Notis: Bygget misslyckades, paketen krockar", "Orsak: Fedora. Lösning: vänta och kör om."),
         item("good", "Har jag några fel på mina wow addons?", "Jag analyserade loggfiler.", tools=["wowfel"]),
         item("good", "Leta nyheter om WoW Forever", "Jag sökte på nätet för de senaste nyheterna."),
         item("avoid", "Finns det några aktuella fel i goblincakes os?", "Undvik generella webbsökningar."),
         item("good", "När grundades Opeth och vilken var senaste skivan?", "Jag använde Wikipedia."),
         item("good", "Senaste nytt om Ducks, ställning och match", "Svara med tydliga rubriker."),
         item("good", "Gör ändringen", "Jag slog upp växelkurser på Riksbanken.", project="p1"),
         item("avoid", "Hej Kakan! Vad är kronan värd idag?", "Undvik att gissa kurser.")]
g.load_lessons = lambda: ITEMS


def went(question, project=None):
    return sorted(i["question"].split()[0] + " " + i["question"].split()[1]
                  for i in g.lessons_for(question, project) + g.solutions_for(question))


for q, want in (("hej kakan!", []), ("fanns det några svenskar med?", []), ("Skriv en dikt om en goblin", []),
                ("Förklara kort skillnaden mellan Flatpak och RPM i fem punkter", []), ("Ge mig ett recept på bullar", []),
                ("Har det varit några fel idag?", []), ("Kan du kolla upp när Oslo grundades?", []),
                ("När spelade jag wow senast?", []), (RAIDER, []), (MIRAGE, []), (LESSON, []),
                ("Discord startar inte", ["Discord startar"]), (BUTTON, ["Senaste nytt"]), ("hur går det för ducks?", ["Senaste nytt"]),
                ("tangentbordet skriver dubbelt i wow", ["Tangentbordet skriver"]), ("Finns det nyheter om WoW Forever?", ["Leta nyheter"]),
                ("Vad är kronan värd nu?", ["Hej Kakan!"]), ("vilka växelkurser gäller?", ["Gör ändringen"]),
                (notice("Goblin AI", "Bygget misslyckades – prov", "se loggen"), ["Notis: Bygget"])):
    check("med till: " + egnaord.own(q)[:50], went(q), want)
check("hänt förut: inte för en demo", felkoll.known_before(MIRAGE), "")
check("hänt förut: inte för en sparad knapp", felkoll.known_before(BUTTON), "")
check("hänt förut: Discord", "genväg" in felkoll.known_before("Discord startar inte"), True)

# ── The notices' quick way ──
for app, summary, body, kind, says in (
        ("GoblinRecorder", "Demon för Mirage är läst – 2 clutchar", "Siffrorna …", "recorder_demo", "din match på **Mirage** – 2 clutchar"),
        ("GoblinRecorder", "Spelar in CS2-matchen", "GoblinRecorder spelar in.", "recorder_spelar_in", "började spela in"),
        ("GoblinRecorder", "Ny säsong: Premier 5", "CS2 Stats visar nu Premier 5.", "recorder_sasong", "**Premier 5**"),
        ("Lokal systemmeddelandetjänst", "Lokal systemmeddelandetjänst", "Broadcast message from a@b: The system will reboot now!", "omstart", "**starta om**"),
        ("Lokal systemmeddelandetjänst", "Lokal systemmeddelandetjänst", "Broadcast message from a@b: The system will power off now!", "omstart", "**stängas av**"),
        ("Systemunderrättelser", "USB-enhet borttagen", "Prov Receiver har bortkopplats.", "usb", "kopplades ur"),
        ("Systemunderrättelser", "USB-enhet detekterad", "Prov Receiver har anslutits.", "usb", "kopplades in")):
    t = time.time()
    got = notiser.handle(notice(app, summary, body)) or {}
    check(f"notis: {summary} {body[-20:]}", (got.get("kind"), says in got.get("answer", ""), "Behöver du göra något?" in got.get("answer", "")),
          (kind, True, True))
    check(f"notis: {summary} direkt", time.time() - t < 1, True)
alex = (notiser.handle(notice("Discord", "\u2068Alex\u2069 (\u2068#releases\u2069, \u2068Info\u2069)", "7.16.2 is now available")) or {})["answer"]
check("Discord: vem, var och vad", "från **Alex** i kanalen **#releases**." in alex and "> 7.16.2 is now available" in alex, True)
check("Discord: ett direktmeddelande", "från **Alex**." in (notiser.handle(notice("Discord", "Alex", "hej")) or {})["answer"], True)
check("okänd notis går den vanliga vägen", notiser.handle(RAIDER), None)
check("annat programs notis: inte till GOBLINCAKES karta", ("byggstatus" in RAIDER, "inte från GOBLINCAKES" in RAIDER), (False, True))
check("egen notis: kartan och loggarna", "byggstatus" in notice("GOBLINCAKES", "x", "y"), True)
for q, want in (("Hur startar man en podd?", False), ("hur startar jag om min router", False), ("Discord startar långsamt", True),
                ("hur startar jag discord, det startar inte", True), ("har tjänsten haft fel idag?", True)):
    check("datorns loggar: " + q, g.own_system_question(q, T), want)
check("systemmeddelande som inte är omstart", notiser.kind("Lokal systemmeddelandetjänst", "x", "Broadcast message: lunch"), "")

# ── The rounds back and the drafts: _ask with a scripted model ──
RUNS = {"warcraftlogs": "Ragnaros: wipe på 12 %", "skrivbord": "Spelas nu: Prov – Låten", "leta": "loggen är tom", "sport": "Ducks 13-15-2"}
g.question_tools = lambda keys, project, messages: {
    k: {"name": k, "fn": k, "desc": k, "fns": [], "guide": "", "run": lambda q, k=k: (RUNS[k], [])} for k in RUNS}
g.sys_tools().gather = lambda text: ("loggen är tom", ["logg prov"])
g.tool_request = lambda answer, tools: tuple(answer.split(" ", 2)[1:]) if answer.startswith("VERKTYG ") else None
g.local_context, g.local_answerer = lambda: 8000, lambda *a: ""


def ask(question, *answers, before=()):
    """(rounds, what was shown while she wrote, the statuses, the answer)"""
    shown, statuses, left, rounds = [], [], list(answers), [0]

    def once(*a, **k):
        rounds[0] += 1
        text = left.pop(0) if left else answers[-1]
        target = g.live_target({"local": True})
        if target:
            target(text)
        return text, "Prov"
    g.ask_once = once
    g.LAST.live, g.LAST.live_on = shown.append, False
    g.LAST.tools, g.LAST.done, g.LAST.cards, g.LAST.steps = [], [], [], None
    g.LAST.sources, g.LAST.knowledge_card, g.LAST.remembered, g.LAST.earlier_sources = [], "", [], []
    g.LAST.remembered_text, g.LAST.memory_moved, g.LAST.kunskap_on, g.LAST.laga, g.LAST.area = "", False, False, False, ""
    chat = [{"role": "system", "content": "Du är Kakan."}, *before, {"role": "user", "content": question}]
    answer, _ = g._ask(chat, {}, status=statuses.append)
    return rounds[0], [s for s in shown if s], statuses, answer


CARD = "Klart – jag startar Moonbyte åt dig.\n```bash\ngoblin moonbyte\n```"
for q, a in (("starta den i terminalen då", CARD), ("Kan du starta moonbyte?", CARD), ("Och du kan inte stoppa musiken?", "Jo, säg bara till."),
             ("Hur startar man en podd?", "Börja med ett ämne."), (RAIDER, "Ni klarade nyckeln i tid."),
             (LESSON, "Variabeln finns inte än.")):
    check("inget omtag: " + egnaord.own(q)[:40], ask(q, a)[0], 1)
check("omtag: låten gissad", ask("Vad spelas just nu?", "Det är nog en ballad.", "VERKTYG skrivbord musik vad", "Prov – Låten")[0], 3)
check("omtag: laget gissat", ask("Hur går det för ducks?", "De ligger etta.", "VERKTYG sport ducks", "Ducks har 13-15-2.")[0], 3)
check("omtag: sa att det är gjort", ask("75", "Jag har ändrat volymen till 75 %.", "VERKTYG skrivbord volym 75", "Volymen är 75 %.")[0], 3)

rounds, shown, statuses, _ = ask("Berätta en saga", "Det var en gång en goblin.")
check("prat: orden syns medan hon skriver", shown, ["Det var en gång en goblin."])
rounds, shown, statuses, answer = ask("Hur går det för ducks?", "De ligger etta.", "VERKTYG sport ducks", "Ducks har 13-15-2.")
check("data: inget utkast syns", shown, [])
check("data: det står att hon skriver", any("Skriver svaret" in s for s in statuses), True)
check("data: rätt svar kom", "13-15-2" in answer, True)
rounds, shown, statuses, _ = ask("75", "Jag har ändrat volymen till 75 %.", "VERKTYG skrivbord volym 75", "Volymen är 75 %.")
check("prat som underkänns: bara det första utkastet, sedan inget", shown, ["Jag har ändrat volymen till 75 %."])
g.LAST.live = None

# ── The receipt ──
def line(*tools):
    r = g.receipt([{"role": "user", "text": "?"}, {"role": "assistant", "text": "Du har inget.", "tools": list(tools)}], 1)
    return r["line"] if r else ""


check("kvittot: kalendern läst", line(("skrivbord", "kalender visa 14")), "läste 1")
check("kvittot: vad som spelas", line(("skrivbord", "musik vad")), "läste 1")
check("kvittot: volymen läst", line(("skrivbord", "volym")), "läste 1")
check("kvittot: volymen ändrad", line(("skrivbord", "volym 40")), "ändrade 1")
check("kvittot: påminnelse borttagen", line(("skrivbord", "påminnelser bort 2")), "ändrade 1")
check("kvittot: båda", line(("skrivbord", "kalender visa"), ("skrivbord", "öppna discord")), "läste 1 · ändrade 1")

for f in TMP.iterdir():
    f.unlink()
TMP.rmdir()
print(f"Ordprovet: {right} av {right + wrong} som väntat")
sys.exit(1 if wrong else 0)
