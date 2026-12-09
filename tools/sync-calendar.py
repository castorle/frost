#!/usr/bin/env python3
"""Synchronise des agendas iCal (.ics) vers ~/.config/frost/events.json.

Agendas : ~/.config/frost/calendars.json, géré depuis Paramètres → Emplois du temps
(hors du dépôt : les URL sont souvent personnelles) :
  [{ "name": "Fac", "url": "https://…/x.ics", "enabled": true }, …]
Tous les agendas sont téléchargés, affichés ou non : chaque événement porte
l'identifiant de son agenda (« calendar » : 12 premiers caractères du MD5 de l'URL,
comme Qt.md5 dans services/Events.qml), jamais l'URL elle-même, qui contient souvent
un jeton personnel. Events.qml masque ceux des agendas désactivés, sans attendre de
synchro. Un agenda injoignable garde ses événements précédents.
Fichiers lisibles par l'utilisateur seul (600). Deux synchros (timer, Paramètres) ne
tournent jamais en même temps (verrou).
État de la dernière synchro (heure, erreurs) : ~/.local/state/frost/calendar-sync.json.
Lancé toutes les heures par frost-calendar.timer (tools/install-calendar.sh) et
après chaque changement dans les paramètres.

Bibliothèque standard seulement. Gère DTSTART/DTEND (avec TZID, en UTC ou sur la
journée) et les récurrences courantes (RRULE : FREQ DAILY, WEEKLY, MONTHLY, YEARLY avec
INTERVAL, COUNT, UNTIL, BYDAY, BYMONTHDAY, BYMONTH, WKST ; EXDATE ; occurrences modifiées par
RECURRENCE-ID). Une règle plus exotique (BYSETPOS, BYWEEKNO…) : première occurrence
seulement.

Les résumés au format du serveur de planning de La Rochelle Université
(« TD; PAS - 136; Architecture des ordinateurs [S5_INFO_TD_MAJ2]; MULLOT Remy [EDT] »)
deviennent « TD Architecture des ordinateurs ».
"""

import fcntl
import hashlib
import json
import os
import re
import sys
import urllib.error
import urllib.parse
import urllib.request
import calendar as cal
from datetime import date, datetime, timedelta, timezone
from pathlib import Path
from zoneinfo import ZoneInfo

CONFIG = Path(os.environ.get("XDG_CONFIG_HOME") or Path.home() / ".config") / "frost"
STATE = Path(os.environ.get("XDG_STATE_HOME") or Path.home() / ".local/state") / "frost"
SOURCES = CONFIG / "calendars.json"
LEGACY = CONFIG / "calendars"  # ancienne liste texte, une URL par ligne
OUTPUT = CONFIG / "events.json"
STATUS = STATE / "calendar-sync.json"
LOCK = STATE / "calendar-sync.lock"

# Fenêtre gardée : événements du jour jusqu'à ~4 mois
PAST = timedelta(days=1)
FUTURE = timedelta(days=120)


def unfold(text: str) -> list[str]:
    lines: list[str] = []
    for line in text.replace("\r\n", "\n").split("\n"):
        if line[:1] in (" ", "\t") and lines:
            lines[-1] += line[1:]
        else:
            lines.append(line)
    return lines


def unescape(v: str) -> str:
    return re.sub(r"\\([\\;,nN])", lambda m: "\n" if m[1] in "nN" else m[1], v)


def calendar_id(url: str) -> str:
    """Identifiant d'un agenda dans events.json (même calcul que Events.calId)."""
    return hashlib.md5(url.encode()).hexdigest()[:12]


def parse_raw(params: dict[str, str], value: str) -> datetime:
    """Date ou date-heure iCal → datetime dans son fuseau (UTC, TZID), naïve sinon.
    Les récurrences se calculent dans ce fuseau : l'heure reste la même au changement
    d'heure."""
    value = value.strip()
    if params.get("VALUE") == "DATE" or len(value) == 8:
        return datetime.combine(date(int(value[:4]), int(value[4:6]), int(value[6:8])), datetime.min.time())
    dt = datetime.strptime(value.rstrip("Z")[:15], "%Y%m%dT%H%M%S")
    if value.endswith("Z"):
        return dt.replace(tzinfo=timezone.utc)
    if "TZID" in params:
        try:
            return dt.replace(tzinfo=ZoneInfo(params["TZID"].strip('"')))
        except Exception:
            return dt
    return dt


