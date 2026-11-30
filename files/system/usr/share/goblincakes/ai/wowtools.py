"""WoW tools for Goblin AI (16 Oct): the AI asks for them with a code block, like a web search.

- wow_errors(query): the errors BugSack/BugGrabber saved (!BugGrabber.lua in WTF – only read,
  never changed: WoW's files are not touched), with the add-on's version from its .toc.
- wcl_pull(query): one pull from Warcraft Logs – result, boss health and phase, deaths with what
  killed them, the damage the raid took, everyone's DPS/HPS and the other pulls on the boss – or,
  with "alla" in the query, every boss in the report (the kill, else the last pull; 17 Oct) –
  through GoblinRecorder's Warcraft Logs client (recorder.py, ~/.config/goblincakes/wcl.json).
  Each pull also has the raid's cooldowns with times, interrupts and dispels (18 Oct), and
  "<boss> förmåga: <namn>" looks at one ability: when it came, who got it, who died and which
  cooldowns were used during it (the user asked who used cooldowns on Venomous Heart and the
  AI only had a summary to go on).

Both return plain text for the AI (Swedish headings, the game's own English names).
"""
import difflib
import json
import os
import re
import sys
import time
import unicodedata
from datetime import datetime
from pathlib import Path

HOME = Path.home()
WOW = HOME / "Games/WoW"  # goblincakes-wow-links: <Version>/AddOns → the real Interface/AddOns
RECORDER = Path(os.environ.get("GOBLINCAKES_RECORDER_SHARE", "/usr/share/goblincakes/recorder"))


class ToolError(Exception):
    pass


# ── BugSack ───────────────────────────────────────────────────────────────────────

def lua_table(text):
    """A small reader for SavedVariables: tables, strings, numbers, booleans, nil."""
    pos = 0

    def skip():
        nonlocal pos
        while pos < len(text):
            if text[pos].isspace():
                pos += 1
            elif text.startswith("--", pos):
                end = text.find("\n", pos)
                pos = len(text) if end < 0 else end
            else:
                break

    def string():
        nonlocal pos
        quote = text[pos]
        pos += 1
        out = []
        while pos < len(text) and text[pos] != quote:
            c = text[pos]
            if c == "\\" and pos + 1 < len(text):
                pos += 1
                c = {"n": "\n", "t": "\t", "r": "\r"}.get(text[pos], text[pos])
            out.append(c)
            pos += 1
        pos += 1
        return "".join(out)

    def value():
        nonlocal pos
        skip()
        c = text[pos]
        if c == "{":
            return table()
        if c in "\"'":
            return string()
        m = re.compile(r"-?[\d.]+(?:e[-+]?\d+)?|true|false|nil").match(text, pos)
        if not m:
            raise ValueError(f"okänt tecken vid {pos}")
        pos = m.end()
        word = m.group()
        return {"true": True, "false": False, "nil": None}.get(word, None) if word in ("true", "false", "nil") \
            else float(word) if "." in word or "e" in word else int(word)

    def table():
        nonlocal pos
        pos += 1
        items, keyed = [], {}
        while True:
            skip()
            if text[pos] == "}":
                pos += 1
                break
            if text[pos] == "[":
                pos += 1
                key = value()
                skip()
                pos += 1  # ]
                skip()
                pos += 1  # =
                keyed[key] = value()
            else:
                m = re.compile(r"[A-Za-z_]\w*\s*=").match(text, pos)
                if m:
                    pos = m.end()
                    keyed[m.group()[:-1].strip()] = value()
                else:
                    items.append(value())
            skip()
            if pos < len(text) and text[pos] in ",;":
                pos += 1
        return keyed if keyed and not items else items or keyed

    out = {}
    for m in re.finditer(r"^(\w+)\s*=\s*", text, re.M):
        pos = m.end()
        try:
            out[m.group(1)] = value()
        except (ValueError, IndexError):
            continue
    return out


def wow_versions():
    """{Retail: <the version's folder (_retail_)>, …} from goblincakes-wow-links' links."""
    out = {}
    for addons in sorted(WOW.glob("*/AddOns")):
        try:
            out[addons.parent.name] = addons.resolve().parents[1]
        except (OSError, IndexError):
            continue
    return out


def versions_text(addon):
    """Where an add-on goes: the computer's WoW versions and their AddOns folders – one = there, several = ask
    which (gemma4 asked the user to run `goblin wow` and paste it, 30 Oct)."""
    found = wow_versions()
    if not found:
        return ("Inga WoW-versioner hittades (~/Games/WoW/<version>/AddOns saknas) – är WoW installerat? "
                "Då länkar `goblin wow` mapparna; kör det själv i ett kodblock.")
    sys.path.insert(0, str(Path(__file__).resolve().parent))
    import wowapi  # noqa: PLC0415
    import ainame  # noqa: PLC0415
    there = {"kakan": f" (en mapp med samma namn finns redan – gjord av dig (## Author: {ainame.name()}): du får skriva över den)",
             "user": " (en mapp med samma namn finns redan – användarens eget tillägg: skriv inte över, fråga användaren)",
             "other": " (en mapp med samma namn finns redan – någon annans tillägg: skriv inte över, fråga användaren)"}
    rows = [f"- {v}: {game / 'Interface/AddOns'}" + there.get(wowapi.addon_maker(game / "Interface/AddOns" / addon), "")
            for v, game in found.items()]
    rule = ("Bara en version: flytta/kopiera tillägget dit själv, fråga inte vilken."
            if len(found) == 1 else
            "Flera versioner: fråga användaren vilken (t.ex. \"Retail eller Classic?\") innan du flyttar något.")
    return ("WoW-versioner på datorn (tilläggen ska ligga i versionens Interface/AddOns/<mappnamn>, mappnamnet = "
            ".toc-filens namn):\n" + "\n".join(rows) + "\n" + rule
            + " Be aldrig användaren köra `goblin wow` och klistra in – du ser versionerna här.")


def addon_version(game, addon):
    toc = next(iter(sorted((game / "Interface/AddOns" / addon).glob("*.toc"))), None)
    if not toc:
        return ""
    try:
        m = re.search(r"^##\s*Version:\s*(.+)$", toc.read_text(errors="replace"), re.M)
    except OSError:
        return ""
    return m.group(1).strip() if m else ""


def wow_errors(query=""):
    """The latest Lua errors (newest session first), at most 8 different ones; query = an add-on
    or a word in the error to look for ("" / "senaste" = all)."""
    words = [w for w in re.findall(r"\w+", query.lower()) if w not in ("senaste", "alla", "fel", "wow")]
    found = []
    for version, game in wow_versions().items():
        for path in sorted(game.glob("WTF/Account/*/SavedVariables/!BugGrabber.lua")):
            try:
                db = lua_table(path.read_text(errors="replace")).get("BugGrabberDB") or {}
            except OSError:
                continue
            for e in db.get("errors") or []:
                if isinstance(e, dict) and e.get("message"):
                    found.append((version, game, e, db.get("session")))
    if not found:
        raise ToolError("hittade inga sparade fel – är BugSack (BugGrabber) installerat, och har WoW stängts "
                        "eller /reload gjorts sedan felet? (felen skrivs till disken då)")
    found.sort(key=lambda f: f[2].get("time") or 0, reverse=True)
    lines, seen = [], set()
    for version, game, e, session in found:
        message = str(e["message"])
        text = (message + " " + str(e.get("stack", ""))).lower()
        if words and not all(w in text for w in words):
            continue
        if message in seen:
            continue
        seen.add(message)
        # The culprit: the first add-on in the message/stack that isn't Blizzard's own (their files
        # are where an add-on's mistake is noticed, seldom the cause)
        names = re.findall(r"Interface/AddOns/([^/\]]+)/", message + "\n" + str(e.get("stack", "")))
        own = [n for n in names if not n.startswith("Blizzard_")]
        m = own or names
        addon = m[0] if m else "okänt tillägg"
        when = datetime.fromtimestamp(e["time"]).strftime("%Y-%m-%d %H:%M") if e.get("time") else "?"
        current = " (senaste spelpasset)" if e.get("session") == session else ""
        ver = addon_version(game, addon) if m and not addon.startswith("Blizzard_") else ""
        stack = "\n".join(str(e.get("stack", "")).splitlines()[:6])
        folder = game / "Interface/AddOns" / addon
        # The user's own add-on (a git folder, 25 Oct): fixed here, not "update it / tell its maker"
        mine = (f"\nDitt eget tillägg (git-mapp): {folder} – rätta felet i filen själv (Interface/AddOns/… i felet = "
                f"{game}/Interface/AddOns/…); `git -C \"{folder}\" diff` visar vad som ändrats sedan senaste commit."
                if (folder / ".git").exists() else "")
        old = "" if current else " – GAMMALT FEL (inte från senaste spelpasset; kan redan vara rättat)"
        lines.append(f"### {addon}{' ' + ver if ver else ''} – {version}, {when}{current}{old}, {e.get('counter', 1)} gånger\n"
                     f"{message}\n" + (f"Stack:\n{stack}" if stack else "") + mine)
        if len(lines) >= 8:
            break
    if not lines:
        raise ToolError(f"inga sparade fel som innehåller \"{query}\"")
    return "Fel som BugSack har sparat (nyast först):\n\n" + "\n\n".join(lines)


# ── Warcraft Logs ─────────────────────────────────────────────────────────────────

DIFFICULTY = {1: "LFR", 3: "Normal", 4: "Heroic", 5: "Mythic", 10: "Mythic+"}


def recorder():
    sys.path.insert(0, str(RECORDER))
    try:
        import recorder as r  # noqa: PLC0415 – only when a pull is asked for
    except ImportError:
        raise ToolError("GoblinRecorder saknas") from None
    if not r.wcl_configured():
        raise ToolError("ingen Warcraft Logs-klient inlagd (GoblinRecorder → Inställningar → Warcraft Logs)")
    return r


def mmss(ms):
    s = max(0, int(ms / 1000))
    return f"{s // 60}:{s % 60:02d}"


def short(n):
    n = float(n or 0)
    return f"{n / 1e6:.1f} M" if n >= 1e6 else f"{n / 1e3:.0f} k" if n >= 1e3 else f"{n:.0f}"


