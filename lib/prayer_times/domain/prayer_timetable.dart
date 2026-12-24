/// Türkmenistan prayer times: one fixed 366-day table per province, read in
/// Türkmenistan time (UTC+5, no daylight saving) whatever the phone's zone is.
library;

/// The seven daily times in source order, with their Türkmen labels.
enum PrayerTime {
  imsak('Agyz beklemek'),
  ertir('Ertir'),
  gunDogyar('Gün dogýar'),
  oyle('Öýle'),
  ikindi('Ikindi'),
  agsam('Agşam'),
  yassy('Ýassy');

  const PrayerTime(this.label);
  final String label;
}

const turkmenistanOffset = Duration(hours: 5);

/// Current Türkmenistan wall-clock time, stored in a UTC [DateTime] so that no
/// local zone or DST rule is ever applied to it.
DateTime turkmenistanNow(DateTime instant) =>
    instant.toUtc().add(turkmenistanOffset);

class PrayerProvince {
  const PrayerProvince(this.id, this.name, this.days);

  /// Display name, e.g. "Ahal welaýaty" or "Aşgabat şäheri".
  final String id, name;

  /// 366 rows (leap-year calendar order) of seven minutes-after-midnight.
  final List<List<int>> days;

  /// Times of the calendar day of [wall] (a Türkmenistan wall clock in UTC).
  List<DateTime> timesOn(DateTime wall) {
    final midnight = DateTime.utc(wall.year, wall.month, wall.day);
    final index = DateTime.utc(
      2024,
      wall.month,
      wall.day,
    ).difference(DateTime.utc(2024)).inDays;
    return [for (final m in days[index]) midnight.add(Duration(minutes: m))];
  }
}

class PrayerMoment {
  const PrayerMoment(this.time, this.at);
  final PrayerTime time;
  final DateTime at;
}

class PrayerDay {
  const PrayerDay({
    required this.times,
    required this.current,
    required this.next,
  });

  /// Today's seven times.
  final List<DateTime> times;

  /// The time whose period we are in (yesterday's Ýassy before today's Agyz beklemek).
  final PrayerTime current;

  /// The next time to come (tomorrow's Agyz beklemek after today's Ýassy).
  final PrayerMoment next;
}

PrayerDay prayerDay(PrayerProvince province, DateTime wall) {
  final today = province.timesOn(wall);
  final upcoming = today.indexWhere((t) => t.isAfter(wall));
  if (upcoming == -1) {
    final tomorrow = province.timesOn(wall.add(const Duration(days: 1)));
    return PrayerDay(
      times: today,
      current: PrayerTime.yassy,
      next: PrayerMoment(PrayerTime.imsak, tomorrow.first),
    );
  }
  return PrayerDay(
    times: today,
    current: upcoming == 0 ? PrayerTime.yassy : PrayerTime.values[upcoming - 1],
    next: PrayerMoment(PrayerTime.values[upcoming], today[upcoming]),
  );
}

/// Whole minutes left, rounded up so "0 min" never shows before the time.
int minutesUntil(DateTime wall, DateTime at) =>
    (at.difference(wall).inSeconds + 59) ~/ 60;

String countdownText(int minutes) {
  final h = minutes ~/ 60, m = minutes % 60;
  return h == 0 ? '$m min' : '$h sag $m min';
}

String clockText(DateTime t) =>
    '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

/// Türkmen month names, January first (lower case, as in running text).
const monthNames = [
  'ýanwar',
  'fewral',
  'mart',
  'aprel',
  'maý',
  'iýun',
  'iýul',
  'awgust',
  'sentýabr',
  'oktýabr',
  'noýabr',
  'dekabr',
];

/// Türkmen weekday names, Monday first, and their calendar abbreviations.
const weekdayNames = [
  'duşenbe',
  'sişenbe',
  'çarşenbe',
  'penşenbe',
  'anna',
  'şenbe',
  'ýekşenbe',
];
const weekdayShort = ['Db', 'Sb', 'Çb', 'Pb', 'An', 'Şb', 'Ýb'];

String dateText(DateTime wall) =>
    '${wall.day} ${monthNames[wall.month - 1]} ${wall.year}';

/// Parses the bundled table; any deviation throws [FormatException].
List<PrayerProvince> parsePrayerTimetable(Object? json) {
  FormatException bad(String why) => FormatException('wagtlar.json: $why');
  if (json is! Map ||
      json['format'] != 1 ||
      json['timeZone'] != 'UTC+05:00' ||
      json['provinces'] is! List) {
    throw bad('header');
  }
  final columns = json['columns'];
  if (columns is! List || columns.length != PrayerTime.values.length) {
    throw bad('columns');
  }
  final time = RegExp(r'^([01]\d|2[0-3]):([0-5]\d)$');
  final provinces = <PrayerProvince>[];
  final ids = <String>{};
  for (final p in json['provinces'] as List) {
    if (p is! Map ||
        p['id'] is! String ||
        p['name'] is! String ||
        (p['name'] as String).isEmpty ||
        !ids.add(p['id'] as String) ||
        p['days'] is! List ||
        (p['days'] as List).length != 366) {
      throw bad('province');
    }
    final days = <List<int>>[];
    for (final row in p['days'] as List) {
      if (row is! List || row.length != PrayerTime.values.length) {
        throw bad('${p['id']} row');
      }
      final minutes = <int>[];
      for (final v in row) {
        final match = v is String ? time.firstMatch(v) : null;
        if (match == null) throw bad('${p['id']} time $v');
        final m = int.parse(match[1]!) * 60 + int.parse(match[2]!);
        if (minutes.isNotEmpty && m < minutes.last) {
          throw bad('${p['id']} order');
        }
        minutes.add(m);
      }
      days.add(List.unmodifiable(minutes));
    }
    provinces.add(PrayerProvince(p['id'] as String, p['name'] as String, days));
  }
  if (provinces.isEmpty) throw bad('no provinces');
  return List.unmodifiable(provinces);
}
