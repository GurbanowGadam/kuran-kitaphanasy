import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kuran_kitaphanasy/main.dart';
import 'package:kuran_kitaphanasy/prayer_times/alerts/prayer_alerts.dart';
import 'package:kuran_kitaphanasy/prayer_times/alerts/prayer_alerts_controller.dart';
import 'package:kuran_kitaphanasy/prayer_times/alerts/prayer_notifier.dart';
import 'package:kuran_kitaphanasy/prayer_times/domain/hijri_calendar.dart';
import 'package:kuran_kitaphanasy/prayer_times/domain/prayer_timetable.dart';
import 'package:kuran_kitaphanasy/prayer_times/presentation/prayer_times_card.dart';
import 'package:kuran_kitaphanasy/reader/settings/reader_preferences.dart';

import 'reader_fixture.dart';

class FakeNotifier implements PrayerNotifier {
  bool allowed = true, exact = true;
  int permissionRequests = 0, exactRequests = 0;
  List<PlannedAlert> scheduled = const [];
  List<PinnedLine> pinned = const [];
  bool lastExact = false;

  @override
  Future<void> init() async {}
  @override
  Future<bool> notificationsAllowed() async => allowed;
  @override
  Future<bool> requestNotifications() async {
    permissionRequests++;
    return allowed;
  }

  @override
  Future<bool> exactAllowed() async => exact;
  @override
  Future<void> requestExact() async => exactRequests++;
  @override
  Future<void> replaceAll(
    List<PlannedAlert> alerts, {
    required bool exact,
    List<PinnedLine> pinned = const [],
  }) async {
    scheduled = alerts;
    this.pinned = pinned;
    lastExact = exact;
  }
}

class FakePreview implements AlertSoundPreview {
  final played = <AlertSound>[];
  @override
  Future<void> play(AlertSound sound) async => played.add(sound);
  @override
  Future<void> stop() async {}
}

final provinces = parsePrayerTimetable(
  jsonDecode(File('assets/namaz_wagtlary/wagtlar.json').readAsStringSync()),
);
final hijri = parseHijriCalendar(
  jsonDecode(
    File('assets/namaz_wagtlary/hijri_umalqura.json').readAsStringSync(),
  ),
);

Future<void> pumpApp(
  WidgetTester t, {
  required FakeNotifier notifier,
  MemoryReaderStore? store,
  FakePreview? preview,
}) async {
  t.view.physicalSize = const Size(1080, 2340);
  t.view.devicePixelRatio = 2.625;
  addTearDown(t.view.reset);
  await t.pumpWidget(
    QuranApp(
      data: Future.value(fixture()),
      store: store ?? MemoryReaderStore(),
      prayerNotifier: notifier,
      soundPreview: preview ?? FakePreview(),
      loadPrayerTimetable: () async => provinces,
      loadHijriCalendar: () async => hijri,
    ),
  );
  await t.pumpAndSettle();
  await t.pump(const Duration(milliseconds: 500));
  await t.pumpAndSettle();
}

Future<void> openSheet(WidgetTester t) async {
  await t.tap(find.byKey(const Key('tab-settings')));
  await t.pumpAndSettle();
  await t.tap(find.byKey(const Key('settings-prayer-alerts')));
  await t.pumpAndSettle();
}

Finder sheetScrollable() => find
    .descendant(
      of: find.byKey(const Key('prayer-alerts-sheet')),
      matching: find.byType(Scrollable),
    )
    .first;

/// Scrolls the settings sheet until [key] is built and on screen, then taps.
Future<void> tapInSheet(WidgetTester t, String key) async {
  final f = find.byKey(Key(key));
  await t.scrollUntilVisible(f, 120, scrollable: sheetScrollable());
  await t.pumpAndSettle();
  await t.tap(f);
}

Future<void> settle(WidgetTester t) async {
  // Changes are scheduled after a short debounce.
  await t.pump(const Duration(milliseconds: 500));
  await t.pumpAndSettle();
}