def candidate_reports(r):
    """Report codes to look in, newest first: GoblinRecorder's films with a Warcraft Logs link, then
    your account's reports from the last week."""
    codes, player = [], ""
    try:
        folder = r.load_config().get("folder")
        for v in r.video_files(folder) if folder else []:
            code = (v.get("wcl") or {}).get("code")
            if code:  # a WoW film – a CS2 film's player is the Steam name
                player = player or v.get("player", "")
            if code and code not in codes:
                codes.append(code)
    except Exception:  # noqa: BLE001 – the films are only a shortcut
        pass
    try:  # WoW Stats' history keeps the links when the films are removed ("senaste" found nothing, 24 Oct)
        runs = sorted((v for v in r.wow_history().values() if isinstance(v, dict) and v.get("url")),
                      key=lambda v: -(v.get("started") or 0))
        for v in runs:
            player = player or v.get("player", "")
            m = re.search(r"reports/([A-Za-z0-9]{16})", v["url"])
            if m and m.group(1) not in codes:
                codes.append(m.group(1))
    except Exception:  # noqa: BLE001
        pass
    user =(r.wcl_load().get("users") or {}).get(player) if player else None
    if user:
        now = time.time() * 1000
        try:
            data = r.wcl_query("query($u:Int,$from:Float,$to:Float){ reportData { reports(userID:$u, startTime:$from,"
                               " endTime:$to, limit: 5) { data { code startTime } } } }",
                               {"u": user, "from": now - 7 * 24 * 3600 * 1000, "to": now})
            recent = sorted(data["reportData"]["reports"]["data"], key=lambda x: -x["startTime"])
            codes = [x["code"] for x in recent if x["code"] not in codes] + codes
        except Exception:  # noqa: BLE001
            pass
    return codes[:6], player


def find_fight(r, query):
    """(report, fight) for the query: a report link/code (+ #fight=N), a boss name, "pull N",
    or the latest boss pull."""
    m = re.search(r"reports/([A-Za-z0-9]{16})(?:#.*?fight=(\d+))?", query) or re.search(r"\b([A-Za-z0-9]{16})\b", query)
    codes, player = ([m.group(1)], "") if m else candidate_reports(r)
    wanted = int(m.group(2)) if m and m.lastindex and m.lastindex >= 2 and m.group(2) else None
    pull = re.search(r"\b(?:pull|försök|forsok)\s*(\d+)", query, re.I)
    key = not m and MPLUS_WORDS.search(query)
    # "senaste nyckeln" (punkt 18, 7 Nov): the newest key in the reports above, newest first – your own
    # uploads, then GoblinRecorder's films and WoW Stats' history. (8 Nov: WoW Stats first gave Den of
    # Nalorakk – GoblinRecorder hadn't recorded the later Murder Row, but Archon had uploaded it.)
    words = [] if key else [w for w in re.findall(r"[\w']+", query.lower())
             if w not in ("senaste", "sista", "pull", "pullen", "wipe", "wipen", "kill", "på", "vi", "den", "fight",
                          "alla", "boss", "bossen", "the", "and", "och", "wipade", "dog", "varför")
             and not w.isdigit() and len(w) > 2]

    def score(name):  # the name matching the most words wins, then the newest (7 Nov: "The Coiled Altar" found
        name = str(name).lower()  # The Blinding Vale through "the", and Altar of Fangs through "altar")
        return sum(1 for w in words if w in name.replace("'", "") or w in name)

    if not m and words:
        # A boss by name: your own latest fight against it (WoW Stats' history), not the newest report that has
        # it – a raid you joined is in someone else's report, where the boss was killed again after you left
        # (25 Oct: haren's report, fight 33, instead of the GOBLINCAKES kill)
        try:
            mine = sorted((v for v in r.wow_history().values() if isinstance(v, dict) and v.get("url")
                           and score(v.get("name", ""))), key=lambda v: (-score(v.get("name", "")), -(v.get("started") or 0)))
        except Exception:  # noqa: BLE001 – the history is only a shortcut
            mine = []
        own = re.search(r"reports/([A-Za-z0-9]{16})(?:#.*?fight=(\d+))?", mine[0]["url"]) if mine else None
        if own:
            codes = [own.group(1)]
            wanted = int(own.group(2)) if own.group(2) and not pull else None
            player = player or mine[0].get("player", "")
    for code in codes:
        rep = r.wcl_query("query($c:String){ reportData { report(code:$c) { code title startTime zone { name }"
                          " fights(killType: Encounters) { id name kill bossPercentage fightPercentage startTime"
                          " endTime lastPhase difficulty encounterID keystoneLevel keystoneBonus"
                          " dungeonPulls { name startTime endTime encounterID } } } } }", {"c": code})["reportData"]["report"]
        if not rep or not rep.get("fights"):
            continue
        fights = rep["fights"]
        if key:
            fights = [f for f in fights if f.get("keystoneLevel")]
        if wanted:
            fights = [f for f in fights if f["id"] == wanted]
        elif words:
            best = max((score(f["name"]) for f in fights), default=0)
            fights = [f for f in fights if best and score(f["name"]) == best] or (fights if m else [])
        if fights and pull:
            boss = fights[-1]["encounterID"]
            same = [f for f in rep["fights"] if f["encounterID"] == boss]
            n = int(pull.group(1))
            fights = [same[n - 1]] if 0 < n <= len(same) else []
        if fights:
            return rep, fights[-1], player
    raise ToolError("hittade ingen sådan pull i dina senaste rapporter på Warcraft Logs (bara uppladdade, "
                    "publika loggar – eller ge rapportens länk)")


ALL_WORDS = re.compile(r"\b(?:alla|allihop|varje|samtliga|all|every|bossar|bossarna)\b", re.I)
MPLUS_WORDS = re.compile(r"(?:\bm\+|\bmythic\s*\+|\bmythic\s*plus\b|\bmplus\b|\bnyckel|\bnycklar|\bnyckeln\b|\bkey(?:s|en)?\b|\bkeystone)", re.I)


# Cooldowns worth reporting (the game's English names, as in Warcraft Logs): raid-wide, on someone
# else, on yourself, Bloodlust and the like, and damage cooldowns (only shown when one ability or
# enemy is asked about – too many otherwise).
RAID_CDS = ("Spirit Link Totem", "Healing Tide Totem", "Tranquility", "Divine Hymn", "Power Word: Barrier",
            "Evangelism", "Rapture", "Apotheosis", "Aura Mastery", "Revival", "Restoral", "Rewind",
            "Zephyr", "Dream Flight", "Emerald Communion", "Rallying Cry", "Anti-Magic Zone", "Darkness",
            "Vampiric Embrace", "Convoke the Spirits", "Ancestral Protection Totem")
EXTERNAL_CDS = ("Pain Suppression", "Guardian Spirit", "Ironbark", "Life Cocoon", "Blessing of Sacrifice",
                "Blessing of Protection", "Blessing of Spellwarding", "Lay on Hands", "Time Dilation",
                "Intervene", "Power Infusion")
PERSONAL_CDS = ("Healthstone", "Demonic Healthstone", "Death Pact", "Ice Block", "Ice Cold", "Alter Time", "Greater Invisibility", "Mirror Image",
                "Divine Shield", "Divine Protection", "Ardent Defender", "Guardian of Ancient Kings",
                "Shield of Vengeance", "Astral Shift", "Unending Resolve", "Dark Pact", "Barkskin",
                "Survival Instincts", "Frenzied Regeneration", "Renewal", "Icebound Fortitude",
                "Anti-Magic Shell", "Lichborne", "Vampiric Blood", "Blur", "Netherwalk", "Fiery Brand",
                "Cloak of Shadows", "Evasion", "Feint", "Crimson Vial", "Aspect of the Turtle",
                "Survival of the Fittest", "Exhilaration", "Fortifying Brew", "Diffuse Magic",
                "Dampen Harm", "Touch of Karma", "Obsidian Scales", "Renewing Blaze", "Die by the Sword",
                "Enraged Regeneration", "Shield Wall", "Last Stand", "Spell Reflection", "Desperate Prayer",
                "Dispersion", "Fade")
LUST = ("Bloodlust", "Heroism", "Time Warp", "Fury of the Aspects", "Primal Rage", "Ancient Hysteria")
DPS_CDS = ("Avenging Wrath", "Breath of Sindragosa", "Invoke Chi-Ji, the Red Crane", "Tip the Scales", "Crusade", "Pillar of Frost", "Empower Rune Weapon", "Army of the Dead",
           "Dark Transformation", "Unholy Assault", "Abomination Limb", "Apocalypse", "Dancing Rune Weapon",
           "Metamorphosis", "The Hunt", "Celestial Alignment", "Incarnation: Chosen of Elune",
           "Incarnation: Avatar of Ashamane", "Berserk", "Force of Nature", "Dragonrage", "Deep Breath",
           "Breath of Eons", "Trueshot", "Bestial Wrath", "Call of the Wild", "Coordinated Assault",
           "Combustion", "Icy Veins", "Arcane Surge", "Invoke Xuen, the White Tiger",
           "Storm, Earth, and Fire", "Celestial Conduit", "Voidform", "Dark Ascension", "Shadowfiend",
           "Adrenaline Rush", "Shadow Blades", "Deathmark", "Kingsbane", "Shadow Dance", "Ascendance",
           "Stormkeeper", "Feral Spirit", "Doom Winds", "Summon Darkglare", "Summon Demonic Tyrant",
           "Summon Infernal", "Avatar", "Recklessness", "Bladestorm", "Ravager", "Thunderous Roar")
RARE_CASTS = 12  # cast at most this often in the pull = not the rotation
SKIP_RARE = {"Auto Shot", "Melee", "Mark of the Wild", "Power Word: Fortitude", "Arcane Intellect", "Battle Shout",
             "Skyfury", "Blessing of the Bronze", "Devotion Aura", "Raise Ally", "Rebirth", "Revive Pet",
             "Call Pet 1", "Lightning Shield", "Death's Advance", "Wild Charge", "Heroic Leap", "Shimmer",
             "Blink", "Disengage", "Dash", "Divine Steed", "Gust of Wind", "Aspect of the Cheetah",
             "Dark Command", "Hand of Reckoning", "Taunt", "Growl", "Provoke", "Death Grip", "Flap"}
CD_KIND = {**{n: "dps" for n in DPS_CDS}, **{n: "egen" for n in PERSONAL_CDS},
           **{n: "extern" for n in EXTERNAL_CDS}, **{n: "lust" for n in LUST},
           **{n: "raid" for n in RAID_CDS}}
