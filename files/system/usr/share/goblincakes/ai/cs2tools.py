"""Goblin AI's ```cs2 tool (22 Oct, the user's wish – "what do I need to work on?"): your own CS2
numbers from GoblinRecorder's read demos (recorder.cs2_demo_*, kept in each match's .json) – the
latest match, the average over the last N and each match in a row, plus rough guide values, so even a
small local model compares with exact numbers instead of guessing."""

import json
import os
import re
import sys
from datetime import datetime
from pathlib import Path

sys.path.insert(0, os.environ.get("GOBLINCAKES_RECORDER_SHARE", "/usr/share/goblincakes/recorder"))
import recorder as R  # noqa: E402

DEFAULT_COUNT = 10
# Rough guide values for an ordinary matchmaking player (not Leetify's). Compared with Leetify on 11 matches, all ten
# players (29 Dec): K/D, HS and ADR match; counter-strafe is close; TTD, sikte and spray are counted as Leetify does and
# land near (off by 47 ms, 1.2° and 5.7 points on average); first shot is our own measure – compare over time only.
# A match on Leetify shows Leetify's ADR, TTD, sikte, spray and counter-strafe (marked "(Leetify)")
GUIDE = """Ungefärliga riktvärden för en vanlig matchmaking-spelare (inte exakta, bara för jämförelse).
Värden märkta (Leetify) är Leetifys egna – samma som användaren ser på leetify.com:
- K/D ~1,0 · ADR ~75 (80+ bra, 90+ mycket bra) · KAST ~70 % (75+ bra) · HS ~40–50 %
- Entry: ungefär lika många vunna som förlorade är normalt
- TTD (time to damage, GOBLINCAKES egen uppskattning) ~500–650 ms, under 450 ms snabbt
- Sikte (crosshair placement, hur många grader siktet flyttas från att fienden syns till första träffen, snitt, egen uppskattning) ~8–12°, under 7° bra
- Reaktion (från att fienden syns till första skottet, egen uppskattning) ~400–500 ms, under 350 ms snabbt
- Counter-strafe (gevärsskott under 34 % av farten, ej hukad, som Leetify) ~70–85 %, 85+ bra
- Spray (skotten i sprayer på 3+ skott som träffar, från tredje kulan när en fiende syns, bara gevär, som Leetify ungefär) ~25–45 %, 50+ bra
- Första skottet är GOBLINCAKES egen mätning – jämför den bara med användarens egna tidigare matcher,
  inte med riktvärden eller Leetify. Ungefär ~20–35 %
- Träffsäkerhet med gevär (AK-47/M4) ~15–25 % (allt skjutande räknas, även spray)
- Flash: några bländade fiender per match är bra; många bländade lagkamrater = kasta om"""


def matches(private=False):
    """The CS2 matches with a read demo, oldest first – Valve's servers, or with private the rest
    (friends' servers, workshop: CS2 Stats → PRIVAT)."""
    folder = R.load_config()["folder"]
    hist = R.cs2_history()
    out = [dict(v, demoStats=R.cs2_leetify_shown(v["demoStats"], v.get("leetify")))  # Leetify's values where it has them
           for v in R.video_files(folder) if v.get("kind") == "cs2" and v.get("demoStats")
           and R.cs2_private(v, hist) == private]
    return sorted(out, key=lambda v: v.get("started", 0))


def _n(x, digits=0):
    if x is None:
        return "–"
    return (f"{x:.{digits}f}" if digits else str(round(x))).replace(".", ",")


def _when(v):
    return datetime.fromtimestamp(v.get("started", 0)).strftime("%Y-%m-%d %H:%M")


def _title(v):
    return f"{v.get('name', '')} {v.get('difficulty', '')} {v.get('score', '')} " \
           f"({ {'win': 'vinst', 'loss': 'förlust', 'tie': 'oavgjort'}.get(v.get('result'), 'avbruten') }) {_when(v)}"


def _src(s, key, count, unit):
    """Where a value comes from: Leetify, or our own measure and how many it rests on."""
    return " (Leetify)" if key in (s.get("leetifyKeys") or []) else f" ({count} {unit})"


