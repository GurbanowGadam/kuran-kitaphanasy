import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kuran_kitaphanasy/prayer_times/alerts/prayer_alerts.dart';
import 'package:kuran_kitaphanasy/prayer_times/domain/hijri_calendar.dart';
import 'package:kuran_kitaphanasy/prayer_times/domain/prayer_location.dart';
import 'package:kuran_kitaphanasy/prayer_times/domain/prayer_place.dart';
import 'package:kuran_kitaphanasy/prayer_times/domain/prayer_timetable.dart';
import 'package:kuran_kitaphanasy/prayer_times/domain/world_cities.dart';
import 'package:kuran_kitaphanasy/prayer_times/location/device_location.dart';
import 'package:kuran_kitaphanasy/prayer_times/location/prayer_location_controller.dart';
import 'package:kuran_kitaphanasy/prayer_times/presentation/prayer_times_card.dart';
import 'package:kuran_kitaphanasy/reader/settings/reader_preferences.dart';
import 'package:timezone/timezone.dart' as tz;

Object? asset(String path) => jsonDecode(File(path).readAsStringSync());

class FakeLocation implements DeviceLocation {
  FakeLocation({this.permission = LocationPermission.denied, this.fix});
  LocationPermission permission;

  /// What "request" turns [LocationPermission.denied] into.
  LocationPermission onRequest = LocationPermission.granted;
  ({double latitude, double longitude})? fix;
  LocationFailure failure = LocationFailure.timeout;
  int requests = 0, settingsOpened = 0;

  @override
  Future<LocationPermission> status() async => permission;
  @override
  Future<LocationPermission> request() async {
    requests++;
    return permission = onRequest;
  }

  @override
  Future<({double latitude, double longitude})> current() async =>
      fix ?? (throw LocationException(failure));
  @override
  Future<void> openSettings() async => settingsOpened++;
}