CD_FILTER = "ability.name in (" + ", ".join(f'"{n}"' for n in CD_KIND) + ")"

# The defensive side (punkt 18, 7 Nov – the user's idea after carried.io): was a defensive up when the big hit came
# or someone died, which own defensives each player used, and CC per player. Only facts and numbers, no grades
# (the user's choice). Retail names; when Warcraft Logs has WoW Forever, its lists go next to these.
# Defensives that lower the damage while their buff is up; heals (Healthstone, Exhilaration …) only show around deaths.
HEAL_CDS = ("Healthstone", "Demonic Healthstone", "Exhilaration", "Crimson Vial", "Renewal", "Death Pact")
GROUP_DR = ("Spirit Link Totem", "Power Word: Barrier", "Rallying Cry", "Anti-Magic Zone", "Darkness", "Aura Mastery")
DEF_BUFFS = {**{n: "raid" for n in GROUP_DR},
             **{n: "extern" for n in EXTERNAL_CDS if n not in ("Power Infusion", "Intervene", "Lay on Hands")},
             **{n: "egen" for n in PERSONAL_CDS if n not in HEAL_CDS}}
DEF_FILTER = "ability.name in (" + ", ".join(f'"{n}"' for n in DEF_BUFFS) + ")"
BIG_HIT = 0.4  # a hit of at least this much of the player's max health, before armor and defensives = a big hit
# Crowd control a player casts (stuns, fears, knockbacks, roots, AoE silences, grips) – interrupts have their own table
CC_SPELLS = ("Hammer of Justice", "Blinding Light", "Repentance", "Turn Evil", "Leg Sweep", "Paralysis",
             "Ring of Peace", "Shockwave", "Storm Bolt", "Intimidating Shout", "Kidney Shot", "Cheap Shot",
             "Blind", "Sap", "Gouge", "Asphyxiate", "Gorefiend's Grasp", "Shadowfury", "Mortal Coil", "Fear",
             "Howl of Terror", "Axe Toss", "Banish", "Chaos Nova", "Fel Eruption", "Imprison", "Sigil of Misery",
             "Sigil of Chains", "Sigil of Silence", "Polymorph", "Ring of Frost", "Dragon's Breath", "Blast Wave",
             "Supernova", "Frost Nova", "Psychic Scream", "Psychic Horror", "Holy Word: Chastise",
             "Shackle Undead", "Mind Control", "Capacitor Totem", "Hex", "Thunderstorm", "Earthbind Totem",
             "Incapacitating Roar", "Mighty Bash", "Maim", "Typhoon", "Ursol's Vortex", "Mass Entanglement",
             "Entangling Roots", "Solar Beam", "Hibernate", "Cyclone", "Intimidation", "Binding Shot",
             "Freezing Trap", "Tar Trap", "High Explosive Trap", "Bursting Shot", "Scatter Shot", "Sleep Walk",
             "Landslide", "Tail Swipe", "Wing Buffet", "Oppressing Roar", "War Stomp", "Quaking Palm",
             "Haymaker", "Bull Rush",
             # 18 Nov: Eyrea's Earthgrab Totem was missing – Kakan said she used no CC
             "Earthgrab Totem", "Sundering", "Lightning Lasso", "Shining Force", "Blinding Sleet", "Death Grip",
             "Void Tendrils")
CC_FILTER = "ability.name in (" + ", ".join(f'"{n}"' for n in CC_SPELLS) + ")"

FIGHT_QUERY = ("query($c:String,$f:[Int]){ reportData { report(code:$c) {"
               " deaths: table(dataType: Deaths, fightIDs:$f)"
               " taken: table(dataType: DamageTaken, fightIDs:$f, viewBy: Ability, hostilityType: Friendlies)"
               " ints: table(dataType: Interrupts, fightIDs:$f)"
               " disp: table(dataType: Dispels, fightIDs:$f)"
               " } } }")

_names = {}  # report code → (ability names by game id, actors by id)


def report_names(r, code):
    if code not in _names:
        md = r.wcl_query("query($c:String){ reportData { report(code:$c) { masterData {"
                         " abilities { gameID name } actors { id name type petOwner } } } } }",
                         {"c": code})["reportData"]["report"]["masterData"]
        _names[code] = ({a["gameID"]: a["name"] for a in md.get("abilities") or []},
                        {a["id"]: a for a in md.get("actors") or []})
    return _names[code]


def events(r, code, fight, pages=8, limit=5000, resources=False, **args):
    """Events in a fight, every page (args: dataType, hostilityType, abilityID, targetID, filterExpression);
    resources = the target's health and max health on each damage event."""
    types = {"dataType": "EventDataType", "hostilityType": "HostilityType", "abilityID": "Float",
             "targetID": "Int", "filterExpression": "String"}
    decl = "".join(f", ${k}:{types[k]}" for k in args)
    call = "".join(f", {k}:${k}" for k in args)
    query = (f"query($c:String,$f:[Int],$s:Float,$e:Float{decl}){{ reportData {{ report(code:$c) {{"
             f" events(fightIDs:$f, startTime:$s, endTime:$e, limit: {limit}{call}"
             f"{', includeResources: true' if resources else ''}) {{ data nextPageTimestamp }} }} }} }}")
    out, start = [], fight["startTime"]
    for _ in range(pages):
        ev = r.wcl_query(query, {"c": code, "f": [fight["id"]], "s": start, "e": fight["endTime"], **args}
                         )["reportData"]["report"]["events"]
        out += ev.get("data") or []
        start = ev.get("nextPageTimestamp")
        if not start:
            break
    return out


def cooldowns(r, rep, fight):
    """The fight's cooldowns in order: {t (ms into the pull), who, name, kind, target}."""
    abilities, actors = report_names(r, rep["code"])
    out, last = [], {}
    for e in events(r, rep["code"], fight, dataType="Casts", hostilityType="Friendlies", filterExpression=CD_FILTER):
        name = abilities.get(e.get("abilityGameID"), "")
        who = (actors.get(e.get("sourceID")) or {}).get("name", "?")
        t = e["timestamp"] - fight["startTime"]
        if name not in CD_KIND or t - last.get((who, name), -99999) < 15000:
            continue  # channels (Divine Hymn) log a cast per tick
        last[(who, name)] = t
        target = (actors.get(e.get("targetID")) or {}).get("name")
        out.append({"t": t, "who": who, "name": name, "kind": CD_KIND[name],
                    "target": target if CD_KIND[name] == "extern" and target != who else None})
    return out


def owner_name(actors, i):
    """A pet's owner (the Felguard's Axe Toss is the warlock's), else the actor itself."""
    a = actors.get(i) or {}
    return (actors.get(a.get("petOwner")) or a).get("name", "?")


def defensive_windows(r, rep, fight):
    """{player: [(start, end, name, kind, from)]} – when each defensive buff was up (ms into the pull)."""
    abilities, actors = report_names(r, rep["code"])
    start, end = fight["startTime"], fight["endTime"]
    out, open_ = {}, {}
    for e in events(r, rep["code"], fight, dataType="Buffs", hostilityType="Friendlies", filterExpression=DEF_FILTER):
        name = abilities.get(e.get("abilityGameID"), "")
        if name not in DEF_BUFFS:
            continue
        k = (e.get("targetID"), name)
        if e["type"] == "applybuff":
            open_[k] = (e["timestamp"], e.get("sourceID"))
        elif e["type"] == "removebuff":
            t0, src = open_.pop(k, (start, e.get("sourceID")))
            out.setdefault(k[0], []).append((t0 - start, e["timestamp"] - start, name, src))
    for (target, name), (t0, src) in open_.items():  # still up when the pull ended
        out.setdefault(target, []).append((t0 - start, end - start, name, src))
    named = {}
    for target, wins in out.items():
        who = (actors.get(target) or {}).get("name", "?")
        for a, b, name, src in wins:
            kind = DEF_BUFFS[name]
            if kind == "extern" and src == target:  # Blessing of Protection on yourself is your own
                kind = "egen"
            named.setdefault(who, []).append((a, b, name, kind, owner_name(actors, src)))
    return named


def big_hits(r, rep, fight):
    """The big hits on players (≥ BIG_HIT of max health before armor and defensives, not melee), the same ability
    on the same player within 3 s counted once: [{t, who, name, pct}]."""
    abilities, actors = report_names(r, rep["code"])
    code, start = rep["code"], fight["startTime"]
    probe = events(r, code, fight, pages=1, limit=400, resources=True, dataType="DamageTaken", hostilityType="Friendlies")
    lowest = min((e["maxHitPoints"] for e in probe if e.get("maxHitPoints")
                  and (actors.get(e.get("targetID")) or {}).get("type") == "Player"), default=0)
    if not lowest:
        return []
    hits = []
    for e in events(r, code, fight, resources=True, dataType="DamageTaken", hostilityType="Friendlies",
                    filterExpression=f"rawDamage > {int(lowest * BIG_HIT)}"):
        target = actors.get(e.get("targetID")) or {}
        if e.get("type") != "damage" or target.get("type") != "Player" or e.get("abilityGameID") == 1 \
                or not e.get("maxHitPoints"):
            continue
        raw = e.get("unmitigatedAmount") or (e.get("amount") or 0) + (e.get("absorbed") or 0) + (e.get("mitigated") or 0)
        pct = raw / e["maxHitPoints"]
        if pct < BIG_HIT:
            continue
        hit = {"t": e["timestamp"] - start, "who": target["name"], "name": abilities.get(e.get("abilityGameID"), "?"),
               "pct": pct}
        same = next((h for h in reversed(hits[-30:]) if h["who"] == hit["who"] and h["name"] == hit["name"]
                     and hit["t"] - h["t"] < 3000), None)
        if same:
            same["pct"] = max(same["pct"], pct)
        else:
            hits.append(hit)
    return hits


def cc_casts(r, rep, fight):
    """{player: {spell: casts}} – crowd control, a pet's under its owner."""
    abilities, actors = report_names(r, rep["code"])
    out = {}
    for e in events(r, rep["code"], fight, dataType="Casts", hostilityType="Friendlies", filterExpression=CC_FILTER):
        name = abilities.get(e.get("abilityGameID"), "")
        if e.get("type") == "cast" and name in CC_SPELLS:
            who = out.setdefault(owner_name(actors, e.get("sourceID")), {})
            who[name] = who.get(name, 0) + 1
    return out


