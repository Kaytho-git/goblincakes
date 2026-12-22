#!/usr/bin/python3
"""Tidsläsaren (22 dec 2026) – the one place that reads Swedish days and times, for the calendar, the reminders, the
clock box and /planering (desktop.parse_when and reminders.parse_at ask here).

Before it there were three half readers and none said when it hadn't understood: "kl halv 8" became 08:00, "fredag
halv åtta" lost its time, "lördag om två veckor" became this Saturday and "28 december till 3 januari" 03:00 – all
answered with "Klart". The rule now: every time word is read, or the caller hears about it (When.question) and asks.

    read(text, now)      → When: day, end_day, time, end_time, at, repeat, before, part … and what is unclear
    When.question        → "" when it is clear, else the question to ask back ("Menar du 07:30 eller 19:30?")
    merge(first, reply)  → the first message completed with the answer to that question
    occurrences(…)       → the dates of a repeating event (RRULE), None when the rule is one this doesn't know

No model, no files. Tried by tools/tid-prov.py (fixed clock), which tools/check.py runs.
"""
import calendar
import datetime as dt
import re
import sys
from dataclasses import dataclass, field, replace

WEEKDAYS = ["måndag", "tisdag", "onsdag", "torsdag", "fredag", "lördag", "söndag"]
MONTHS = ["jan", "feb", "mar", "apr", "maj", "jun", "jul", "aug", "sep", "okt", "nov", "dec"]
MONTH = (r"(?P<mon>jan(?:uari)?|feb(?:ruari)?|mar(?:s)?|apr(?:il)?|maj|juni?|juli?|aug(?:usti)?|sep(?:t(?:ember)?)?|"
         r"okt(?:ober)?|nov(?:ember)?|dec(?:ember)?)")
MONTH2 = MONTH.replace("?P<mon>", "?P<mon2>")
WD = r"(?:måndag|tisdag|onsdag|torsdag|fredag|lördag|söndag)"
NUMBERS = {w: n for n, w in enumerate(
    "noll ett två tre fyra fem sex sju åtta nio tio elva tolv tretton fjorton femton sexton sjutton arton nitton "
    "tjugo".split())} | {"en": 1, "trettio": 30, "fyrtio": 40, "fyrtiofem": 45, "femtio": 50, "sextio": 60}
ORDINALS = {w: n for n, w in enumerate(
    "första andra tredje fjärde femte sjätte sjunde åttonde nionde tionde elfte tolfte trettonde fjortonde femtonde "
    "sextonde sjuttonde artonde nittonde tjugonde".split(), 1)}
ORDINALS |= {f"tjugo{w}": 20 + n for w, n in list(ORDINALS.items())[:9]} | {"trettionde": 30, "trettioförsta": 31}
NUM = (r"(?:\d+(?:[.,]\d+)?|en och en halv|ett och ett halvt|halvannan|en halv|"
       + "|".join(sorted(NUMBERS, key=len, reverse=True)) + r")")
HOUR = r"(?:[01]?\d|2[0-4]|" + "|".join(w for w, n in NUMBERS.items() if 1 <= n <= 12) + r")"
UNIT = r"(?P<unit>sek\w*|min\w*|tim\w*|h|dag\w*|veck\w*|mån\w*|år)"

# A part of the day without a clock time: the hour a reminder comes (said in the answer); the calendar asks instead
PARTS = {"morgon": 8, "förmiddag": 10, "lunch": 12, "eftermiddag": 15, "kväll": 19, "natt": 23}
LATE = {"eftermiddag", "kväll"}
PM_WORDS = re.compile(r"\b(?:middag\w*|kvällsmat\w*|bio\w*|fest\w*|öl|pub\w*|krog\w*|konsert\w*|julbord\w*|dejt\w*|"
                      r"teater\w*|after\s*work|aw|raid\w*)\b", re.I)
AM_WORDS = re.compile(r"\b(?:frukost\w*|väck\w*|vakna\w*|dagis\w*|förskola\w*|morgonmöte\w*)\b", re.I)
# Time words that must not be left over – then something wasn't understood
LEFT = re.compile(rf"\b(?:halv|kvart|kl|klockan|bitti|varje|varannan|vartannat|veckor|nästa|förra|{WD}(?:en|s|ar)?|"
                  rf"(?:om|efter|varje|var)\s+{NUM}\s+(?:min|tim|dag|veck|mån)\w*|\d{{1,2}}[:.]\d{{2}})\b", re.I)


@dataclass
class When:
    day: dt.date | None = None
    end_day: dt.date | None = None      # the last day, included
    time: dt.time | None = None
    end_time: dt.time | None = None
    at: dt.datetime | None = None       # "om 20 minuter": the moment itself
    minutes: int | None = None          # how long ("i två timmar")
    shift: dt.timedelta | None = None   # "en timme senare", "fram en vecka" – for moving something
    part: str = ""                      # morgon, kväll …
    span: str = ""                      # a whole week/weekend/month was said ("nästa vecka") – no single day
    named: bool = False                 # only a weekday was said ("fredag") – which week is a reading
    repeat: dict | None = None          # {"freq": "DAILY|WEEKLY|MONTHLY|YEARLY", "interval": n, "days": [0..6]}
    before: int | str | None = None     # minutes before to remind; "kväll" = the evening before
    times: list = field(default_factory=list)   # two possible times – ask
    days: list = field(default_factory=list)    # two possible days – ask
    cannot: str = ""                    # understood, but not something this can do
    left: list = field(default_factory=list)    # time words nobody read
    rest: str = ""                      # the text without its times

    @property
    def found(self):
        return bool(self.day or self.time or self.at or self.part or self.repeat or self.times or self.days or self.shift)

    @property
    def question(self):
        """What to ask back, "" when everything was understood."""
        if self.cannot:
            return self.cannot
        if self.days:
            return "Menar du " + " eller ".join(say_day(d) for d in self.days) + "?"
        if self.times:
            return "Menar du " + " eller ".join(f"{t:%H:%M}" for t in self.times) + "?"
        if self.left:
            return f"Jag förstår inte hela tiden (”{', '.join(self.left)}”) – skriv dagen och klockslaget, t.ex. *fredag 14:30*."
        return ""

    def start(self, hour=None):
        """The moment; `hour` = when no clock time was said (None = midnight, a whole day)."""
        if self.at:
            return self.at
        if self.day is None:
            return None
        t = self.time or dt.time(PARTS[self.part] if self.part and hour is not None else hour or 0)
        return dt.datetime.combine(self.day, t)


