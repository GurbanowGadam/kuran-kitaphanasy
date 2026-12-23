/// Where the prayer times come from: a Türkmenistan province table, or an
/// astronomical calculation (adhan) for any other place in the world.
library;

import 'package:adhan_dart/adhan_dart.dart';
import 'package:timezone/timezone.dart' as tz;

import 'hijri_calendar.dart';
import 'prayer_timetable.dart';

/// A place whose seven daily times can be listed in its own wall clock.
///
/// Wall-clock values are kept in UTC [DateTime]s so that the phone's zone
/// and daylight rules never touch them; [toInstant] gives the real moment.
abstract interface class PrayerPlace {
  /// "Ahal welaýaty", "İstanbul, Türkiýe".
  String get name;

  /// Türkmenistan tables have their own Agyz beklemek time; calculated
  /// places start fasting at Ertir (the dawn), as the Diyanet calendar does.
  bool get separateImsak;

  DateTime wallNow(DateTime instant);
  DateTime toInstant(DateTime wall);

  /// The seven times of the civil day of [wall] (Agyz beklemek = Ertir when
  /// [separateImsak] is false).
  List<DateTime> timesOn(DateTime wall);
}

/// Calculation methods offered in settings (adhan presets), with Türkmen
/// labels. Shia (Jafari, Tehran) presets and UOIF's 12° are left out.
enum PrayerMethod {
  turkiye('Türkiýe Diýanet', 'Ertir 18°, ýassy 17°, temkin bilen'),
  muslimWorldLeague('Musulman dünýä ligasy', 'Ertir 18°, ýassy 17°'),
  ummAlQura('Ummul-Kura, Mekge', 'Ertir 18,5°, ýassy agşamdan 90 min soň'),
  russia('Russiýa musulmanlary', 'Ertir 16°, ýassy 15°'),
  egyptian('Müsür', 'Ertir 19,5°, ýassy 17,5°'),
  karachi('Karaçi', 'Ertir 18°, ýassy 18°'),
  northAmerica('Demirgazyk Amerika (ISNA)', 'Ertir 15°, ýassy 15°'),
  dubai('Dubaý', 'Ertir 18,2°, ýassy 18,2°'),
  qatar('Katar', 'Ertir 18°, ýassy agşamdan 90 min soň'),
  kuwait('Kuweýt', 'Ertir 18°, ýassy 17,5°'),
  gulfRegion('Aýlag sebiti', 'Ertir 19,5°, ýassy agşamdan 90 min soň'),
  jordan('Iordaniýa', 'Ertir 18°, ýassy 18°'),
  singapore('Singapur', 'Ertir 20°, ýassy 18°'),
  indonesian('Indoneziýa', 'Ertir 20°, ýassy 18°'),
  morocco('Marokko', 'Ertir 19°, ýassy 17°'),
  algerian('Alžir', 'Ertir 18°, ýassy 17°'),
  tunisia('Tunis', 'Ertir 18°, ýassy 18°'),
  portugal('Portugaliýa', 'Ertir 18°, ýassy agşamdan 77 min soň'),
  moonsightingCommittee(
    'Aý görmek komiteti',
    'Ertir 18°, ýassy 18°, möwsüme görä',
  );

  const PrayerMethod(this.label, this.detail);
  final String label, detail;

  CalculationParameters parameters() => switch (this) {
    turkiye => CalculationMethodParameters.turkiye(),
    muslimWorldLeague => CalculationMethodParameters.muslimWorldLeague(),
    ummAlQura => CalculationMethodParameters.ummAlQura(),
    russia => CalculationMethodParameters.russia(),
    egyptian => CalculationMethodParameters.egyptian(),
    karachi => CalculationMethodParameters.karachi(),
    northAmerica => CalculationMethodParameters.northAmerica(),
    dubai => CalculationMethodParameters.dubai(),
    qatar => CalculationMethodParameters.qatar(),
    kuwait => CalculationMethodParameters.kuwait(),
    gulfRegion => CalculationMethodParameters.gulfRegion(),
    jordan => CalculationMethodParameters.jordan(),
    singapore => CalculationMethodParameters.singapore(),
    indonesian => CalculationMethodParameters.indonesian(),
    morocco => CalculationMethodParameters.morocco(),
    algerian => CalculationMethodParameters.algerian(),
    tunisia => CalculationMethodParameters.tunisia(),
    portugal => CalculationMethodParameters.portugal(),
    moonsightingCommittee =>
      CalculationMethodParameters.moonsightingCommittee(),
  };

  static PrayerMethod? byName(Object? name) {
    for (final m in values) {
      if (m.name == name) return m;
    }
    return null;
  }
}