_own_defs = {}  # report code → {player: {own defensives used anywhere in the report}}


def report_own_defensives(r, rep):
    """Each player's own defensives used in any pull or key of the report – to say which ones they have but did
    not use in this one (WCL doesn't tell what a character has, only what it cast)."""
    if rep["code"] in _own_defs:
        return _own_defs[rep["code"]]
    abilities, actors = report_names(r, rep["code"])
    own = [n for n, k in CD_KIND.items() if k == "egen"]
    flt = "ability.name in (" + ", ".join(f'"{n}"' for n in own) + ")"
    fights = rep.get("fights") or []
    out = {}
    if fights:
        span = {"id": 0, "startTime": min(f["startTime"] for f in fights), "endTime": max(f["endTime"] for f in fights)}
        query = ("query($c:String,$f:[Int],$s:Float,$e:Float,$x:String){ reportData { report(code:$c) {"
                 " events(fightIDs:$f, startTime:$s, endTime:$e, limit: 5000, dataType: Casts, hostilityType: Friendlies,"
                 " filterExpression:$x) { data nextPageTimestamp } } } }")
        t = span["startTime"]
        for _ in range(10):
            ev = r.wcl_query(query, {"c": rep["code"], "f": [f["id"] for f in fights], "s": t, "e": span["endTime"],
                                     "x": flt})["reportData"]["report"]["events"]
            for e in ev.get("data") or []:
                name = abilities.get(e.get("abilityGameID"), "")
                if e.get("type") == "cast" and name in own:
                    out.setdefault((actors.get(e.get("sourceID")) or {}).get("name", "?"), set()).add(name)
            t = ev.get("nextPageTimestamp")
            if not t:
                break
    _own_defs[rep["code"]] = out
    return out


def api_error(e):
    """The API's fault as a sentence. 429 = the client's points for the hour are used up (7 Nov: the tests used
    them all – GoblinRecorder's fetches share them)."""
    if "429" in str(e):
        return ToolError("Warcraft Logs timgräns är nådd (för många hämtningar den senaste timmen, även GoblinRecorders) "
                         "– försök igen om en stund, högst en timme")
    return ToolError(f"Warcraft Logs svarade inte: {e}")


_fights = {}  # (report, fight, its end, compact) → (data, stats): a pull that has ended doesn't change


def fight_data_stats(r, rep, fight, compact=False):
    """fight_data + the players' numbers, kept for the follow-up questions about the same pull."""
    key = (rep["code"], fight["id"], fight["endTime"], compact)
    if key not in _fights:
        if len(_fights) > 40:
            _fights.clear()
        _fights[key] = (fight_data(r, rep, fight, compact), r.wcl_stats({"code": rep["code"], "fight": fight["id"]}))
    return _fights[key]


def fight_data(r, rep, fight, compact=False, defensive=True):
    data = r.wcl_query(FIGHT_QUERY, {"c": rep["code"], "f": [fight["id"]]})["reportData"]["report"]
    data["cooldowns"] = cooldowns(r, rep, fight)
    if not defensive:  # one ability (wcl_ability) only needs the deaths and the cooldowns
        return data
    data["windows"] = defensive_windows(r, rep, fight)
    data["bighits"] = [] if compact else big_hits(r, rep, fight)  # every boss at once: 13 s more, 8 kB more
    data["cc"] = cc_casts(r, rep, fight)
    data["owndefs"] = report_own_defensives(r, rep)
    return data


def cd_text(c):
    return f"{mmss(c['t'])} {c['who']} {c['name']}{' på ' + c['target'] if c.get('target') else ''} ({c['kind']})"


def wcl_pull(query=""):
    r = recorder()
    table = re.search(r"(?:tabell|table)\s*:\s*(.+)$", query, re.I)
    if table:  # like an ability: the link may come before or after
        link = re.compile(r"\S*warcraftlogs\.com/reports/\S+|\b[A-Za-z0-9]{16}\b")
        links = " ".join(link.findall(table.group(1)))
        return wcl_table(r, f"{query[:table.start()]} {links}".strip(), " ".join(link.sub(" ", table.group(1)).split()))
    ability = re.search(r"(?:förmåga|formaga|ability|mekanik)\s*:?\s*(.+)$", query, re.I)
    if ability:  # the link may come before or after the name
        link = re.compile(r"\S*warcraftlogs\.com/reports/\S+|\b[A-Za-z0-9]{16}\b")
        wanted = link.sub(" ", ability.group(1))
        links = " ".join(link.findall(ability.group(1)))
        return wcl_ability(r, f"{query[:ability.start()]} {links}".strip(), " ".join(wanted.split()).strip(" \"'–-"))
    if ALL_WORDS.search(query):
        return wcl_all(r, query)
    try:
        rep, fight, player = find_fight(r, query)
        data, stats = fight_data_stats(r, rep, fight)
        data = {**data, "pulldeaths": pull_deaths(r, rep, fight)}
    except ToolError:
        raise
    except Exception as e:  # noqa: BLE001 – the API or the network
        raise api_error(e) from None
    return pull_text(rep, fight, player, data, stats)


def pull_text(rep, fight, player, data, stats, compact=False):
    """The pull as text for the AI; compact = fewer rows (several bosses in one answer)."""
    same = [f for f in rep["fights"] if f["encounterID"] == fight["encounterID"]]
    number = same.index(fight) + 1
    length = fight["endTime"] - fight["startTime"]
    diff = DIFFICULTY.get(fight.get("difficulty"), "")
    result = "KILL" if fight.get("kill") else f"WIPE på {fight.get('bossPercentage', 0):.1f} % bossliv (fas {fight.get('lastPhase') or '?'})"
    key = bool(fight.get("keystoneLevel"))
    if key:  # a whole Mythic+ key is one fight; keystoneBonus = how many levels the key went up (0 = not in time)
        diff = f"Mythic+ +{fight['keystoneLevel']}"
        bonus = fight.get("keystoneBonus")
        result = ("KLAR" if fight.get("kill") else "INTE KLAR") + (
            "" if bonus is None else f", {'i tid – nyckeln gick upp ' + str(bonus) + ' nivå' + ('er' if bonus > 1 else '') if bonus else 'inte i tid'}")
    pulls = fight.get("dungeonPulls") or []

    def where(t):  # in a key: which pull (boss or trash, by its main enemy) the time was in
        if not pulls:
            return ""
        at = t + fight["startTime"]
        n = next((i for i, p in enumerate(pulls, 1) if p["startTime"] - 2000 <= at <= p["endTime"] + 5000), 0)
        p = pulls[n - 1] if n else None
        return f" [pull {n}: {p['name']}{' (boss)' if p.get('encounterID') else ''}]" if p else " [mellan pulls]"
    out = [f"Warcraft Logs: {rep.get('title', '')} – {fight['name']} {diff}, pull {number} av {len(same)}: {result}, "
           f"{mmss(length)} lång.",
           f"Länk: https://www.warcraftlogs.com/reports/{rep['code']}#fight={fight['id']}"]
    if key:  # 18 Nov: Kakan called the key "The Council of Tribes Mythic+ +16" – a boss from the [pull …] tags
        out.append(f"Dungeon: {fight['name']} – namnen i [pull …] nedan är bossar och fiender i den, inte dungeonens namn.")
    if fight.get("kill") and not key:
        # 7 Nov: "varför dog vi på Twin Fangs?" – qwen3.5 read the kill as a wipe ("the first death decided it")
        out.append("OBS: det här var en KILL – bossen dog och ni vann pullen. Dödsfallen nedan kostade, men ledde inte "
                   "till en wipe." + (" Wipes på bossen: pull " + ", ".join(
                       str(i) for i, f in enumerate(same, 1) if not f.get("kill")) + " (fråga om `<boss> pull N`)."
                       if any(not f.get("kill") for f in same) else ""))
    if player and not compact:
        out.append(f"Användarens karaktär: {player.split('-')[0]}")
    if not compact:
        out.append(summary_text(fight, data, stats, same, result))

    def table(key):
        v = data.get(key) or {}
        return (v.get("data") or {}) if isinstance(v, dict) else {}

    def groups(t):  # interrupt/dispel tables: one entry per enemy ability, sometimes one level down
        out_ = []
        for e in t.get("entries") or []:
            out_ += e.get("entries") if isinstance(e.get("entries"), list) else [e]
        return out_

    limit = 8 if compact else 20
    deaths = sorted(table("deaths").get("entries") or [], key=lambda d: d.get("timestamp", 0))
    if deaths:
        out.append("\nDödsfall i ordning (tid in i pullen – vem – dödande förmåga och från vem – skada sista sekunderna):")
        for d in deaths[:limit]:
            dmg = d.get("damage") or {}
            ability = (d.get("killingBlow") or {}).get("name") or "?"
            src = ", ".join(s["name"] for s in (dmg.get("sources") or [])[:2])
            top = ", ".join(f"{a['name']} {short(a.get('total'))}" for a in sorted(
                dmg.get("abilities") or [], key=lambda a: -a.get("total", 0))[:3])
            t = d.get("timestamp", 0) - fight["startTime"]
            out.append(f"- {mmss(t)}{where(t)} {d['name']} ({d.get('icon', d.get('type', '')).replace('-', ' ')})"
                       f" – {ability}{' (' + src + ')' if src else ''}; {top}")
        if len(deaths) > limit:
            out.append(f"- … och {len(deaths) - limit} till")
    else:
        out.append("\nInga dödsfall.")
    taken = sorted(table("taken").get("entries") or [], key=lambda a: -a.get("total", 0))[:6 if compact else 10]
    if taken:
        out.append(f"\nSkadan {'gruppen' if key else 'raiden'} tog, mest först (förmåga – från – totalt – träffar):")
        for a in taken:
            hits = (a.get("hitCount") or 0) + (a.get("tickCount") or 0)
            out.append(f"- {a['name']} – {a.get('actorName', '?')} – {short(a.get('total'))} – {hits}")
    cds = [c for c in data.get("cooldowns") or [] if c["kind"] != "dps" and (not compact or c["kind"] != "egen")]
    if cds:
        out.append("\nCooldowns" + (" (raid, lust och på andra)" if compact else "") +
                   " i tidsordning (tid vem förmåga (sort: raid, lust, extern = på någon annan, egen = försvar"
                   " på sig själv)); skade-cooldowns finns bara när du frågar om en förmåga/fiende:")
        for c in cds[:30 if compact else 120]:
            out.append(f"- {cd_text(c)}")
    else:
        out.append("\nInga raid-cooldowns hittades i loggen.")
    ints = groups(table("ints"))
    if ints:
        out.append("\nInterrupts (fiendens förmåga – påbörjade – avbrutna – vem avbröt):")
        for g in sorted(ints, key=lambda g: -(g.get("spellsBegun") or 0))[:4 if compact else 8]:
            who = ", ".join(f"{d['name']} {d.get('total', 0)}" for d in sorted(
                g.get("details") or [], key=lambda d: -d.get("total", 0)))
            out.append(f"- {g['name']} – {g.get('spellsBegun', 0)} – {g.get('spellsInterrupted', 0)} – {who or 'ingen'}")
    disp = groups(table("disp"))
    if disp and not compact:
        out.append("\nDispels (debuff – vem tog bort den, antal):")
        for g in disp[:8]:
            who = ", ".join(f"{d['name']} {d.get('total', 0)}" for d in sorted(
                g.get("details") or [], key=lambda d: -d.get("total", 0)))
            out.append(f"- {g['name']} – {who}")
    out += defensive_text(fight, data, stats, deaths[:limit], where, compact)
    players = stats.get("players") or []
    if players:
        # With words, not bare numbers between dashes (22 Nov: qwen3.5 read Schjoo's 352 DPS as 352 k and
        # Razerharanir's 932 HPS as "932 k, störst healer", and left out the tanks)
        out.append("\nSpelarna (DPS = skada gjord per sekund, HPS = healing per sekund – inte skada tagen):")
        for p in players:
            parse = f" · parse {p['parse']:.0f}" if p.get("parse") is not None else ""
            out.append(f"- {p['name']} ({ROLE_WORD.get(p['role'], p['role'])}, {p['spec']} {p['class']}): DPS {short(p['dps'])} · HPS {short(p['hps'])}"
                       f" · dödsfall {p['deaths']}{parse}")
    if len(same) > 1:
        out.append(f"\nAlla pulls på {fight['name']} i rapporten (nr – resultat – tid – hur många spelare som dog):")
        for i, f in enumerate(same, 1):
            res = "KILL" if f.get("kill") else f"wipe vid {f.get('bossPercentage', 0):.1f} % bossliv fas {f.get('lastPhase') or '?'}"
            mark = "  ← den här" if f is fight else ""
            died = (data.get("pulldeaths") or {}).get(f["id"])
            out.append(f"- {i} – {res} – {mmss(f['endTime'] - f['startTime'])}"
                       + (f" – {died} dog" if died is not None else "") + mark)
    return "\n".join(out)


