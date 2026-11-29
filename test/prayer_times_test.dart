import 'dart:convert';
import 'dart:io';
import 'dart:ui' show Tristate;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kuran_kitaphanasy/library.dart';
import 'package:kuran_kitaphanasy/main.dart';
import 'package:kuran_kitaphanasy/prayer_times/domain/prayer_timetable.dart';
import 'package:kuran_kitaphanasy/prayer_times/presentation/prayer_times_card.dart';
import 'package:kuran_kitaphanasy/reader/settings/reader_preferences.dart';

import 'reader_fixture.dart';

Map<String, dynamic> bundled() =>
    jsonDecode(File('assets/namaz_wagtlary/wagtlar.json').readAsStringSync());

/// Türkmenistan wall time [h]:[m] on 2026-11-29, as a UTC instant.
DateTime tm(int h, int m, {int day = 29, int month = 11}) =>
    DateTime.utc(2026, month, day, h, m).subtract(turkmenistanOffset);

void main() {
  final provinces = parsePrayerTimetable(bundled());
  final ahal = provinces.first;

  group('timetable', () {
    test('bundles the five provinces with 366 days each', () {
      expect(provinces.map((p) => p.name), [
        'Ahal',
        'Balkan',
        'Daşoguz',
        'Lebap',
        'Mary',
      ]);
      expect(provinces.every((p) => p.days.length == 366), isTrue);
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
      expect(dateText(DateTime.utc(2026, 11, 29)), '29 noýabr 2026, Ýekşenbe');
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
    expect(textOf(t, 'prayer-next'), 'Imsak  06:12'); // tomorrow
    expect(find.byKey(const Key('prayer-details')), findsNothing);
    final now = turkmenistanNow(tm(20, 19));
    final left = minutesUntil(now, prayerDay(ahal, now).next.at);
    expect(textOf(t, 'prayer-countdown'), countdownText(left));
  });

  testWidgets('expands to all seven times and remembers province', (t) async {
    final store = await pumpCard(t, now: tm(14, 0));
    await t.tap(find.byKey(const Key('prayer-toggle')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('prayer-details')), findsOneWidget);
    expect(find.text('Ahal welaýaty'), findsOneWidget);
    expect(find.text('29 noýabr 2026, Ýekşenbe'), findsOneWidget);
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

    await t.tap(find.byKey(const Key('prayer-pick-province')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('prayer-province-bn')));
    await t.pumpAndSettle();
    expect(find.text('Balkan welaýaty'), findsOneWidget);
    expect(find.bySemanticsLabel('Öýle 13:40'), findsOneWidget);
    expect(await store.read(PrayerTimesCard.storeKey), {
      'version': 1,
      'province': 'bn',
      'expanded': true,
    });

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
