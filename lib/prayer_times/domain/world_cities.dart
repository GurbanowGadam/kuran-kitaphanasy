/// Bundled world city list (GeoNames cities15000, CC BY 4.0), built by
/// tools/namaz_wagtlary/build_cities.py. Offline search and nearest-city
/// lookup; no network.
library;

import 'dart:math' as math;

class WorldCity {
  const WorldCity({
    required this.id,
    required this.name,
    required this.country,
    required this.countryName,
    required this.region,
    required this.latitude,
    required this.longitude,
    required this.zone,
    this.alternates = const [],
    this.province,
  });

  final int id;
  final String name, country, countryName, region, zone;
  final double latitude, longitude;
  final List<String> alternates;

  /// Türkmenistan cities: the province table that gives their times.
  final String? province;

  /// "İstanbul, Türkiýe"; "Springfield, Illinois, Amerikanyň …" for twins.
  String get label =>
      [name, if (region.isNotEmpty) region, countryName].join(', ');
}

/// Lower-case with Türkmen, Turkish and common Latin accents folded to
/// ASCII, so "asgabat" finds "Aşgabat" and "koln" finds "Köln".
String foldPlaceName(String text) {
  final lower = text.replaceAll('İ', 'i').toLowerCase();
  // Most names are plain ASCII once lower-cased: nothing left to fold.
  var ascii = true;
  for (var i = 0; i < lower.length; i++) {
    if (lower.codeUnitAt(i) >= 0x80) {
      ascii = false;
      break;
    }
  }
  if (ascii) return lower;
  final out = StringBuffer();
  for (final rune in lower.runes) {
    if (rune == 0x307) continue; // combining dot above (i̇)
    final folded = _runeFolds[rune];
    folded == null ? out.writeCharCode(rune) : out.write(folded);
  }
  return out.toString();
}

/// [_folds] keyed by code point, so folding needs no String per letter.
final _runeFolds = {
  for (final e in _folds.entries) e.key.runes.single: e.value,
};

/// The fold table, for the equivalence test only.
const placeNameFoldsForTest = _folds;

const _folds = {
  'ş': 's',
  'ś': 's',
  'š': 's',
  'ș': 's',
  'ý': 'y',
  'ÿ': 'y',
  'ä': 'a',
  'á': 'a',
  'à': 'a',
  'â': 'a',
  'ã': 'a',
  'å': 'a',
  'ā': 'a',
  'ą': 'a',
  'ö': 'o',
  'ó': 'o',
  'ò': 'o',
  'ô': 'o',
  'õ': 'o',
  'ø': 'o',
  'ō': 'o',
  'ü': 'u',
  'ú': 'u',
  'ù': 'u',
  'û': 'u',
  'ū': 'u',
  'ň': 'n',
  'ñ': 'n',
  'ń': 'n',
  'ç': 'c',
  'ć': 'c',
  'č': 'c',
  'ž': 'z',
  'ź': 'z',
  'ż': 'z',
  'ı': 'i',
  'í': 'i',
  'ì': 'i',
  'î': 'i',
  'ï': 'i',
  'ī': 'i',
  'é': 'e',
  'è': 'e',
  'ê': 'e',
  'ë': 'e',
  'ē': 'e',
  'ę': 'e',
  'ə': 'e',
  'ğ': 'g',
  'ł': 'l',
  'ß': 'ss',
};

typedef WorldCountry = ({String code, String name});

class WorldCities {
  WorldCities._(this.cities, this._folded, this.countries);

  /// Most populous first (the file's order).
  final List<WorldCity> cities;
  final List<List<String>> _folded;

  /// Countries that have listed cities: Türkmenistan first, then by name.
  final List<WorldCountry> countries;