def up_at(windows, who, t):
    """The defensives up on a player at a time (ms into the pull)."""
    return sorted({f"{n} ({k}{', från ' + src if k != 'egen' and src != who else ''})"
                   for a, b, n, k, src in windows.get(who, []) if a - 300 <= t <= b + 300})


def summary_text(fight, data, stats, same, result):
    """A few plain lines first (22 Nov: qwen3.5 put Drõw's Vampiric Blood from the cooldown list "uppe vid
    dödsfallen" – Drõw didn't die; the details are ~9 000 characters, a small model holds on to the top better)."""
    deaths = sorted((((data.get("deaths") or {}).get("data") or {}).get("entries") or []),
                    key=lambda d: d.get("timestamp", 0))
    windows = data.get("windows") or {}
    names = [p["name"] for p in stats.get("players") or []]
    dead = []
    for d in deaths[:8]:
        t = d.get("timestamp", 0) - fight["startTime"]
        up = up_at(windows, d["name"], t)
        dead.append(f"{d['name']} {mmss(t)} (uppe vid döden: {', '.join(up) if up else 'ingen defensiv'})")
    alive = len([n for n in names if n not in {d["name"] for d in deaths}])
    line = f"SAMMANFATTNING (läs först): {result}. "
    line += (f"{len(deaths)} dödsfall: " + "; ".join(dead) + (f" … och {len(deaths) - 8} till" if len(deaths) > 8 else "")
             + "." if deaths else "Ingen dog.")
    if names:
        line += f" Överlevde: {alive} av {len(names)} spelare."
    others = data.get("pulldeaths") or {}
    rest = [f"pull {i} {'KILL' if f.get('kill') else 'wipe'} – {others[f['id']]} dog" for i, f in enumerate(same, 1)
            if f is not fight and f["id"] in others]
    if rest:
        line += " Andra pulls på bossen: " + ", ".join(rest) + "."
    return line


_pull_deaths = {}  # (report, the boss's pulls and their ends) → {fight id: players who died}


def pull_deaths(r, rep, fight):
    """How many players died in each pull on the boss – one fetch for all of them."""
    same = [f for f in rep["fights"] if f["encounterID"] == fight["encounterID"]]
    if len(same) < 2 or fight.get("keystoneLevel"):
        return {}
    key = (rep["code"], tuple((f["id"], f["endTime"]) for f in same))
    if key not in _pull_deaths:
        try:
            got = r.wcl_query("query($c:String,$f:[Int]){ reportData { report(code:$c) { t: table(dataType: Deaths, "
                              "fightIDs:$f) } } }", {"c": rep["code"], "f": [f["id"] for f in same]})
            entries = ((got["reportData"]["report"].get("t") or {}).get("data") or {}).get("entries") or []
        except Exception:  # noqa: BLE001 – only the count is missing
            return {}
        per = {}
        for e in entries:
            per.setdefault(e.get("fight"), set()).add(e.get("name"))
        _pull_deaths[key] = {f["id"]: len(per.get(f["id"], ())) for f in same}  # 0 = nobody died
    return _pull_deaths[key]


def defensive_text(fight, data, stats, deaths, where, compact):
    """The defensive side (punkt 18): defensives at each death and at the big hits, own defensives per player, CC."""
    out = []
    windows, cds = data.get("windows") or {}, data.get("cooldowns") or []
    roles = {p["name"]: p["role"] for p in stats.get("players") or []}
    up = lambda who, t: up_at(windows, who, t)  # noqa: E731
    if deaths:
        out.append("\nDefensiver vid dödsfallen (UPPE VID DÖDEN = det enda som skyddade just då; ANVÄNT TIDIGARE = egna "
                   "defensiver/heals tidigare i " + ("nyckeln" if fight.get("keystoneLevel") else "pullen")
                   + " med tid, var INTE uppe vid döden om de inte också står under uppe):")
        for d in deaths:
            who, t = d["name"], d.get("timestamp", 0) - fight["startTime"]
            before = {}  # name → its times, the one used last first
            for c in cds:
                if c["who"] == who and c["kind"] == "egen" and c["t"] <= t:
                    before.setdefault(c["name"], []).append(mmss(c["t"]))
            used = {c["name"] for c in cds if c["who"] == who and c["kind"] == "egen"}
            unused = sorted((data.get("owndefs") or {}).get(who, set()) - used)
            given = [f"{c['name']} från {c['who']} {mmss(c['t'])}" for c in cds
                     if c["kind"] == "extern" and c.get("target") == who and t - 30000 <= c["t"] <= t]
            role = {"tanks": "tank", "healers": "healer", "dps": "dps"}.get(roles.get(who), "")
            out.append(f"- {mmss(t)}{where(t)} {who}{' (' + role + ')' if role else ''}: UPPE VID DÖDEN: {', '.join(up(who, t)) or 'ingen'} | ANVÄNT TIDIGARE: "
                       + ("; ".join(f"{n} {', '.join(ts[-4:])}" for n, ts in
                                     before.items()) or "inga")
                       + (f" | extern på hen (30 s före): {', '.join(given)}" if given else "")
                       + (f" | inte använda här (fanns i andra pulls): {', '.join(unused)}" if unused else ""))
    hits = data.get("bighits") or []
    if hits:
        per = {}
        for h in hits:
            h["up"] = up(h["who"], h["t"])
            per.setdefault(h["who"], []).append(h)
        out.append(f"\nStora smällar (en träff ≥ {BIG_HIT * 100:.0f} % av spelarens maxliv före armor och defensiver, inte "
                   "melee), per spelare" + ("" if compact else "; de största med tid, förmåga, % av maxliv och vad som var uppe") + ":")
        for who, hs in sorted(per.items(), key=lambda x: (roles.get(x[0]) != "tanks", -len(x[1]))):
            own = sum(1 for h in hs if any("(egen" in u for u in h["up"]))
            other = sum(1 for h in hs if h["up"] and not any("(egen" in u for u in h["up"]))
            line = (f"- {who}{' (tank)' if roles.get(who) == 'tanks' else ''}: {len(hs)} smällar – {own} med egen defensiv "
                    f"uppe, {other} med bara extern/raid uppe, {len(hs) - own - other} utan någon defensiv")
            if not compact:
                top = sorted(hs, key=lambda h: -h["pct"])[:3]
                line += ". Största: " + "; ".join(f"{mmss(h['t'])}{where(h['t'])} {h['name']} {h['pct'] * 100:.0f} % "
                                         f"({', '.join(h['up']) or 'ingen uppe'})" for h in top)
            out.append(line)
    if not compact:
        players = [p["name"] for p in stats.get("players") or []] or sorted({c["who"] for c in cds})
        rows = []
        for who in players:
            mine = {}
            for c in cds:
                if c["who"] == who and c["kind"] == "egen":
                    mine[c["name"]] = mine.get(c["name"], 0) + 1
            unused = sorted((data.get("owndefs") or {}).get(who, set()) - set(mine))
            rows.append(f"- {who}: " + (", ".join(f"{n} {v}" for n, v in sorted(mine.items(), key=lambda x: -x[1])) or "inga")
                        + (f" | inte här: {', '.join(unused)}" if unused else ""))
        out.append("\nEgna defensiver och heals per spelare (antal gånger här | använda i andra pulls i rapporten men "
                   "inte här – vad en karaktär har syns inte i loggen, bara vad den använde):")
        out += rows
    cc = data.get("cc") or {}
    out.append("\nCC per spelare (stun, fear, knockback, root, silence m.m. – antal casts; interrupts står ovan):"
               if cc else "\nIngen CC (stun, fear, knockback …) i loggen.")
    for who, spells in sorted(cc.items(), key=lambda x: -sum(x[1].values())):
        out.append(f"- {who}: {sum(spells.values())} – " + ", ".join(
            f"{n} {v}" for n, v in sorted(spells.items(), key=lambda x: -x[1])))
    return out