void main() {
  testWidgets('first start asks for permission once, then schedules', (
    t,
  ) async {
    final store = MemoryReaderStore();
    final notifier = FakeNotifier();
    await pumpApp(t, notifier: notifier, store: store);
    expect(notifier.permissionRequests, 1);
    expect(notifier.scheduled, isNotEmpty);
    expect(notifier.lastExact, isTrue);
    expect(notifier.scheduled.map((a) => a.time).toSet(), {
      PrayerTime.ertir,
      PrayerTime.oyle,
      PrayerTime.ikindi,
      PrayerTime.agsam,
      PrayerTime.yassy,
    });
    expect((await store.read(PrayerAlerts.storeKey))?['asked'], isTrue);

    // A later start does not ask again.
    await t.pumpWidget(const SizedBox());
    final again = FakeNotifier();
    await pumpApp(t, notifier: again, store: store);
    expect(again.permissionRequests, 0);
    expect(again.scheduled, isNotEmpty);
  });

  testWidgets('rows switch alerts on/off and pick sounds and minutes', (
    t,
  ) async {
    final notifier = FakeNotifier();
    final preview = FakePreview();
    await pumpApp(t, notifier: notifier, preview: preview);
    await openSheet(t);
    expect(find.byKey(const Key('prayer-alerts-sheet')), findsOneWidget);
    expect(find.byKey(const Key('alerts-permission')), findsNothing);

    // Agyz beklemek is off by default; switching it on schedules it.
    expect(notifier.scheduled.any((a) => a.time == PrayerTime.imsak), isFalse);
    await tapInSheet(t, 'alert-switch-imsak');
    await settle(t);
    expect(notifier.scheduled.any((a) => a.time == PrayerTime.imsak), isTrue);

    // Öýle: an early alert with Ses 2, 45 minutes before.
    await tapInSheet(t, 'alert-expand-oyle');
    await t.pumpAndSettle();
    expect(find.textContaining('Bu gün '), findsOneWidget);
    await tapInSheet(t, 'alert-before-oyle');
    await t.pumpAndSettle();
    expect(find.byKey(const Key('sound-picker')), findsOneWidget);
    await t.tap(find.byKey(const Key('sound-play-ses1')));
    await t.tap(find.byKey(const Key('sound-ses2')));
    await t.pumpAndSettle();
    expect(preview.played, [AlertSound.ses1, AlertSound.ses2]);
    // The picker stays open to compare sounds; close it.
    await t.tap(
      find.descendant(
        of: find.byKey(const Key('sound-picker')),
        matching: find.byTooltip('Ýap'),
      ),
    );
    await t.pumpAndSettle();
    expect(
      find.descendant(
        of: find.byKey(const Key('alert-row-oyle')),
        matching: find.text('Wagtynda we 30 minut öň'),
      ),
      findsOneWidget,
    );
    for (var i = 0; i < 3; i++) {
      await tapInSheet(t, 'alert-minutes-oyle-plus');
      await t.pump();
    }
    await settle(t);
    expect(find.text('45 min'), findsOneWidget);
    // Fridays have the Juma row instead (it failed on Thursday afternoons,
    // when tomorrow's Juma was the first Öýle alert left).
    final early = notifier.scheduled.firstWhere(
      (a) => a.time == PrayerTime.oyle && a.kind == AlertKind.before && !a.juma,
    );
    expect(early.sound, AlertSound.ses2);
    expect(early.body, startsWith('45 minut galdy'));

    // Turning the row off removes both Öýle alerts (Juma on Fridays is
    // its own row and stays).
    await tapInSheet(t, 'alert-switch-oyle');
    await settle(t);
    expect(
      notifier.scheduled.any((a) => a.time == PrayerTime.oyle && !a.juma),
      isFalse,
    );
  });

  testWidgets('Juma namazy is its own row, like the prayers', (t) async {
    final store = MemoryReaderStore();
    final notifier = FakeNotifier();
    await pumpApp(t, notifier: notifier, store: store);
    await openSheet(t);
    expect(notifier.scheduled.where((a) => a.juma), isNotEmpty);

    // Same controls as the other rows: open, early minutes, switch.
    await tapInSheet(t, 'alert-expand-juma');
    expect(find.text('Juma namazy'), findsWidgets);
    await t.pumpAndSettle();
    expect(find.byKey(const Key('alert-today-juma')), findsOneWidget);
    expect(
      t.widget<Text>(find.byKey(const Key('alert-today-juma'))).data,
      matches(RegExp(r'^(Bu gün|Indiki Anna) \d\d:\d\d · öňünden ')),
    );
    await tapInSheet(t, 'alert-minutes-juma-plus');
    await settle(t);
    expect(find.text('35 min'), findsOneWidget);
    await tapInSheet(t, 'alert-switch-juma');
    await settle(t);

    final saved = PrayerAlertSettings.fromJson(
      await store.read(PrayerAlerts.storeKey),
    );
    expect(saved.juma.enabled, isFalse);
    expect(saved.juma.beforeMinutes, 35);
    expect(notifier.scheduled.where((a) => a.juma), isEmpty);
    // Friday noon is silent; Öýle on other days still comes.
    for (final a in notifier.scheduled) {
      if (turkmenistanNow(a.at).weekday == DateTime.friday) {
        expect(a.time, isNot(PrayerTime.oyle));
      }
    }
    expect(notifier.scheduled.any((a) => a.time == PrayerTime.oyle), isTrue);
  });

  testWidgets('pinned "next time" line can be switched on and off', (t) async {
    final store = MemoryReaderStore();
    final notifier = FakeNotifier();
    await pumpApp(t, notifier: notifier, store: store);
    expect(notifier.pinned, isEmpty);
    await openSheet(t);
    await t.tap(find.byKey(const Key('alerts-pinned')));
    await settle(t);
    expect(notifier.pinned, isNotEmpty);
    expect(notifier.pinned.first.start, isNull);
    expect(notifier.pinned.first.title, matches(RegExp(r'^\D+ \d\d:\d\d$')));
    expect(
      PrayerAlertSettings.fromJson(await store.read(PrayerAlerts.storeKey))
          .pinned,
      isTrue,
    );
    await t.tap(find.byKey(const Key('alerts-pinned')));
    await settle(t);
    expect(notifier.pinned, isEmpty);
  });

  testWidgets('missing permissions show Türkmen banners with actions', (
    t,
  ) async {
    final notifier = FakeNotifier()..allowed = false;
    await pumpApp(t, notifier: notifier);
    await openSheet(t);
    expect(find.byKey(const Key('alerts-permission')), findsOneWidget);
    await t.tap(
      find.descendant(
        of: find.byKey(const Key('alerts-permission')),
        matching: find.text('Rugsat ber'),
      ),
    );
    await t.pumpAndSettle();
    expect(notifier.permissionRequests, 2);

    notifier
      ..allowed = true
      ..exact = false;
    await t.tap(
      find.descendant(
        of: find.byKey(const Key('alerts-permission')),
        matching: find.text('Rugsat ber'),
      ),
    );
    await t.pumpAndSettle();
    expect(find.byKey(const Key('alerts-exact')), findsOneWidget);
    expect(notifier.lastExact, isFalse);
    await t.tap(
      find.descendant(
        of: find.byKey(const Key('alerts-exact')),
        matching: find.text('Rugsat ber'),
      ),
    );
    await t.pumpAndSettle();
    expect(notifier.exactRequests, 1);
  });

  testWidgets('the prayer card one settings button holds the place and '
      'the alerts; province change reschedules', (t) async {
    final store = MemoryReaderStore();
    await store.write(PrayerTimesCard.storeKey, {
      'version': 1,
      'province': 'ag',
      'expanded': true,
    });
    final notifier = FakeNotifier();
    await pumpApp(t, notifier: notifier, store: store);
    expect(notifier.scheduled.first.body, contains('Ahal welaýaty'));

    await t.tap(find.byKey(const Key('prayer-pick-province')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('prayer-province-bn')));
    await t.pumpAndSettle();
    expect(notifier.scheduled.first.body, contains('Balkan welaýaty'));

    // No separate bell any more (owner 2026-12-23).
    expect(find.byKey(const Key('prayer-alerts')), findsNothing);
    await t.tap(find.byKey(const Key('prayer-pick-province')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('tab-alerts')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('prayer-alerts-sheet')), findsOneWidget);
    expect(find.textContaining('Balkan welaýaty'), findsOneWidget);
  });

  testWidgets('last lines stay above the phone navigation bar', (t) async {
    await pumpApp(t, notifier: FakeNotifier());
    t.view.padding = const FakeViewPadding(bottom: 48 * 2.625);
    t.view.viewPadding = const FakeViewPadding(bottom: 48 * 2.625);
    addTearDown(t.view.resetPadding);
    addTearDown(t.view.resetViewPadding);
    await t.pumpAndSettle();
    await openSheet(t);
    final screen = t.view.physicalSize.height / t.view.devicePixelRatio;
    final footer = find.byKey(const Key('alerts-footer'));
    await t.scrollUntilVisible(footer, 300, scrollable: sheetScrollable());
    // Scroll to the very end: the footer must end above the bar.
    await t.drag(sheetScrollable(), const Offset(0, -2000));
    await t.pumpAndSettle();
    expect(t.getBottomLeft(footer).dy, lessThanOrEqualTo(screen - 48));

    await tapInSheet(t, 'alert-expand-ertir');
    await t.pumpAndSettle();
    await tapInSheet(t, 'alert-at-ertir');
    await t.pumpAndSettle();
    final picker = find
        .descendant(
          of: find.byKey(const Key('sound-picker')),
          matching: find.byType(Scrollable),
        )
        .first;
    await t.drag(picker, const Offset(0, -2000));
    await t.pumpAndSettle();
    expect(
      t.getBottomLeft(find.byKey(const Key('sound-ses3'))).dy,
      lessThanOrEqualTo(screen - 48),
    );
  });

  testWidgets('sheet fits a small phone with large text', (t) async {
    final notifier = FakeNotifier()..exact = false;
    await pumpApp(t, notifier: notifier);
    t.view.physicalSize = const Size(320, 640);
    t.view.devicePixelRatio = 1;
    t.platformDispatcher.textScaleFactorTestValue = 1.3;
    addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
    await t.pumpAndSettle();
    await openSheet(t);
    await tapInSheet(t, 'alert-expand-ertir');
    await t.pumpAndSettle();
    await tapInSheet(t, 'alert-before-ertir');
    await t.pumpAndSettle();
    expect(find.byKey(const Key('sound-picker')), findsOneWidget);
    expect(t.takeException(), isNull);
  });
}