def match_text(v):
    s = v["demoStats"]
    t = s.get("thrown", {})
    lines = [_title(v),
             f"K–D–A {s['kills']}–{s['deaths']}–{s['assists']} · K/D {_n(s['kd'], 2)} · ADR {_n(s['adr'], 1)}"
             f"{' (Leetify)' if 'adr' in (s.get('leetifyKeys') or []) else ''} · KAST {s['kast']} % · HS {s['hs']} %",
             f"Entry vunna–förlorade {s['entryWon']}–{s['entryLost']} · trades {s['trades']} · blev hämnad {s['traded']} gånger · "
             f"clutchar vunna {s['clutchWon']} av {s['clutches']} · " + " ".join(f"{k} {n}" for k, n in s["multi"].items() if n),
             f"TTD {_n(s.get('ttd'))} ms{_src(s, 'ttd', s.get('ttdCount', 0), 'gånger')} · "
             f"sikte {_n(s.get('cp'), 1)}°{_src(s, 'cp', s.get('cpCount', 0), 'gånger')}",
             f"Reaktion {_n(s.get('reaction'))} ms · första skottet {_n(s.get('firstShot'))} % ({s.get('firstShots', 0)} skott) · "
             f"spray {_n(s.get('spray'))} %{_src(s, 'spray', s.get('sprayShots', 0), 'skott')} · "
             f"counter-strafe {_n(s.get('strafe'))} %{_src(s, 'strafe', s.get('strafeShots', 0), 'skott')}",
             "Vapen: " + "; ".join(f"{w['name']} {w['kills']} kills, {w['hs']} HS, träff {_n(w['acc'])} % av {w['shots']} skott"
                                   for w in s.get("weapons", [])),
             f"Granater: {t.get('flash', 0)} flash ({s.get('flashed', 0)} fiender och {s.get('teamFlashed', 0)} lagkamrater bländade, "
             f"{s.get('flashAssists', 0)} flash-assist), {t.get('smoke', 0)} smoke, {t.get('he', 0)} HE ({s.get('heDmg', 0)} skada), "
             f"{t.get('molotov', 0)} molotov ({s.get('fireDmg', 0)} skada)",
             "Ekonomi: snitt $" + str(s.get("avgEquip", 0)) + " · " + ", ".join(
                 f"{name} {b['rounds']} rundor ({b['won']} vunna, {b['kills']} kills)"
                 for name, b in (("fullköp", s["buys"].get("full")), ("halvköp", s["buys"].get("force")), ("eco", s["buys"].get("eco")))
                 if b and b["rounds"])]
    lt = (v.get("leetify") or {}).get("stats") or {}
    if lt:
        pct = lambda key: _n(100 * lt[key]) if isinstance(lt.get(key), (int, float)) else "–"  # noqa: E731
        lines.append(f"Leetify: huvudträffar {pct('accuracy_head')} % av träffarna · träff när fienden syntes "
                     f"{pct('accuracy_enemy_spotted')} %")
    rounds = v.get("demoRounds") or []
    if rounds:
        lines.append("Rundor (V/F, kills, skada, dog?): " + " ".join(
            f"{r['r']}:{'V' if r['won'] else 'F'}{r['k']}k{r['dmg']}{'' if r['died'] else 'ö'}" for r in rounds)
            + " (ö = överlevde)")
    return "\n".join(lines)


def average_text(ms):
    def avg(key):
        xs = [m["demoStats"].get(key) for m in ms if m["demoStats"].get(key) is not None]
        return sum(xs) / len(xs) if xs else None
    per = lambda key: _n(sum(m["demoStats"].get(key, 0) for m in ms) / len(ms), 1)  # noqa: E731 – per match
    guns = {}
    for m in ms:
        for w in m["demoStats"].get("weapons", []):
            g = guns.setdefault(w["name"], {"kills": 0, "hs": 0, "shots": 0, "hits": 0})
            for k in g:
                g[k] += w.get(k) or 0
    wins = sum(m.get("result") == "win" for m in ms)
    lines = [f"Snitt över de senaste {len(ms)} matcherna ({wins} vinster):",
             f"K/D {_n(avg('kd'), 2)} · ADR {_n(avg('adr'), 1)} · KAST {_n(avg('kast'))} % · HS {_n(avg('hs'))} % · "
             f"TTD {_n(avg('ttd'))} ms · sikte {_n(avg('cp'), 1)}° · reaktion {_n(avg('reaction'))} ms · "
             f"första skottet {_n(avg('firstShot'))} % · spray {_n(avg('spray'))} % · counter-strafe {_n(avg('strafe'))} %",
             f"Per match i snitt: entry vunna {per('entryWon')}, förlorade {per('entryLost')} · trades {per('trades')} · "
             f"clutchar vunna {per('clutchWon')} av {per('clutches')} · fiender bländade {per('flashed')} · "
             f"lagkamrater bländade {per('teamFlashed')}",
             "Vapen totalt: " + "; ".join(
                 f"{name} {g['kills']} kills, HS {_n(100 * g['hs'] / g['kills']) if g['kills'] else '–'} %, "
                 f"träff {_n(100 * g['hits'] / g['shots']) if g['shots'] else '–'} %"
                 for name, g in sorted(guns.items(), key=lambda x: -x[1]["kills"])[:6]),
             "Match för match (äldst först): " + " | ".join(
                 f"{m.get('name', '')} {m.get('score', '')} ADR {_n(m['demoStats']['adr'])} K/D {_n(m['demoStats']['kd'], 2)} "
                 f"TTD {_n(m['demoStats'].get('ttd'))} sikte {_n(m['demoStats'].get('cp'), 1)}" for m in ms)]
    return "\n".join(lines)