def wcl_all(r, query):
    """Every boss in one report: the kill (else the last pull) per boss, in the order they were fought."""
    m = re.search(r"reports/([A-Za-z0-9]{16})", query) or re.search(r"\b([A-Za-z0-9]{16})\b", query)
    try:
        codes, player = ([m.group(1)], "") if m else candidate_reports(r)
        for code in codes:
            rep, _, player2 = find_fight(r, f"reports/{code}")
            break
        else:
            raise ToolError("hittade ingen rapport på Warcraft Logs – ge rapportens länk")
        player = player or player2
        bosses = {}
        for f in rep["fights"]:  # the kill wins, else the latest pull
            b = bosses.get(f["encounterID"])
            if not b or not b.get("kill"):
                bosses[f["encounterID"]] = f
        chosen = sorted(bosses.values(), key=lambda f: f["startTime"])
        parts = [f"Warcraft Logs: {rep.get('title', '')} – {len(chosen)} bossar i rapporten "
                 f"({', '.join(f['name'] + (' (kill)' if f.get('kill') else ' (ingen kill)') for f in chosen)})."
                 " Analysera varje boss för sig, sedan det som går igen."]
        if player:
            parts.append(f"Användarens karaktär: {player.split('-')[0]}")
        for f in chosen:
            data, stats = fight_data_stats(r, rep, f, compact=True)
            parts.append("\n══════ " + f["name"] + " ══════\n" + pull_text(rep, f, "", data, stats, compact=True))
        parts.append("\nOBS: här finns inte skade-cooldowns, de stora smällarna per spelare eller vad som hände under en "
                     "viss förmåga eller fiende (smällarna: be om bossen för sig, `<boss>`). "
                     "Frågar användaren om en förmåga/mekanik/fiende (t.ex. vilka som körde cooldowns på något), be nu "
                     "om den igen (warcraftlogs `<boss> förmåga: <namn>`) innan du svarar – gissa inte ur listorna ovan.")
    except ToolError:
        raise
    except Exception as e:  # noqa: BLE001 – the API or the network
        raise api_error(e) from None
    return "\n".join(parts)



def waves_of(times, gap):
    """Times (ms) → [start, end] groups where nothing happened for gap ms in between."""
    waves = []
    for t in sorted(set(times)):
        if waves and t - waves[-1][1] < gap:
            waves[-1][1] = t
        else:
            waves.append([t, t])
    return waves


def wcl_ability(r, boss_query, wanted):
    """One ability or enemy in one pull: every time it came, who got it, who took (or did) how much,
    who died during it and the cooldowns used around it – also damage cooldowns and lust."""
    try:
        rep, fight, _ = find_fight(r, boss_query or "senaste")
        abilities, actors = report_names(r, rep["code"])
        code, low = rep["code"], wanted.lower()
        ids = [i for i, n in abilities.items() if n.lower() == low] or \
              [i for i, n in abilities.items() if low in n.lower()][:4]
        enemies = [a for a in actors.values() if a.get("type") == "NPC" and a["name"].lower() == low]
        if not ids and not enemies:
            names = sorted(set(abilities.values()) | {a["name"] for a in actors.values() if a.get("type") == "NPC"})
            near = difflib.get_close_matches(wanted, names, n=6, cutoff=0.6)
            raise ToolError(f"ingen förmåga eller fiende som heter \"{wanted}\" i rapporten"
                            + (f" – menade du: {', '.join(near)}?" if near else ""))
        evs = []
        for i in ids:
            for src, dtype, host in (("e", "Buffs", "Enemies"), ("e", "Debuffs", "Enemies"), ("ec", "Casts", "Enemies"),
                                     ("fd", "Debuffs", "Friendlies"), ("fc", "Casts", "Friendlies"),
                                     ("dt", "DamageTaken", "Friendlies")):
                evs += [{**e, "src": src} for e in events(r, code, fight, dataType=dtype, hostilityType=host, abilityID=i)]
        casts = [e for e in events(r, code, fight, dataType="Casts", hostilityType="Friendlies")
                 if e["type"] == "cast" and (actors.get(e.get("sourceID")) or {}).get("type") == "Player"]
        hits = []  # damage on the enemy asked about
        for a in enemies:
            hits += events(r, code, fight, dataType="DamageDone", hostilityType="Friendlies", targetID=a["id"])
        kept = next((_fights[k] for k in _fights if k[:3] == (code, fight["id"], fight["endTime"])), None)
        data = kept[0] if kept else fight_data(r, rep, fight, defensive=False)
    except ToolError:
        raise
    except Exception as e:  # noqa: BLE001 – the API or the network
        raise api_error(e) from None

    start = fight["startTime"]
    who = lambda i: (actors.get(i) or {}).get("name", "?")  # noqa: E731
    what = (abilities[ids[0]] if ids else enemies[0]["name"])
    out = [f"Warcraft Logs: {rep.get('title', '')} – {fight['name']}, pull {fight['id']} i rapporten "
           f"({'KILL' if fight.get('kill') else 'wipe'}, {mmss(fight['endTime'] - start)} lång) – {what}.",
           f"Länk: https://www.warcraftlogs.com/reports/{code}#fight={fight['id']}"]
    if not evs and not hits:
        return "\n".join(out + ["Den syns inte i den här pullen (fråga om en annan pull eller boss)."])

    # When it came: the enemy's casts, its buffs that are removed again (not auras that last the
    # whole fight), debuffs on players, player casts, the damage, the enemy being hit
    ends = sorted(e["timestamp"] for e in evs if e["type"] in ("removebuff", "removedebuff"))
    applied = [e for e in evs if e["src"] == "e" and e["type"] in ("applybuff", "applydebuff")
               and any(0 < t - e["timestamp"] < 90000 for t in ends)]
    for times, gap in (([e["timestamp"] for e in evs if e["src"] == "ec" and e["type"] == "cast"]
                        + [e["timestamp"] for e in applied], 8000),
                       ([e["timestamp"] for e in evs if e["src"] == "fd" and e["type"] == "applydebuff"], 8000),
                       ([e["timestamp"] for e in evs if e["src"] == "fc" and e["type"] == "cast"], 8000),
                       ([e["timestamp"] for e in evs if e["src"] == "dt"], 4000),
                       ([e["timestamp"] for e in hits], 6000)):
        if times:
            waves = waves_of(times, gap)
            break
    for w in waves:  # a buff/debuff lasts until it is removed
        after = [t for t in ends if w[1] <= t < w[1] + 90000]
        w[1] = max(w[1], after[0] if after else w[1])
    if enemies and hits:  # the enemy: from the first to the last hit in each wave
        for w in waves:
            inside = [e["timestamp"] for e in hits if w[0] - 2000 <= e["timestamp"] <= w[1] + 30000]
            w[1] = max(w[1], max(inside) if inside else w[1])

    def tally(rows, key):
        out_ = {}
        for e in rows:
            if e["type"] == "damage":
                n = who(e.get(key))
                out_[n] = out_.get(n, 0) + (e.get("amount") or 0) + (e.get("absorbed") or 0)
        return sorted(out_.items(), key=lambda x: -x[1])

    # Everything a player casts rarely (trinkets, potions, cooldowns – whatever they are called this
    # season) counts; spells cast often are the rotation. The name lists only miss new things.
    count = {}
    for e in casts:
        k = (e["sourceID"], e.get("abilityGameID"))
        count[k] = count.get(k, 0) + 1
    players = sorted({who(e["sourceID"]) for e in casts})

    def rare(a, b):
        found, seen = {}, set()
        for e in casts:
            name = abilities.get(e.get("abilityGameID"), "?")
            k = (e["sourceID"], e.get("abilityGameID"))
            if a - 5000 <= e["timestamp"] <= b + 3000 and count[k] <= RARE_CASTS and k not in seen \
                    and CD_KIND.get(name) not in ("raid", "extern", "egen", "lust", "dps") and name not in SKIP_RARE:
                seen.add(k)
                found.setdefault(who(e["sourceID"]), []).append(f"{mmss(e['timestamp'] - start)} {name}")
        return found

    deaths = sorted(((data.get("deaths") or {}).get("data") or {}).get("entries") or [],
                    key=lambda d: d.get("timestamp", 0))
    out.append(f"Den kom {len(waves)} gång{'er' if len(waves) != 1 else ''}. Tiderna är från pullens början; "
               "cooldowns räknas från 5 s före till 3 s efter. Sort: dps = skade-cooldown, raid, lust, "
               "extern = på någon annan, egen = försvar på sig själv.")
    for n, (a, b) in enumerate(waves[:15], 1):
        inside = [e for e in evs if a - 1000 <= e["timestamp"] <= b + 1000]
        got = sorted({who(e.get("targetID")) for e in inside
                      if e["src"] == "fd" and e["type"] in ("applydebuff", "applydebuffstack", "refreshdebuff")})
        used = sorted({who(e.get("sourceID")) for e in inside if e["src"] == "fc" and e["type"] == "cast"})
        taken = tally([e for e in inside if e["src"] == "dt"], "targetID")
        done = tally([e for e in hits if a - 1000 <= e["timestamp"] <= b + 1000], "sourceID")
        long = b - a > 60000  # an aura or damage all through the pull: only its own deaths, no cooldowns
        died = [d for d in deaths if a <= d.get("timestamp", 0) <= b + 5000
                and (not long or (d.get("killingBlow") or {}).get("name", "").lower() == what.lower())]
        cds = [] if long else [c for c in data["cooldowns"] if a - start - 5000 <= c["t"] <= b - start + 3000]
        out.append(f"\n{n}. {mmss(a - start)}–{mmss(b - start)}"
                   + (" (pågår större delen av pullen – cooldowns visas inte, dödsfall bara av den)" if long else ""))
        if got:
            out.append(f"- Fick den: {', '.join(got)}")
        if used:
            out.append(f"- Använde den: {', '.join(used)}")
        if taken:
            out.append(f"- Skada av den: {short(sum(v for _, v in taken))} totalt; mest: "
                       + ", ".join(f"{w} {short(v)}" for w, v in taken[:6]))
        if done:
            out.append(f"- Skada på {enemies[0]['name']}: {short(sum(v for _, v in done))} totalt; "
                       + ", ".join(f"{w} {short(v)}" for w, v in done[:12]))
        out.append("- Dog under den (eller inom 5 s): " + ("; ".join(
            f"{d['name']} {mmss(d['timestamp'] - start)} av {(d.get('killingBlow') or {}).get('name', '?')}"
            for d in died) if died else "ingen"))
        if not long:
            out.append("- Cooldowns: " + ("; ".join(cd_text(c) for c in cds) if cds else "inga"))
            other = rare(a, b)
            if other:
                out.append("- Annat som castades sällan (trinkets, potions, andra cooldowns): " + "; ".join(
                    f"{p}: {', '.join(v)}" for p, v in sorted(other.items())))
            busy = {c["who"] for c in cds} | set(other)
            idle = [p for p in players if p not in busy]
            out.append("- Använde ingen cooldown, trinket eller potion här: " + (", ".join(idle) if idle else "alla använde något"))
    if len(waves) > 15:
        out.append(f"\n… och {len(waves) - 15} gånger till.")
    if len(waves) > 1:
        taken = tally([e for e in evs if e["src"] == "dt"], "targetID")
        if taken:
            out.append("\nSkada av den under hela pullen, mest först: "
                       + ", ".join(f"{w} {short(v)}" for w, v in taken[:10]))
        done = tally(hits, "sourceID")
        if done:
            out.append(f"\nSkada på {enemies[0]['name']} under hela pullen: "
                       + ", ".join(f"{w} {short(v)}" for w, v in done[:20]))
    return "\n".join(out)


