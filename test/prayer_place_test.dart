import 'package:adhan_dart/adhan_dart.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kuran_kitaphanasy/prayer_times/domain/prayer_location.dart';
import 'package:kuran_kitaphanasy/prayer_times/domain/prayer_place.dart';
import 'package:kuran_kitaphanasy/prayer_times/domain/prayer_timetable.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

int minutes(DateTime t) => t.hour * 60 + t.minute;
int parse(String hm) =>
    int.parse(hm.substring(0, 2)) * 60 + int.parse(hm.substring(3));

CalculatedPlace place(
  double lat,
  double lon,
  String zone, {
  PrayerMethod method = PrayerMethod.turkiye,
  AsrRule asr = AsrRule.ewwel,
}) => CalculatedPlace(
  name: 'x',
  latitude: lat,
  longitude: lon,
  location: tz.getLocation(zone),
  method: method,
  asr: asr,
);

void main() {
  setUpAll(tzdata.initializeTimeZones);

  // namazvakitleri.diyanet.gov.tr, read 2026-12-23:
  // date, İmsak, Güneş, Öğle, İkindi, Akşam, Yatsı.
  const istanbul = {
    23: ['06:47', '08:19', '13:08', '15:26', '17:47', '19:13'],
    27: ['06:49', '08:21', '13:10', '15:28', '17:49', '19:16'],
    31: ['06:50', '08:22', '13:12', '15:31', '17:52', '19:18'],
  };
  const ankara = {
    23: ['06:30', '08:00', '12:52', '15:14', '17:34', '19:00'],
    27: ['06:32', '08:02', '12:54', '15:16', '17:37', '19:02'],
    31: ['06:33', '08:03', '12:56', '15:19', '17:40', '19:05'],
  };

  void matchesDiyanet(CalculatedPlace p, Map<int, List<String>> table) {
    for (final MapEntry(key: day, value: expected) in table.entries) {
      final t = p.timesOn(DateTime.utc(2026, 12, day));
      final got = [t[0], t[2], t[3], t[4], t[5], t[6]].map(minutes).toList();
      for (var i = 0; i < 6; i++) {
        expect(
          (got[i] - parse(expected[i])).abs(),
          lessThanOrEqualTo(1),
          reason: 'Dec $day column $i: ${got.map((m) => '$m')} vs $expected',
        );
      }
    }
  }

  test('Diyanet method matches the official Istanbul and Ankara calendar', () {
    // GeoNames city coordinates, as bundled (0.01°).
    matchesDiyanet(place(41.01, 28.95, 'Europe/Istanbul'), istanbul);
    matchesDiyanet(place(39.92, 32.85, 'Europe/Istanbul'), ankara);
  });

  test('calculated places start fasting at dawn: imsak equals ertir', () {
    final t = place(
      41.01,
      28.95,
      'Europe/Istanbul',
    ).timesOn(DateTime.utc(2026, 12, 23));
    expect(t[0], t[1]);
    expect(place(0, 0, 'UTC').separateImsak, isFalse);
  });

  test('asr rule: only ewwel (Şafygy) and sany (Hanafy); Hanafi default', () {
    expect(AsrRule.values, [AsrRule.ewwel, AsrRule.sany]);
    expect(AsrRule.ewwel.madhab, Madhab.shafi);
    expect(AsrRule.sany.madhab, Madhab.hanafi);
    expect(AsrRule.ewwel.detail, isNot(contains('Diýanet')));
    // The withdrawn "auto" and anything unknown read as Hanafi.
    expect(AsrRule.byName('auto'), AsrRule.sany);
    expect(AsrRule.byName(null), AsrRule.sany);
    expect(const PrayerLocationSettings().asr, AsrRule.sany);
    final day = DateTime.utc(2026, 6, 21);
    final ewwel = place(41.01, 28.95, 'Europe/Istanbul').timesOn(day)[4];
    final sany = place(
      41.01,
      28.95,
      'Europe/Istanbul',
      asr: AsrRule.sany,
    ).timesOn(day)[4];
    expect(sany.difference(ewwel).inMinutes, inInclusiveRange(40, 90));
  });

  test('country defaults', () {
    expect(methodForCountry('TR'), PrayerMethod.turkiye);
    expect(methodForCountry('SA'), PrayerMethod.ummAlQura);
    expect(methodForCountry('RU'), PrayerMethod.russia);
    expect(methodForCountry('DE'), PrayerMethod.muslimWorldLeague);
  });

  test('daylight saving: Berlin summer times are in CEST', () {
    final p = place(
      52.52,
      13.41,
      'Europe/Berlin',
      method: PrayerMethod.muslimWorldLeague,
    );
    final summer = p.timesOn(DateTime.utc(2026, 7, 1));
    final winter = p.timesOn(DateTime.utc(2026, 1, 15));
    // Solar noon in Berlin is ≈12:07 CET; summer clocks show ≈13:10.
    expect(minutes(summer[3]), inInclusiveRange(13 * 60 + 5, 13 * 60 + 20));
    expect(minutes(winter[3]), inInclusiveRange(12 * 60 + 5, 12 * 60 + 20));
    final instant = p.toInstant(summer[3]);
    expect(p.wallNow(instant), summer[3]);
    expect(instant.isUtc, isTrue);
  });

  test('high latitude: Moscow midsummer still has ordered times', () {
    final p = place(55.75, 37.62, 'Europe/Moscow', method: PrayerMethod.russia);
    final t = p.timesOn(DateTime.utc(2026, 6, 21));
    for (var i = 1; i < 7; i++) {
      expect(t[i].isBefore(t[i - 1]), isFalse);
    }
    // 1/7 of the night rule keeps ýassy well before midnight.
    expect(minutes(t[6]), lessThan(24 * 60));
  });

  test('polar summer (Tromsø) is resolved instead of crashing', () {
    final p = place(
      69.65,
      18.96,
      'Europe/Oslo',
      method: PrayerMethod.muslimWorldLeague,
    );
    expect(p.timesOn(DateTime.utc(2026, 6, 21)), hasLength(7));
  });

  test('a province keeps its own table and UTC+5', () {
    final province = PrayerProvince('ag', 'Ahal welaýaty', [
      for (var d = 0; d < 366; d++) [390, 430, 500, 810, 1000, 1100, 1180],
    ]);
    final p = province.place;
    expect(p.separateImsak, isTrue);
    expect(p.name, 'Ahal welaýaty');
    final wall = DateTime.utc(2026, 12, 23, 10);
    expect(p.toInstant(wall), DateTime.utc(2026, 12, 23, 5));
    expect(p.timesOn(wall).first, DateTime.utc(2026, 12, 23, 6, 30));
  });
}
