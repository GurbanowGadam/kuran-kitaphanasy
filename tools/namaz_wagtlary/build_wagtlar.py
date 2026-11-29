#!/usr/bin/env python3
"""Build assets/namaz_wagtlary/wagtlar.json from the owner's times.db.

The source table is copied verbatim (no rounding, no corrections). The build
fails closed when a province does not have exactly 366 days (Feb 29 included),
a time is not HH:MM, or a day's times are out of order.

    python3 tools/namaz_wagtlary/build_wagtlar.py [path/to/times.db] [out.json]
"""

from __future__ import annotations

import hashlib
import json
import re
import sqlite3
import sys
from datetime import date, timedelta
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
DEFAULT_SOURCE = ROOT / "namaz_wagtlary" / "times.db"
DEFAULT_OUT = ROOT / "assets" / "namaz_wagtlary" / "wagtlar.json"

# Column order is the order of the day; names are the source's Türkmen labels.
COLUMNS = ["fasting", "morning", "sunrise", "noon", "afternoon", "evening", "night"]
PROVINCES = {
    "ag": "Ahal welaýaty",
    "bn": "Balkan welaýaty",
    "dz": "Daşoguz welaýaty",
    "lb": "Lebap welaýaty",
    "mr": "Mary welaýaty",
}
# The source has no city rows; the owner chose Ahal's times for Aşgabat.
ALIASES = {"as": ("Aşgabat şäheri", "ag")}
# Owner-approved fixes of source typos (2026-11-29). Each applies only when the
# source still holds the wrong value; otherwise the build stops.
# Balkan 31 Mar: ýassy is agşam + 80 min every other day (19:49 → 21:09).
# Balkan 31 Dec: gün dogýar is ertir + 70 min every other day (07:33 → 08:43).
CORRECTIONS = {
    ("bn", 3, 31, "night"): ("20:09", "21:09"),
    ("bn", 12, 31, "sunrise"): ("08:03", "08:43"),
}
TIME = re.compile(r"^([01]\d|2[0-3]):[0-5]\d$")


def leap_days() -> list[tuple[int, int]]:
    start = date(2024, 1, 1)
    return [((start + timedelta(d)).month, (start + timedelta(d)).day) for d in range(366)]


def build(source: Path) -> dict:
    raw = source.read_bytes()
    con = sqlite3.connect(f"file:{source}?mode=ro", uri=True)
    try:
        rows = con.execute(
            "SELECT province, month, day, " + ", ".join(COLUMNS) + " FROM pray_times"
        ).fetchall()
    finally:
        con.close()
    by_province: dict[str, dict[tuple[int, int], list[str]]] = {}
    applied = []
    for province, month, day, *times in rows:
        for column, value in enumerate(COLUMNS):
            fix = CORRECTIONS.get((province, month, day, value))
            if fix is None:
                continue
            if times[column] != fix[0]:
                raise ValueError(
                    f"correction {province} {month}/{day} {value}: source has "
                    f"{times[column]!r}, expected {fix[0]!r}"
                )
            times[column] = fix[1]
            applied.append(
                {"id": province, "month": month, "day": day, "column": value,
                 "source": fix[0], "corrected": fix[1]}
            )
        if province not in PROVINCES:
            raise ValueError(f"unknown province {province!r}")
        days = by_province.setdefault(province, {})
        if (month, day) in days:
            raise ValueError(f"duplicate {province} {month}/{day}")
        for t in times:
            if not isinstance(t, str) or not TIME.match(t):
                raise ValueError(f"bad time {t!r} at {province} {month}/{day}")
        if times != sorted(times):
            raise ValueError(f"times out of order at {province} {month}/{day}")
        days[(month, day)] = list(times)
    if len(applied) != len(CORRECTIONS):
        raise ValueError("a correction's row is missing from the source")
    calendar = leap_days()
    provinces = []
    for code, name in PROVINCES.items():
        days = by_province.get(code)
        if days is None or set(days) != set(calendar):
            raise ValueError(f"{code}: expected exactly 366 calendar days")
        provinces.append({"id": code, "name": name, "days": [days[k] for k in calendar]})
    by_id = {p["id"]: p for p in provinces}
    aliases = [
        {"id": code, "name": name, "sameAs": of, "days": by_id[of]["days"]}
        for code, (name, of) in ALIASES.items()
    ]
    provinces = aliases + provinces
    return {
        "format": 1,
        "source": "Namazly Android app, assets/files/times.db (table pray_times)",
        "sourceSha256": hashlib.sha256(raw).hexdigest(),
        "timeZone": "UTC+05:00",
        "columns": COLUMNS,
        "corrections": applied,
        "provinces": provinces,
    }


def main(argv: list[str]) -> int:
    source = Path(argv[1]) if len(argv) > 1 else DEFAULT_SOURCE
    out = Path(argv[2]) if len(argv) > 2 else DEFAULT_OUT
    data = build(source)
    out.parent.mkdir(parents=True, exist_ok=True)
    out.write_text(
        json.dumps(data, ensure_ascii=False, separators=(",", ":")) + "\n",
        encoding="utf-8",
    )
    print(f"wrote {out} ({len(data['provinces'])} places × 366 days)")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
