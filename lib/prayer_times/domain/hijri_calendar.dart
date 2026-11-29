/// Umm al-Qura Hijri calendar from a bundled month-length table (generated
/// from ICU by tools/namaz_wagtlary/build_hijri.mjs). Dates outside the table
/// have no Hijri date; nothing is estimated.
library;

/// Türkmen month names exactly as given by the owner (2026-11-29),
/// Muharram first.
const hijriMonths = [
  'Aşyr',
  'Sapar',
  '4 Tirkeşik 1',
  '4 Tirkeşik 2',
  '4 Tirkeşik 3',
  '4 Tirkeşik 4',
  'Rejep',
  'Meret',
  'Oraza',
  'Baýram',
  'Boş aý',
  'Gurban',
];

class HijriDate {
  const HijriDate(this.year, this.month, this.day);
  final int year, month, day;

  /// "20 · 4 Tirkeşik 4 · 1448": the dots keep the day apart from month
  /// names that start with a number.
  @override
  String toString() => '$day · ${hijriMonths[month - 1]} · $year';
}

class HijriCalendar {
  HijriCalendar._(this.firstYear, this._starts);

  final int firstYear;

  /// Start of every month plus the day after the last one (UTC midnights).
  final List<DateTime> _starts;

  /// The Hijri date of the civil day of [wall], or null outside the table.
  HijriDate? dateOf(DateTime wall) {
    final day = DateTime.utc(wall.year, wall.month, wall.day);
    if (day.isBefore(_starts.first) || !day.isBefore(_starts.last)) {
      return null;
    }
    var lo = 0, hi = _starts.length - 1; // _starts[lo] <= day < _starts[hi]
    while (hi - lo > 1) {
      final mid = (lo + hi) ~/ 2;
      if (_starts[mid].isAfter(day)) {
        hi = mid;
      } else {
        lo = mid;
      }
    }
    return HijriDate(
      firstYear + lo ~/ 12,
      lo % 12 + 1,
      day.difference(_starts[lo]).inDays + 1,
    );
  }
}

/// Parses the bundled table; any deviation throws [FormatException].
HijriCalendar parseHijriCalendar(Object? json) {
  FormatException bad(String why) =>
      FormatException('hijri_umalqura.json: $why');
  if (json is! Map ||
      json['format'] != 1 ||
      json['calendar'] != 'islamic-umalqura' ||
      json['firstYear'] is! int ||
      json['firstMonthStart'] is! String ||
      json['monthLengths'] is! String) {
    throw bad('header');
  }
  final start = DateTime.tryParse('${json['firstMonthStart']}T00:00:00Z');
  final lengths = json['monthLengths'] as String;
  if (start == null ||
      lengths.isEmpty ||
      lengths.length % 12 != 0 ||
      !RegExp(r'^[01]+$').hasMatch(lengths)) {
    throw bad('table');
  }
  final starts = [start];
  for (final c in lengths.split('')) {
    starts.add(starts.last.add(Duration(days: c == '1' ? 30 : 29)));
  }
  return HijriCalendar._(json['firstYear'] as int, List.unmodifiable(starts));
}
