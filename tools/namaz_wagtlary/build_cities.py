#!/usr/bin/env python3
"""Dünýä şäherleriniň sanawyny (namaz wagtlary üçin ýer saýlamak) taýýarlaýar.

Çeşme: GeoNames `cities15000.txt` + `admin1CodesASCII.txt` (CC BY 4.0,
https://www.geonames.org/), git-e girmeýär:
  ~/kuran-kitaphanasy-kaynak/geonames/
Ýurt atlary Türkmençe: ICU/CLDR (`node`, Intl.DisplayNames 'tk').

Önüm: assets/namaz_wagtlary/cities.json
  cities: [geonameId, ady, ýurt, sebit|"", lat, lon, zolakIndex, [goşmaça atlar]?]
  ilaty köpden aza tertipde (gözleg netijeleriniň tertibi şol).
  - Sebit (admin1) diňe şol ýurtda ady gaýtalanýan şäherlerde ýazylýar.
  - Goşmaça atlar (gözleg üçin): ASCII ýazgysy, 100 müňden uly şäherlerde
    Kiril atlary (Москва), Türkmenistanda Türkmen harply atlar.
  - Şäheriň bölekleri (GeoNames PPLX, meselem Berlin-Mitte) goşulmaýar.
  - Koordinatalar 0,01° (≈1 km) takyklykda: namaz wagty üçin ýeterlik.

Türkmenistan: `turkmenistan` = {geonameId: welaýat id (wagtlar.json)}; şol
şäherlerde wagtlar hasaplanmaýar, welaýat tablisasyndan alynýar. GeoNames
admin1: S → as (Aşgabat şäheri), 01 ag, 02 bn, 03 dz, 04 lb, 05 mr; kody
bolmadyk (00) şäher iň ýakyn kodly Türkmen şäheriniň welaýatyny alýar.

Ulanyş:
  python3 tools/namaz_wagtlary/build_cities.py [çeşme_klasory] [çykyş]
"""
from __future__ import annotations

import hashlib
import json
import re
import subprocess
import sys
import unicodedata
from collections import Counter
from pathlib import Path
from zoneinfo import ZoneInfo, available_timezones

ROOT = Path(__file__).resolve().parents[2]
SOURCE = Path.home() / 'kuran-kitaphanasy-kaynak/geonames'
OUT = ROOT / 'assets/namaz_wagtlary/cities.json'
BIG = 100_000
MAX_ALTS = 3
CYRILLIC = re.compile(r"^[Ѐ-ӿ' .\-]+$")
TURKMEN = re.compile('[ňýäöüşžçÄÖÜŞŇÝŽ]')
# Türkmenistan şäherleriniň GeoNames-de iňlisçe/köne ýazylan atlary: sanawda
# Türkmençe görünsin (GeoNames ady gözleg üçin goşmaça at bolup galýar).
# Gyzylarbat 2022-de Serdar diýlip atlandyryldy.
TM_NAMES = {
    162183: 'Aşgabat',
    1219762: 'Baýramaly',
    1218021: 'Ýolöten',
    161931: 'Serdar',
}


