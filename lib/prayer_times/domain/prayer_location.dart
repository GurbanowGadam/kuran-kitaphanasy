/// The chosen place for prayer times and how it is turned into a
/// [PrayerPlace]. Stored under `_namaz_wagtlary` (schema version 2; version 1
/// held only `province` and `expanded`).
library;

import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import 'hijri_calendar.dart';
import 'prayer_place.dart';
import 'prayer_timetable.dart';
import 'world_cities.dart';

enum PlaceKind { province, city, gps }

/// What is remembered of a chosen city, so the card never has to load the
/// world list at start-up.
class SavedCity {
  const SavedCity({
    required this.id,
    required this.name,
    required this.country,
    required this.countryName,
    required this.region,
    required this.latitude,
    required this.longitude,
    required this.zone,
    this.province,
  });

  factory SavedCity.of(WorldCity c) => SavedCity(
    id: c.id,
    name: c.name,
    country: c.country,
    countryName: c.countryName,
    region: c.region,
    latitude: c.latitude,
    longitude: c.longitude,
    zone: c.zone,
    province: c.province,
  );

  final int id;
  final String name, country, countryName, region, zone;
  final double latitude, longitude;

  /// Türkmenistan: the province table used instead of a calculation.
  final String? province;

  String get label =>
      [name, if (region.isNotEmpty) region, countryName].join(', ');

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'country': country,
    'countryName': countryName,
    'region': region,
    'lat': latitude,
    'lon': longitude,
    'zone': zone,
    if (province != null) 'province': province,
  };

  static SavedCity? fromJson(Object? j) {
    if (j is! Map) return null;
    final [id, name, country, countryName, region, lat, lon, zone] = [
      j['id'],
      j['name'],
      j['country'],
      j['countryName'],
      j['region'],
      j['lat'],
      j['lon'],
      j['zone'],
    ];
    final province = j['province'];
    if (id is! int ||
        name is! String ||
        name.isEmpty ||
        country is! String ||
        countryName is! String ||
        region is! String ||
        lat is! num ||
        lon is! num ||
        lat.abs() > 90 ||
        lon.abs() > 180 ||
        zone is! String ||
        (province != null && province is! String)) {
      return null;
    }
    return SavedCity(
      id: id,
      name: name,
      country: country,
      countryName: countryName,
      region: region,
      latitude: lat.toDouble(),
      longitude: lon.toDouble(),
      zone: zone,
      province: province as String?,
    );
  }
}

class PrayerLocationSettings {
  const PrayerLocationSettings({
    this.kind = PlaceKind.province,
    this.province = 'ag',
    this.city,
    this.method,
    this.asr = AsrRule.sany,
    this.expanded = false,
    this.locationAsked = false,
  });

  final PlaceKind kind;

  /// Province id (wagtlar.json) when [kind] is [PlaceKind.province]; also
  /// the fallback when a saved city is damaged.
  final String province;

  /// The chosen city, or the listed city nearest the last GPS fix.
  final SavedCity? city;

  /// Null: the country's usual method ([methodForCountry]).
  final PrayerMethod? method;
  final AsrRule asr;
  final bool expanded;

  /// The location permission was asked once on first start.
  final bool locationAsked;

  PrayerLocationSettings copyWith({
    PlaceKind? kind,
    String? province,
    SavedCity? city,
    PrayerMethod? Function()? method,
    AsrRule? asr,
    bool? expanded,
    bool? locationAsked,
  }) => PrayerLocationSettings(
    kind: kind ?? this.kind,
    province: province ?? this.province,
    city: city ?? this.city,
    method: method == null ? this.method : method(),
    asr: asr ?? this.asr,
    expanded: expanded ?? this.expanded,
    locationAsked: locationAsked ?? this.locationAsked,
  );

  /// The method actually used for [city] (auto → by country).
  PrayerMethod methodFor(SavedCity city) =>
      method ?? methodForCountry(city.country);

  Map<String, dynamic> toJson() => {
    'version': 2,
    'kind': kind.name,
    'province': province,
    if (city != null) 'city': city!.toJson(),
    'method': method?.name,
    'asr': asr.name,
    'expanded': expanded,
    'locationAsked': locationAsked,
  };

