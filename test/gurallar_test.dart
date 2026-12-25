import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kuran_kitaphanasy/app/app_theme.dart';
import 'package:kuran_kitaphanasy/main.dart';
import 'package:kuran_kitaphanasy/prayer_times/domain/hijri_calendar.dart';
import 'package:kuran_kitaphanasy/prayer_times/domain/prayer_location.dart';
import 'package:kuran_kitaphanasy/prayer_times/domain/prayer_timetable.dart';
import 'package:kuran_kitaphanasy/prayer_times/domain/world_cities.dart';
import 'package:kuran_kitaphanasy/prayer_times/location/device_location.dart';
import 'package:kuran_kitaphanasy/prayer_times/location/prayer_location_controller.dart';
import 'package:kuran_kitaphanasy/prayer_times/presentation/monthly_times_page.dart';
import 'package:kuran_kitaphanasy/prayer_times/presentation/religious_days_page.dart';
import 'package:kuran_kitaphanasy/reader/settings/reader_preferences.dart';
import 'package:kuran_kitaphanasy/trackers/data/tracker_book.dart';
import 'package:kuran_kitaphanasy/trackers/domain/tracker.dart';
import 'package:kuran_kitaphanasy/trackers/presentation/kaza_page.dart';

import 'reader_fixture.dart';

Object? asset(String path) => jsonDecode(File(path).readAsStringSync());