def to_local(dt: datetime) -> datetime:
    """→ datetime locale naïve (fuseau du système)."""
    return dt.astimezone().replace(tzinfo=None) if dt.tzinfo else dt


def parse_dt(params: dict[str, str], value: str) -> datetime:
    """Date ou date-heure iCal → datetime locale naïve (fuseau du système)."""
    return to_local(parse_raw(params, value))


DAYS = {"MO": 0, "TU": 1, "WE": 2, "TH": 3, "FR": 4, "SA": 5, "SU": 6}
SUPPORTED = {"FREQ", "INTERVAL", "COUNT", "UNTIL", "BYDAY", "BYMONTHDAY", "BYMONTH", "WKST"}
MAX_OCCURRENCES = 2000


def same_basis(a: datetime, b: datetime) -> tuple[datetime, datetime]:
    """Rend deux datetimes comparables (l'une naïve, l'autre avec fuseau)."""
    if (a.tzinfo is None) == (b.tzinfo is None):
        return a, b
    return to_local(a), to_local(b)


def nth_weekday(year: int, month: int, weekday: int, n: int) -> int | None:
    """Jour du mois du n-ième `weekday` (n < 0 : en partant de la fin), ou None."""
    days = [d for d in range(1, cal.monthrange(year, month)[1] + 1) if date(year, month, d).weekday() == weekday]
    if n == 0 or abs(n) > len(days):
        return None
    return days[n - 1] if n > 0 else days[n]