# `<boss> tabell: <vad> [spelare: X] [tid: 3:24-3:29]` (22 Nov, the user: "Kakan kan hämta det som bes om" – "vem tog
# mest skada?" wasn't in the pull's data, and the whole log (~175 000 events a pull) doesn't fit her memory, so
# Warcraft Logs adds it up and she asks for the table she needs). The order matters: "skada tagen" before "skada".
TABLE_KINDS = (
    (r"skada\s*tagen|tagen\s*skada|tog\s*skada|damage\s*taken|\btaken\b", "DamageTaken", "skada tagen"),
    (r"skada|damage|\bdps\b", "DamageDone", "skada gjord"),
    (r"heal|läkning|lakning|\bhps\b", "Healing", "healing"),
    (r"debuff", "Debuffs", "debuffar"),
    (r"buff", "Buffs", "buffar"),
    (r"interrupt|kick|avbr", "Interrupts", "interrupts"),
    (r"dispel", "Dispels", "dispels"),
    (r"död|dod|death", "Deaths", "dödsfall"),
    (r"cast", "Casts", "casts"),
)
TABLE_ROWS = 20
ROLE_WORD = {"tanks": "tank", "healers": "healer"}
_tables = {}  # (report, fight, end, kind, player, start, end) → the table: a pull that has ended doesn't change


def table_request(text):
    """"skada tagen spelare: Tuborayray tid: 3:24-3:29" → (kind, label, player, (start ms, end ms) or None)."""
    tid = re.search(r"\btid\s*:?\s*(\d+):(\d\d)\s*[-–]\s*(\d+):(\d\d)", text, re.I)
    window = None
    if tid:
        a, b, c, d = (int(x) for x in tid.groups())
        window = ((a * 60 + b) * 1000, (c * 60 + d) * 1000)
        text = text[:tid.start()] + text[tid.end():]
    who = re.search(r"\bspelare\s*:?\s*(.+?)\s*$", text, re.I)
    player = who.group(1).strip(" \"'.,") if who else ""
    what = text[:who.start()] if who else text
    kind = next(((k, label) for pattern, k, label in TABLE_KINDS if re.search(pattern, what, re.I)), None)
    if not kind:
        raise ToolError("okänd tabell – välj en av: " + ", ".join(label for _, _, label in TABLE_KINDS)
                        + " (+ `spelare: <namn>` och/eller `tid: m:ss-m:ss`)")
    return kind[0], kind[1], player, window


def wcl_table(r, boss_query, request):
    """One of Warcraft Logs' tables for a pull – per player, or one player's per ability; a time window if asked."""
    kind, label, wanted, window = table_request(request)
    try:
        rep, fight, _ = find_fight(r, boss_query or "senaste")
        code = rep["code"]
        _, actors = report_names(r, code)
        players = {a["name"]: a for a in actors.values() if a.get("type") == "Player"}
        player = None
        if wanted:
            fold = lambda s: "".join(c for c in unicodedata.normalize("NFKD", s.casefold())  # noqa: E731
                                     if not unicodedata.combining(c))  # "Drow" = Drõw, "akii" = Akíí
            player = next((a for n, a in players.items() if fold(n) == fold(wanted)), None)
            start_of = [a for n, a in players.items() if fold(n).startswith(fold(wanted))]
            player = player or (start_of[0] if len(start_of) == 1 else None)  # "Tubo" = Tuborayray
            if not player:
                near = difflib.get_close_matches(wanted, list(players), n=6, cutoff=0.5)
                raise ToolError(f"ingen spelare som heter \"{wanted}\" i rapporten"
                                + (f" – menade du: {', '.join(near)}?" if near else f" (spelarna: {', '.join(sorted(players))})"))
        start, end = fight["startTime"], fight["endTime"]
        if window:
            start, end = start + window[0], min(end, start + window[1])
            if end <= start:
                raise ToolError(f"tiden ligger utanför pullen (den är {mmss(fight['endTime'] - fight['startTime'])} lång)")
        key = (code, fight["id"], fight["endTime"], kind, player and player["id"], start, end)
        if key not in _tables:
            args = f"dataType: {kind}, fightIDs:$f, startTime:$s, endTime:$e"
            if kind in ("DamageTaken", "Debuffs"):
                args += ", hostilityType: Friendlies"
            if kind in ("DamageTaken", "DamageDone", "Healing", "Casts"):
                args += ", viewBy: " + ("Ability" if player else "Source")
            if player and kind not in ("Interrupts", "Dispels", "Deaths"):
                args += f", sourceID: {int(player['id'])}"
            got = r.wcl_query("query($c:String,$f:[Int],$s:Float,$e:Float){ reportData { report(code:$c) {"
                              f" t: table({args}) roles: playerDetails(fightIDs:$f) }} }} }}",
                              {"c": code, "f": [fight["id"]], "s": start, "e": end})["reportData"]["report"]
            if len(_tables) > 60:
                _tables.clear()
            _tables[key] = ((got.get("t") or {}).get("data") or {}, (got.get("roles") or {}).get("data") or {})
        data, roles = _tables[key]
    except ToolError:
        raise
    except Exception as e:  # noqa: BLE001 – the API or the network
        raise api_error(e) from None
    role = {}
    for group, name in (("tanks", "tank"), ("healers", "healer"), ("dps", "dps")):
        for p in (roles.get("playerDetails") or {}).get(group) or []:
            role[p.get("name")] = name
    who = lambda n: f"{n} ({role[n]})" if n in role else n  # noqa: E731
    span = (f", {mmss(window[0])}–{mmss(min(window[1], fight['endTime'] - fight['startTime']))} in i pullen"
            if window else ", hela pullen")
    same = [f for f in rep["fights"] if f["encounterID"] == fight["encounterID"]]
    out = [f"Warcraft Logs-tabell: {fight['name']}, pull {same.index(fight) + 1} av {len(same)} "
           f"({'KILL' if fight.get('kill') else 'wipe'}, {mmss(fight['endTime'] - fight['startTime'])} lång) – {label}"
           f"{' för ' + who(player['name']) if player else ' – hela raiden, per buff/debuff' if kind in ('Buffs', 'Debuffs') else ' i ordning' if kind == 'Deaths' else ' per spelare'}{span}.",
           f"Länk: https://www.warcraftlogs.com/reports/{code}#fight={fight['id']}"]
    rows = table_rows(kind, data, player, who, fight)
    if not rows:
        return "\n".join(out + ["Inget i den här tabellen" + (" för spelaren" if player else "") + " (prova en annan tid eller tabell)."])
    out += rows[:TABLE_ROWS]
    if len(rows) > TABLE_ROWS:
        out.append(f"… och {len(rows) - TABLE_ROWS} rader till.")
    return "\n".join(out)


def table_rows(kind, data, player, who, fight):
    """The table as lines with words – 18 Nov/22 Nov: bare numbers between dashes were read in the wrong column."""
    entries = data.get("entries") or []
    if player and kind in ("DamageTaken", "DamageDone", "Healing", "Casts"):
        merged = {}  # one player's: the same name (and source) twice = one row
        for e in entries:
            k = (e.get("name"), e.get("actorName") if kind == "DamageTaken" else None)
            m = merged.setdefault(k, {**e, "total": 0, "hitCount": 0, "tickCount": 0})
            for f in ("total", "hitCount", "tickCount"):
                m[f] += e.get(f) or 0
        entries = list(merged.values())
    entries = sorted(entries, key=lambda e: -(e.get("total") or 0))
    noun = {"DamageTaken": "skada tagen", "DamageDone": "skada gjord", "Healing": "healing", "Casts": "casts"}.get(kind)
    if kind in ("DamageTaken", "DamageDone", "Healing", "Casts"):
        num = (lambda v: f"{v:.0f}") if kind == "Casts" else short
        out = []
        for e in entries:
            if player:  # one player's, per ability – what hit them / what they did, and from whom
                hits = (e.get("hitCount") or 0) + (e.get("tickCount") or 0)
                src = f" (från {e['actorName']})" if kind == "DamageTaken" and e.get("actorName") else ""
                out.append(f"- {e.get('name', '?')}{src} – {noun} {num(e.get('total'))}"
                           + (f" – {hits} träffar" if hits and kind != "Casts" else ""))
            else:
                merged = {}  # the same name twice (Lava Burst, Death Strike – two spell ids) = one
                for a in e.get("abilities") or []:
                    merged[a.get("name", "?")] = merged.get(a.get("name", "?"), 0) + (a.get("total") or 0)
                top = [{"name": n, "total": v} for n, v in sorted(merged.items(), key=lambda kv: -kv[1])[:3]]
                over = f" (overheal {short(e['overheal'])})" if kind == "Healing" and e.get("overheal") else ""
                out.append(f"- {who(e.get('name', '?'))} – {noun} {num(e.get('total'))}{over}"
                           + (" – mest: " + ", ".join(f"{a['name']} {num(a.get('total'))}" for a in top) if top else ""))
        return out
    if kind in ("Buffs", "Debuffs"):
        auras = sorted(data.get("auras") or [], key=lambda a: -(a.get("totalUptime") or 0))
        length = max(1, fight["endTime"] - fight["startTime"])
        return [f"- {a.get('name', '?')} – uppe {mmss(a.get('totalUptime') or 0)} ({100 * (a.get('totalUptime') or 0) / length:.0f} % av pullen)"
                f" – {a.get('totalUses') or 0} gånger" for a in auras]
    if kind in ("Interrupts", "Dispels"):
        groups = []
        for e in entries:
            groups += e.get("entries") if isinstance(e.get("entries"), list) else [e]
        per, out = {}, []
        for g in groups:
            for d in g.get("details") or []:
                if player and d.get("name") != player["name"]:
                    continue
                per[d.get("name")] = per.get(d.get("name"), 0) + (d.get("total") or 0)
            if kind == "Interrupts" and not player:
                out.append(f"- fiendens {g.get('name', '?')}: påbörjad {g.get('spellsBegun', 0)} gånger, avbruten "
                           f"{g.get('spellsInterrupted', 0)}, gick igenom {g.get('spellsCompleted', 0)}")
        word = "interrupts (kicks)" if kind == "Interrupts" else "dispels"
        return [f"- {who(n)} – {word} {v}" for n, v in sorted(per.items(), key=lambda kv: -kv[1])] + out
    if kind == "Deaths":
        deaths = sorted(data.get("entries") or [], key=lambda d: d.get("timestamp", 0))
        return [f"- {mmss(d.get('timestamp', 0) - fight['startTime'])} {who(d.get('name', '?'))} – dog av "
                f"{(d.get('killingBlow') or {}).get('name') or '?'}" for d in deaths
                if not player or d.get("name") == player["name"]]
    return []