void main() {
  final provinces = parsePrayerTimetable(
    asset('assets/namaz_wagtlary/wagtlar.json'),
  );
  final hijri = parseHijriCalendar(
    asset('assets/namaz_wagtlary/hijri_umalqura.json'),
  );
  final cities = WorldCities.parse(asset('assets/namaz_wagtlary/cities.json'));

  setUpAll(ensureTimeZones);

  Future<void> pumpApp(WidgetTester t, {TrackerStore? trackers}) async {
    await t.pumpWidget(
      QuranApp(
        data: Future.value(fixture()),
        trackerStore: trackers,
        loadPrayerTimetable: () async => provinces,
        loadHijriCalendar: () async => hijri,
      ),
    );
    await t.pumpAndSettle();
  }

  Future<void> openTool(WidgetTester t, String key) async {
    await t.ensureVisible(find.byKey(Key(key)));
    await t.pumpAndSettle();
    await t.tap(find.byKey(Key(key)));
    await t.pumpAndSettle();
  }

  group('Kitaphana', () {
    testWidgets('no Hasaplar tab; Gurallar under the shelf has four tools', (
      t,
    ) async {
      await pumpApp(t);
      expect(find.byKey(const Key('tab-trackers')), findsNothing);
      expect(find.byType(NavigationDestination), findsNWidgets(3));
      expect(find.byKey(const Key('tools-section')), findsOneWidget);
      final shelf = t.getTopLeft(find.byKey(const Key('shelf-section'))).dy;
      final tools = t.getTopLeft(find.byKey(const Key('tools-section'))).dy;
      expect(tools, greaterThan(shelf));
      for (final (key, label) in [
        ('tool-kaza', 'Kaza\nhasaby'),
        ('tool-imsakiye', 'Namaz\nsenenamasy'),
        ('tool-religious', 'Dini\ngünler'),
        ('tool-tesbih', 'Tesbih'),
      ]) {
        expect(
          find.descendant(of: find.byKey(Key(key)), matching: find.text(label)),
          findsOneWidget,
        );
      }
      // Medium icons, not large ones (owner 2026-12-25).
      expect(
        t.getSize(find.byKey(const Key('tool-kaza-icon'))).height,
        IconSizes.medium,
      );
      // Sazlamalar no longer copies or restores a backup.
      await t.tap(find.byKey(const Key('tab-settings')));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('settings-export')), findsNothing);
      expect(find.byKey(const Key('settings-import')), findsNothing);
    });

    testWidgets('each tool opens its page', (t) async {
      await pumpApp(t);
      for (final (key, title) in [
        ('tool-imsakiye', 'Namaz senenamasy'),
        ('tool-religious', 'Dini günler'),
        ('tool-kaza', 'Kaza hasaby'),
      ]) {
        await openTool(t, key);
        expect(
          find.descendant(of: find.byType(AppBar), matching: find.text(title)),
          findsOneWidget,
        );
        await t.pageBack();
        await t.pumpAndSettle();
      }
      expect(t.takeException(), isNull);
    });

    testWidgets('Kaza and Dini günler use the smaller sizes', (t) async {
      await pumpApp(t);
      await openTool(t, 'tool-kaza');
      final label = t.widget<Text>(
        find
            .descendant(
              of: find.byKey(const Key('kaza-row-0')),
              matching: find.byType(Text),
            )
            .first,
      );
      expect(label.style?.fontSize, 16);
      expect(t.getSize(find.byKey(const Key('kaza-up-0'))).height, 40);
      await t.pageBack();
      await t.pumpAndSettle();
      await openTool(t, 'tool-religious');
      expect(
        t.widget<Text>(find.byKey(const Key('religious-year'))).style?.fontSize,
        18,
      );
    });

    testWidgets('four tools fit a 320px phone with large text', (t) async {
      t.view.physicalSize = const Size(320, 640);
      t.view.devicePixelRatio = 1;
      t.platformDispatcher.textScaleFactorTestValue = 1.3;
      addTearDown(t.view.reset);
      addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
      await pumpApp(t);
      await t.scrollUntilVisible(
        find.byKey(const Key('tool-imsakiye')),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(t.takeException(), isNull);
      final tile = t.getRect(find.byKey(const Key('tool-imsakiye')));
      // On screen, after FittedBox shrinking.
      final word = t.getRect(find.text('Namaz\nsenenamasy'));
      expect(word.width, lessThanOrEqualTo(tile.width));
    });

    testWidgets('Tesbih tool is a shortcut to the Tesbih tab', (t) async {
      await pumpApp(t);
      await openTool(t, 'tool-tesbih');
      expect(find.byKey(const Key('tesbih-tap')), findsOneWidget);
      expect(
        t.widget<NavigationBar>(find.byType(NavigationBar)).selectedIndex,
        1,
      );
      expect(find.byType(AppBar), findsNothing);
    });
  });

  group('Kaza hasaby', () {
    testWidgets('arrows, typed count, own kinds and the written history', (
      t,
    ) async {
      final store = MemoryTrackerStore();
      await pumpApp(t, trackers: store);
      await openTool(t, 'tool-kaza');
      expect(find.byKey(const Key('kaza-help')), findsOneWidget);
      for (var i = 0; i < kazaPrayers.length; i++) {
        expect(find.byKey(Key('kaza-row-$i')), findsOneWidget);
      }
      expect(find.text(' (Hanafylar)', findRichText: true), findsNothing);
      expect(find.textContaining('Hanafylar', findRichText: true), findsOne);

      Text value(int i) => t.widget<Text>(find.byKey(Key('kaza-value-$i')));
      IconButton down(int i) =>
          t.widget<IconButton>(find.byKey(Key('kaza-down-$i')));
      expect(value(0).data, '0');
      expect(down(0).onPressed, isNull);

      // Up: one more missed. Down: one made up.
      await t.tap(find.byKey(const Key('kaza-up-0')));
      await t.tap(find.byKey(const Key('kaza-up-0')));
      await t.pump();
      expect(value(0).data, '2');
      await t.tap(find.byKey(const Key('kaza-down-0')));
      await t.pump();
      expect(value(0).data, '1');

      // Tapping the row types the number.
      await t.tap(find.byKey(const Key('kaza-row-1')));
      await t.pumpAndSettle();
      await t.enterText(find.byKey(const Key('kaza-count-field')), '3000');
      await t.tap(find.byKey(const Key('kaza-count-save')));
      await t.pumpAndSettle();
      expect(value(1).data, '3\u00a0000');

      // "+" adds a kind of the user's own.
      await t.tap(find.byKey(const Key('kaza-add')));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('kaza-add-sheet')), findsOneWidget);
      expect(find.textContaining('Oraza, tilawat sejdesi'), findsOneWidget);
      await t.enterText(find.byKey(const Key('kaza-new-name')), 'Öýle');
      await t.pump();
      expect(find.text('Bu at eýýäm bar.'), findsOneWidget);
      await t.enterText(find.byKey(const Key('kaza-new-name')), 'Oraza kazasy');
      await t.enterText(find.byKey(const Key('kaza-new-count')), '30');
      await t.pump();
      await t.tap(find.byKey(const Key('kaza-new-save')));
      await t.pumpAndSettle();
      expect(find.text('Oraza kazasy'), findsOneWidget);
      expect(value(6).data, '30');

      // History: written lines, newest first; no chart.
      await t.ensureVisible(find.byKey(const Key('kaza-history')));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('kaza-history-last')), findsOneWidget);
      expect(find.textContaining('Soňky 30 gün'), findsNothing);
      await t.tap(find.byKey(const Key('kaza-history')));
      await t.pumpAndSettle();
      expect(find.text('Bu gün'), findsOneWidget);
      final first = find.byKey(const Key('kaza-history-row-0'));
      expect(
        find.descendant(of: first, matching: find.text('Oraza kazasy')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: first, matching: find.text('30 kaza goşuldy')),
        findsOneWidget,
      );
      expect(find.text('1 kaza edildi'), findsOneWidget);
      await t.pageBack();
      await t.pumpAndSettle();

      // The user's own kind can be deleted (after asking); prayers cannot.
      await t.tap(find.byKey(const Key('kaza-row-0')));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('kaza-row-delete')), findsNothing);
      await t.tap(find.text('Ýatyr'));
      await t.pumpAndSettle();
      await t.ensureVisible(find.byKey(const Key('kaza-row-6')));
      await t.tap(find.byKey(const Key('kaza-row-6')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('kaza-row-delete')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('kaza-row-delete-confirm')));
      await t.pumpAndSettle();
      expect(find.text('Oraza kazasy'), findsNothing);

      await t.pumpAndSettle();
      final saved = decodeTrackers(jsonDecode(store.value!)).single;
      expect(saved.items.map((i) => i.value), [1, 3000, 0, 0, 0, 0]);
      expect(t.takeException(), isNull);
    });

    testWidgets('old Hasaplar data: kaza kept, the rest deleted', (t) async {
      final store = MemoryTrackerStore(
        jsonEncode({
          'format': trackerFormat,
          'version': 2,
          'trackers': [
            Tracker.kaza(DateTime(2026))
                .withRemaining([5, 4, 3, 2, 1, 0], DateTime(2026))
                .toJson(),
            const Tracker(
              id: 'h',
              name: 'Hatym',
              kind: TrackerKind.progress,
              items: [TrackerItem(label: '', value: 20, target: 604)],
            ).toJson(),
          ],
        }),
      );
      await pumpApp(t, trackers: store);
      await openTool(t, 'tool-kaza');
      expect(t.widget<Text>(find.byKey(const Key('kaza-value-0'))).data, '5');
      final saved = decodeTrackers(jsonDecode(store.value!));
      expect(saved.map((t) => t.id), [kazaTrackerId]);
    });

    testWidgets('unreadable data is shown as an error and never replaced', (
      t,
    ) async {
      final store = MemoryTrackerStore('{"broken');
      await pumpApp(t, trackers: store);
      await openTool(t, 'tool-kaza');
      expect(find.byKey(const Key('kaza-load-error')), findsOneWidget);
      expect(find.byKey(const Key('kaza-add')), findsNothing);
      expect(store.value, '{"broken');
    });

    testWidgets('fits a 320px phone with large text', (t) async {
      t.view.physicalSize = const Size(320, 640);
      t.view.devicePixelRatio = 1;
      t.platformDispatcher.textScaleFactorTestValue = 1.3;
      addTearDown(t.view.reset);
      addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
      final book = TrackerBook(store: MemoryTrackerStore());
      await book.load();
      book.setRemaining(0, 1234567);
      book.addRow('Tilawat sejdesiniň kazasy', 12);
      await t.pumpWidget(MaterialApp(home: KazaPage(book: book)));
      await t.pumpAndSettle();
      expect(t.takeException(), isNull);
    });
  });

  group('Imsakiýe', () {
    Future<PrayerLocation> pumpMonth(
      WidgetTester t, {
      Map<String, dynamic>? saved,
      DateTime? now,
    }) async {
      final store = MemoryReaderStore();
      if (saved != null) await store.write(PrayerLocation.storeKey, saved);
      final location = PrayerLocation(
        store: store,
        device: const NoDeviceLocation(),
        loadCities: () async => cities,
      );
      addTearDown(location.dispose);
      await t.pumpWidget(
        MaterialApp(
          home: MonthlyTimesPage(
            location: location,
            load: () async => provinces,
            loadHijri: () async => hijri,
            // 24 December 2026, 10:00 in Türkmenistan.
            now: () => now ?? DateTime.utc(2026, 12, 24, 5),
          ),
        ),
      );
      await t.pumpAndSettle();
      return location;
    }

    testWidgets('Türkmenistan: seven columns straight from the table', (
      t,
    ) async {
      await pumpMonth(t);
      expect(find.text('Dekabr 2026'), findsOneWidget);
      expect(find.text('Ahal welaýaty'), findsOneWidget);
      expect(find.byKey(const Key('month-method')), findsNothing);
      for (final p in PrayerTime.values) {
        expect(find.byKey(Key('month-head-${p.name}')), findsOneWidget);
      }
      // Today's row is shown and its times are the table's.
      final today = find.byKey(const Key('month-day-24'));
      expect(today, findsOneWidget);
      final ag = provinces.firstWhere((p) => p.id == 'ag');
      final times = ag.timesOn(DateTime.utc(2026, 12, 24));
      for (final time in times) {
        expect(
          find.descendant(of: today, matching: find.text(clockText(time))),
          findsWidgets,
        );
      }
      expect(
        find.descendant(of: today, matching: find.text('Pb')),
        findsOneWidget,
      );
    });

    testWidgets('this year and the next only', (t) async {
      await pumpMonth(t);
      IconButton button(String key) =>
          t.widget<IconButton>(find.byKey(Key(key)));
      for (var i = 0; i < 12; i++) {
        await t.tap(find.byKey(const Key('month-next')));
        await t.pumpAndSettle();
      }
      expect(find.text('Dekabr 2027'), findsOneWidget);
      expect(button('month-next').onPressed, isNull);
      for (var i = 0; i < 23; i++) {
        await t.tap(find.byKey(const Key('month-prev')));
        await t.pumpAndSettle();
      }
      expect(find.text('Ýanwar 2026'), findsOneWidget);
      expect(button('month-prev').onPressed, isNull);
      // 29 February 2028 is out of range; 2027 has 28 days in February.
      for (var i = 0; i < 13; i++) {
        await t.tap(find.byKey(const Key('month-next')));
        await t.pumpAndSettle();
      }
      expect(find.text('Fewral 2027'), findsOneWidget);
      await t.scrollUntilVisible(
        find.byKey(const Key('month-day-28')),
        300,
        scrollable: find.byType(Scrollable).last,
      );
      expect(find.byKey(const Key('month-day-29')), findsNothing);
    });

    testWidgets('a calculated place: six columns, method and asr shown', (
      t,
    ) async {
      final istanbul = cities.cities.firstWhere(
        (c) => c.name == 'Istanbul' && c.country == 'TR',
      );
      await pumpMonth(
        t,
        saved: PrayerLocationSettings(
          kind: PlaceKind.city,
          city: SavedCity.of(istanbul),
        ).toJson(),
      );
      expect(find.byKey(const Key('month-head-imsak')), findsNothing);
      expect(find.byKey(Key('month-head-${PrayerTime.ertir.name}')), findsOne);
      expect(find.text('Türkiýe Diýanet · Asr-y sany'), findsOneWidget);
      // Diyanet's own Istanbul calendar for 23 December 2026 (checked on
      // namazvakitleri.diyanet.gov.tr): imsak 06:47, öğle 13:08.
      final day = find.byKey(const Key('month-day-23'));
      expect(
        find.descendant(of: day, matching: find.text('06:47')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: day, matching: find.text('13:08')),
        findsOneWidget,
      );
    });

    testWidgets('narrow phone: seven columns fit', (t) async {
      t.view.physicalSize = const Size(320, 640);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      await pumpMonth(t);
      expect(t.takeException(), isNull);
    });
  });

  group('Dini günler', () {
    Future<void> pumpDays(WidgetTester t, DateTime now) async {
      await t.pumpWidget(
        MaterialApp(
          home: ReligiousDaysPage(loadHijri: () async => hijri, now: () => now),
        ),
      );
      await t.pumpAndSettle();
    }

    testWidgets('timeline of the year, next one marked, two years only', (
      t,
    ) async {
      await pumpDays(t, DateTime(2026, 3, 1));
      expect(find.text('2026'), findsOneWidget);
      expect(find.text('Hijri 1447 – 1448'), findsOneWidget);
      expect(find.text('Magraj gijesi'), findsOneWidget);
      expect(find.text('15 ýanwar, penşenbe'), findsOneWidget);
      expect(find.text('26 · Rejep · 1447'), findsOneWidget);
      final next = find.byKey(const Key('religious-next'));
      expect(
        find.descendant(of: next, matching: find.text('Gadyr gijesi')),
        findsOneWidget,
      );
      await t.scrollUntilVisible(
        find.text('Oraza baýramy'),
        200,
        scrollable: find.byType(Scrollable).last,
      );
      expect(find.text('20–22 mart, anna–ýekşenbe'), findsOneWidget);
      expect(find.text('1–3 · Baýram · 1447'), findsOneWidget);
      expect(find.byKey(const Key('religious-note')), findsOneWidget);

      IconButton button(String key) =>
          t.widget<IconButton>(find.byKey(Key(key)));
      expect(button('religious-prev').onPressed, isNull);
      await t.tap(find.byKey(const Key('religious-next-year')));
      await t.pumpAndSettle();
      expect(find.text('2027'), findsOneWidget);
      expect(button('religious-next-year').onPressed, isNull);
      expect(t.takeException(), isNull);
    });
  });
}
