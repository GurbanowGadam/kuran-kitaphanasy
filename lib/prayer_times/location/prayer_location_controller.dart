import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../../reader/settings/reader_preferences.dart';
import '../domain/prayer_location.dart';
import '../domain/prayer_place.dart';
import '../domain/world_cities.dart';
import 'device_location.dart';

const worldCitiesAsset = 'assets/namaz_wagtlary/cities.json';

/// 1.7 MB of cities: decoded and indexed in a background isolate (on the
/// UI isolate it stalled the first frames when the place is "Häzirki ýerim").
Future<WorldCities> loadBundledWorldCities() async => compute(
  parseWorldCities,
  await rootBundle.loadString(worldCitiesAsset, cache: false),
  debugLabel: 'world-cities',
);

WorldCities parseWorldCities(String raw) => WorldCities.parse(jsonDecode(raw));

/// Türkmen message for a failed "Häzirki ýerim".
String locationFailureText(LocationFailure f) => switch (f) {
  LocationFailure.denied =>
    'Ýerleşiş rugsady berilmedi. Şäheri sanawdan saýlap bilersiňiz.',
  LocationFailure.off =>
    'Telefonyň ýerleşiş hyzmaty öçük. Ony açyň ýa-da şäheri saýlaň.',
  LocationFailure.timeout =>
    'Ýerleşişi kesgitläp bolmady. Täzeden synanyşyň ýa-da şäheri saýlaň.',
  LocationFailure.unavailable =>
    'Bu enjamda ýerleşiş elýeterli däl. Şäheri sanawdan saýlaň.',
};

/// Owns the chosen place (card, settings sheet and alerts read the same
/// store key) and the "where am I" lookup.
class PrayerLocation extends ChangeNotifier {
  PrayerLocation({
    required this.store,
    DeviceLocation? device,
    Future<WorldCities> Function()? loadCities,
  }) : device = device ?? const NoDeviceLocation(),
       loadCities = loadCities ?? loadBundledWorldCities;

  static const storeKey = '_namaz_wagtlary';

  final ReaderStore store;
  final DeviceLocation device;
  final Future<WorldCities> Function() loadCities;

  PrayerLocationSettings settings = const PrayerLocationSettings();
  bool loaded = false;

  /// A GPS lookup is running (the sheet shows progress).
  bool locating = false;

  /// The last "Häzirki ýerim" failure, shown in the sheet until the next try.
  LocationFailure? failure;

  /// Raised after every change of place or calculation (alerts reschedule).
  VoidCallback? onPlaceChanged;

  Future<WorldCities>? _cities;
  Future<void>? _loading;

  Future<WorldCities> cities() =>
      _cities ??= loadCities().catchError((Object e) {
        _cities = null; // let "Täzeden synanyş" load again
        throw e;
      });

  Future<void> load() => _loading ??= () async {
    try {
      settings = PrayerLocationSettings.fromJson(await store.read(storeKey));
    } catch (_) {
      // A preference read failure only means the defaults are shown.
    }
    loaded = true;
    notifyListeners();
  }();

  Future<void> _save() async {
    try {
      await store.write(storeKey, settings.toJson());
    } catch (_) {}
  }

  Future<void> _set(PrayerLocationSettings next, {bool place = true}) async {
    settings = next;
    notifyListeners();
    // Alerts read the place from the store: save first.
    await _save();
    if (place) onPlaceChanged?.call();
  }

  Future<void> setExpanded(bool v) =>
      _set(settings.copyWith(expanded: v), place: false);

  Future<void> chooseProvince(String id) =>
      _set(settings.copyWith(kind: PlaceKind.province, province: id));

  Future<void> chooseCity(WorldCity city) =>
      _set(settings.copyWith(kind: PlaceKind.city, city: SavedCity.of(city)));

  Future<void> setMethod(PrayerMethod? method) =>
      _set(settings.copyWith(method: () => method));

  Future<void> setAsr(AsrRule asr) => _set(settings.copyWith(asr: asr));

  /// "Häzirki ýerim": asks permission if needed, reads one approximate fix
  /// and takes the nearest listed city. Returns whether it succeeded.
  Future<bool> useDeviceLocation({bool ask = true}) async {
    if (locating) return false;
    locating = true;
    failure = null;
    notifyListeners();
    try {
      var permission = await device.status();
      if (permission == LocationPermission.denied && ask) {
        permission = await device.request();
      }
      if (permission != LocationPermission.granted) {
        throw LocationException(
          permission == LocationPermission.unavailable
              ? LocationFailure.unavailable
              : LocationFailure.denied,
        );
      }
      final fix = await device.current();
      final city = (await cities()).nearest(fix.latitude, fix.longitude);
      locating = false;
      await _set(
        settings.copyWith(kind: PlaceKind.gps, city: SavedCity.of(city)),
      );
      return true;
    } on LocationException catch (e) {
      failure = e.failure;
    } catch (_) {
      failure = LocationFailure.timeout;
    }
    locating = false;
    notifyListeners();
    return false;
  }

  /// First start: ask for location once (owner 2026-12-23), and follow the
  /// phone when "Häzirki ýerim" is the chosen place. Silent on failure: the
  /// saved place stays.
  Future<void> startup() async {
    await load();
    if (!settings.locationAsked) {
      settings = settings.copyWith(locationAsked: true);
      await _save();
      final permission = await device.status();
      if (permission == LocationPermission.unavailable) return;
      if (await useDeviceLocation()) return;
      failure = null;
      notifyListeners();
      return;
    }
    if (settings.kind == PlaceKind.gps &&
        await device.status() == LocationPermission.granted) {
      await useDeviceLocation(ask: false);
      failure = null;
      notifyListeners();
    }
  }
}