def _v(x):
    return "–" if x is None else x


def last_played(R):
    """"När spelade jag wow senast?" (30 Nov): the latest raid evening and the latest key on their own lines with the
    date – the whole summary had both under "din senaste statistik" as if they were one evening."""
    runs = sorted((v for v in R.wow_history().values() if isinstance(v, dict) and v.get("started")),
                  key=lambda v: -v["started"])
    if not runs:
        return "Inga WoW-kvällar sparade än – GoblinRecorder sparar dem när loggen hämtas från Warcraft Logs."
    day = lambda v: time.strftime("%Y-%m-%d", time.localtime(v["started"]))  # noqa: E731
    who = lambda v: str(v.get("player", "")).split("-")[0]  # noqa: E731
    lines = ["Frågan gäller bara NÄR – svara kort med datumen nedan, ingen sammanställning av parses. Raidkvällen och "
             "nyckeln är olika dagar: blanda inte ihop dem.",
             f"Senast spelat (det som finns i Warcraft Logs): {day(runs[0])} ({who(runs[0])})"]
    raid = next((v for v in runs if v.get("kind") != "mplus"), None)
    if raid:
        evening = [v for v in runs if v.get("kind") != "mplus" and day(v) == day(raid) and who(v) == who(raid)]
        bosses = list(dict.fromkeys(v.get("name", "?") for v in reversed(evening)))
        kills = sum(v.get("result") == "kill" for v in evening)
        lines.append(f"Senaste raidkvällen: {day(raid)} ({who(raid)}, {raid.get('difficulty') or '?'}) – "
                     f"{', '.join(bosses)}; {kills} kills av {len(evening)} pulls")
    keys = [v for v in runs if v.get("kind") == "mplus"]
    if keys:
        latest = [v for v in keys if day(v) == day(keys[0])]
        lines.append(f"Senaste nycklarna: {day(keys[0])} ({who(keys[0])}) – "
                     + ", ".join(f"{v.get('name', '?')} +{v.get('level')} ({'i tid' if v.get('result') in ('kill', 'timed') else 'inte i tid'})"
                                 for v in reversed(latest)))
    lines.append("Spel utan logg till Warcraft Logs syns inte här.")
    return "\n".join(lines)


def wow_stats(query):
    """Goblin AI's ```wowstats tool (22 Oct, the user's wish): your parses per boss and dungeon, kills,
    item level – put together from GoblinRecorder's history (recorder.wow_overview), no calls."""
    sys.path.insert(0, os.environ.get("GOBLINCAKES_RECORDER_SHARE", "/usr/share/goblincakes/recorder"))
    import recorder as R  # noqa: PLC0415
    try:  # GoblinRecorder fetches only when someone looks (18 Nov): ask for tonight's numbers first
        R.wcl_ask_wait(45)
    except Exception:  # noqa: BLE001
        pass
    q = (query or "").lower()
    if "senast spela" in q:
        return last_played(R)
    days = int(m.group(1)) if (m := re.search(r"(\d+)\s*dag", q)) else 0
    folder = R.load_config()["folder"]
    o = R.wow_overview(folder, "", days)
    if not o["player"]:
        return "Inga WoW-siffror än – GoblinRecorder sparar dem när loggen för en inspelad pull hämtas från Warcraft Logs."
    # Every character (7 Nov, the user: the answer was about one character only): the one named, else the one
    # played last – and the others are named, so the AI knows they exist
    players = o.get("players") or [o["player"]]
    named = next((p for p in players if re.search(rf"\b{re.escape(p.split('-')[0].lower())}\b", q)), "")
    if named and named != o["player"]:
        o = R.wow_overview(folder, named, days)
    others = [p.split("-")[0] for p in players if p != o["player"]]
    every = []
    if others and not named and re.search(r"\b(?:alla|karaktärer|karaktärerna|chars?|twinks?|alts?)\b", q):
        for p in players:   # "alla mina karaktärer": a short line each, then the details of the latest
            x = R.wow_overview(folder, p, days)
            m = x["mplus"]
            raid = "; ".join(f"raid {d} parse bäst {_v(r['best'])} median {_v(r['median'])}" for d, r in x["raid"].items())
            every.append(f"- {x['name']} ({x['spec']} {x['class']}, ilvl {x['ilvl'] or '?'}): "
                         + "; ".join(t for t in (raid, f"M+ {m['runs']} nycklar, parse bäst {_v(m['best'])} median {_v(m['median'])}"
                                                 if m["runs"] else "") if t) or "inga siffror")
    # one spec at a time like the page (1 Nov): the one asked about, else the one played last
    asked = next((x["spec"] for x in o.get("specs", []) if x["spec"].lower() in q), "")
    if asked and asked != o["chosenSpec"]:
        o = R.wow_overview(folder, o["player"], days, "", asked)
    metric = "HPS" if o["role"] == "healers" else "DPS"
    lines = [f"{o['name']} – {o['spec']} {o['class']}, item level {o['ilvl'] or '?'}"
             + (f", de senaste {days} dagarna" if days else ", allt inspelat")
             + (" (bara den specen; spelar även " + ", ".join(x["spec"] for x in o["specs"] if x["spec"] != o["chosenSpec"])
                + " – nämn specen för dess siffror)" if len(o.get("specs", [])) > 1 else ""),
             "Parse = Warcraft Logs percentil (healers på HPS, andra på DPS); ilvl-parse = mot samma item level (i raid); i Mythic+ är parse mot samma nyckelnivå (det Warcraft Logs visar) och alla-parse mot alla nivåer. "
             "Färger hos WCL: 25 grön, 50 blå, 75 lila, 95 orange, 99 rosa, 100 guld."]
    if others:
        lines.insert(1, "Bara den här karaktären. Andra karaktärer med siffror: " + ", ".join(others)
                     + " – nämn namnet för deras siffror, eller \"alla karaktärer\".")
    if every:
        lines += ["\nALLA KARAKTÄRER (kort):"] + every
    # The newest of each, said outright: "senaste bossen" got the last line of the boss list (24 Oct)
    runs = sorted((v for v in R.wow_history().values() if isinstance(v, dict) and v.get("parse") is not None
                   and v.get("player", o["player"]) == o["player"]), key=lambda v: -(v.get("started") or 0))
    for label, mplus in (("Senaste raidbossen", False), ("Senaste nyckeln", True)):
        v = next((v for v in runs if (v.get("kind") == "mplus") == mplus), None)
        if v:
            what = f"{v['name']} +{v.get('level')}" if mplus else f"{v['name']} ({v.get('difficulty', '')})"
            lines.append(f"{label}: {what}, {v.get('result', '')}, {time.strftime('%Y-%m-%d', time.localtime(v['started']))}"
                         f" – parse {v['parse']}, {'alla' if mplus else 'ilvl'}-parse {_v(v.get('ilvlParse'))}")
    for d, r in o["raid"].items():
        lines.append(f"\nRAID {d}: parse bästa snitt {_v(r['best'])}, parse median snitt {_v(r['median'])}, {r['kills']} kills av {r['pulls']} pulls")
        for b in r["bosses"]:
            lines.append(f"- {b['name']}: PARSE bäst {_v(b['best'])}, median {_v(b['median'])}, ilvl-parse {_v(b['ilvlParse'])} | "
                         f"{b['kills']} kills, {b['wipes']} wipes, bästa {metric} {b['amount'] or '–'}, snabbast "
                         f"{round(b['fastest'] or 0)} s")
    mp = o["mplus"]
    if mp["runs"]:
        lines.append(f"\nMYTHIC+: {mp['timed']} i tid av {mp['runs']}, parse bästa snitt {_v(mp['best'])}, parse median snitt {_v(mp['median'])}")
        # The key level and the parse apart (7 Nov: "Altar of Fangs: bäst +13, median +13" – the key level was read
        # as the parse, which was 0)
        for x in mp["dungeons"]:
            lines.append(f"- {x['name']}: PARSE bäst {_v(x['best'])}, median {_v(x['median'])} | NYCKEL bästa i tid "
                         f"+{x['bestLevel'] or '–'}, högsta +{x['topLevel'] or '–'}, {x['pulls']} körningar, {x['kills']} i tid")
    if o["trend"]:
        lines.append("\nParse över tid (äldst först): " + ", ".join(f"{t['name']} {t['parse']}" for t in o["trend"][-20:]))
    if o["missing"]:
        lines.append(f"\n{o['missing']} kills/nycklar saknar siffror (loggen inte hämtad).")
    return "\n".join(lines)
