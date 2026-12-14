"""Generate the public, anonymous calendar overlay (no user data)."""
import argparse
import concurrent.futures
import json
import sys
import urllib.request
from datetime import date, datetime, timedelta
from pathlib import Path
from zoneinfo import ZoneInfo

import holidays

COUNTRIES = ("CN", "JP", "US", "ES", "GB", "FR", "DE", "KR", "CA", "AU")
# Inclusive dates in the published State Council notices. Compensatory workdays are not holidays.
CN_OFFICIAL = {
    2026: (("01-01","01-03","元旦"),("02-15","02-23","春节"),("04-04","04-06","清明节"),
           ("05-01","05-05","劳动节"),("06-19","06-21","端午节"),("09-25","09-27","中秋节"),("10-01","10-07","国庆节")),
    2027: (("01-01","01-03","元旦"),("02-05","02-13","春节"),("04-03","04-05","清明节"),
           ("05-01","05-05","劳动节"),("06-09","06-09","端午节"),("09-15","09-15","中秋节"),("10-01","10-07","国庆节")),
}
OBSERVANCES = {
    "CN": (("09-03","中国人民抗日战争胜利纪念日"),("12-13","南京大屠杀死难者国家公祭日")),
    "JP": (("08-06","広島平和記念日"),("08-09","ながさき平和の日"),("08-15","終戦の日")),
    "US": (("06-14","Flag Day"),("09-11","Patriot Day"),("12-07","National Pearl Harbor Remembrance Day")),
    "ES": (("04-23","Día del Libro"),),
    "GB": (("11-11","Armistice Day"),),
}
ENDPOINT = "https://nagerholidays.com/api/v4/Holidays"
ROOT = Path(__file__).resolve().parents[1]

def anniversary(d):
    try:
        return d.replace(year=d.year + 1)
    except ValueError:
        return date(d.year + 1, 2, 28)

def entries_for(country, year):
    native = holidays.country_holidays(country, years=[year], observed=True, expand=False)
    result = {(d, str(name), "holiday") for d, name in native.items() if d.year == year}
    if country == "CN" and year in CN_OFFICIAL:
        result = set()
        for first, last, name in CN_OFFICIAL[year]:
            d, end = (date.fromisoformat(f"{year}-{part}") for part in (first, last))
            while d <= end:
                result.add((d, name, "holiday"))
                d += timedelta(days=1)
    if "unofficial" in native.supported_categories:
        for d, name in holidays.country_holidays(country, years=[year], categories=("unofficial",), expand=False).items():
            if d.year == year:
                result.add((d, str(name), "observance"))
    result.update((date.fromisoformat(f"{year}-{d}"), n, "observance") for d,n in OBSERVANCES.get(country, ()))
    return result

def remote_rows(country, year, fetch=urllib.request.urlopen):
    url = f"{ENDPOINT}/{country}/{year}"
    req = urllib.request.Request(url, headers={"Accept":"application/json", "User-Agent":"TongChat-calendar-feed/1"})
    with fetch(req, timeout=8) as response:
        if response.geturl() != url:
            raise ValueError("unexpected upstream redirect")
        raw = response.read(262145)
    if len(raw) > 262144:
        raise ValueError("oversize payload")
    payload = json.loads(raw)
    if not isinstance(payload, list) or not 1 <= len(payload) <= 500:
        raise ValueError("invalid source payload")
    records = set()
    for item in payload:
        if not isinstance(item, dict) or item.get("countryCode") != country:
            raise ValueError("bad source country")
        if item.get("nationalHoliday") is not True:
            continue
        day = date.fromisoformat(item["date"])
        kinds = item.get("holidayTypes")
        name = item.get("name")
        if day.year != year or not isinstance(kinds, list) or not isinstance(name, str) or not 1 <= len(name.strip()) <= 120:
            raise ValueError("bad source row")
        if "Public" in kinds:
            records.add((day, name.strip(), "holiday"))
        elif "Observance" in kinds:
            records.add((day, name.strip(), "observance"))
    if sum(kind=="holiday" for _,_,kind in records) < 3:
        raise ValueError("implausible public calendar")
    return records

def build(today, use_network, previous=None, source=remote_rows):
    end = anniversary(today)
    years = range(today.year, end.year + 1)
    jobs = [(cc,yr) for yr in years for cc in COUNTRIES if cc != "CN"]
    remote = {}
    if use_network:
        with concurrent.futures.ThreadPoolExecutor(max_workers=10) as pool:
            futures = {pool.submit(source, cc, yr):(cc,yr) for cc,yr in jobs}
            for task in concurrent.futures.as_completed(futures):
                cc,yr=futures[task]
                try:
                    remote[cc,yr] = task.result()
                except (TypeError, KeyError, ValueError, OSError) as exc:
                    print(f"{cc}/{yr}: keep valid cache or bundled source ({type(exc).__name__})", file=sys.stderr)
    out = {}
    live = {}
    for yr in years:
        out[str(yr)] = {}
        live[str(yr)] = {}
        for cc in COUNTRIES:
            rows = entries_for(cc,yr)
            added = set()
            live_rows=remote.get((cc,yr))
            if live_rows is None and previous:
                old = previous.get("upstream",{}).get(str(yr),{}).get(cc,[])
                live_rows = {(date.fromisoformat(item["date"]),item["name"],item["kind"]) for item in old}
            if live_rows:
                # Use remote additions without replacing a localized baseline name or a curated date.
                # On identical date and type, the verified local baseline wins.
                occupied = {(d,k) for d,_,k in rows}
                unique = set()
                for d,n,k in sorted(live_rows):
                    if (d,k) not in occupied and (d,k) not in unique:
                        unique.add((d,k))
                        added.add((d,n,k))
                rows |= added
                live[str(yr)][cc] = [dict(date=d.isoformat(),name=n,kind=k) for d,n,k in sorted(live_rows) if today <= d < end]
            out[str(yr)][cc] = [dict(date=d.isoformat(),name=n,kind=k) for d,n,k in sorted(rows) if today <= d < end]
    return dict(version=1, window={"from":today.isoformat(),"untilExclusive":end.isoformat()}, years=out, upstream=live,
                sources={"baseline":"python-holidays "+holidays.__version__, "remote":"Nager.Date v4, national public holidays and observances only",
                    "CN-2026":"https://www.gov.cn/zhengce/zhengceku/202511/content_7047091.htm",
                    "CN-2027":"https://www.gov.cn/zhengce/content/202611/content_7085101.htm"})

def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--as-of", type=date.fromisoformat)
    parser.add_argument("--online", action="store_true")
    parser.add_argument("--output", type=Path, default=ROOT/"data/calendar-holidays.json")
    args = parser.parse_args()
    today = args.as_of or datetime.now(ZoneInfo("Asia/Shanghai")).date()
    prev=json.loads(args.output.read_text(encoding="utf-8")) if args.output.exists() else None
    result=build(today,args.online,prev)
    args.output.parent.mkdir(parents=True,exist_ok=True)
    tmp=args.output.with_suffix(".tmp")
    tmp.write_text(json.dumps(result, ensure_ascii=False, separators=(",",":"), sort_keys=True)+"\n",encoding="utf-8")
    tmp.replace(args.output)

if __name__ == "__main__":
    main()
