#!/usr/bin/env python3
"""KALI · lee los calendarios iCal de Airbnb y deja la base de datos al día.
Lo ejecuta GitHub Actions cada hora (ver .github/workflows/airbnb-sync.yml).
Variables de entorno: SUPABASE_URL, SUPABASE_SERVICE_KEY, ICAL_KALI, ICAL_LIA"""
import os, re, json, datetime, urllib.request, urllib.parse

URL = os.environ["SUPABASE_URL"].rstrip("/")
KEY = os.environ["SUPABASE_SERVICE_KEY"]
FEEDS = {"cali": os.environ["ICAL_KALI"], "lia": os.environ["ICAL_LIA"]}
OUT_TIME = {"cali": "11:00", "lia": "12:00"}   # hora de check-out = hora de entrada de la limpieza
CLEANER = "jovie"
PH = datetime.timezone(datetime.timedelta(hours=8))
now = datetime.datetime.now(PH)
today = now.strftime("%Y-%m-%d")
iso_now = now.astimezone(datetime.timezone.utc).isoformat().replace("+00:00", "Z")

def api(method, path, body=None, prefer=None):
    h = {"apikey": KEY, "Authorization": "Bearer " + KEY, "Content-Type": "application/json"}
    if prefer: h["Prefer"] = prefer
    req = urllib.request.Request(URL + "/rest/v1/" + path, method=method, headers=h,
                                 data=None if body is None else json.dumps(body).encode())
    with urllib.request.urlopen(req, timeout=40) as r:
        raw = r.read().decode()
    return json.loads(raw) if raw else None

def get_coll(name):
    rows = api("GET", "docs?collection=eq.%s&select=id,data" % urllib.parse.quote(name)) or []
    return {r["id"]: r["data"] for r in rows}

def upsert(rows):
    if rows: api("POST", "docs", rows, prefer="resolution=merge-duplicates,return=minimal")

def delete(coll, id_):
    api("DELETE", "docs?collection=eq.%s&id=eq.%s" % (urllib.parse.quote(coll), urllib.parse.quote(id_)), prefer="return=minimal")

def fetch_ical(url):
    req = urllib.request.Request(url, headers={"User-Agent": "Mozilla/5.0"})
    with urllib.request.urlopen(req, timeout=40) as r:
        txt = r.read().decode("utf-8", "replace")
    if "BEGIN:VCALENDAR" not in txt: raise RuntimeError("no es un calendario iCal")
    return txt

def parse(txt):
    txt = re.sub(r"\r?\n[ \t]", "", txt)
    out = []
    for blk in re.findall(r"BEGIN:VEVENT(.*?)END:VEVENT", txt, re.S):
        g = lambda k: (re.search(r"^%s[^:\n]*:(.*)$" % k, blk, re.M) or [None, ""])[1].strip()
        ds, de = g("DTSTART"), g("DTEND")
        if len(ds) < 8 or len(de) < 8: continue
        d = lambda s: f"{s[0:4]}-{s[4:6]}-{s[6:8]}"
        desc = g("DESCRIPTION")
        out.append({"summary": g("SUMMARY"), "start": d(ds), "end": d(de),
                    "code": (re.search(r"details/([A-Z0-9]+)", desc) or [None, None])[1],
                    "phone": (re.search(r"Last 4 Digits\)\s*:\s*(\d+)", desc) or [None, ""])[1]})
    return out

bookings, cleanings = get_coll("bookings"), get_coll("cleanings")
rows, report, errors, seen = [], {"creadas": 0, "cambiadas": 0, "quitadas": 0}, [], set()

for house, url in FEEDS.items():
    try:
        events = parse(fetch_ical(url))
    except Exception as e:
        errors.append(f"{house}: {e}"); continue
    for ev in events:
        if ev["summary"].strip().lower() != "reserved" or not ev["code"] or ev["end"] < today: continue
        bid, cid = "ab_" + ev["code"], "cl_ab_" + ev["code"]
        seen.add(bid)
        if bid not in bookings:
            rows.append({"collection": "bookings", "id": bid, "data": {
                "house": house, "guest": "Airbnb" + (f" ····{ev['phone']}" if ev["phone"] else ""),
                "checkin": ev["start"], "checkout": ev["end"], "inTime": "", "outTime": OUT_TIME[house],
                "guests": 0, "notes": "", "source": "airbnb", "airbnbCode": ev["code"], "createdAt": iso_now, "createdBy": "airbnb"}})
            if cid not in cleanings:
                rows.append({"collection": "cleanings", "id": cid, "data": {
                    "house": house, "date": ev["end"], "time": OUT_TIME[house], "assignedTo": CLEANER,
                    "status": "pending", "bookingId": bid, "note": "", "createdAt": iso_now}})
            report["creadas"] += 1
        else:
            b = bookings[bid]
            if (b.get("checkin"), b.get("checkout"), b.get("house")) != (ev["start"], ev["end"], house):
                rows.append({"collection": "bookings", "id": bid, "data": {**b, "checkin": ev["start"], "checkout": ev["end"], "house": house, "outTime": OUT_TIME[house]}})
                c = cleanings.get(cid)
                if c and c.get("status") != "done":
                    rows.append({"collection": "cleanings", "id": cid, "data": {**c, "date": ev["end"], "house": house, "time": OUT_TIME[house]}})
                report["cambiadas"] += 1

upsert(rows)
ok_houses = {h for h in FEEDS if not any(e.startswith(h + ":") for e in errors)}
for bid, b in bookings.items():   # reservas canceladas en Airbnb
    if b.get("source") == "airbnb" and bid not in seen and b.get("house") in ok_houses and b.get("checkin", "") >= today:
        delete("bookings", bid)
        if cleanings.get("cl_" + bid, {}).get("status") != "done": delete("cleanings", "cl_" + bid)
        report["quitadas"] += 1
upsert([{"collection": "meta", "id": "airbnb", "data": {"lastSync": iso_now, "errors": errors}}])
print(json.dumps({**report, "errores": errors}, ensure_ascii=False))
if errors and len(errors) == len(FEEDS): raise SystemExit(1)