def say_day(d):
    return f"{WEEKDAYS[d.weekday()]} {d.day} {MONTHS[d.month - 1]}"


def number(text):
    text = text.strip().lower().replace(",", ".")
    if text in ("en halv",):
        return 0.5
    if text in ("en och en halv", "ett och ett halvt", "halvannan"):
        return 1.5
    return float(NUMBERS[text]) if text in NUMBERS else float(text)


def easter(year):
    a, b, c = year % 19, year // 100, year % 100
    d = (19 * a + b - b // 4 - (b - (b + 8) // 25 + 1) // 3 + 15) % 30
    e = (32 + 2 * (b % 4) + 2 * (c // 4) - d - c % 4) % 7
    f = d + e - 7 * ((a + 11 * d + 22 * e) // 451) + 114
    return dt.date(year, f // 31, f % 31 + 1)


def _midsummer(year):
    return next(d for d in (dt.date(year, 6, n) for n in range(19, 26)) if d.weekday() == 4)


HOLIDAYS = [
    (r"julafton(?:en)?", lambda y: dt.date(y, 12, 24)), (r"annandag(?:en)?\s+jul|annandagen", lambda y: dt.date(y, 12, 26)),
    (r"juldagen", lambda y: dt.date(y, 12, 25)), (r"nyårsafton(?:en)?", lambda y: dt.date(y, 12, 31)),
    (r"nyårsdagen", lambda y: dt.date(y, 1, 1)), (r"trettondagen|trettondedag\s+jul", lambda y: dt.date(y, 1, 6)),
    (r"alla\s+hjärtans\s+dag", lambda y: dt.date(y, 2, 14)), (r"valborg(?:smässoafton)?", lambda y: dt.date(y, 4, 30)),
    (r"nationaldagen", lambda y: dt.date(y, 6, 6)), (r"midsommarafton(?:en)?", _midsummer),
    (r"midsommardagen", lambda y: _midsummer(y) + dt.timedelta(days=1)), (r"lucia(?:dagen)?", lambda y: dt.date(y, 12, 13)),
    (r"långfredag(?:en)?", lambda y: easter(y) - dt.timedelta(days=2)),
    (r"påskafton(?:en)?", lambda y: easter(y) - dt.timedelta(days=1)), (r"annandag(?:en)?\s+påsk", lambda y: easter(y) + dt.timedelta(days=1)),
    (r"påskdagen", easter)]


def _month(name):
    return MONTHS.index(name[:3].lower()) + 1


def _in_year(today, month, day, year=None):
    """The date – this year, or next when it has passed; None for the 31st of February."""
    try:
        if year:
            return dt.date(year, month, day)
        d = dt.date(today.year, month, day)
        return d if d >= today else dt.date(today.year + 1, month, day)
    except ValueError:
        return None


def _day_of_month(today, day):
    y, m = today.year, today.month
    for _ in range(13):
        if day <= calendar.monthrange(y, m)[1] and dt.date(y, m, day) >= today:
            return dt.date(y, m, day)
        y, m = (y + 1, 1) if m == 12 else (y, m + 1)
    return None


def add_months(d, n, day=None):
    m = d.month - 1 + n
    y, m = d.year + m // 12, m % 12 + 1
    return d.replace(year=y, month=m, day=min(day or d.day, calendar.monthrange(y, m)[1]))


class _Reader:
    def __init__(self, text, now, loose, hint=None):
        self.now, self.today, self.loose = now, now.date(), loose
        self.hint = hint or When()
        self.all = f"{text} {self.hint.rest}"
        t = " " + " ".join(text.lower().replace("”", '"').split()) + " "
        t = re.sub(r"\bklockan\b|\bkl\.(?=\s|\d)|\bklo\b", "kl", t)
        t = re.sub(r"\bkl(?=\d)", "kl ", t)
        t = re.sub(r"\b(?:prick|exakt|ungefär|runt|cirka|ca|omkring|senast)\s+(?=kl\b|\d|halv\b|kvart\b)", "", t)
        t = re.sub(r"\b(" + "|".join(sorted(ORDINALS, key=len, reverse=True)) + r")\b(?=\s+(?:" + "|".join(MONTHS) + r"))",
                   lambda m: str(ORDINALS[m.group(1)]), t)
        t = re.sub(r"\bden\s+(" + "|".join(sorted(ORDINALS, key=len, reverse=True)) + r")\b",
                   lambda m: f"den {ORDINALS[m.group(1)]}:e", t)
        self.t = t
        self.w = When()

    def take(self, pattern, mark=" ¤ "):
        """The first match, and the text without it (¤ = a day stood here)."""
        m = re.search(pattern, self.t, re.I)
        if m:
            self.t = self.t[:m.start()] + mark + self.t[m.end():]
        return m

    # ── Reminder before, length, moving ──
    def before(self):
        w = self.w
        m = self.take(rf"\b(?:och\s+)?(?:påminn\w*(?:\s+(?:mig|oss))?\s+)?(?P<n>{NUM})\s*{UNIT}\s+(?:innan|före|i\s+förväg)\b", " ")
        if m:
            per = {"s": 1 / 60, "m": 1, "t": 60, "h": 60, "d": 1440, "v": 10080}
            unit = m.group("unit")
            w.before = None if unit.startswith(("mån", "år")) else round(number(m.group("n")) * per[unit[0]])
            return
        m = self.take(r"\b(?:och\s+)?(?:påminn\w*(?:\s+(?:mig|oss))?\s+)?(?:en\s+)?(?P<w>halvtimme|kvart|dagen|dan|kvällen)\s+(?:innan|före)\b", " ")
        if m:
            w.before = {"halvtimme": 30, "kvart": 15, "kvällen": "kväll"}.get(m.group("w"), 1440)

    def moves(self):
        sign = r"(?P<{0}>framåt|fram|bakåt|tillbaka|senare|tidigare)"
        m = self.take(rf"\b{sign.format('a')}\s+(?:med\s+)?(?P<n>{NUM})\s*{UNIT}\b", " ") or \
            self.take(rf"\b(?P<n>{NUM})\s*{UNIT}\s+{sign.format('a')}\b", " ") or \
            self.take(r"\b(?P<a>framåt|fram|bakåt|tillbaka)?\s*(?:med\s+)?en\s+(?P<k>halvtimme|kvart)(?:\s+(?P<b>framåt|fram|bakåt|senare|tidigare))\b", " ")
        if not m:
            return
        g = m.groupdict()
        back = (g.get("a") or g.get("b") or "") in ("bakåt", "tillbaka", "tidigare")
        if g.get("k"):
            delta = dt.timedelta(minutes=30 if g["k"] == "halvtimme" else 15)
        elif g["unit"].startswith(("mån", "år")):
            self.w.left.append(m.group(0).strip())
            return
        else:
            delta = dt.timedelta(minutes=number(g["n"]) * {"s": 1 / 60, "m": 1, "t": 60, "h": 60, "d": 1440, "v": 10080}[g["unit"][0]])
        self.w.shift = -delta if back else delta

    def relative(self):
        """"om 20 minuter" = a moment; "om två veckor" = days (with a weekday: that many weeks after the coming one)."""
        w, moments = self.w, []
        while True:
            m = self.take(rf"\b(?:om|efter)\s+(?P<h>{NUM})\s*(?:h|tim\w*)\s+(?:och\s+)?(?P<m>{NUM})\s*min\w*\b", " ")
            if m:
                moments.append(dt.timedelta(hours=number(m.group("h")), minutes=number(m.group("m"))))
                continue
            m = self.take(r"\b(?:om|efter)\s+(?:(?:en|ett|1)\s+)?(?P<w>halvtimme|kvart|trekvart)\b", " ") or \
                self.take(r"\b(?:om|efter)\s+(?P<w>en\s+halv\s+timme|en\s+timme\s+och\s+en\s+kvart|en\s+timme\s+och\s+en\s+halv)\b", " ")
            if m:
                word = " ".join(m.group("w").split())
                moments.append(dt.timedelta(minutes={"halvtimme": 30, "kvart": 15, "trekvart": 45, "en halv timme": 30,
                                                     "en timme och en kvart": 75, "en timme och en halv": 90}[word]))
                continue
            m = self.take(rf"\b(?:om|efter)\s+(?P<n>{NUM})\s*(?P<unit>sek\w*|min\w*|tim\w*|h)\b", " ")
            if m:
                moments.append(dt.timedelta(seconds=number(m.group("n")) * {"s": 1, "m": 60, "t": 3600, "h": 3600}[m.group("unit")[0]]))
                continue
            break
        if not moments and self.loose:  # "20 min" alone, as the tool's line is written
            m = re.fullmatch(rf"\s*(?P<n>{NUM})\s*(?P<unit>s\w*|m|min\w*|h|t|tim\w*|d|dag\w*)\s*", self.t)
            if m:
                self.t = " "
                moments.append(dt.timedelta(seconds=number(m.group("n")) * {"s": 1, "m": 60, "t": 3600, "h": 3600, "d": 86400}[m.group("unit")[0]]))
            elif re.fullmatch(r"\s*(?:en\s+)?halvtimme\s*", self.t):
                self.t = " "
                moments.append(dt.timedelta(minutes=30))
        if len(moments) > 1:
            w.cannot = "Jag läser flera tider – skriv en påminnelse i taget."
        elif moments:
            w.at = (self.now if moments[0] < dt.timedelta(minutes=1) else self.now.replace(second=0, microsecond=0)) + moments[0]
        m = self.take(rf"\b(?:om|efter)\s+(?P<n>{NUM})\s*(?P<unit>dag\w*|veck\w*|mån\w*|år)\b")
        if m:
            n = number(m.group("n"))
            unit = m.group("unit")[0]
            if n != int(n):
                w.left.append(m.group(0).strip())
            elif unit == "v":
                return int(n) * 7, True
            elif unit == "d":
                return int(n), False
            else:
                w.day = add_months(self.today, int(n) * (12 if unit == "å" else 1))
        return None, False

    def repeats(self):
        w = self.w
        if self.take(rf"\b(?:varje|var|varannan)\s+(?:(?:halv)?timme|minut|kvart|{NUM}(?::e|:a)?\s+(?:minut|timme))\b", " "):
            w.cannot = "Jag kan upprepa varje dag, vecka, månad eller år – inte flera gånger om dagen."
            return
        every = r"(?P<e>varje|varannan|vartannat|var\s+(?P<n>\d+|" + "|".join(ORDINALS) + r")(?::e|:a|:de)?|alla)"
        days = rf"(?P<d>{WD}(?:ar|en)?(?:\s*(?:,|och|&)\s*(?:varje\s+)?{WD}(?:ar|en)?)*)"
        m = self.take(rf"\b{every}\s+{days}\b") or self.take(rf"\bpå\s+(?P<d>{WD}ar(?:\s*(?:,|och|&)\s*(?:på\s+)?{WD}ar)*)\b")
        gd = m.groupdict() if m else {}
        if m:
            found = sorted({WEEKDAYS.index(x) for x in re.findall(WD, gd["d"])})
            w.repeat = {"freq": "WEEKLY", "interval": self._every(gd), "days": found}
            return
        m = self.take(rf"\b{every}\s+(?P<u>dag|dygn|vecka|månad|år|morgon|förmiddag|eftermiddag|kväll|natt|vardag(?:ar)?|helg(?:er)?)\b")
        if m:
            gd, u = m.groupdict(), m.group("u")
            if u.startswith("vardag"):
                w.repeat = {"freq": "WEEKLY", "interval": 1, "days": [0, 1, 2, 3, 4]}
            elif u.startswith("helg"):
                w.repeat = {"freq": "WEEKLY", "interval": self._every(gd), "days": [5, 6]}
            else:
                w.repeat = {"freq": {"vecka": "WEEKLY", "månad": "MONTHLY", "år": "YEARLY"}.get(u, "DAILY"),
                            "interval": self._every(gd), "days": []}
                if u in PARTS:
                    w.part = u
            return
        m = self.take(r"\b(?:på\s+)?vardagar(?:na)?\b|\b(?:dagligen|dagligdags)\b|\bveckovis\b|\bmånadsvis\b|\bårligen\b")
        if m:
            word = m.group(0)
            w.repeat = ({"freq": "WEEKLY", "interval": 1, "days": [0, 1, 2, 3, 4]} if "vardag" in word else
                        {"freq": "WEEKLY" if "veck" in word else "MONTHLY" if "mån" in word else "YEARLY" if "år" in word else "DAILY",
                         "interval": 1, "days": []})

    @staticmethod
    def _every(gd):
        e, n = gd.get("e") or "varje", gd.get("n")
        if e in ("varannan", "vartannat"):
            return 2
        return (ORDINALS.get(n) or int(n)) if n else 1

    # ── Days ──
    def one_day(self, weeks=None):
        """The first day phrase left in the text: (date, start of it, end of it), or None. Fills w.days/span/part."""
        t, today, w = self.t, self.today, self.w
        found = []

        def add(m, day, end=None, **more):
            found.append((m.start(), -(m.end() - m.start()), m, day, end, more))
        for m in re.finditer(r"\b(\d{4})-(\d{1,2})-(\d{1,2})\b", t):
            try:
                add(m, dt.date(int(m.group(1)), int(m.group(2)), int(m.group(3))))
            except ValueError:
                add(m, None, bad=True)
        for m in re.finditer(rf"\b(?:den\s+)?(?P<d>\d{{1,2}})(?::?d?e|:a)?\s*(?:-|–|till|t\.?o\.?m\.?)\s*(?:den\s+)?(?P<e>\d{{1,2}})(?::?d?e|:a)?\s+{MONTH}\b(?:\s+(?P<y>20\d\d))?", t):
            y = int(m.group("y")) if m.group("y") else None
            a = _in_year(today, _month(m.group("mon")), int(m.group("d")), y)
            b = a and _in_year(a, _month(m.group("mon")), int(m.group("e")), y)
            add(m, a, b, bad=not (a and b and b >= a))
        for m in re.finditer(rf"\b(?:den\s+)?(?P<d>\d{{1,2}})(?::?d?e|:a)?\s*{MONTH}\b(?:\s+(?P<y>20\d\d))?", t):
            d = _in_year(today, _month(m.group("mon")), int(m.group("d")), int(m.group("y")) if m.group("y") else None)
            add(m, d, bad=d is None)
        for m in re.finditer(r"(?<![\d/+-])\b(?:den\s+)?(\d{1,2})/(\d{1,2})\b(?!/)", t):
            if 1 <= int(m.group(1)) <= 31 and 1 <= int(m.group(2)) <= 12:
                d = _in_year(today, int(m.group(2)), int(m.group(1)))
                add(m, d, bad=d is None)
        for m in re.finditer(r"\bden\s+(\d{1,2})(?::?d?e|:a)?\b(?!\s*[:.]\d)|\b(\d{1,2}):(?:e|de|a)\b", t):
            n = int(m.group(1) or m.group(2))
            if 1 <= n <= 31:
                add(m, _day_of_month(today, n), number=True)
        for pattern, day in HOLIDAYS:
            for m in re.finditer(rf"\b(?:på\s+)?(?:{pattern})\b", t):
                add(m, day(today.year) if day(today.year) >= today else day(today.year + 1))
        for pattern, n, more in ((r"i\s*förrgår|förrgår", -2, {}), (r"i\s*går|igår", -1, {}), (r"i\s*övermorgon|övermorgon", 2, {}),
                                 (r"i\s*morgon|imorgon|i\s*morron|imorron|imorn", 1, {}), (r"i\s*morse|imorse", 0, {"part": "morgon"}),
                                 (r"i\s*kväll|ikväll", 0, {"part": "kväll"}), (r"i\s*natt|inatt", 0, {"part": "natt"}),
                                 (r"i\s*eftermiddag", 0, {"part": "eftermiddag"}), (r"i\s*dag|idag", 0, {})):
            for m in re.finditer(rf"\b(?:{pattern})\b", t):
                add(m, today + dt.timedelta(days=n), **more)
        for m in re.finditer(rf"\bi\s+({WD})s\b", t):  # "i tisdags"
            n = (today.weekday() - WEEKDAYS.index(m.group(1))) % 7 or 7
            add(m, today - dt.timedelta(days=n))
        for m in re.finditer(rf"\b(?:(?:nu\s+)?på\s+)?(?P<nx>nästa\s+|nästkommande\s+)?(?P<w>{WD})(?:en)?(?P<nv>\s+(?:i\s+)?nästa\s+vecka)?\b"
                             rf"|\bnästa\s+vecka\s*,?\s*(?:på\s+)?(?P<w2>{WD})(?:en)?\b", t):
            n = WEEKDAYS.index(m.group("w") or m.group("w2"))
            coming = today + dt.timedelta(days=(n - today.weekday()) % 7 or 7)
            monday = today + dt.timedelta(days=7 - today.weekday())
            if m.group("nv") or m.group("w2"):
                add(m, monday + dt.timedelta(days=n), weekday=n)
            elif m.group("nx") and coming < monday:  # "nästa fredag" on a Tuesday: this week's or the next?
                add(m, None, choices=[coming, coming + dt.timedelta(days=7)], weekday=n)
            else:
                add(m, coming, weekday=n, named=not m.group("nx"))
        monday = today - dt.timedelta(days=today.weekday())
        for pattern, first, last, words in (
                (r"nästa\s+vecka", 7, 13, "nästa vecka"), (r"förra\s+veckan", -7, -1, "förra veckan"),
                (r"(?:i\s+|den\s+här\s+|hela\s+)?veckan\b(?!\s*\d)|denna\s+vecka", None, None, "den närmaste veckan"),
                (r"nästa\s+helg", 12, 13, "nästa helg"), (r"(?:i\s+|nu\s+i\s+|den\s+här\s+)helgen|\bhelgen", 5, 6, "i helgen")):
            for m in re.finditer(rf"\b(?:{pattern})\b", t):
                a, b = (today, today + dt.timedelta(days=6)) if first is None else \
                    (monday + dt.timedelta(days=first), monday + dt.timedelta(days=last))
                add(m, max(a, today) if words == "i helgen" else a, b, span=words)
        for m in re.finditer(rf"\b(?:i\s+)?(?:hela\s+)?(?:nästa\s+månad|(?:den\s+här\s+)?månaden)\b|\bi\s+{MONTH}\b(?:\s+(?P<y>20\d\d))?", t):
            if m.group("mon"):
                d = _in_year(today.replace(day=1), _month(m.group("mon")), 1, int(m.group("y")) if m.group("y") else None)
                words = "i " + m.group("mon")
            else:
                d = add_months(today.replace(day=1), 1) if "nästa" in m.group(0) else today.replace(day=1)
                words = "nästa månad" if "nästa" in m.group(0) else "den här månaden"
            add(m, max(d, today) if d.month == today.month and d.year == today.year else d,
                d.replace(day=calendar.monthrange(d.year, d.month)[1]), span=words)
        if not found:
            return None
        _, _, m, day, end, more = min(found, key=lambda f: f[:2])
        self.t = t[:m.start()] + " ¤ " + t[m.end():]
        return day, end, more, m.start(), m.group(0).strip()

    def days(self):
        w = self.w
        extra, weeks = self.relative()
        self.repeats()
        got = self.one_day()
        first_at = None
        if got:
            day, end, more, first_at, said = got
            if more.get("bad"):
                w.left.append(said)
            if day is not None and extra and weeks and "weekday" in more:
                day, extra = day + dt.timedelta(days=extra), None
            w.day, w.end_day, w.span = day, end, more.get("span", "")
            w.days = more.get("choices", [])
            w.named = bool(more.get("named")) and not weeks
            w.part = w.part or more.get("part", "")
            if w.repeat and day is not None and re.search(r"\btill(?:\s+och\s+med)?\s+¤\s*$", self.t[:first_at + 3]):
                self.t = re.sub(r"\btill(?:\s+och\s+med)?\s+¤", " ", self.t, count=1)
                w.day, w.end_day = None, end or day  # "varje dag till fredag": only its last day was said
                return
            # The rest of the same day ("fredag den 25:e", "fredag 25 december"), or the last day ("… till söndag")
            while True:
                m = re.search(r"¤\s*(?P<c>,|\(|-|–|(?:och\s+)?(?:fram\s+)?till(?:\s+och\s+med)?|t\.?o\.?m\.?|och|eller)?\s*$", self.t[:self._next_at()])
                before_next = self.t
                got = self.one_day()
                if not got:
                    break
                day2, end2, more2, _, said2 = got
                link = m.group("c") if m else None
                if m and link in (None, ",", "(") and ("weekday" in more) != ("weekday" in more2):
                    date, wd = (day2, more["weekday"]) if "weekday" in more else (w.day, more2["weekday"])
                    if date is not None and date.weekday() != wd:
                        w.cannot = f"{date.day} {MONTHS[date.month - 1]} är en {WEEKDAYS[date.weekday()]}, inte {WEEKDAYS[wd]} – vilken dag menar du?"
                    w.day, w.days, w.named, more = date, [], False, {}
                    w.part = w.part or more2.get("part", "")
                elif m and link and link not in (",", "(", "och", "eller") and day2 is not None and w.day is not None:
                    if day2 < w.day and "weekday" in more2:
                        day2 += dt.timedelta(days=7 * -(-(w.day - day2).days // 7))
                    elif day2 < w.day and more2.get("number"):
                        day2 = _day_of_month(w.day, day2.day)
                    if day2 < w.day:
                        w.left.append(said2)
                    else:
                        w.end_day = end2 or day2
                elif day2 == w.day and not more2.get("span"):
                    w.part = w.part or more2.get("part", "")
                elif more2.get("span") and not w.span:
                    self.t = before_next  # "på fredag i veckan": the day is the smaller
                    self.t = re.sub(re.escape(said2), " ", self.t, count=1)
                else:
                    w.cannot = "Jag läser flera dagar – skriv en i taget, eller *från … till …*."
                    break
        elif extra is not None:
            w.day = self.today + dt.timedelta(days=extra)
            extra = None
        if extra is not None and got is None and w.day is None:
            w.day = self.today + dt.timedelta(days=extra)

    def _next_at(self):
        """Where the next day phrase starts (one_day without changing anything)."""
        keep, reader = self.t, _Reader("", self.now, self.loose)
        reader.t = keep
        got = reader.one_day()
        return got[3] if got else len(keep)

    # ── Clock times ──
    def clock(self):
        w = self.w
        m = self.take(r"\bi\s+(?P<n>" + NUM + r")\s*(?P<unit>min\w*|tim\w*|h)\b", " ")
        if m:
            w.minutes = round(number(m.group("n")) * (1 if m.group("unit").startswith("min") else 60))
        for word, pattern in (("morgon", r"(?:på\s+|tidigt\s+)?(?:morgonen|morronen|bitti|morgon)"), ("förmiddag", r"(?:på\s+)?förmiddag(?:en)?"),
                              ("eftermiddag", r"(?:på\s+)?eftermiddag(?:en)?"), ("kväll", r"(?:på\s+|sent\s+på\s+)?kväll(?:en)?"),
                              ("natt", r"(?:på\s+|mitt\s+i\s+)?natten?"), ("lunch", r"(?:vid|efter|till|på)\s+lunch(?:en|tid)?|mitt\s+på\s+dagen")):
            if self.take(rf"\b(?:{pattern})\b", " ¤ " if "¤" in self.t else " "):
                w.part = word
                break
        if self.take(r"\b(?:vid\s+)?midnatt\b", " "):
            w.time = dt.time(0)
            if w.day:
                w.day += dt.timedelta(days=1)
            return
        found = []
        mins = r"(?P<mm>kvart|fem|tio|tjugo|\d{1,2}\s*(?:min\w*)?|(?:fem|tio|tjugo|tolv|tjugofem)\s+min\w*)"
        tail = r"(?=\s*(?:$|[,.;!?)¤-]|(?:på|hos|i|med|att|och|påminn\w*|till|för|hemma|varje|så)\b))"
        while True:
            m = self.take(rf"\b(?:(?:mellan|från)\s+)?(?:kl\s+)?(?P<a>[01]?\d|2[0-4])(?:[:.](?P<am>[0-5]\d))?\s*(?:-|–|till|och)\s*(?:kl\s+)?(?P<b>[01]?\d|2[0-4])(?:[:.](?P<bm>[0-5]\d))?\b"
                          rf"(?<!\d\d\d)", "\x00") if self._range_ok() else None
            if m:
                self.t = self.t.replace("\x00", " ")
                a, b = int(m.group("a")), int(m.group("b"))
                start = self.at_clock(a, int(m.group("am") or 0), bare=not m.group("am"))
                stop = (b % 24, int(m.group("bm") or 0))
                if isinstance(start, dt.time):
                    if stop <= (start.hour, start.minute) and b < 12:
                        stop = (stop[0] + 12, stop[1])
                    if stop > (start.hour, start.minute) or b == 24:
                        w.end_time = dt.time(*stop)
                    else:
                        w.left.append(m.group(0).strip())
                found.append(start)
                continue
            m = self.take(rf"\b(?:kl\s+)?{mins}\s+(?P<o>över|i|innan)\s+(?P<half>halv\s+)?(?P<h>{HOUR})\b", " ")
            if m:
                minutes = 15 if m.group("mm") == "kvart" else int(number(re.match(r"\w+", m.group("mm")).group(0)) if m.group("mm") != "tjugofem min" else 25)
                h = int(number(m.group("h")))
                total = h * 60 - (30 if m.group("half") else 0) + (minutes if m.group("o") == "över" else -minutes)
                found.append(self.at_clock(total // 60 % 24, total % 60, spoken=True))
                continue
            m = self.take(rf"\b(?:kl\s+)?halv\s+(?P<h>{HOUR})\b", " ")
            if m:
                found.append(self.at_clock((int(number(m.group("h"))) - 1) % 24, 30, spoken=True))
                continue
            m = self.take(r"(?<![\d.,-])\b(?:kl\s+|vid\s+)?(?P<h>[01]?\d|2[0-4])[:.](?P<m>[0-5]\d)\b(?![.:]\d)", " ")
            if m:
                found.append(self.at_clock(int(m.group("h")) % 24, int(m.group("m")), exact=True))
                continue
            m = self.take(rf"\bkl\s+(?P<h>{HOUR})\b(?!\s*[:.]\d)|\b(?:vid\s+)?(?P<h2>[01]?\d|2[0-4])[\s-]?tiden\b|\bvid\s+(?P<h3>{HOUR})\b{tail}", " ")
            if m:
                h = m.group("h") or m.group("h2") or m.group("h3")
                found.append(self.at_clock(int(number(h)) % 24, 0, spoken=not h.isdigit(), bare=h.isdigit(), exact=len(h) == 2 and h[0] == "0"))
                continue
            m = self.take(rf"(?<=¤)\s+(?P<h>[01]?\d|2[0-3]){tail}", " ") or \
                self.take(rf"^\s*(?P<h>[01]?\d|2[0-3])\s+(?=¤)", " ")
            if not m and self.loose:
                m = self.take(rf"(?<![\d.,:+-])\b(?P<h>[01]?\d|2[0-3])\b(?![.,:]\d)", " ")
                if not m and not found:  # "åtta" alone, as an answer
                    m = re.fullmatch(rf"[\s¤]*(?P<h>{HOUR})\s*", self.t)
                    if m:
                        self.t = " "
            if m and not found:
                h = m.group("h")
                if not h.isdigit():
                    found.append(self.at_clock(int(number(h)), 0, spoken=True))
                    continue
                found.append(self.at_clock(int(h), 0, bare=True, exact=len(h) == 2 and h[0] == "0"))
                continue
            break
        found = [f for f in found if f is not None]
        if len(found) > 1:
            w.cannot = w.cannot or "Jag läser flera klockslag – skriv ett i taget."
        elif found:
            if isinstance(found[0], list):
                w.times = found[0]
            else:
                w.time = found[0]

    def _range_ok(self):
        """A range of hours, not a score or a year: "kl 13-15", "13:00–15:00", "måndag 8-10", "från 8 till 10"."""
        return re.search(r"(?:\bkl|\bfrån|\bmellan|¤)\s+(?:kl\s+)?(?:[01]?\d|2[0-4])(?:[:.][0-5]\d)?\s*(?:-|–|till|och)\s*(?:kl\s+)?(?:[01]?\d|2[0-4])\b"
                         r"|\b\d{1,2}[:.][0-5]\d\s*(?:-|–|till)\s*(?:kl\s+)?\d{1,2}[:.][0-5]\d\b", self.t)

    def at_clock(self, h, m, spoken=False, bare=False, exact=False):
        """A time, or the two it can be. 24-hour as written; a spoken hour ("halv åtta") can be morning or evening:
        the part of the day, the word it is about, or the hour decides – else both, and the user is asked."""
        w = self.w
        day, part = w.day or self.hint.day, w.part or self.hint.part
        t = dt.time(h % 24, m)
        if h >= 13 or h == 0:
            return t
        late = dt.time((h + 12) % 24, m) if h != 12 else t
        if part in LATE:
            return late
        if part in ("morgon", "förmiddag"):
            return t
        if part == "natt":
            return dt.time(0, m) if h == 12 else (late if h >= 9 else t)
        if exact:
            return t
        if day == self.today and dt.datetime.combine(self.today, t) <= self.now < dt.datetime.combine(self.today, late):
            return late
        if day is None and not w.repeat and not w.days and not w.at:
            # A time alone: the next one that comes ("påminn mig halv 8" at ten = 19:30, at eleven at night = 07:30)
            return min((t, late), key=lambda x: (dt.datetime.combine(self.today, x) - self.now).total_seconds() % 86400)
        if PM_WORDS.search(self.all):
            return late
        if AM_WORDS.search(self.all):
            return t
        if 1 <= h <= 4:
            return late
        if 5 <= h <= 7 and spoken:
            return [t, late]
        return t

    def run(self):
        w = self.w
        self.before()
        self.moves()
        self.days()
        self.clock()
        if w.repeat and w.end_day is None and w.day is None:
            m = re.search(r"\btill\b\s*$", self.t)
            if m:
                w.left.append("till")
        for m in LEFT.finditer(self.t):
            w.left.append(" ".join(m.group(0).split()))
        w.rest = " ".join(self.t.replace("¤", " ").split())
        if w.repeat:
            first_repeat(w, self.now)
        return w


def first_repeat(w, now):
    """The first day of something repeated, when no day was said (or only its last: "varje dag till fredag")."""
    if w.day is not None:
        return
    d = now.date()
    if w.repeat["days"]:
        while d.weekday() not in w.repeat["days"]:
            d += dt.timedelta(days=1)
    t = w.time or (dt.time(PARTS[w.part]) if w.part else None)
    if t and dt.datetime.combine(d, t) <= now:
        d = next_day(d, w.repeat) if w.repeat["days"] else d + dt.timedelta(days=1)
    w.day = d


def next_day(d, repeat, day_of_month=None):
    """The next day of a repeat after d."""
    n, freq = repeat.get("interval", 1), repeat["freq"]
    if freq == "DAILY":
        return d + dt.timedelta(days=n)
    if freq == "WEEKLY":
        days = repeat.get("days") or [d.weekday()]
        later = [x for x in days if x > d.weekday()]
        if later:
            return d + dt.timedelta(days=later[0] - d.weekday())
        return d + dt.timedelta(days=7 * n - d.weekday() + days[0])
    return add_months(d, n if freq == "MONTHLY" else 12 * n, day_of_month)


def say_repeat(repeat):
    n, days = repeat.get("interval", 1), repeat.get("days") or []
    if days == [0, 1, 2, 3, 4]:
        return "varje vardag"
    if days:
        return ("varje " if n == 1 else "varannan " if n == 2 else f"var {n}:e vecka på ") + " och ".join(
            ", ".join(WEEKDAYS[d] for d in part) for part in (days[:-1], days[-1:]) if part)
    unit, neuter = {"DAILY": ("dag", 0), "WEEKLY": ("vecka", 0), "MONTHLY": ("månad", 0), "YEARLY": ("år", 1)}[repeat["freq"]]
    return f"varje {unit}" if n == 1 else f"{'vartannat' if neuter else 'varannan'} {unit}" if n == 2 else f"var {n}:e {unit}"


def rrule(repeat, until=None):
    out = f"FREQ={repeat['freq']}"
    if repeat.get("interval", 1) > 1:
        out += f";INTERVAL={repeat['interval']}"
    if repeat.get("days"):
        out += ";BYDAY=" + ",".join(["MO", "TU", "WE", "TH", "FR", "SA", "SU"][d] for d in repeat["days"])
    return out + (f";UNTIL={until}" if until else "")


def read(text, now=None, loose=False, hint=None):
    """The day and time in a message. loose = the text is only a time ("4 nov 23", "20 min") – a bare number is an hour.
    hint = a When that was known before (the event being moved, the question answered): only helps to choose 7 or 19."""
    return _Reader(text, now or dt.datetime.now(), loose, hint).run()


FILLER = {"på", "kl", "ja", "den", "det", "tack", "kanske", "vid", "då", "menar", "jag", "är", "av", "dem", "de", "så", "blir",
          "till", "nu", "gärna", "snälla", "helst", "säg", "typ", "i", "japp", "jo", "okej", "ok", "bra", "blir", "tar", "vi"}


def is_reply(text):
    """The message is only a time – an answer to "när?", not a new question ("hur blir vädret imorgon?")."""
    if "?" in text or len(text) > 80:
        return False
    w = read(text, loose=True)
    return w.found and not [x for x in re.findall(r"[\wåäö]+", w.rest) if x not in FILLER]


def merge(first, reply):
    """The first message completed with the answer to the question back."""
    out = replace(first, left=list(reply.left), cannot=reply.cannot)
    if reply.at:
        return replace(out, at=reply.at, day=None, time=None, times=[], days=[])
    if reply.day or reply.days:
        day = reply.day
        if first.span and day and first.end_day and not reply.span:  # "nästa vecka" → "fredag": that week's Friday
            inside = [first.day + dt.timedelta(days=n) for n in range((first.end_day - first.day).days + 1)]
            if day not in inside and len(inside) <= 7:
                day = next((d for d in inside if d.weekday() == day.weekday()), day)
        out = replace(out, day=day, named=reply.named and day == reply.day, days=reply.days, end_day=reply.end_day or (None if first.span else first.end_day), span=reply.span)
    if reply.time or reply.times:
        out = replace(out, time=reply.time, times=reply.times, end_time=reply.end_time or first.end_time, part=reply.part or first.part)
    elif reply.part and first.times:
        late = reply.part in LATE or reply.part == "natt"
        out = replace(out, time=first.times[1 if late else 0], times=[], part=reply.part)
    elif reply.part:
        out = replace(out, part=reply.part)
    if reply.repeat:
        out = replace(out, repeat=reply.repeat)
    return out


# ── Repeating events in the calendar file ───────────────────────────────────────

KNOWN_RULE = {"FREQ", "INTERVAL", "COUNT", "UNTIL", "BYDAY", "BYMONTHDAY", "BYMONTH", "WKST"}
DAYS_ICAL = ["MO", "TU", "WE", "TH", "FR", "SA", "SU"]


def _month_days(y, m, rule, start):
    """The days of a month a MONTHLY/YEARLY rule means."""
    last = calendar.monthrange(y, m)[1]
    if rule.get("BYMONTHDAY"):
        out = {n if n > 0 else last + 1 + n for n in map(int, rule["BYMONTHDAY"].split(","))}
        if rule.get("BYDAY"):
            names = {DAYS_ICAL.index(x[-2:]) for x in rule["BYDAY"].split(",")}
            out = {n for n in out if 1 <= n <= last and dt.date(y, m, n).weekday() in names}
    elif rule.get("BYDAY"):
        out = set()
        for x in rule["BYDAY"].split(","):
            days = [n for n in range(1, last + 1) if dt.date(y, m, n).weekday() == DAYS_ICAL.index(x[-2:])]
            nth = int(x[:-2]) if x[:-2] else 0
            out |= set(days) if not nth else {days[nth - 1 if nth > 0 else nth]} if abs(nth) <= len(days) else set()
    else:
        out = {start.day}
    return sorted(n for n in out if 1 <= n <= last)


def occurrences(rule_text, start, first, last, skip=()):
    """The dates first..last (dates) a repeating event falls on; start = its first datetime. None = a rule with parts
    this doesn't know (BYSETPOS …) – then the caller says so instead of guessing."""
    rule = dict(p.split("=", 1) for p in rule_text.strip().upper().split(";") if "=" in p)
    freq, n = rule.get("FREQ"), int(rule.get("INTERVAL") or 1)
    if set(rule) - KNOWN_RULE or freq not in ("DAILY", "WEEKLY", "MONTHLY", "YEARLY") or n < 1:
        return None
    if freq == "DAILY" and (rule.get("BYDAY") or rule.get("BYMONTHDAY") or rule.get("BYMONTH")) \
            or freq == "WEEKLY" and (rule.get("BYMONTHDAY") or rule.get("BYMONTH")) \
            or freq == "MONTHLY" and rule.get("BYMONTH") or freq == "YEARLY" and rule.get("BYDAY") and not rule.get("BYMONTH"):
        return None
    until = None
    m = re.match(r"(\d{8})(?:T(\d{6})(Z?))?", rule.get("UNTIL", ""))
    if m:
        until = dt.datetime.strptime(m.group(1) + (m.group(2) or "235959"), "%Y%m%d%H%M%S")
        if m.group(3):
            until = until.replace(tzinfo=dt.timezone.utc).astimezone().replace(tzinfo=None)
    count = int(rule["COUNT"]) if rule.get("COUNT") else None

    def dates():
        d0 = start.date()
        if freq == "DAILY":
            d = d0
            while True:
                yield d
                d += dt.timedelta(days=n)
        elif freq == "WEEKLY":
            week0 = 6 if rule.get("WKST") == "SU" else 0
            monday = d0 - dt.timedelta(days=(d0.weekday() - week0) % 7)
            names = [DAYS_ICAL.index(x[-2:]) for x in rule["BYDAY"].split(",")] if rule.get("BYDAY") else [d0.weekday()]
            while True:
                for off in sorted((x - week0) % 7 for x in names):
                    yield monday + dt.timedelta(days=off)
                monday += dt.timedelta(days=7 * n)
        else:
            y, mon = d0.year, d0.month
            months = sorted(map(int, rule["BYMONTH"].split(","))) if rule.get("BYMONTH") else [d0.month]
            while True:
                for mm in (months if freq == "YEARLY" else [mon]):
                    for day in _month_days(y, mm, rule, d0):
                        yield dt.date(y, mm, day)
                if freq == "YEARLY":
                    y += n
                else:
                    mon += n
                    y, mon = y + (mon - 1) // 12, (mon - 1) % 12 + 1
                if y > last.year + 1:
                    return
    out, seen = [], 0
    for d in dates():
        if d < start.date():
            continue
        if d > last or (until and dt.datetime.combine(d, start.time()) > until):
            break
        seen += 1
        if count and seen > count:
            break
        if d >= first and d not in skip:
            out.append(d)
    return out


if __name__ == "__main__":
    for arg in sys.argv[1:]:
        got = read(arg)
        print(arg, "→", {k: v for k, v in got.__dict__.items() if v not in (None, "", [])}, got.question)