void main() {
  final provinces = parsePrayerTimetable(
    asset('assets/namaz_wagtlary/wagtlar.json'),
  );
  final hijri = parseHijriCalendar(
    asset('assets/namaz_wagtlary/hijri_umalqura.json'),
  );
  final cities = WorldCities.parse(asset('assets/namaz_wagtlary/cities.json'));
  WorldCity city(String name, String country) =>
      cities.cities.firstWhere((c) => c.name == name && c.country == country);
  final istanbul = city('Istanbul', 'TR');
  final berlin = city('Berlin', 'DE');

  setUpAll(ensureTimeZones);

  group('world city list', () {
    test('searches Türkmen, Cyrillic and accent-free spellings', () {
      expect(cities.search('asgabat').first.name, 'Aşgabat');
      expect(cities.search('Ashgabat').first.name, 'Aşgabat');
      expect(cities.search('москва').first.name, 'Moscow');
      expect(cities.search('istanbul').first, istanbul);
      expect(cities.search('koln').map((c) => c.name), contains('Köln'));
      expect(cities.search('  '), isEmpty);
      expect(cities.search('a', limit: 5), hasLength(5));
    });

    test('countries first, then their cities (Türkmenistan on top)', () {
      expect(cities.countries.first, (code: 'TM', name: 'Türkmenistan'));
      expect(cities.countries, contains((code: 'DE', name: 'Germaniýa')));
      expect(cities.countries.length, 244);
      expect(cities.searchCountries('germ').first.code, 'DE');
      expect(cities.searchCountries('turk').map((c) => c.code), ['TM', 'TR']);
      final tm = cities.inCountry('TM');
      expect(tm.first.name, 'Aşgabat');
      expect(tm.map((c) => c.name), containsAll(['Serdar', 'Baýramaly']));
      expect(tm.every((c) => c.country == 'TM'), isTrue);
      expect(cities.inCountry('DE').first, berlin);
      expect(cities.search('berl', country: 'DE').first, berlin);
      expect(cities.search('istanbul', country: 'DE'), isEmpty);
    });

    test('country names are Türkmen', () {
      expect(istanbul.label, 'Istanbul, Türkiýe');
      expect(berlin.countryName, 'Germaniýa');
    });

    test('nearest city, and Türkmenistan cities carry their province', () {
      expect(cities.nearest(41.02, 28.96), istanbul);
      expect(cities.nearest(37.38, 60.51).province, 'ag'); // Tejen, Ahal
      expect(cities.nearest(37.95, 58.38).province, 'as'); // Aşgabat
      expect(cities.nearest(40.02, 52.96).province, 'bn'); // Türkmenbaşy
      final tm = cities.cities.where((c) => c.country == 'TM');
      expect(tm.every((c) => c.province != null), isTrue);
      expect(tm.map((c) => c.province).toSet(), {
        'as',
        'ag',
        'bn',
        'dz',
        'lb',
        'mr',
      });
    });

    test('every city zone exists in the bundled time-zone database', () {
      final missing = <String>{};
      for (final c in cities.cities) {
        try {
          resolvePrayerPlace(
            PrayerLocationSettings(kind: PlaceKind.city, city: SavedCity.of(c)),
            provinces,
          );
        } catch (_) {
          missing.add(c.zone);
        }
      }
      expect(missing, isEmpty);
    });

    test('a damaged list is refused', () {
      expect(() => WorldCities.parse({'format': 1}), throwsFormatException);
      final doc = asset('assets/namaz_wagtlary/cities.json')! as Map;
      (doc['cities'] as List)[0] = [1, '', 'TR', '', 0, 0, 0];
      expect(() => WorldCities.parse(doc), throwsFormatException);
    });
  });

  group('settings and resolution', () {
    test('version 1 keeps its province; version 2 round-trips', () {
      final v1 = PrayerLocationSettings.fromJson({
        'version': 1,
        'province': 'bn',
        'expanded': true,
      });
      expect(v1.kind, PlaceKind.province);
      expect(v1.province, 'bn');
      expect(v1.expanded, isTrue);
      expect(v1.locationAsked, isFalse);

      final v2 = PrayerLocationSettings(
        kind: PlaceKind.city,
        city: SavedCity.of(berlin),
        method: PrayerMethod.turkiye,
        asr: AsrRule.sany,
        locationAsked: true,
      );
      final back = PrayerLocationSettings.fromJson(
        jsonDecode(jsonEncode(v2.toJson())),
      );
      expect(back.kind, PlaceKind.city);
      expect(back.city!.label, 'Berlin, Germaniýa');
      expect(back.method, PrayerMethod.turkiye);
      expect(back.asr, AsrRule.sany);
      expect(back.locationAsked, isTrue);
    });

    test('a damaged city falls back to the province', () {
      final s = PrayerLocationSettings.fromJson({
        'version': 2,
        'kind': 'city',
        'province': 'lb',
        'city': {'id': 'x'},
      });
      expect(s.kind, PlaceKind.province);
      expect(resolvePrayerPlace(s, provinces).name, 'Lebap welaýaty');
    });

    test('Türkmenistan always uses its table, even as a city or by GPS', () {
      for (final kind in [PlaceKind.city, PlaceKind.gps]) {
        final place = resolvePrayerPlace(
          PrayerLocationSettings(
            kind: kind,
            city: SavedCity.of(city('Mary', 'TM')),
          ),
          provinces,
        );
        expect(place.name, 'Mary welaýaty');
        expect(place.separateImsak, isTrue);
      }
    });

    test('elsewhere: calculated, with the country method by default', () {
      final s = PrayerLocationSettings(
        kind: PlaceKind.city,
        city: SavedCity.of(istanbul),
      );
      final place = resolvePrayerPlace(s, provinces) as CalculatedPlace;
      expect(place.name, 'Istanbul, Türkiýe');
      expect(place.method, PrayerMethod.turkiye);
      expect(place.separateImsak, isFalse);
      final berlinPlace = resolvePrayerPlace(
        PrayerLocationSettings(
          kind: PlaceKind.city,
          city: SavedCity.of(berlin),
          method: PrayerMethod.karachi,
        ),
        provinces,
      ) as CalculatedPlace;
      expect(berlinPlace.method, PrayerMethod.karachi);
    });

    test(
      'six times: after Ýassy the next is Ertir, never a separate imsak',
      () {
        final place = resolvePrayerPlace(
          PrayerLocationSettings(
            kind: PlaceKind.city,
            city: SavedCity.of(istanbul),
          ),
          provinces,
        );
        expect(shownTimes(place), isNot(contains(PrayerTime.imsak)));
        expect(shownTimes(place), hasLength(6));
        expect(prayerLabel(PrayerTime.ertir, place), 'Ertir');
        final late = prayerDayAt(place, DateTime.utc(2026, 12, 23, 23));
        expect(late.next.time, PrayerTime.ertir);
        expect(late.current, PrayerTime.yassy);
        final early = prayerDayAt(place, DateTime.utc(2026, 12, 23, 3));
        expect(early.next.time, PrayerTime.ertir);
        expect(clockText(early.next.at), '06:47'); // Diyanet İmsak
      },
    );

    test('Umm al-Qura: Ýassy 30 minutes later in Ramadan', () {
      CalculatedPlace mecca(HijriCalendar? h) => CalculatedPlace(
        name: 'Mekke',
        latitude: 21.42,
        longitude: 39.83,
        location: tz.getLocation('Asia/Riyadh'),
        method: PrayerMethod.ummAlQura,
        asr: AsrRule.sany,
        hijri: h,
      );
      // 1448 Ramadan ≈ February 2027.
      final day = DateTime.utc(2027, 2, 20);
      expect(hijri.dateOf(day)!.month, 9);
      final plain = mecca(null).timesOn(day);
      final ramadan = mecca(hijri).timesOn(day);
      expect(ramadan[6].difference(plain[6]).inMinutes, 30);
      expect(ramadan[5].difference(ramadan[6]).inMinutes, -120);
    });
  });

  group('alerts at a calculated place', () {
    test('no separate imsak alert; times in the place zone', () {
      final place = resolvePrayerPlace(
        PrayerLocationSettings(
          kind: PlaceKind.city,
          city: SavedCity.of(istanbul),
        ),
        provinces,
      );
      final settings = const PrayerAlertSettings().update(
        PrayerTime.imsak,
        const PrayerAlert(),
      );
      final plan = planPrayerAlerts(
        place: place,
        settings: settings,
        now: DateTime.utc(2026, 12, 23, 0), // 03:00 in Istanbul
        days: 1,
      );
      expect(plan.where((a) => a.time == PrayerTime.imsak), isEmpty);
      final ertir = plan.firstWhere(
        (a) => a.time == PrayerTime.ertir && a.kind == AlertKind.at,
      );
      expect(ertir.title, 'Ertir 06:47');
      expect(ertir.at, DateTime.utc(2026, 12, 23, 3, 47)); // UTC+3
      expect(ertir.body, 'Wagt girdi · Istanbul, Türkiýe');
      final pinned = planPinned(
        place: place,
        settings: settings.copyWith(pinned: true),
        now: DateTime.utc(2026, 12, 23, 0),
        days: 1,
      );
      expect(pinned.first.title, 'Ertir 06:47');
    });
  });

  group('controller', () {
    PrayerLocation controller(MemoryReaderStore store, FakeLocation device) =>
        PrayerLocation(
          store: store,
          device: device,
          loadCities: () async => cities,
        );

    test('first start asks once and follows the phone', () async {
      final store = MemoryReaderStore();
      final device = FakeLocation(fix: (latitude: 41.0, longitude: 28.97));
      var changes = 0;
      final c = controller(store, device)..onPlaceChanged = () => changes++;
      await c.startup();
      expect(device.requests, 1);
      expect(c.settings.kind, PlaceKind.gps);
      expect(c.settings.city!.name, 'Istanbul');
      expect(c.settings.locationAsked, isTrue);
      expect(changes, 1);

      // Next start: no question; the fix is refreshed silently.
      device.fix = (latitude: 52.52, longitude: 13.40);
      final again = controller(store, device);
      await again.startup();
      expect(device.requests, 1);
      expect(again.settings.city!.name, 'Berlin');
    });

    test('a refusal keeps the saved province and is not asked again', () async {
      final store = MemoryReaderStore();
      await store.write(PrayerLocation.storeKey, {
        'version': 1,
        'province': 'lb',
        'expanded': false,
      });
      final device = FakeLocation()..onRequest = LocationPermission.denied;
      final c = controller(store, device);
      await c.startup();
      expect(c.settings.kind, PlaceKind.province);
      expect(c.settings.province, 'lb');
      expect(c.failure, isNull);
      await controller(store, device).startup();
      expect(device.requests, 1);
    });

    test('Häzirki ýerim failures are reported in Türkmen', () async {
      final device = FakeLocation(permission: LocationPermission.granted)
        ..failure = LocationFailure.off;
      final c = controller(MemoryReaderStore(), device);
      await c.load();
      expect(await c.useDeviceLocation(), isFalse);
      expect(c.failure, LocationFailure.off);
      expect(locationFailureText(c.failure!), contains('öçük'));
      expect(c.settings.kind, PlaceKind.province);
    });
  });

  group('card and settings sheet', () {
    Future<(MemoryReaderStore, FakeLocation)> pump(
      WidgetTester t, {
      Map<String, dynamic>? saved,
      FakeLocation? device,
      DateTime? now,
    }) async {
      final store = MemoryReaderStore();
      if (saved != null) await store.write(PrayerLocation.storeKey, saved);
      device ??= FakeLocation();
      final location = PrayerLocation(
        store: store,
        device: device,
        loadCities: () async => cities,
      );
      addTearDown(location.dispose);
      await t.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: PrayerTimesCard(
                store: store,
                location: location,
                load: () async => provinces,
                loadHijri: () async => hijri,
                now: () => now ?? DateTime.utc(2026, 12, 23, 9),
                alertsPanel: (_) => const Text('alerts here'),
              ),
            ),
          ),
        ),
      );
      await t.pumpAndSettle();
      return (store, device);
    }

    Map<String, dynamic> saved(WorldCity c, {String kind = 'city'}) =>
        PrayerLocationSettings(
          kind: PlaceKind.values.byName(kind),
          city: SavedCity.of(c),
          expanded: true,
        ).toJson();

    testWidgets('a calculated place shows six times in its own clock', (
      t,
    ) async {
      await pump(t, saved: saved(istanbul));
      expect(find.text('Istanbul, Türkiýe'), findsOneWidget);
      expect(find.byKey(const Key('prayer-time-imsak')), findsNothing);
      expect(find.byKey(const Key('prayer-time-divider')), findsNWidgets(5));
      // 09:00 UTC = 12:00 in Istanbul; Öýle (Diyanet 13:08) is next.
      expect(find.bySemanticsLabel('Ertir 06:47'), findsOneWidget);
      expect(find.bySemanticsLabel('Öýle 13:08'), findsOneWidget);
      // Hanafi asr-y sany by default (owner 2026-12-24); Diyanet's own
      // calendar (asr-y ewwel) would say 15:26.
      expect(find.bySemanticsLabel('Ikindi 16:03'), findsOneWidget);
      // Just "Ertir" (owner 2026-12-25), with a note under the row.
      expect(
        find.descendant(
          of: find.byKey(const Key('prayer-time-ertir')),
          matching: find.text('Ertir'),
        ),
        findsOneWidget,
      );
      expect(
        find.text('Gün: Gün dogýar · Agyz beklemek Ertir bilen deň'),
        findsOneWidget,
      );
      expect(t.takeException(), isNull);
    });

    testWidgets('one settings button: tabs, city search, method and asr', (
      t,
    ) async {
      final (store, _) = await pump(
        t,
        saved: const PrayerLocationSettings(expanded: true).toJson(),
      );
      expect(find.byKey(const Key('prayer-alerts')), findsNothing);
      await t.tap(find.byKey(const Key('prayer-pick-province')));
      await t.pumpAndSettle();
      expect(find.text('Ýerleşýän ýeri'), findsOneWidget);
      // Türkmenistan: no calculation settings.
      expect(find.byKey(const Key('prayer-method')), findsNothing);

      await t.tap(find.byKey(const Key('tab-alerts')));
      await t.pumpAndSettle();
      expect(find.text('alerts here'), findsOneWidget);
      await t.tap(find.byKey(const Key('tab-place')));
      await t.pumpAndSettle();

      // Türkmenistan is a country like the others: provinces, then cities.
      expect(
        find.descendant(
          of: find.byKey(const Key('prayer-country')),
          matching: find.text('Türkmenistan'),
        ),
        findsOneWidget,
      );
      expect(find.byKey(const Key('prayer-province-ag')), findsOneWidget);
      expect(find.byKey(const Key('prayer-place-note')), findsNothing);
      final list = find
          .descendant(
            of: find.byKey(const Key('prayer-place-list')),
            matching: find.byType(Scrollable),
          )
          .first;
      final tejen = city('Tejen', 'TM');
      await t.scrollUntilVisible(
        find.byKey(const Key('prayer-city-search')),
        200,
        scrollable: list,
      );
      await t.enterText(find.byKey(const Key('prayer-city-search')), 'tej');
      await t.pumpAndSettle();
      expect(
        find.descendant(
          of: find.byKey(Key('prayer-city-${tejen.id}')),
          matching: find.text('Ahal welaýaty'),
        ),
        findsOneWidget,
      );

      // Another country: pick it, then its city.
      await t.scrollUntilVisible(
        find.byKey(const Key('prayer-country')),
        -200,
        scrollable: list,
      );
      await t.tap(find.byKey(const Key('prayer-country')));
      await t.pumpAndSettle();
      await t.enterText(find.byKey(const Key('prayer-country-search')), 'germ');
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('prayer-country-DE')));
      await t.pumpAndSettle();
      expect(
        find.descendant(
          of: find.byKey(const Key('prayer-country')),
          matching: find.text('Germaniýa'),
        ),
        findsOneWidget,
      );
      expect(find.byKey(const Key('prayer-province-ag')), findsNothing);
      // Choosing a country alone changes nothing yet.
      expect((await store.read(PrayerLocation.storeKey))!['kind'], 'province');
      await t.scrollUntilVisible(
        find.byKey(Key('prayer-city-${berlin.id}')),
        200,
        scrollable: list,
      );
      await t.tap(find.byKey(Key('prayer-city-${berlin.id}')));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('prayer-province-sheet')), findsNothing);
      expect(find.text('Berlin, Germaniýa'), findsOneWidget);
      expect((await store.read(PrayerLocation.storeKey))!['kind'], 'city');

      await t.tap(find.byKey(const Key('prayer-pick-province')));
      await t.pumpAndSettle();
      final method = find.byKey(const Key('prayer-method'));
      await t.scrollUntilVisible(
        method,
        200,
        scrollable: find
            .descendant(
              of: find.byKey(const Key('prayer-place-list')),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      expect(
        find.descendant(
          of: method,
          matching: find.text('Ýurda görä: Musulman dünýä ligasy'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byKey(const Key('prayer-asr')),
          matching: find.text('Asr-y sany · Kölege 2 esse · Hanafy'),
        ),
        findsOneWidget,
      );
      await t.tap(method);
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('prayer-method-turkiye')));
      await t.pumpAndSettle();
      // The method no longer changes the asr rule: still Hanafi.
      expect(
        find.descendant(
          of: find.byKey(const Key('prayer-asr')),
          matching: find.text('Asr-y sany · Kölege 2 esse · Hanafy'),
        ),
        findsOneWidget,
      );
      await t.tap(find.byKey(const Key('prayer-asr')));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('prayer-asr-auto')), findsNothing);
      expect(find.text('Usula görä'), findsNothing);
      await t.tap(find.byKey(const Key('prayer-asr-ewwel')));
      await t.pumpAndSettle();
      final s = PrayerLocationSettings.fromJson(
        await store.read(PrayerLocation.storeKey),
      );
      expect(s.method, PrayerMethod.turkiye);
      expect(s.asr, AsrRule.ewwel);
    });

    testWidgets('Häzirki ýerim: found, or explained with a settings link', (
      t,
    ) async {
      final device = FakeLocation()..onRequest = LocationPermission.blocked;
      await pump(
        t,
        saved: const PrayerLocationSettings(expanded: true).toJson(),
        device: device,
      );
      await t.tap(find.byKey(const Key('prayer-pick-province')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('prayer-place-gps')));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('prayer-location-error')), findsOneWidget);
      expect(find.textContaining('rugsady berilmedi'), findsOneWidget);
      await t.tap(find.byKey(const Key('prayer-location-settings')));
      expect(device.settingsOpened, 1);

      device
        ..permission = LocationPermission.granted
        ..fix = (latitude: 41.0, longitude: 28.97);
      await t.tap(find.byKey(const Key('prayer-place-gps')));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('prayer-province-sheet')), findsNothing);
      expect(find.text('Istanbul, Türkiýe'), findsOneWidget);
      expect(find.byIcon(Icons.my_location), findsOneWidget);
    });

    testWidgets('a GPS fix inside Türkmenistan shows the province table', (
      t,
    ) async {
      await pump(t, saved: saved(city('Tejen', 'TM'), kind: 'gps'));
      expect(find.text('Ahal welaýaty'), findsOneWidget);
      expect(find.byKey(const Key('prayer-time-imsak')), findsOneWidget);
    });

    testWidgets('narrow phone: six times and the settings sheet fit', (
      t,
    ) async {
      t.view.physicalSize = const Size(320, 640);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      await pump(t, saved: saved(istanbul));
      await t.tap(find.byKey(const Key('prayer-pick-province')));
      await t.pumpAndSettle();
      expect(t.takeException(), isNull);
    });
  });
}
