#!/usr/bin/env python3
"""Tests de tools/sync-calendar.py (récurrences RRULE, fuseau, identifiant d'agenda, fusion).
Usage : TZ=Europe/Paris python3 -I tools/test-sync-calendar.py (lancé par la CI)."""
import pathlib
import sys, importlib.util
from datetime import datetime, timedelta, timezone
from zoneinfo import ZoneInfo
spec = importlib.util.spec_from_file_location("sc", pathlib.Path(__file__).resolve().parent / "sync-calendar.py")
sc = importlib.util.module_from_spec(spec); spec.loader.exec_module(sc)
P = ZoneInfo("Europe/Paris")
def occ(start, rule, horizon):
    return [o.strftime("%a %Y-%m-%d %H:%M") for o in sc.occurrences(start, rule, horizon)]
H = datetime(2027, 3, 31, tzinfo=P)
fails = 0
def check(name, got, exp):
    global fails
    ok = got == exp
    fails += not ok
    print(("ok   " if ok else "ÉCHEC"), name, "" if ok else f"\n   obtenu  {got}\n   attendu {exp}")
s = datetime(2026, 10, 19, 10, 0, tzinfo=P)  # lundi
check("WEEKLY COUNT=3", occ(s, "FREQ=WEEKLY;COUNT=3", H), ["Mon 2026-10-19 10:00", "Mon 2026-10-26 10:00", "Mon 2026-11-02 10:00"])
r = sc.occurrences(s, "FREQ=WEEKLY;COUNT=3", H)
check("heure murale au passage à l'heure d'hiver (25 oct.)", [o.utcoffset() for o in r], [timedelta(hours=2), timedelta(hours=1), timedelta(hours=1)])
check("WEEKLY BYDAY=MO,WE INTERVAL=2 COUNT=4", occ(s, "FREQ=WEEKLY;INTERVAL=2;BYDAY=MO,WE;COUNT=4", H), ["Mon 2026-10-19 10:00", "Wed 2026-10-21 10:00", "Mon 2026-11-02 10:00", "Wed 2026-11-04 10:00"])
check("WEEKLY BYDAY avant le début ignoré", occ(datetime(2026,10,21,9,tzinfo=P), "FREQ=WEEKLY;BYDAY=MO,WE;COUNT=3", H), ["Wed 2026-10-21 09:00", "Mon 2026-10-26 09:00", "Wed 2026-10-28 09:00"])
check("UNTIL UTC inclus", occ(s, "FREQ=WEEKLY;UNTIL=20261102T090000Z", H), ["Mon 2026-10-19 10:00", "Mon 2026-10-26 10:00", "Mon 2026-11-02 10:00"])
check("UNTIL date", occ(s, "FREQ=DAILY;UNTIL=20261021", H), ["Mon 2026-10-19 10:00", "Tue 2026-10-20 10:00", "Wed 2026-10-21 10:00"])
check("DAILY BYDAY jours ouvrés", occ(datetime(2026,11,20,8,tzinfo=P), "FREQ=DAILY;BYDAY=MO,TU,WE,TH,FR;COUNT=3", H), ["Fri 2026-11-20 08:00", "Mon 2026-11-23 08:00", "Tue 2026-11-24 08:00"])
check("MONTHLY le 31 (mois courts sautés)", occ(datetime(2026,1,31,12,tzinfo=P), "FREQ=MONTHLY;COUNT=3", H), ["Sat 2026-01-31 12:00", "Tue 2026-03-31 12:00", "Sun 2026-05-31 12:00"])
check("MONTHLY dernier vendredi", occ(datetime(2026,11,27,18,tzinfo=P), "FREQ=MONTHLY;BYDAY=-1FR;COUNT=3", H), ["Fri 2026-11-27 18:00", "Fri 2026-12-25 18:00", "Fri 2027-01-29 18:00"])
check("MONTHLY BYMONTHDAY=-1", occ(datetime(2026,11,30,9,tzinfo=P), "FREQ=MONTHLY;BYMONTHDAY=-1;COUNT=3", H), ["Mon 2026-11-30 09:00", "Thu 2026-12-31 09:00", "Sun 2027-01-31 09:00"])
check("YEARLY 29 février", occ(datetime(2024,2,29,tzinfo=P), "FREQ=YEARLY;COUNT=2", datetime(2033,1,1,tzinfo=P)), ["Thu 2024-02-29 00:00", "Tue 2028-02-29 00:00"])
check("règle impossible : se termine (DTSTART seul)", occ(datetime(2026,2,1,tzinfo=P), "FREQ=MONTHLY;BYMONTH=2;BYMONTHDAY=31", H), ["Sun 2026-02-01 00:00"])
check("BYSETPOS non géré : première seulement", occ(s, "FREQ=MONTHLY;BYDAY=MO;BYSETPOS=1", H), ["Mon 2026-10-19 10:00"])
check("sans fin : borné à l'horizon", len(sc.occurrences(s, "FREQ=DAILY", datetime(2026,11,18,tzinfo=P))), 30)
check("naïf (sans fuseau)", occ(datetime(2026,10,19,10), "FREQ=WEEKLY;COUNT=2", datetime(2027,1,1)), ["Mon 2026-10-19 10:00", "Mon 2026-10-26 10:00"])
check("UTC", occ(datetime(2026,10,19,8,tzinfo=timezone.utc), "FREQ=WEEKLY;COUNT=2", H.astimezone(timezone.utc)), ["Mon 2026-10-19 08:00", "Mon 2026-10-26 08:00"])
check("DTSTART hors BYDAY : gardé en premier", occ(datetime(2026,10,20,9,tzinfo=P), "FREQ=WEEKLY;BYDAY=MO;COUNT=3", H), ["Tue 2026-10-20 09:00", "Mon 2026-10-26 09:00", "Mon 2026-11-02 09:00"])
check("WKST=SU, INTERVAL=2 (exemple de la RFC 5545)", occ(datetime(1997,8,5,9), "FREQ=WEEKLY;INTERVAL=2;COUNT=4;BYDAY=TU,SU;WKST=SU", datetime(1998,1,1)), ["Tue 1997-08-05 09:00", "Sun 1997-08-17 09:00", "Tue 1997-08-19 09:00", "Sun 1997-08-31 09:00"])
check("WKST=MO, INTERVAL=2 (même exemple)", occ(datetime(1997,8,5,9), "FREQ=WEEKLY;INTERVAL=2;COUNT=4;BYDAY=TU,SU;WKST=MO", datetime(1998,1,1)), ["Tue 1997-08-05 09:00", "Sun 1997-08-10 09:00", "Tue 1997-08-19 09:00", "Sun 1997-08-24 09:00"])
check("COUNT=1", occ(s, "FREQ=DAILY;COUNT=1", H), ["Mon 2026-10-19 10:00"])
check("calendar_id = md5[:12]", sc.calendar_id("https://edt.univ-larochelle.fr/x.ics?token=abc"), __import__("hashlib").md5(b"https://edt.univ-larochelle.fr/x.ics?token=abc").hexdigest()[:12])
# Fusion : événements à la main gardés, copies sans agenda d'une ancienne synchro retirées
cours = {"title": "TP Archi", "start": "2026-12-07T16:45", "calendar": "abc"}
main = {"title": "TD stats", "start": "2026-12-01T10:00"}
copie = {"title": "TP Archi", "start": "2026-12-07T09:45", "end": "2026-12-07T11:15", "location": ""}
check("fusion : copie d'ancienne synchro retirée (cours déplacé)", sc.merge([main, copie, dict(cours)], [cours]), [main, cours])
check("fusion : sans agenda téléchargé, rien n'est retiré", sc.merge([main, copie], []), [main, copie])
check("fusion : fichier invalide ignoré", sc.merge(["x", 3, None, main], []), [main])
sys.exit(1 if fails else 0)
