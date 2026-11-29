import importlib.util
import json
import sqlite3
import tempfile
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
spec = importlib.util.spec_from_file_location(
    "build_wagtlar", ROOT / "tools" / "namaz_wagtlary" / "build_wagtlar.py"
)
build_wagtlar = importlib.util.module_from_spec(spec)
spec.loader.exec_module(build_wagtlar)

ROW = ["06:32", "07:12", "08:22", "13:30", "16:30", "18:10", "19:30"]


def make_db(path: Path, mutate=None):
    con = sqlite3.connect(path)
    con.execute(
        "CREATE TABLE pray_times (id INTEGER PRIMARY KEY, month INT, day INT,"
        " fasting TEXT, morning TEXT, sunrise TEXT, noon TEXT, afternoon TEXT,"
        " evening TEXT, night TEXT, province TEXT)"
    )
    for code in build_wagtlar.PROVINCES:
        for month, day in build_wagtlar.leap_days():
            row = list(ROW)
            if mutate:
                row = mutate(code, month, day, row)
            if row is not None:
                con.execute(
                    "INSERT INTO pray_times (month, day, fasting, morning, sunrise,"
                    " noon, afternoon, evening, night, province)"
                    " VALUES (?,?,?,?,?,?,?,?,?,?)",
                    [month, day, *row, code],
                )
    con.commit()
    con.close()


def typo_free(c, m, d, r):
    """Puts the real source typos back so the owner's corrections apply."""
    if (c, m, d) == ("bn", 3, 31):
        return [*r[:6], "20:09"]
    if (c, m, d) == ("bn", 12, 31):
        return [*r[:2], "08:03", *r[3:]]
    return r


class BuildWagtlarTest(unittest.TestCase):
    def build(self, mutate=typo_free):
        with tempfile.TemporaryDirectory() as tmp:
            db = Path(tmp) / "times.db"
            make_db(db, mutate)
            return build_wagtlar.build(db)

    def test_copies_every_day_verbatim_in_calendar_order(self):
        data = self.build(
            lambda c, m, d, r: typo_free(c, m, d, [*r[:6], f"19:{d:02d}"] if m == 2 else r)
        )
        self.assertEqual(
            [p["id"] for p in data["provinces"]], ["as", "ag", "bn", "dz", "lb", "mr"]
        )
        self.assertEqual(data["provinces"][0]["sameAs"], "ag")
        self.assertEqual(data["provinces"][0]["days"], data["provinces"][1]["days"])
        days = data["provinces"][1]["days"]
        self.assertEqual(len(days), 366)
        self.assertEqual(days[31 + 28][6], "19:29")  # Feb 29 kept
        self.assertEqual(days[0], ROW)

    def test_fails_closed_on_missing_day_bad_time_or_order(self):
        for mutate in (
            lambda c, m, d, r: None if (c, m, d) == ("lb", 2, 29) else typo_free(c, m, d, r),
            lambda c, m, d, r: ["6:32", *r[1:]] if (m, d) == (5, 5) else typo_free(c, m, d, r),
            lambda c, m, d, r: [r[1], r[0], *r[2:]] if (m, d) == (5, 5) else typo_free(c, m, d, r),
        ):
            with self.assertRaises(ValueError):
                self.build(mutate)

    def test_owner_corrections_replace_only_the_expected_typos(self):
        def typos(c, m, d, r):
            if (c, m, d) == ("bn", 3, 31):
                return [*r[:6], "20:09"]
            if (c, m, d) == ("bn", 12, 31):
                return [*r[:2], "08:03", *r[3:]]
            return r

        data = self.build(typos)
        days = {p["id"]: p["days"] for p in data["provinces"]}["bn"]
        self.assertEqual(days[31 + 29 + 30][6], "21:09")  # 31 Mar
        self.assertEqual(days[365][2], "08:43")  # 31 Dec
        self.assertEqual(len(data["corrections"]), 2)
        # A source that no longer has the typo stops the build.
        with self.assertRaises(ValueError):
            self.build(lambda c, m, d, r: r)

    def test_bundled_asset_matches_shape(self):
        data = json.loads((ROOT / "assets/namaz_wagtlary/wagtlar.json").read_text())
        self.assertEqual(data["format"], 1)
        self.assertEqual(len(data["provinces"]), 6)
        balkan = {p["id"]: p["days"] for p in data["provinces"]}["bn"]
        self.assertEqual(balkan[90][6], "21:09")
        self.assertEqual(balkan[365][2], "08:43")
        for p in data["provinces"]:
            self.assertEqual(len(p["days"]), 366)


if __name__ == "__main__":
    unittest.main()