  /// Parses cities.json; any deviation throws [FormatException].
  factory WorldCities.parse(Object? json) {
    FormatException bad(String why) => FormatException('cities.json: $why');
    if (json is! Map ||
        json['format'] != 1 ||
        json['countries'] is! Map ||
        json['zones'] is! List ||
        json['cities'] is! List ||
        json['turkmenistan'] is! Map) {
      throw bad('header');
    }
    final countries = (json['countries'] as Map).cast<String, Object?>();
    final zones = (json['zones'] as List).cast<Object?>();
    final provinces = (json['turkmenistan'] as Map).cast<String, Object?>();
    final cities = <WorldCity>[];
    final ids = <int>{};
    for (final row in json['cities'] as List) {
      if (row is! List || row.length < 7 || row.length > 8) {
        throw bad('row');
      }
      final [id, name, cc, region, lat, lon, zone, ...rest] = row;
      if (id is! int ||
          !ids.add(id) ||
          name is! String ||
          name.isEmpty ||
          cc is! String ||
          countries[cc] is! String ||
          region is! String ||
          lat is! num ||
          lon is! num ||
          lat.abs() > 90 ||
          lon.abs() > 180 ||
          zone is! int ||
          zone < 0 ||
          zone >= zones.length ||
          zones[zone] is! String) {
        throw bad('city $row');
      }
      final alternates = rest.isEmpty ? const <String>[] : rest.first;
      if (alternates is! List || alternates.any((a) => a is! String)) {
        throw bad('alternates $id');
      }
      final province = provinces['$id'];
      if (cc == 'TM' && province is! String) throw bad('TM province $id');
      cities.add(
        WorldCity(
          id: id,
          name: name,
          country: cc,
          countryName: countries[cc] as String,
          region: region,
          latitude: lat.toDouble(),
          longitude: lon.toDouble(),
          zone: zones[zone] as String,
          alternates: List.unmodifiable(alternates.cast<String>()),
          province: province as String?,
        ),
      );
    }
    if (cities.isEmpty) throw bad('empty');
    final used = {for (final c in cities) c.country};
    final sortKey = {
      for (final code in used) code: foldPlaceName(countries[code] as String),
    };
    final listed =
        [for (final code in used) (code: code, name: countries[code] as String)]
          ..sort((a, b) {
            if (a.code == 'TM' || b.code == 'TM') {
              return a.code == 'TM' ? (b.code == 'TM' ? 0 : -1) : 1;
            }
            return sortKey[a.code]!.compareTo(sortKey[b.code]!);
          });
    return WorldCities._(List.unmodifiable(cities), [
      for (final c in cities)
        [foldPlaceName(c.name), ...c.alternates.map(foldPlaceName)],
    ], List.unmodifiable(listed));
  }

  /// One country's cities, most populous first.
  List<WorldCity> inCountry(String code) => [
    for (final c in cities)
      if (c.country == code) c,
  ];

  /// Countries whose Türkmen name or code starts with, then contains, [query].
  List<WorldCountry> searchCountries(String query) {
    final q = foldPlaceName(query.trim());
    if (q.isEmpty) return countries;
    final starts = <WorldCountry>[], contains = <WorldCountry>[];
    for (final c in countries) {
      final name = foldPlaceName(c.name);
      if (name.startsWith(q) || c.code.toLowerCase() == q) {
        starts.add(c);
      } else if (name.contains(q)) {
        contains.add(c);
      }
    }
    return [...starts, ...contains];
  }

  /// Names that start with [query] first, then names containing it; each
  /// group most populous first. Empty query: nothing.
  /// With [country], only that country's cities.
  List<WorldCity> search(String query, {int limit = 40, String? country}) {
    final q = foldPlaceName(query.trim());
    if (q.isEmpty) return const [];
    final starts = <WorldCity>[], contains = <WorldCity>[];
    for (var i = 0; i < cities.length; i++) {
      if (country != null && cities[i].country != country) continue;
      final names = _folded[i];
      if (names.any((n) => n.startsWith(q))) {
        starts.add(cities[i]);
        if (starts.length >= limit) break;
      } else if (contains.length < limit && names.any((n) => n.contains(q))) {
        contains.add(cities[i]);
      }
    }
    return [...starts, ...contains].take(limit).toList();
  }

  WorldCity? byId(int id) {
    for (final c in cities) {
      if (c.id == id) return c;
    }
    return null;
  }

  /// The city for a GPS fix: the most populous listed city within 15 km
  /// (a suburb gets its city's name), else simply the closest one.
  WorldCity nearest(double latitude, double longitude) {
    const earthKm = 6371.0;
    double km(WorldCity c) {
      final p1 = latitude * math.pi / 180, p2 = c.latitude * math.pi / 180;
      final dp = p2 - p1;
      final dl = (c.longitude - longitude) * math.pi / 180;
      final a =
          math.pow(math.sin(dp / 2), 2) +
          math.cos(p1) * math.cos(p2) * math.pow(math.sin(dl / 2), 2);
      return 2 * earthKm * math.asin(math.min(1, math.sqrt(a)));
    }

    var best = cities.first;
    var bestKm = double.infinity;
    // Most populous first: the first city within reach wins.
    for (final c in cities) {
      final d = km(c);
      if (d <= 15) return c;
      if (d < bestKm) {
        best = c;
        bestKm = d;
      }
    }
    return best;
  }
}