/// The method a country's mosques usually follow (owner 2026-12-23: chosen
/// by country, changeable in settings). Everything else: Muslim World League.
PrayerMethod methodForCountry(String country) => switch (country) {
  'TR' || 'CY' => PrayerMethod.turkiye,
  'SA' || 'YE' => PrayerMethod.ummAlQura,
  'RU' => PrayerMethod.russia,
  'EG' || 'SD' || 'LY' || 'SY' || 'LB' || 'IQ' => PrayerMethod.egyptian,
  'PK' || 'IN' || 'BD' || 'AF' => PrayerMethod.karachi,
  'US' || 'CA' => PrayerMethod.northAmerica,
  'AE' => PrayerMethod.dubai,
  'QA' => PrayerMethod.qatar,
  'KW' => PrayerMethod.kuwait,
  'BH' || 'OM' => PrayerMethod.gulfRegion,
  'JO' || 'PS' => PrayerMethod.jordan,
  'SG' || 'MY' || 'BN' => PrayerMethod.singapore,
  'ID' => PrayerMethod.indonesian,
  'MA' => PrayerMethod.morocco,
  'DZ' => PrayerMethod.algerian,
  'TN' => PrayerMethod.tunisia,
  'PT' => PrayerMethod.portugal,
  _ => PrayerMethod.muslimWorldLeague,
};

/// Ikindi (Asr): shadow once the object's length (asr-y ewwel, as in the
/// Diyanet calendar) or twice (asr-y sany, Abu Hanifa).
enum AsrRule {
  auto('Usula görä', 'Diýanet: asr-y ewwel, beýlekiler: asr-y sany'),
  ewwel('Asr-y ewwel', 'Kölege 1 esse · Diýanet, Şafygy'),
  sany('Asr-y sany', 'Kölege 2 esse · Hanafy');

  const AsrRule(this.label, this.detail);
  final String label, detail;

  /// Owner 2026-12-23: Diyanet keeps its own (asr-y ewwel) so the time
  /// matches Turkish mosques; every other method uses the Hanafi time.
  Madhab madhabFor(PrayerMethod method) => switch (this) {
    ewwel => Madhab.shafi,
    sany => Madhab.hanafi,
    auto => method == PrayerMethod.turkiye ? Madhab.shafi : Madhab.hanafi,
  };

  /// [ewwel] or [sany]: what [auto] means for [method].
  AsrRule effective(PrayerMethod method) =>
      madhabFor(method) == Madhab.shafi ? ewwel : sany;

  static AsrRule byName(Object? name) =>
      values.firstWhere((r) => r.name == name, orElse: () => auto);
}

/// The times of this place could not be calculated (e.g. a polar day).
class PrayerCalculationException implements Exception {
  const PrayerCalculationException(this.message);
  final String message;
  @override
  String toString() => 'PrayerCalculationException: $message';
}

class CalculatedPlace implements PrayerPlace {
  CalculatedPlace({
    required this.name,
    required this.latitude,
    required this.longitude,
    required this.location,
    required this.method,
    required this.asr,
    this.hijri,
  });

  @override
  final String name;
  final double latitude, longitude;
  final tz.Location location;
  final PrayerMethod method;
  final AsrRule asr;

  /// Umm al-Qura's Ýassy is 30 minutes later in Ramadan (Oraza aýy).
  final HijriCalendar? hijri;

  @override
  bool get separateImsak => false;

  @override
  DateTime wallNow(DateTime instant) {
    final local = tz.TZDateTime.from(instant, location);
    return DateTime.utc(
      local.year,
      local.month,
      local.day,
      local.hour,
      local.minute,
      local.second,
    );
  }

  @override
  DateTime toInstant(DateTime wall) => tz.TZDateTime(
    location,
    wall.year,
    wall.month,
    wall.day,
    wall.hour,
    wall.minute,
    wall.second,
  ).toUtc();

  @override
  List<DateTime> timesOn(DateTime wall) {
    final date = DateTime.utc(wall.year, wall.month, wall.day);
    final coordinates = Coordinates(latitude, longitude);
    final params = method.parameters()
      ..madhab = asr.madhabFor(method)
      ..highLatitudeRule = HighLatitudeRule.recommended(coordinates)
      ..polarCircleResolution = PolarCircleResolution.aqrabYaum;
    if (method == PrayerMethod.ummAlQura && hijri?.dateOf(date)?.month == 9) {
      params.adjustments = {...params.adjustments, Prayer.isha: 30};
    }
    final PrayerTimes t;
    try {
      t = PrayerTimes(
        date: date,
        coordinates: coordinates,
        calculationParameters: params,
      );
    } catch (e) {
      throw PrayerCalculationException('$e');
    }
    final times = [
      for (final instant in [
        t.fajr,
        t.fajr,
        t.sunrise,
        t.dhuhr,
        t.asr,
        t.maghrib,
        t.isha,
      ])
        wallNow(instant),
    ];
    for (var i = 1; i < times.length; i++) {
      if (times[i].isBefore(times[i - 1])) {
        throw const PrayerCalculationException('order');
      }
    }
    return times;
  }
}

/// Türkmenistan tables: fixed UTC+5, own Agyz beklemek column.
extension ProvincePlace on PrayerProvince {
  PrayerPlace get place => _ProvincePlace(this);
}

class _ProvincePlace implements PrayerPlace {
  const _ProvincePlace(this.province);
  final PrayerProvince province;

  @override
  String get name => province.name;
  @override
  bool get separateImsak => true;
  @override
  DateTime wallNow(DateTime instant) => turkmenistanNow(instant);
  @override
  DateTime toInstant(DateTime wall) => wall.subtract(turkmenistanOffset);
  @override
  List<DateTime> timesOn(DateTime wall) => province.timesOn(wall);
}