  /// Damaged values fall back one by one; a city kind without a valid city
  /// falls back to the province.
  factory PrayerLocationSettings.fromJson(Object? json) {
    if (json is! Map) return const PrayerLocationSettings();
    final version = json['version'];
    final province = json['province'] is String
        ? json['province'] as String
        : 'ag';
    final expanded = json['expanded'] is bool && json['expanded'] as bool;
    if (version == 1) {
      return PrayerLocationSettings(province: province, expanded: expanded);
    }
    if (version != 2) return const PrayerLocationSettings();
    final city = SavedCity.fromJson(json['city']);
    var kind = PlaceKind.values.firstWhere(
      (k) => k.name == json['kind'],
      orElse: () => PlaceKind.province,
    );
    if (kind != PlaceKind.province && city == null) kind = PlaceKind.province;
    return PrayerLocationSettings(
      kind: kind,
      province: province,
      city: city,
      method: PrayerMethod.byName(json['method']),
      asr: AsrRule.byName(json['asr']),
      expanded: expanded,
      locationAsked:
          json['locationAsked'] is bool && json['locationAsked'] as bool,
    );
  }
}

bool _zonesReady = false;

/// Loads the bundled IANA database (all zones, link names included) once.
void ensureTimeZones() {
  if (_zonesReady) return;
  tzdata.initializeTimeZones();
  _zonesReady = true;
}

/// The place whose times are shown and alerted.
///
/// Türkmenistan, whether chosen as a province, a city or found by GPS,
/// always uses its province table (owner 2026-12-23).
PrayerPlace resolvePrayerPlace(
  PrayerLocationSettings s,
  List<PrayerProvince> provinces, {
  HijriCalendar? hijri,
}) {
  PrayerProvince province(String id) =>
      provinces.firstWhere((p) => p.id == id, orElse: () => provinces.first);
  final city = s.city;
  if (s.kind == PlaceKind.province || city == null) {
    return province(s.province).place;
  }
  if (city.province case final id?) return province(id).place;
  ensureTimeZones();
  return CalculatedPlace(
    name: city.label,
    latitude: city.latitude,
    longitude: city.longitude,
    location: tz.getLocation(city.zone),
    method: s.methodFor(city),
    asr: s.asr,
    hijri: hijri,
  );
}

/// Label of a time at a place: calculated places show Agyz beklemek and
/// Ertir as one time, named just "Ertir" (owner 2026-12-23: six times
/// outside Türkmenistan; 2026-12-25: "sadece Ertir yazması yeterli").
String prayerLabel(PrayerTime t, PrayerPlace place) =>
    !place.separateImsak && (t == PrayerTime.ertir || t == PrayerTime.imsak)
    ? PrayerTime.ertir.label
    : t.label;

/// Short cell label of the times row: "Agyz" and "Gün" keep seven times
/// readable on a narrow phone; the legend under the row spells them out.
String prayerShortLabel(PrayerTime t, PrayerPlace place) => switch (t) {
  PrayerTime.imsak when place.separateImsak => 'Agyz',
  PrayerTime.gunDogyar => 'Gün',
  _ => prayerLabel(t, place),
};

/// The line under the times row explaining the short labels.
String prayerLegend(PrayerPlace place) => place.separateImsak
    ? 'Agyz: Agyz beklemek · Gün: Gün dogýar'
    : 'Gün: Gün dogýar · Agyz beklemek Ertir bilen deň';

/// The times shown for a place (Agyz beklemek hidden when merged).
List<PrayerTime> shownTimes(PrayerPlace place) => [
  for (final t in PrayerTime.values)
    if (place.separateImsak || t != PrayerTime.imsak) t,
];

PrayerDay prayerDayAt(PrayerPlace place, DateTime wall) {
  final shown = shownTimes(place);
  final today = place.timesOn(wall);
  final i = shown.indexWhere((t) => today[t.index].isAfter(wall));
  if (i == -1) {
    final tomorrow = place.timesOn(wall.add(const Duration(days: 1)));
    return PrayerDay(
      times: today,
      current: PrayerTime.yassy,
      next: PrayerMoment(shown.first, tomorrow[shown.first.index]),
    );
  }
  return PrayerDay(
    times: today,
    current: i == 0 ? PrayerTime.yassy : shown[i - 1],
    next: PrayerMoment(shown[i], today[shown[i].index]),
  );
}
