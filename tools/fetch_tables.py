#!/usr/bin/env python3
"""
Downloads the built-in prayer-time tables (the 12 months from the build date) for Iran's 31 provincial capitals
from the AlAdhan API, using method 7 (Institute of Geophysics, University of Tehran)
and Jafari midnight (midnightMode=1), Asia/Tehran time. One request per city per year.

Nothing is calculated here: values are copied from the API as-is.
Output: <outdir>/<city_id>.txt  (format documented in app/.../Table.kt)
"""
import json
import os
import sys
import time
import urllib.parse
import urllib.request

import datetime

TODAY = datetime.date.today()
END = TODAY + datetime.timedelta(days=366)
FIRST_KEY = TODAY.year * 10000 + TODAY.month * 100 + TODAY.day
LAST_KEY = END.year * 10000 + END.month * 100 + END.day

CITIES = [
    ("tehran", 35.6892, 51.3890), ("mashhad", 36.2605, 59.6168), ("isfahan", 32.6546, 51.6680),
    ("tabriz", 38.0800, 46.2919), ("shiraz", 29.5918, 52.5837), ("ahvaz", 31.3183, 48.6706),
    ("karaj", 35.8400, 50.9391), ("qom", 34.6399, 50.8759), ("kermanshah", 34.3142, 47.0650),
    ("urmia", 37.5527, 45.0761), ("rasht", 37.2808, 49.5832), ("zahedan", 29.4963, 60.8629),
    ("kerman", 30.2832, 57.0788), ("hamadan", 34.7983, 48.5148), ("arak", 34.0954, 49.7013),
    ("yazd", 31.8974, 54.3569), ("ardabil", 38.2498, 48.2933), ("bandarabbas", 27.1832, 56.2666),
    ("qazvin", 36.2688, 50.0041), ("zanjan", 36.6736, 48.4787), ("sanandaj", 35.3219, 46.9862),
    ("khorramabad", 33.4878, 48.3558), ("gorgan", 36.8456, 54.4393), ("sari", 36.5633, 53.0601),
    ("bushehr", 28.9234, 50.8203), ("birjand", 32.8649, 59.2262), ("bojnurd", 37.4747, 57.3290),
    ("ilam", 33.6374, 46.4227), ("shahrekord", 32.3256, 50.8644), ("yasuj", 30.6682, 51.5880),
    ("semnan", 35.5729, 53.3971),
]

BASE = "https://api.aladhan.com/v1/calendar/"


def get(url):
    for attempt in range(8):
        try:
            req = urllib.request.Request(url, headers={"User-Agent": "azan-widget-build/1.0"})
            with urllib.request.urlopen(req, timeout=90) as r:
                return json.load(r)
        except Exception as e:  # noqa: BLE001
            wait = 5 * (attempt + 1)
            print(f"  retry in {wait}s ({e})", flush=True)
            time.sleep(wait)
    raise RuntimeError("failed: " + url)


def year_days(lat, lon, year):
    q = urllib.parse.urlencode({
        "latitude": lat, "longitude": lon, "method": 7,
        "midnightMode": 1, "timezonestring": "Asia/Tehran",
    })
    try:
        data = get(f"{BASE}{year}?{q}")["data"]
        if isinstance(data, dict):
            days = [d for m in range(1, 13) for d in data.get(str(m), [])]
            if len(days) >= 365:
                return days
    except RuntimeError:
        pass
    days = []
    for m in range(1, 13):
        days += get(f"{BASE}{year}/{m}?{q}")["data"]
        time.sleep(0.5)
    return days


def mins(s):
    h, m = s.split()[0].split(":")
    return int(h) * 60 + int(m)


def row(d):
    t = d["timings"]
    mid = mins(t["Midnight"])
    if mid < 720:
        mid += 1440
    dd, mm, yy = d["date"]["gregorian"]["date"].split("-")
    key = int(yy) * 10000 + int(mm) * 100 + int(dd)
    h = d["date"]["hijri"]
    return (f"{key},{mins(t['Fajr'])},{mins(t['Sunrise'])},{mins(t['Dhuhr'])},"
            f"{mins(t['Sunset'])},{mins(t['Maghrib'])},{mid},{int(h['day'])},{int(h['month']['number'])}")


def main():
    out = sys.argv[1] if len(sys.argv) > 1 else "app/src/main/assets/tables"
    os.makedirs(out, exist_ok=True)
    for cid, lat, lon in CITIES:
        path = os.path.join(out, cid + ".txt")
        lines = [f"#{cid}|{lat}|{lon}"]
        for y in range(TODAY.year, END.year + 1):
            print(f"{cid} {y}", flush=True)
            for d in year_days(lat, lon, y):
                r = row(d)
                if FIRST_KEY <= int(r.split(",", 1)[0]) <= LAST_KEY:
                    lines.append(r)
            time.sleep(1)
        with open(path + ".tmp", "w", encoding="utf-8") as f:
            f.write("\n".join(lines) + "\n")
        os.replace(path + ".tmp", path)

    # Sanity check printed to the build log.
    with open(os.path.join(out, "tehran.txt"), encoding="utf-8") as f:
        for line in f:
            if line.startswith(f"{FIRST_KEY},"):
                p = [int(x) for x in line.strip().split(",")]
                fmt = lambda v: f"{(v // 60) % 24:02d}:{v % 60:02d}"
                print(f"Tehran {FIRST_KEY}:", " ".join(fmt(v) for v in p[1:7]), "hijri", p[7], p[8])


if __name__ == "__main__":
    main()
