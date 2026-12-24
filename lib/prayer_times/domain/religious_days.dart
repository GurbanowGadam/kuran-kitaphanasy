/// Religious days and blessed nights of a Gregorian year (Dini günler,
/// owner 2026-12-24), read from the bundled Umm al-Qura table: no estimate,
/// a date outside the table is an error.
///
/// Names follow the Müftülük's Namaz kitaby ("Mübärek gijelerde namaz
/// okamak": Regaýyb, Magraj, Beragat, Gadyr gijesi) and Oraza kitaby (Arafa
/// güni, Oraza/Gurban baýramy, Aşyr aýynyň onunjy güni); Mawlid gijesi,
/// Hijri täze ýyl and Aşyr güni were approved by the owner.
///
/// A night ("gijesi") belongs to the evening of the date shown: Magraj gijesi
/// is the night before 27 Rejep, so it is listed on 26 Rejep, as Diyanet's
/// calendar lists kandils.
library;

import 'hijri_calendar.dart';

class ReligiousDay {
  const ReligiousDay({
    required this.name,
    required this.start,
    required this.end,
    required this.hijriStart,
    required this.hijriEnd,
    this.night = false,
  });

  final String name;

  /// Civil dates (UTC midnight); equal for a single day.
  final DateTime start, end;
  final HijriDate hijriStart, hijriEnd;

  /// A blessed night, kept on the evening of [start].
  final bool night;

  int get days => end.difference(start).inDays + 1;
}

class _Rule {
  const _Rule(
    this.name,
    this.month,
    this.day, {
    this.days = 1,
    this.night = false,
  });
  final String name;
  final int month, day, days;
  final bool night;
}

/// In Hijri order. Regaýyb gijesi and the eve of Oraza baýramy have their
/// own rules below.
const _rules = [
  _Rule('Hijri täze ýyl', 1, 1),
  _Rule('Aşyr güni', 1, 10),
  _Rule('Mawlid gijesi', 3, 11, night: true),
  _Rule('Magraj gijesi', 7, 26, night: true),
  _Rule('Beragat gijesi', 8, 14, night: true),
  _Rule('Oraza aýynyň başy', 9, 1),
  _Rule('Gadyr gijesi', 9, 26, night: true),
  _Rule('Oraza baýramy', 10, 1, days: 3),
  _Rule('Arafa güni', 12, 9),
  _Rule('Gurban baýramy', 12, 10, days: 4),
];

/// Every religious day starting in [year], in date order. Throws
/// [StateError] when the Hijri table does not cover the year.
List<ReligiousDay> religiousDays(int year, HijriCalendar calendar) {
  final first = DateTime.utc(year);
  final last = DateTime.utc(year, 12, 31);
  HijriDate hijri(DateTime d) =>
      calendar.dateOf(d) ??
      (throw StateError('Hijri senenama $d senesini öz içine almaýar'));

  // Every civil day of the year with a margin, by its Hijri date. A Hijri
  // date not found here falls in another civil year.
  final civilOf = <(int, int, int), DateTime>{};
  for (
    var day = first.subtract(const Duration(days: 40));
    !day.isAfter(last.add(const Duration(days: 40)));
    day = day.add(const Duration(days: 1))
  ) {
    final h = hijri(day);
    civilOf[(h.year, h.month, h.day)] = day;
  }
  final years = {for (final k in civilOf.keys) k.$1};
  final found = <ReligiousDay>[];

  ReligiousDay make(
    String name,
    DateTime start,
    int days, {
    bool night = false,
  }) {
    final end = start.add(Duration(days: days - 1));
    return ReligiousDay(
      name: name,
      start: start,
      end: end,
      hijriStart: hijri(start),
      hijriEnd: hijri(end),
      night: night,
    );
  }

  for (final y in years) {
    DateTime? civil(int m, int d) => civilOf[(y, m, d)];
    final dates = <ReligiousDay?>[
      for (final r in _rules)
        if (civil(r.month, r.day) case final start?)
          make(r.name, start, r.days, night: r.night),
      // The night before the first Friday (anna) of Rejep.
      if (civil(7, 1) case final rejep?)
        make(
          'Regaýyb gijesi',
          rejep
              .add(Duration(days: (DateTime.friday - rejep.weekday) % 7))
              .subtract(const Duration(days: 1)),
          1,
          night: true,
        ),
      // The last day of Oraza aýy, whether it has 29 or 30 days.
      if (civil(10, 1) case final eid?)
        make(
          'Oraza baýramynyň arafa güni',
          eid.subtract(const Duration(days: 1)),
          1,
        ),
    ];
    found.addAll(dates.nonNulls.where((d) => d.start.year == year));
  }
  found.sort((a, b) => a.start.compareTo(b.start));
  return found;
}
