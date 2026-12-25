import 'dart:convert';
import 'dart:io';
import 'dart:ui' show Tristate;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kuran_kitaphanasy/library.dart';
import 'package:kuran_kitaphanasy/main.dart';
import 'package:kuran_kitaphanasy/prayer_times/domain/hijri_calendar.dart';
import 'package:kuran_kitaphanasy/prayer_times/domain/prayer_timetable.dart';
import 'package:kuran_kitaphanasy/prayer_times/presentation/prayer_times_card.dart';
import 'package:kuran_kitaphanasy/reader/settings/reader_preferences.dart';

import 'reader_fixture.dart';

Map<String, dynamic> bundled() =>
    jsonDecode(File('assets/namaz_wagtlary/wagtlar.json').readAsStringSync());

/// Türkmenistan wall time [h]:[m] on 2026-11-29, as a UTC instant.
DateTime tm(int h, int m, {int day = 29, int month = 11}) =>
    DateTime.utc(2026, month, day, h, m).subtract(turkmenistanOffset);

Map<String, dynamic> bundledHijri() => jsonDecode(
  File('assets/namaz_wagtlary/hijri_umalqura.json').readAsStringSync(),
);

void main() {
  final provinces = parsePrayerTimetable(bundled());
  final hijri = parseHijriCalendar(bundledHijri());
  final ahal = provinces.firstWhere((p) => p.id == 'ag');

  group('timetable', () {
    test('bundles Aşgabat (Ahal times) and five provinces, 366 days', () {
      expect(provinces.map((p) => p.name), [
        'Aşgabat şäheri',
        'Ahal welaýaty',
        'Balkan welaýaty',
        'Daşoguz welaýaty',
        'Lebap welaýaty',
        'Mary welaýaty',
      ]);
      expect(provinces.every((p) => p.days.length == 366), isTrue);
      final asgabat = provinces.firstWhere((p) => p.id == 'as');
      final ahal = provinces.firstWhere((p) => p.id == 'ag');
      expect(asgabat.days, ahal.days);
    });

    test('fails closed on a missing day, a bad time or wrong order', () {
      Map<String, dynamic> broken(void Function(List days) change) {
        final json = bundled();
        change(json['provinces'][0]['days'] as List);
        return json;
      }

      for (final json in [
        broken((d) => d.removeLast()),
        broken((d) => d[3][2] = '7:40'),
        broken((d) => d[3] = [...d[3].reversed]),
        {...bundled(), 'timeZone': 'UTC'},
      ]) {
        expect(() => parsePrayerTimetable(json), throwsFormatException);
      }
    });

    test('reads Türkmenistan time whatever the phone zone is', () {
      final wall = turkmenistanNow(tm(20, 19));
      expect((wall.hour, wall.minute, wall.day), (20, 19, 29));
      expect(wall.isUtc, isTrue);
    });

    test('next time rolls over to tomorrow and leap day is kept', () {
      final row = ahal.days[333]; // 29 Nov in the leap-year index
      expect(clockText(ahal.timesOn(turkmenistanNow(tm(12, 0)))[0]), '06:11');
      expect(row.first, 6 * 60 + 11);

      var day = prayerDay(ahal, turkmenistanNow(tm(20, 19)));
      expect(day.current, PrayerTime.yassy);
      expect(day.next.time, PrayerTime.imsak);
      expect(day.next.at.day, 30);
      expect(clockText(day.next.at), '06:12');

      day = prayerDay(ahal, turkmenistanNow(tm(3, 0)));
      expect(day.current, PrayerTime.yassy);
      expect(day.next.time, PrayerTime.imsak);
      expect(day.next.at.day, 29);

      day = prayerDay(ahal, turkmenistanNow(tm(13, 0)));
      expect(day.current, PrayerTime.gunDogyar);
      day = prayerDay(ahal, turkmenistanNow(tm(14, 0)));
      expect(day.current, PrayerTime.oyle);
      expect(day.next.time, PrayerTime.ikindi);

      // 2027 is not a leap year: 28 Feb is followed by 1 Mar.
      final feb = turkmenistanNow(
        tm(23, 0, day: 28, month: 2).add(const Duration(days: 365)),
      );
      expect(prayerDay(ahal, feb).next.at.month, 3);
    });

    test('countdown text', () {
      expect(countdownText(562), '9 sag 22 min');
      expect(countdownText(45), '45 min');
      final wall = DateTime.utc(2026, 1, 1, 10, 0, 30);
      expect(minutesUntil(wall, DateTime.utc(2026, 1, 1, 10, 1)), 1);
      expect(dateText(DateTime.utc(2026, 11, 29)), '29 noýabr 2026');
    });
  });

  group('hijri (Umm al-Qura)', () {
    test('matches known month starts and holidays', () {
      const known = {
        '2026-11-29': (1448, 6, 19), // owner's design sample
        '2022-04-02': (1443, 9, 1),
        '2022-05-02': (1443, 10, 1),
        '2022-07-09': (1443, 12, 10),
        '2023-03-23': (1444, 9, 1),
        '2023-04-21': (1444, 10, 1),
        '2023-06-28': (1444, 12, 10),
        '2024-03-11': (1445, 9, 1),
        '2024-04-10': (1445, 10, 1),
        '2024-06-16': (1445, 12, 10),
        '2024-07-07': (1446, 1, 1),
        '2025-03-01': (1446, 9, 1),
        '2025-03-30': (1446, 10, 1),
        '2025-06-06': (1446, 12, 10),
        '2025-06-26': (1447, 1, 1),
        '2026-03-20': (1447, 10, 1),
      };
      known.forEach((day, want) {
        final h = hijri.dateOf(DateTime.parse('${day}T12:00:00Z'))!;
        expect((h.year, h.month, h.day), want, reason: day);
      });
      expect(
        '${hijri.dateOf(DateTime.utc(2026, 11, 29))}',
        '19 · 4 Tirkeşik 4 · 1448',
      );
    });

    test('no date outside the table, and a broken table fails', () {
      expect(hijri.dateOf(DateTime.utc(2018, 9, 10)), isNull);
      expect(hijri.dateOf(DateTime.utc(2018, 9, 11))!.day, 1);
      expect(hijri.dateOf(DateTime.utc(2090)), isNull);
      for (final json in [
        {...bundledHijri(), 'calendar': 'islamic-civil'},
        {...bundledHijri(), 'monthLengths': '0101'},
        {...bundledHijri(), 'monthLengths': '012101010101'},
        {...bundledHijri(), 'firstMonthStart': 'dün'},
      ]) {
        expect(() => parseHijriCalendar(json), throwsFormatException);
      }
    });
  });

  Future<MemoryReaderStore> pumpCard(
    WidgetTester t, {
    MemoryReaderStore? store,
    Future<List<PrayerProvince>> Function()? load,
    DateTime? now,
  }) async {
    store ??= MemoryReaderStore();
    await t.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: PrayerTimesCard(
              store: store,
              load: load ?? () async => provinces,
              loadHijri: () async => hijri,
              now: () => now ?? tm(20, 19),
            ),
          ),
        ),
      ),
    );
    await t.pumpAndSettle();
    return store;
  }

  String textOf(WidgetTester t, String key) =>
      t.widget<Text>(find.byKey(Key(key))).textSpan!.toPlainText();

  testWidgets('collapsed card shows the next time and countdown', (t) async {
    await pumpCard(t);
    expect(textOf(t, 'prayer-next'), 'Agyz beklemek  06:12'); // tomorrow
    expect(find.byKey(const Key('prayer-details')), findsNothing);
    final now = turkmenistanNow(tm(20, 19));
    final left = minutesUntil(now, prayerDay(ahal, now).next.at);
    expect(textOf(t, 'prayer-countdown'), countdownText(left));
  });

  testWidgets('countdown turns at the minute; asleep in the background', (
    t,
  ) async {
    var clock = tm(14, 0).add(const Duration(seconds: 30));
    await t.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: PrayerTimesCard(
            store: MemoryReaderStore(),
            load: () async => provinces,
            loadHijri: () async => hijri,
            now: () => clock,
          ),
        ),
      ),
    );
    await t.pumpAndSettle();
    String left() => countdownText(
      minutesUntil(
        turkmenistanNow(clock),
        prayerDay(ahal, turkmenistanNow(clock)).next.at,
      ),
    );
    Future<void> live(Duration d) async {
      // Real time: the clock and the timers move together, second by second.
      for (var i = 0; i < d.inSeconds; i++) {
        clock = clock.add(const Duration(seconds: 1));
        await t.pump(const Duration(seconds: 1));
      }
    }

    final first = textOf(t, 'prayer-countdown');
    expect(first, left());
    // The minute turns 30 s later: shown within a second, not up to 20 s late.
    await live(const Duration(seconds: 31));
    expect(textOf(t, 'prayer-countdown'), isNot(first));
    expect(textOf(t, 'prayer-countdown'), left());

    // Back from the background (the clock moved, no timer ran): current at
    // once, not at the next tick.
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    clock = clock.add(const Duration(minutes: 5));
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await t.pump();
    expect(textOf(t, 'prayer-countdown'), left());
  });

  testWidgets('expands to all seven times and remembers province', (t) async {
    final store = await pumpCard(t, now: tm(14, 0));
    await t.tap(find.byKey(const Key('prayer-toggle')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('prayer-details')), findsOneWidget);
    expect(find.text('Ahal welaýaty'), findsOneWidget);
    expect(find.text('29 noýabr 2026'), findsOneWidget);
    expect(find.text('19 · 4 Tirkeşik 4 · 1448'), findsOneWidget);
    for (final p in PrayerTime.values) {
      expect(find.byKey(Key('prayer-time-${p.name}')), findsOneWidget);
    }
    expect(
      t
          .getSemantics(find.bySemanticsLabel('Öýle 13:30'))
          .getSemanticsData()
          .flagsCollection
          .isSelected,
      Tristate.isTrue,
    );
    // Owner's sample 2026-12-25: short labels, Häzir/Indiki, a legend.
    String cellText(PrayerTime p) => t
        .widgetList<Text>(
          find.descendant(
            of: find.byKey(Key('prayer-time-${p.name}')),
            matching: find.byType(Text),
          ),
        )
        .first
        .data!;
    expect(cellText(PrayerTime.imsak), 'Agyz');
    expect(cellText(PrayerTime.ertir), 'Ertir');
    expect(cellText(PrayerTime.gunDogyar), 'Gün');
    expect(
      find.descendant(
        of: find.byKey(const Key('prayer-time-oyle')),
        matching: find.byKey(const Key('prayer-now-marker')),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byKey(const Key('prayer-time-ikindi')),
        matching: find.byKey(const Key('prayer-next-marker')),
      ),
      findsOneWidget,
    );
    expect(find.text('Häzir'), findsOneWidget);
    expect(find.text('Indiki'), findsOneWidget);
    expect(find.text('Agyz: Agyz beklemek · Gün: Gün dogýar'), findsOneWidget);
    // The legend starts at the left edge with the times, not centred.
    expect(
      t.getTopLeft(find.byKey(const Key('prayer-legend'))).dx,
      lessThan(
        t.getTopLeft(find.byKey(const Key('prayer-time-imsak'))).dx + 16,
      ),
    );

    await t.tap(find.byKey(const Key('prayer-pick-province')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('prayer-province-bn')));
    await t.pumpAndSettle();
    expect(find.text('Balkan welaýaty'), findsOneWidget);
    expect(find.bySemanticsLabel('Öýle 13:40'), findsOneWidget);
    expect(
      await store.read(PrayerTimesCard.storeKey),
      allOf(
        containsPair('version', 2),
        containsPair('kind', 'province'),
        containsPair('province', 'bn'),
        containsPair('expanded', true),
      ),
    );

    // A new card restores both the province and the open state.
    await t.pumpWidget(const SizedBox());
    await pumpCard(t, store: store, now: tm(14, 0));
    expect(find.text('Balkan welaýaty'), findsOneWidget);
  });

  testWidgets('seven times fit a narrow phone without overflow', (t) async {
    t.view.physicalSize = const Size(320, 640);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final store = MemoryReaderStore();
    await store.write(PrayerTimesCard.storeKey, {
      'version': 1,
      'province': 'ag',
      'expanded': true,
    });
    await pumpCard(t, store: store);
    expect(find.byKey(const Key('prayer-details')), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets('neighbouring times are clearly apart, with separators', (
    t,
  ) async {
    for (final width in [320.0, 411.0]) {
      t.view.physicalSize = Size(width, 800);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      final store = MemoryReaderStore();
      await store.write(PrayerTimesCard.storeKey, {
        'version': 1,
        'province': 'ag',
        'expanded': true,
      });
      await pumpCard(t, store: store);
      expect(
        find.byKey(const Key('prayer-time-divider')),
        findsNWidgets(PrayerTime.values.length - 1),
      );
      final rects = [
        for (final p in PrayerTime.values)
          t.getRect(
            find.descendant(
              of: find.byKey(Key('prayer-time-${p.name}')),
              matching: find.textContaining(':'),
            ),
          ),
      ];
      for (var i = 1; i < rects.length; i++) {
        expect(
          rects[i].left - rects[i - 1].right,
          greaterThanOrEqualTo(8),
          reason: 'gap before ${PrayerTime.values[i].label} at $width',
        );
      }
      await t.pumpWidget(const SizedBox());
    }
  });

  testWidgets('load failure shows a Türkmen retry', (t) async {
    var calls = 0;
    await pumpCard(
      t,
      load: () async {
        if (calls++ == 0) throw const FormatException('bad');
        return provinces;
      },
    );
    expect(find.text('Namaz wagtlary açylmady.'), findsOneWidget);
    await t.tap(find.byKey(const Key('prayer-retry')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('prayer-next')), findsOneWidget);
  });

  testWidgets('library shows the card above Kurany Kerim, no welcome', (
    t,
  ) async {
    await t.pumpWidget(
      MaterialApp(
        home: LibraryPage(
          dark: false,
          openBook: (_) {},
          prayerTimes: PrayerTimesCard(
            store: MemoryReaderStore(),
            load: () async => provinces,
            loadHijri: () async => hijri,
          ),
        ),
      ),
    );
    await t.pumpAndSettle();
    expect(find.text('Okamaga hoş geldiňiz.'), findsNothing);
    expect(
      t.getBottomLeft(find.byKey(const Key('prayer-card'))).dy,
      lessThan(t.getTopLeft(find.byKey(const Key('book-quran'))).dy),
    );
  });

  testWidgets('app home places the prayer card on Kitaphana', (t) async {
    await t.pumpWidget(QuranApp(data: Future.value(fixture())));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('prayer-card')), findsOneWidget);
  });
}