CHEAT_NOTE = """Fuskkollen (GOBLINCAKES egen, ur demon) letar tecken: siktet följer fiender bakom väggar/rök, reaktioner
under 200 ms (minst en fjärdedel, och hälften under 270 ms), blixtsnabba ryck rakt på fienden före en träff, skott inom
31 ms när fienden går in i ett stilla sikte (triggerbot, bara med minst 15 sådana skott), skott som går i samma ögonblick
som siktet når fienden efter en vridning (minst 6 skott, 90 %), kills genom rök/vägg. Fienden mäts där skytten såg honom.
"Dueller att titta på" = ryck som landade och träffade direkt; de höjer inte nivån, vanliga spelare har också någon. "hög" = två tecken eller fler, "medel" = ett, "låg" = inget. Det är bara en misstanke, aldrig ett bevis –
säg det till användaren, och kalla ingen fuskare. Bannlysningar syns senare på Leetify/csstats.gg."""


def cheat_text(v):
    """The cheat check for one match (recorder.cs2_suspicion, kept in demoPlayers)."""
    ps = v.get("demoPlayers") or []
    if not any("suspect" in p for p in ps):
        return "Fuskkollen har inte körts på den här matchen (demon lästes före 22 nov och finns inte kvar)."
    if not any(p.get("suspect") for p in ps):
        return "Fuskkollen kunde inte mätas på den här kartan (kartans väggar saknas i awpy)."
    lines = []
    for team, title in (("theirs", "MOTSTÅNDARNA"), ("mine", "DITT LAG")):
        lines.append(title + ":")
        for p in ps:
            if p.get("team") != team:
                continue
            w = f"{100 * p['wallTrack'] / p['aliveSec']:.1f} %".replace(".", ",") \
                if p.get("wallTrack") is not None and p.get("aliveSec") else "–"
            if "quickReact" in p:  # 29 Dec: measured where the shooter saw the enemy; older matches keep their numbers
                fast = (f"reaktioner under 200 ms {p['quickReact']} av {p.get('cleanReact', '–')}"
                        + (f" (hälften under {p['reactMs']} ms)" if p.get("reactMs") else "")
                        + f" · skott i samma ögonblick som siktet nådde fienden {p.get('arriveQuick', '–')} av "
                          f"{p.get('arriveShots', '–')} efter en vridning")
            else:
                fast = f"reaktioner under 150 ms {p.get('fastReact', '–')} av {p.get('cleanReact', '–')} (äldre mätning)"
            lines.append(f"- {p['name']}{' (du)' if p.get('me') else ''}: {p.get('suspect') or 'kunde inte mätas'} misstanke"
                         f" · sikte bakom väggar {w} av tiden · {fast} · snäpp {p.get('snapKills', '–')} av {p.get('snapChecked', '–')} kills · "
                         f"triggerskott (inom 31 ms in i stilla sikte) {p.get('triggerQuick', '–')} av {p.get('triggerHeld', '–')} · "
                         f"kills genom rök/vägg {(p.get('smokeKills') or 0) + (p.get('wallKills') or 0)} av {p.get('kills', '–')}"
                         + (" – " + "; ".join(p["suspectWhy"]) if p.get("suspectWhy") else "")
                         + (" · dueller att titta på: " + ", ".join(f"mot {d['vs']} runda {d['round']} (tick {d['tick']})"
                                                                    for d in p["duels"]) if p.get("duels") else ""))
    return "\n".join(lines)


def cs2_stats(query):
    """The text for the AI: `senaste`, `senaste 20` / `20`, or a map name (its latest match); `fusk` = the cheat check."""
    q = (query or "").lower()
    private = "privat" in q
    ms = matches(private)
    if not ms and private:
        return "Inga privata CS2-matcher med läst demo än (CS2 Stats → PRIVAT)."
    if not ms:
        waiting = [v for v in R.video_files(R.load_config()["folder"]) if v.get("kind") == "cs2" and v.get("demo") == "waiting"]
        return ("Inga CS2-matcher med läst demo än." + (f" {len(waiting)} väntar på demon (ladda ner i CS2: Watch → Your Matches)."
                                                      if waiting else " GoblinRecorder läser demon efter en Competitive/Premier-match."))
    count = int(m.group(1)) if (m := re.search(r"(\d+)", q)) else DEFAULT_COUNT
    latest = ms[-1]
    for v in reversed(ms):  # a map named: its latest match
        if v.get("name", "").lower() in q or v.get("map", "").lower() in q:
            latest = v
            break
    recent = ms[-max(1, count):]
    if "fusk" in q:
        return "\n\n".join(["FUSKKOLLEN – " + ("SENASTE MATCHEN" if latest is ms[-1] else "MATCHEN") + ": " + _title(latest),
                             cheat_text(latest), CHEAT_NOTE])
    return "\n\n".join([
        "SENASTE MATCHEN" if latest is ms[-1] else "MATCHEN", match_text(latest),
        average_text(recent) + (f"\n(Frågan gällde {count} matcher – bara {len(ms)} har läst demo än, så snittet "
                                f"bygger på {len(ms)}.)" if count > len(ms) else ""),
        GUIDE,
    ])