def sha256(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


def fold(text: str) -> str:
    """Gaýtalanýan goşmaça atlary aýyrmak üçin (gözleg Dart-da:
    `foldPlaceName`, lib/prayer_times/domain/world_cities.dart)."""
    plain = ''.join(c for c in unicodedata.normalize('NFKD', text)
                    if not unicodedata.combining(c))
    return plain.lower().translate(str.maketrans('ıəøł', 'ieol'))


def turkmen_country_names(codes: list[str]) -> dict[str, str]:
    script = (
        "const d=new Intl.DisplayNames(['tk'],{type:'region',fallback:'none'});"
        "const out={};for(const c of JSON.parse(process.argv[1])){out[c]=d.of(c)||null}"
        "console.log(JSON.stringify(out))"
    )
    names = json.loads(subprocess.run(
        ['node', '-e', script, json.dumps(codes)],
        check=True, capture_output=True, text=True).stdout)
    missing = [c for c, n in names.items() if not n or n == c]
    if missing:
        sys.exit(f'Türkmençe ýurt ady ýok: {missing}')
    return names


TM_PROVINCES = {'S': 'as', '01': 'ag', '02': 'bn', '03': 'dz', '04': 'lb', '05': 'mr'}


def turkmen_provinces(rows: list[list]) -> dict[str, str]:
    known = [(r, TM_PROVINCES[r[9]]) for r in rows if r[2] == 'TM' and r[9] in TM_PROVINCES]
    out = {}
    for r in rows:
        if r[2] != 'TM':
            continue
        if r[9] in TM_PROVINCES:
            out[str(r[0])] = TM_PROVINCES[r[9]]
        else:
            near = min(known, key=lambda k: (k[0][4] - r[4]) ** 2 + (k[0][5] - r[5]) ** 2)
            out[str(r[0])] = near[1]
    if set(out.values()) != set(TM_PROVINCES.values()):
        sys.exit('Türkmenistanyň welaýatlary doly däl')
    return out


def build(source: Path, out: Path) -> None:
    cities_txt = source / 'cities15000.txt'
    admin_txt = source / 'admin1CodesASCII.txt'
    for f in (cities_txt, admin_txt):
        if not f.exists():
            sys.exit(f'Çeşme tapylmady: {f}')
    admin = {}
    for line in admin_txt.read_text(encoding='utf-8').splitlines():
        code, name, *_ = line.split('\t')
        admin[code] = name
    zones_known = available_timezones()
    rows = []
    for line in cities_txt.read_text(encoding='utf-8').splitlines():
        f = line.split('\t')
        if len(f) != 19:
            sys.exit(f'Bozuk setir: {line[:60]}')
        gid, name, ascii_name, alts, lat, lon = f[0], f[1], f[2], f[3], f[4], f[5]
        cc, a1, pop, zone = f[8], f[10], int(f[14] or 0), f[17]
        if not name or not cc or zone not in zones_known:
            sys.exit(f'Ýalňyş şäher {gid}: ady/ýurdy/zolagy {name!r} {cc!r} {zone!r}')
        if f[7] == 'PPLX':
            continue  # a district of a bigger city: same times, odd name
        lat_f, lon_f = float(lat), float(lon)
        if not (-90 <= lat_f <= 90 and -180 <= lon_f <= 180):
            sys.exit(f'Ýalňyş koordinata {gid}')
        extra = []
        seen = {fold(name), fold(ascii_name)}
        candidates = alts.split(',') if alts else []
        for alt in candidates:
            alt = alt.strip()
            ok = (pop >= BIG and CYRILLIC.match(alt)) or \
                 (cc == 'TM' and TURKMEN.search(alt))
            if ok and fold(alt) not in seen and len(alt) <= 40:
                seen.add(fold(alt))
                extra.append(alt)
            if len(extra) >= MAX_ALTS:
                break
        if ascii_name and fold(ascii_name) != fold(name):
            extra.insert(0, ascii_name)
        if cc == 'TM' and int(gid) in TM_NAMES:
            extra = [a for a in [name, *extra] if a != TM_NAMES[int(gid)]]
            name = TM_NAMES[int(gid)]
        rows.append([int(gid), name, cc, admin.get(f'{cc}.{a1}', ''),
                     round(lat_f, 2), round(lon_f, 2), zone, pop, extra, a1])
    twins = Counter((r[2], fold(r[1])) for r in rows)
    zones = sorted({r[6] for r in rows})
    zone_index = {z: i for i, z in enumerate(zones)}
    rows.sort(key=lambda r: -r[7])
    cities = []
    for r in rows:
        region = r[3] if twins[(r[2], fold(r[1]))] > 1 else ''
        city = [r[0], r[1], r[2], region, r[4], r[5], zone_index[r[6]]]
        if r[8]:
            city.append(r[8])
        cities.append(city)
    countries = turkmen_country_names(sorted({r[2] for r in rows}))
    # Every zone must still resolve; the app ships the same IANA names.
    for z in zones:
        ZoneInfo(z)
    doc = {
        'format': 1,
        'source': {
            'name': 'GeoNames cities15000',
            'license': 'CC BY 4.0',
            'url': 'https://www.geonames.org/',
            'citiesSha256': sha256(cities_txt),
            'admin1Sha256': sha256(admin_txt),
            'countryNames': 'Unicode CLDR (tk)',
            'zones': 'IANA (uygulama: timezone latest_all)',
        },
        'countries': countries,
        'turkmenistan': turkmen_provinces(rows),
        'zones': zones,
        'cities': cities,
    }
    out.parent.mkdir(parents=True, exist_ok=True)
    out.write_text(json.dumps(doc, ensure_ascii=False, separators=(',', ':')) + '\n',
                   encoding='utf-8')
    print(f'{len(cities)} şäher, {len(countries)} ýurt, {len(zones)} zolak, '
          f'{out.stat().st_size / 1e6:.2f} MB')


if __name__ == '__main__':
    args = sys.argv[1:]
    build(Path(args[0]) if args else SOURCE, Path(args[1]) if len(args) > 1 else OUT)
