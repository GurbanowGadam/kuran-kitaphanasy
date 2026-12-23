import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kuran_kitaphanasy/prayer_times/alerts/prayer_alerts.dart';
import 'package:kuran_kitaphanasy/prayer_times/alerts/prayer_notifier.dart';
import 'package:kuran_kitaphanasy/prayer_times/domain/prayer_place.dart';
import 'package:kuran_kitaphanasy/prayer_times/domain/prayer_timetable.dart';

void main() {
  final provinces = parsePrayerTimetable(
    jsonDecode(File('assets/namaz_wagtlary/wagtlar.json').readAsStringSync()),
  );
  final ag = provinces.firstWhere((p) => p.id == 'ag');

  /// Türkmenistan wall time as a UTC instant.
  DateTime tm(int month, int day, int h, int m) =>
      DateTime.utc(2026, month, day, h, m).subtract(turkmenistanOffset);

  test(
    'defaults: the five prayers at their time and 30 min before, system sound',
    () {
      const s = PrayerAlertSettings();
      for (final p in PrayerTime.values) {
        final a = s.of(p);
        final prayer = p != PrayerTime.imsak && p != PrayerTime.gunDogyar;
        expect(a.enabled, prayer, reason: p.label);
        expect(a.atSound, AlertSound.system);
        expect(a.beforeSound, AlertSound.system);
        expect(a.beforeMinutes, 30);
      }
      // Juma: its own row, on, like the prayers.
      expect(s.juma.enabled, isTrue);
      expect(s.juma.atSound, AlertSound.system);
      expect(s.juma.beforeSound, AlertSound.system);
      expect(s.juma.beforeMinutes, 30);
    },
  );

  test('plan lists future alerts only, at the Türkmenistan instant', () {
    // Sunday 29 Nov 2026, 14:00 in Türkmenistan.
    final plan = planPrayerAlerts(
      place: ag.place,
      settings: const PrayerAlertSettings(),
      now: tm(11, 29, 14, 0),
      days: 1,
    );
    // Each prayer: 30 minutes before, then at its time.
    expect(plan.map((a) => (a.time, a.kind)), [
      (PrayerTime.ikindi, AlertKind.before),
      (PrayerTime.ikindi, AlertKind.at),
      (PrayerTime.agsam, AlertKind.before),
      (PrayerTime.agsam, AlertKind.at),
      (PrayerTime.yassy, AlertKind.before),
      (PrayerTime.yassy, AlertKind.at),
    ]);
    expect(plan.first.at, tm(11, 29, 15, 50));
    expect(plan.first.body, '30 minut galdy · Ahal welaýaty');
    expect(plan.first.sound, AlertSound.system);
    final ikindi = plan[1];
    expect(ikindi.at, tm(11, 29, 16, 20));
    expect(ikindi.at.isUtc, isTrue);
    expect(ikindi.title, 'Ikindi 16:20');
    expect(ikindi.body, 'Wagt girdi · Ahal welaýaty');
    expect(ikindi.sound, AlertSound.system);
  });

  test('before-time alerts, sounds and the summary line', () {
    var s = const PrayerAlertSettings();
    s = s.update(
      PrayerTime.oyle,
      s
          .of(PrayerTime.oyle)
          .copyWith(
            beforeSound: AlertSound.ses2,
            beforeMinutes: 45,
            atSound: AlertSound.ses1,
          ),
    );
    final plan = planPrayerAlerts(
      place: ag.place,
      settings: s,
      now: tm(11, 29, 6, 0),
      days: 1,
    ).where((a) => a.time == PrayerTime.oyle).toList();
    expect(plan.map((a) => a.at), [tm(11, 29, 12, 45), tm(11, 29, 13, 30)]);
    expect(plan.first.body, '45 minut galdy · Ahal welaýaty');
    expect(plan.first.sound, AlertSound.ses2);
    expect(plan.last.sound, AlertSound.ses1);
    expect(alertSummary(s.of(PrayerTime.oyle)), 'Wagtynda we 45 minut öň');
    expect(alertSummary(const PrayerAlert()), 'Wagtynda we 30 minut öň');
    expect(
      alertSummary(const PrayerAlert(beforeSound: AlertSound.off)),
      'Wagtynda',
    );
    expect(alertSummary(const PrayerAlert(enabled: false)), 'Öçük');
    expect(
      alertSummary(
        const PrayerAlert(
          atSound: AlertSound.off,
          beforeSound: AlertSound.system,
        ),
      ),
      'Diňe 30 minut öň',
    );
  });

  test('Friday: Juma alerts take the place of Öýle', () {
    // 4 Dec 2026 is a Friday.
    final now = tm(12, 4, 6, 0);
    expect(DateTime.utc(2026, 12, 4).weekday, DateTime.friday);
    var s = const PrayerAlertSettings();
    s = s.copyWith(juma: s.juma.copyWith(beforeMinutes: 60));
    var noon = planPrayerAlerts(
      place: ag.place,
      settings: s,
      now: now,
      days: 1,
    ).where((a) => a.time == PrayerTime.oyle).toList();
    expect(noon.map((a) => (a.kind, a.juma)), [
      (AlertKind.before, true),
      (AlertKind.at, true),
    ]);
    expect(noon.first.at, tm(12, 4, 12, 30));
    expect(noon.first.title, 'Juma namazy 13:30');
    expect(noon.first.body, '60 minut galdy · Ahal welaýaty');
    expect(noon.last.body, 'Wagt girdi · Ahal welaýaty');

    // Öýle's own settings do not apply on Friday; Juma off = silence.
    s = s.update(
      PrayerTime.oyle,
      s.of(PrayerTime.oyle).copyWith(atSound: AlertSound.ses3),
    );
    s = s.copyWith(juma: s.juma.copyWith(enabled: false));
    noon = planPrayerAlerts(
      place: ag.place,
      settings: s,
      now: now,
      days: 1,
    ).where((a) => a.time == PrayerTime.oyle).toList();
    expect(noon, isEmpty);

    // Other days keep Öýle, and Juma never appears.
    final thursday = planPrayerAlerts(
      place: ag.place,
      settings: s.copyWith(juma: const PrayerAlert()),
      now: tm(12, 3, 6, 0),
      days: 1,
    );
    expect(thursday.any((a) => a.juma), isFalse);
    expect(
      thursday.where((a) => a.time == PrayerTime.oyle).map((a) => a.sound),
      contains(AlertSound.ses3),
    );
  });

  test('next Friday for the Juma row', () {
    expect(
      nextFriday(DateTime.utc(2026, 11, 30, 9)),
      DateTime.utc(2026, 12, 4),
    );
    expect(
      nextFriday(DateTime.utc(2026, 12, 4, 23)),
      DateTime.utc(2026, 12, 4),
    );
  });

  test('off switches and the "off" sound produce nothing', () {
    var s = const PrayerAlertSettings();
    for (final p in PrayerTime.values) {
      s = s.update(p, s.of(p).copyWith(enabled: false));
    }
    s = s.copyWith(juma: const PrayerAlert(enabled: false));
    expect(
      planPrayerAlerts(place: ag.place, settings: s, now: tm(11, 29, 0, 0)),
      isEmpty,
    );
    s = const PrayerAlertSettings();
    s = s.update(
      PrayerTime.ertir,
      s
          .of(PrayerTime.ertir)
          .copyWith(atSound: AlertSound.off, beforeSound: AlertSound.off),
    );
    expect(
      planPrayerAlerts(
        place: ag.place,
        settings: s,
        now: tm(11, 29, 0, 0),
        days: 1,
      ).where((a) => a.time == PrayerTime.ertir),
      isEmpty,
    );
  });

  test('14 days by default, unique ids, sorted, within Android limits', () {
    var s = const PrayerAlertSettings();
    for (final p in PrayerTime.values) {
      s = s.update(
        p,
        s.of(p).copyWith(enabled: true, beforeSound: AlertSound.ses3),
      );
    }
    final plan = planPrayerAlerts(
      place: ag.place,
      settings: s,
      now: tm(11, 29, 0, 0),
    );
    expect(plan.length, lessThanOrEqualTo(14 * 14 + 2));
    expect(plan.map((a) => a.id).toSet().length, plan.length);
    expect(plan.every((a) => a.id >= 0 && a.id < 1 << 31), isTrue);
    for (var i = 1; i < plan.length; i++) {
      expect(plan[i].at.isBefore(plan[i - 1].at), isFalse);
    }
    expect(plan.last.at.difference(tm(11, 29, 0, 0)).inDays, lessThan(14));
  });

  test('settings json round trip; damage falls back field by field', () {
    var s = const PrayerAlertSettings().copyWith(
      juma: const PrayerAlert(
        enabled: false,
        atSound: AlertSound.ses1,
        beforeMinutes: 90,
      ),
      asked: true,
    );
    s = s.update(
      PrayerTime.agsam,
      const PrayerAlert(
        enabled: true,
        atSound: AlertSound.ses2,
        beforeSound: AlertSound.silent,
        beforeMinutes: 15,
      ),
    );
    expect(PrayerAlertSettings.fromJson(s.toJson()).toJson(), s.toJson());
    for (final bad in [
      null,
      'x',
      {'version': 9},
    ]) {
      expect(
        PrayerAlertSettings.fromJson(bad).toJson(),
        const PrayerAlertSettings().toJson(),
      );
    }
    final partly = PrayerAlertSettings.fromJson({
      'version': 1,
      'alerts': {
        'oyle': {
          'enabled': false,
          'at': 'loud',
          'before': 'ses2',
          'minutes': 999,
        },
      },
      'fridayMinutes': -5,
    });
    final oyle = partly.of(PrayerTime.oyle);
    expect(oyle.enabled, isFalse);
    expect(oyle.atSound, AlertSound.system);
    expect(oyle.beforeSound, AlertSound.ses2);
    expect(oyle.beforeMinutes, 30);
    expect(partly.juma.beforeMinutes, 30);
    expect(partly.of(PrayerTime.agsam).enabled, isTrue);
  });

  test(
    'older saves get the new default early alert on untouched rows only',
    () {
      final old = PrayerAlertSettings.fromJson({
        'version': 1,
        'alerts': {
          // Untouched old default: gains the 30-minute early alert.
          'oyle': {
            'enabled': true,
            'at': 'system',
            'before': 'off',
            'minutes': 30,
          },
          // Changed by the user: kept as it was.
          'agsam': {
            'enabled': true,
            'at': 'ses3',
            'before': 'off',
            'minutes': 30,
          },
          'imsak': {
            'enabled': false,
            'at': 'system',
            'before': 'off',
            'minutes': 30,
          },
        },
        'asked': true,
      });
      expect(old.of(PrayerTime.oyle).beforeSound, AlertSound.system);
      expect(old.of(PrayerTime.agsam).beforeSound, AlertSound.off);
      expect(old.of(PrayerTime.agsam).atSound, AlertSound.ses3);
      expect(old.of(PrayerTime.imsak).enabled, isFalse);
      expect(old.asked, isTrue);
      expect(old.toJson()['version'], 3);
    },
  );

  test('three bundled sounds; removed Ses 4–5 fall back to the system', () {
    expect(AlertSound.short, [
      AlertSound.ses1,
      AlertSound.ses2,
      AlertSound.ses3,
    ]);
    for (final s in AlertSound.short) {
      expect(
        File('android/app/src/main/res/raw/${s.file}.wav').existsSync(),
        isTrue,
      );
      // The preview path changes with the sounds: just_audio keeps a copy of
      // every asset it played under its path and never refreshes it.
      expect(s.previewAsset, 'assets/sounds/v2/${s.file}.wav');
      expect(File(s.previewAsset!).existsSync(), isTrue);
    }
    expect(AlertSound.system.previewAsset, isNull);
    expect(Directory('assets/sounds').listSync().whereType<File>(), isEmpty);
    final old = PrayerAlertSettings.fromJson({
      'version': 3,
      'alerts': {
        'oyle': {
          'enabled': true,
          'at': 'ses5',
          'before': 'ses4',
          'minutes': 20,
        },
        'agsam': {
          'enabled': true,
          'at': 'ses2',
          'before': 'off',
          'minutes': 30,
        },
      },
    });
    expect(old.of(PrayerTime.oyle).atSound, AlertSound.system);
    expect(old.of(PrayerTime.oyle).beforeSound, AlertSound.system);
    expect(old.of(PrayerTime.oyle).beforeMinutes, 20);
    expect(old.of(PrayerTime.agsam).atSound, AlertSound.ses2);
    // New sounds need new Android channels (a channel's sound is cached).
    expect(
      LocalPrayerNotifier.channelId(AlertSound.ses1),
      'namaz_wagty_ses1_v2',
    );
    expect(
      LocalPrayerNotifier.channelId(AlertSound.system),
      'namaz_wagty_system',
    );
    expect(LocalPrayerNotifier.retiredChannels, [
      for (var n = 1; n <= 5; n++) 'namaz_wagty_ses$n',
    ]);
  });

  test('older Friday switches become the Juma row', () {
    final quiet = PrayerAlertSettings.fromJson({
      'version': 2,
      'fridaySkipNoon': true,
      'fridayReminder': false,
      'fridayMinutes': 45,
    });
    expect(quiet.juma.enabled, isFalse);
    final reminder = PrayerAlertSettings.fromJson({
      'version': 2,
      'fridaySkipNoon': false,
      'fridayReminder': true,
      'fridayMinutes': 60,
    });
    expect(reminder.juma.enabled, isTrue);
    expect(reminder.juma.beforeMinutes, 60);
    expect(reminder.toJson()['version'], 3);
    expect(reminder.toJson().containsKey('fridaySkipNoon'), isFalse);
  });

  group('pinned "next time" line', () {
    test('off by default; saved like the other settings', () {
      expect(const PrayerAlertSettings().pinned, isFalse);
      final on = const PrayerAlertSettings().copyWith(pinned: true);
      expect(PrayerAlertSettings.fromJson(on.toJson()).pinned, isTrue);
    });

    test('nothing planned while off', () {
      expect(
        planPinned(
          place: ag.place,
          settings: const PrayerAlertSettings(),
          now: tm(11, 29, 14, 0),
        ),
        isEmpty,
      );
    });

    test('shows the next time now, then switches at every time', () {
      final s = const PrayerAlertSettings().copyWith(pinned: true);
      final plan = planPinned(
        place: ag.place,
        settings: s,
        now: tm(11, 29, 14, 0),
        days: 1,
      );
      // Now (until Ikindi), then at Ikindi, Agşam and Ýassy.
      expect(plan.first.start, isNull);
      expect(plan.first.title, 'Ikindi 16:20');
      expect(plan.first.body, 'Ahal welaýaty');
      expect(plan.first.until, tm(11, 29, 16, 20));
      expect(plan.map((e) => e.start), [
        null,
        tm(11, 29, 16, 20),
        tm(11, 29, 18, 0),
        tm(11, 29, 19, 20),
      ]);
      expect(plan[1].title, 'Agşam 18:00');
      // After Ýassy the next is tomorrow's Agyz beklemek.
      expect(plan.last.title, 'Agyz beklemek 06:12');
      expect(plan.last.until, tm(11, 30, 6, 12));
      // Every line ends where the next one starts: one line at a time.
      for (var i = 1; i < plan.length; i++) {
        expect(plan[i].start, plan[i - 1].until);
      }
      expect(plan.map((e) => e.id).toSet().length, plan.length);
    });

    test('on Friday the noon line says Juma namazy', () {
      final s = const PrayerAlertSettings().copyWith(pinned: true);
      final plan = planPinned(
        place: ag.place,
        settings: s,
        now: tm(12, 4, 9, 0),
        days: 1,
      );
      expect(plan.first.title, 'Juma namazy 13:30');
    });
  });

  test('minute steps stay within 5 to 120', () {
    expect(stepMinutes(30, 1), 35);
    expect(stepMinutes(5, -1), 5);
    expect(stepMinutes(120, 1), 120);
  });
}