def occurrences(start: datetime, rule: str, horizon: datetime) -> list[datetime]:
    """Débuts des occurrences d'une RRULE, de `start` jusqu'à `horizon` (même fuseau)."""
    parts = dict(p.split("=", 1) for p in rule.split(";") if "=" in p)
    freq = parts.get("FREQ", "").upper()
    if freq not in ("DAILY", "WEEKLY", "MONTHLY", "YEARLY") or set(parts) - SUPPORTED:
        return [start]
    interval = max(1, int(parts.get("INTERVAL", "1") or 1))
    count = int(parts["COUNT"]) if parts.get("COUNT", "").isdigit() else None
    until = None
    if "UNTIL" in parts:
        until = parse_raw({}, parts["UNTIL"])
        if len(parts["UNTIL"].strip()) == 8:
            until += timedelta(days=1) - timedelta(seconds=1)  # jour inclus
    byday = []
    for d in filter(None, parts.get("BYDAY", "").upper().split(",")):
        m = re.fullmatch(r"([+-]?\d{1,2})?(MO|TU|WE|TH|FR|SA|SU)", d)
        if m:
            byday.append((int(m[1]) if m[1] else 0, DAYS[m[2]]))
    bymonthday = [int(x) for x in parts.get("BYMONTHDAY", "").split(",") if re.fullmatch(r"[+-]?\d{1,2}", x)]
    bymonth = [int(x) for x in parts.get("BYMONTH", "").split(",") if x.isdigit()]
    # Premier jour de la semaine (WKST, lundi par défaut) : compte pour INTERVAL > 1
    wkst = DAYS.get(parts.get("WKST", "MO").upper(), 0)
    def at(d: date) -> datetime:
        return datetime.combine(d, start.time(), tzinfo=start.tzinfo)

    def periods():
        """(premier jour de la période, débuts candidats), période par période."""
        k = 0
        while True:
            if freq == "DAILY":
                d = start.date() + timedelta(days=k * interval)
                ok = (not byday or d.weekday() in {w for _, w in byday}) and (not bymonth or d.month in bymonth) and (not bymonthday or d.day in bymonthday)
                yield d, [at(d)] if ok else []
            elif freq == "WEEKLY":
                first = start.date() - timedelta(days=(start.weekday() - wkst) % 7) + timedelta(weeks=k * interval)
                offsets = sorted({(w - wkst) % 7 for _, w in byday} or {(start.weekday() - wkst) % 7})
                days = [first + timedelta(days=o) for o in offsets]
                yield first, [at(d) for d in days if not bymonth or d.month in bymonth]
            else:
                if freq == "MONTHLY":
                    m0 = start.month - 1 + k * interval
                    months = [(start.year + m0 // 12, m0 % 12 + 1)]
                else:
                    y = start.year + k * interval
                    months = [(y, m) for m in (sorted(bymonth) or [start.month])]
                out = []
                for y, m in months:
                    if freq == "MONTHLY" and bymonth and m not in bymonth:
                        continue
                    last = cal.monthrange(y, m)[1]
                    days = set()
                    for n, w in byday:
                        if n:
                            d = nth_weekday(y, m, w, n)
                            if d:
                                days.add(d)
                        else:
                            days |= {d for d in range(1, last + 1) if date(y, m, d).weekday() == w}
                    if bymonthday:
                        md = {d if d > 0 else last + 1 + d for d in bymonthday}
                        days = (days & md) if byday else md
                    if not byday and not bymonthday:
                        days = {start.day}
                    out += [at(date(y, m, d)) for d in sorted(days) if 1 <= d <= last]
                yield date(months[0][0], months[0][1], 1), out
            k += 1

    # DTSTART est toujours la première occurrence, même s'il ne suit pas la règle
    # (RFC 5545, 3.3.10), et compte dans COUNT
    result: list[datetime] = [start] if start <= horizon else []
    if count == 1:
        return result
    for first, period in periods():
        # Période entièrement après l'horizon : fin (même si une règle ne produit rien,
        # BYMONTHDAY=31 en février…)
        if first > horizon.date():
            break
        for occ in period:
            if occ <= start:
                continue
            if until is not None:
                a, b = same_basis(occ, until)
                if a > b:
                    return result
            if occ > horizon or len(result) >= MAX_OCCURRENCES:
                return result
            result.append(occ)
            if count is not None and len(result) >= count:
                return result
    return result
    return result


def parse_events(text: str):
    ev = None
    for line in unfold(text):
        if line == "BEGIN:VEVENT":
            ev = {}
        elif line == "END:VEVENT":
            if ev is not None:
                yield ev
            ev = None
        elif ev is not None and ":" in line:
            head, value = line.split(":", 1)
            name, *rest = head.split(";")
            params = dict(p.split("=", 1) for p in rest if "=" in p)
            if name.upper() == "EXDATE":
                # Plusieurs lignes possibles, chacune avec plusieurs dates
                ev.setdefault("EXDATES", []).extend((params, v) for v in value.split(",") if v.strip())
            else:
                ev[name.upper()] = (params, value)


def title_of(summary: str, location: str) -> str:
    """« Type; salle; cours [groupe]; prof [EDT] » → « Type cours ». Autre format : inchangé."""
    parts = [p.strip() for p in summary.split(";") if p.strip()]
    rooms = {r.strip() for r in location.split(";")}
    courses: list[str] = []
    for p in parts:
        m = re.fullmatch(r"(.+?)\s*\[[^\]]+\]", p)
        if m and not p.endswith("[EDT]"):
            name = re.sub(r"\s+", " ", m[1])
            if name not in courses:
                courses.append(name)
    # Le serveur abîme parfois les accents (« ?? ») : garder la version propre
    def damaged(c: str) -> bool:
        pat = re.escape(c).replace(r"\?\?", ".")
        return "??" in c and any(o != c and re.fullmatch(pat, o) for o in courses)
    courses = [c for c in courses if not damaged(c)]
    if not courses and len(parts) > 1:
        # Sans cours (réunion…) : le premier libellé qui n'est ni une salle ni un groupe
        courses = [p for p in parts[1:] if p not in rooms and "[" not in p][:1]
    if not courses:
        return re.sub(r"\s*\[EDT\]$", "", summary).strip()
    return f"{parts[0]} {' / '.join(courses)}" if parts[0] not in courses else " / ".join(courses)


def load_sources() -> list[dict]:
    if not SOURCES.exists() and LEGACY.exists():
        urls = [l.strip() for l in LEGACY.read_text().splitlines() if l.strip() and not l.lstrip().startswith("#")]
        cals = [{"name": "Emploi du temps" if i == 0 else f"Emploi du temps {i + 1}", "url": u, "enabled": True} for i, u in enumerate(urls)]
        SOURCES.write_text(json.dumps(cals, ensure_ascii=False, indent=1) + "\n")
        LEGACY.unlink()
    if not SOURCES.exists():
        return []
    try:
        raw = json.loads(SOURCES.read_text())
    except ValueError as e:
        print(f"calendars.json illisible : {e}", file=sys.stderr)
        return []
    return [c for c in raw if isinstance(c, dict) and isinstance(c.get("url"), str) and c["url"]]


MAX_BYTES = 20_000_000


class WebOnlyRedirects(urllib.request.HTTPRedirectHandler):
    """Redirections vers http(s) seulement (urllib suivrait aussi ftp://)."""

    def redirect_request(self, req, fp, code, msg, headers, newurl):
        if not re.match(r"https?://", newurl, re.I):
            raise urllib.error.HTTPError(newurl, code, "redirection refusée", headers, fp)
        return super().redirect_request(req, fp, code, msg, headers, newurl)


OPENER = urllib.request.build_opener(WebOnlyRedirects)


def fetch(url: str, now: datetime) -> list[dict]:
    if url.startswith("webcal://"):
        url = "https://" + url[len("webcal://"):]
    # Seulement le web : urllib accepterait aussi file:// et ftp://
    if not re.match(r"https?://", url, re.I):
        raise ValueError("lien non pris en charge (http ou https seulement)")
    req = urllib.request.Request(url, headers={"User-Agent": "frost-calendar"})
    with OPENER.open(req, timeout=30) as r:
        data = r.read(MAX_BYTES + 1)
    if len(data) > MAX_BYTES:
        raise ValueError("agenda trop volumineux")
    text = data.decode("utf-8", errors="replace")
    if "BEGIN:VCALENDAR" not in text:
        raise ValueError("ce lien ne renvoie pas un agenda iCal")
    out = []
    events = list(parse_events(text))
    # Occurrences modifiées ou annulées d'une récurrence (RECURRENCE-ID) : elles
    # remplacent l'occurrence d'origine, repérée par son UID et son début
    overridden: set[tuple[str, datetime]] = set()
    for ev in events:
        if "RECURRENCE-ID" in ev:
            try:
                overridden.add((ev.get("UID", ({}, ""))[1], parse_dt(*ev["RECURRENCE-ID"])))
            except ValueError:
                pass

    def add(ev: dict, start: datetime, end: datetime) -> None:
        if end < now - PAST or start > now + FUTURE:
            return
        loc = unescape(ev.get("LOCATION", ({}, ""))[1]).strip()
        item = {
            "title": title_of(unescape(ev.get("SUMMARY", ({}, ""))[1]), loc),
            "start": start.strftime("%Y-%m-%dT%H:%M"),
            "end": end.strftime("%Y-%m-%dT%H:%M"),
        }
        if loc:
            item["location"] = loc
        out.append(item)

    for ev in events:
        if "DTSTART" not in ev or ev.get("STATUS", ({}, ""))[1].upper() == "CANCELLED":
            continue
        try:
            raw = parse_raw(*ev["DTSTART"])
            if "DTEND" in ev:
                duration = parse_raw(*ev["DTEND"]) - raw
            elif len(ev["DTSTART"][1].strip()) == 8 or ev["DTSTART"][0].get("VALUE") == "DATE":
                duration = timedelta(days=1)
            else:
                duration = timedelta(hours=1)
        except (ValueError, TypeError):
            continue
        if "RRULE" not in ev or "RECURRENCE-ID" in ev:
            start = to_local(raw)
            add(ev, start, to_local(raw + duration))
            continue
        horizon = now + FUTURE
        horizon = horizon.astimezone(raw.tzinfo) if raw.tzinfo else horizon
        try:
            starts = occurrences(raw, ev["RRULE"][1], horizon)
        except (ValueError, OverflowError):
            starts = [raw]
        excluded = set()
        for params, v in ev.get("EXDATES", []):
            try:
                excluded.add(parse_dt(params, v))
            except ValueError:
                pass
        uid = ev.get("UID", ({}, ""))[1]
        for occ in starts:
            start = to_local(occ)
            if start in excluded or (uid, start) in overridden:
                continue
            add(ev, start, to_local(occ + duration))

    # Accents abîmés (« efficacit?? ») : reprendre un mot propre vu ailleurs
    words = {w for e in out for w in e["title"].split() if "?" not in w}

    def repair(w: str) -> str:
        if "??" not in w:
            return w
        pat = re.compile(re.escape(w).replace(r"\?\?", "."))
        return next((c for c in words if pat.fullmatch(c)), w)

    for e in out:
        e["title"] = " ".join(repair(w) for w in e["title"].split())
    return out


def write_private(path: Path, data: str) -> None:
    """Écrit sur place (la surveillance du FileView suit le fichier), lisible par
    l'utilisateur seul."""
    fd = os.open(path, os.O_WRONLY | os.O_CREAT | os.O_TRUNC, 0o600)
    os.fchmod(fd, 0o600)
    with os.fdopen(fd, "w", encoding="utf-8") as f:
        f.write(data)


def merge(previous: list, fetched: list[dict]) -> list[dict]:
    """Événements à écrire : ceux des agendas, plus ceux ajoutés à la main (sans agenda),
    triés par début. Un événement sans agenda qui porte le titre d'un cours d'agenda est une
    copie laissée par la première version de cette synchro, qui ne notait pas l'agenda :
    retirée, sinon affichée en double (ou à son ancien horaire si le cours a été déplacé),
    même quand l'agenda est masqué."""
    titles = {e.get("title") for e in fetched}
    manual = [e for e in previous if isinstance(e, dict) and not e.get("calendar") and e.get("title") not in titles]
    return sorted(manual + fetched, key=lambda e: str(e.get("start", "")))


def main() -> int:
    CONFIG.mkdir(parents=True, exist_ok=True)
    STATE.mkdir(parents=True, exist_ok=True)
    # Une synchro à la fois (timer horaire et Paramètres) : la seconde attend la première
    lock = os.fdopen(os.open(LOCK, os.O_WRONLY | os.O_CREAT, 0o600), "w")
    fcntl.flock(lock, fcntl.LOCK_EX)
    # Les liens d'agenda contiennent souvent un jeton personnel
    for f in (SOURCES, OUTPUT, STATUS):
        if f.exists():
            f.chmod(0o600)
    cals = load_sources()
    now = datetime.now()

    try:
        previous = json.loads(OUTPUT.read_text()) if OUTPUT.exists() else []
    except ValueError:
        previous = []
    if not isinstance(previous, list):
        previous = []
    fetched: list[dict] = []
    status: dict[str, dict] = {}
    failed = False
    for c in cals:
        url = c["url"]
        cid = calendar_id(url)
        try:
            items = fetch(url, now)
            status[cid] = {"ok": True, "count": len(items)}
        except Exception as err:
            if isinstance(err, urllib.error.HTTPError):
                reason = f"le serveur répond {err.code}"
            elif isinstance(err, (urllib.error.URLError, OSError)):
                reason = "serveur injoignable"
            else:
                reason = str(err)
            # Journal : nom ou serveur seulement, jamais le lien (jeton personnel)
            print(f"échec ({c.get('name') or urllib.parse.urlsplit(url).hostname}) : {reason}", file=sys.stderr)
            failed = True
            # Injoignable : garder ce qu'on avait
            # (anciens fichiers : l'agenda y était noté par son URL)
            items = [p for p in previous if isinstance(p, dict) and p.get("calendar") in (cid, url)]
            status[cid] = {"ok": False, "count": len(items), "error": reason}
        for it in items:
            it["calendar"] = cid
        fetched += items

    # Événements ajoutés à la main (sans agenda) : conservés, sauf copies d'anciennes synchros
    data = json.dumps(merge(previous, fetched), ensure_ascii=False, indent=1) + "\n"
    if data != (OUTPUT.read_text() if OUTPUT.exists() else ""):
        write_private(OUTPUT, data)
    write_private(STATUS, json.dumps({"synced": now.strftime("%Y-%m-%dT%H:%M:%S"), "calendars": status}, ensure_ascii=False) + "\n")
    print(f"{sum(s['count'] for s in status.values())} événements, {len(cals)} agenda{'s' if len(cals) > 1 else ''}")
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main())
