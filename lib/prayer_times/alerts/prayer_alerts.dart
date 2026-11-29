/// Prayer-time notifications: settings and the pure scheduling plan.
/// No Flutter or plugin code here, so it is fully unit-tested.
library;

import '../domain/prayer_timetable.dart';

/// What plays when an alert fires. [off] means no alert at all.
enum AlertSound {
  off('Öçük', 'Bu duýduryş gelmeýär'),
  silent('Sessiz', 'Bildiriş gelýär, ýöne ses çykmaýar'),
  system('Ulgam sesi', 'Telefonyň adaty bildiriş sesi'),
  ses1('Ses 1', null),
  ses2('Ses 2', null),
  ses3('Ses 3', null),
  ses4('Ses 4', null),
  ses5('Ses 5', null);

  const AlertSound(this.label, this.description);
  final String label;
  final String? description;

  /// The bundled short sounds (placeholders until the owner's sounds).
  static const short = [ses1, ses2, ses3, ses4, ses5];

  /// Raw resource / asset base name of a short sound.
  String? get file => short.contains(this) ? 'wagt_ses_${index - 2}' : null;
}

class PrayerAlert {
  const PrayerAlert({
    this.enabled = true,
    this.atSound = AlertSound.system,
    this.beforeSound = AlertSound.system,
    this.beforeMinutes = 30,
  });

  /// The row switch; off silences both the at-time and the early alert.
  final bool enabled;
  final AlertSound atSound, beforeSound;
  final int beforeMinutes;

  PrayerAlert copyWith({
    bool? enabled,
    AlertSound? atSound,
    AlertSound? beforeSound,
    int? beforeMinutes,
  }) => PrayerAlert(
    enabled: enabled ?? this.enabled,
    atSound: atSound ?? this.atSound,
    beforeSound: beforeSound ?? this.beforeSound,
    beforeMinutes: beforeMinutes ?? this.beforeMinutes,
  );

  Map<String, dynamic> toJson() => {
    'enabled': enabled,
    'at': atSound.name,
    'before': beforeSound.name,
    'minutes': beforeMinutes,
  };
}

const minAlertMinutes = 5, maxAlertMinutes = 120, alertMinuteStep = 5;

int stepMinutes(int minutes, int direction) =>
    (minutes + direction * alertMinuteStep).clamp(
      minAlertMinutes,
      maxAlertMinutes,
    );

/// Agyz beklemek and Gün dogýar are not prayers: off until chosen.
PrayerAlert _defaultFor(PrayerTime t) =>
    PrayerAlert(enabled: t != PrayerTime.imsak && t != PrayerTime.gunDogyar);

class PrayerAlertSettings {
  const PrayerAlertSettings({
    this.alerts = const {},
    this.fridaySkipNoon = false,
    this.fridayReminder = false,
    this.fridayMinutes = 45,
    this.asked = false,
  });

  /// Only changed rows are stored; [of] fills in the defaults.
  final Map<PrayerTime, PrayerAlert> alerts;

  /// Friday: no Öýle alerts during the Juma prayer.
  final bool fridaySkipNoon;

  /// Friday: a reminder [fridayMinutes] before Öýle.
  final bool fridayReminder;
  final int fridayMinutes;

  /// The notification permission was requested once on first start.
  final bool asked;

  PrayerAlert of(PrayerTime t) => alerts[t] ?? _defaultFor(t);

  PrayerAlertSettings update(PrayerTime t, PrayerAlert a) =>
      copyWith(alerts: {...alerts, t: a});

  PrayerAlertSettings copyWith({
    Map<PrayerTime, PrayerAlert>? alerts,
    bool? fridaySkipNoon,
    bool? fridayReminder,
    int? fridayMinutes,
    bool? asked,
  }) => PrayerAlertSettings(
    alerts: alerts ?? this.alerts,
    fridaySkipNoon: fridaySkipNoon ?? this.fridaySkipNoon,
    fridayReminder: fridayReminder ?? this.fridayReminder,
    fridayMinutes: fridayMinutes ?? this.fridayMinutes,
    asked: asked ?? this.asked,
  );

  Map<String, dynamic> toJson() => {
    'version': 2,
    'alerts': {for (final t in PrayerTime.values) t.name: of(t).toJson()},
    'fridaySkipNoon': fridaySkipNoon,
    'fridayReminder': fridayReminder,
    'fridayMinutes': fridayMinutes,
    'asked': asked,
  };

  /// Unknown or damaged values fall back one by one to the defaults.
  factory PrayerAlertSettings.fromJson(Object? json) {
    final version = json is Map ? json['version'] : null;
    if (json is! Map || (version != 1 && version != 2)) {
      return const PrayerAlertSettings();
    }
    AlertSound? sound(Object? v) {
      for (final s in AlertSound.values) {
        if (s.name == v) return s;
      }
      return null;
    }

    int? minutes(Object? v) =>
        v is int &&
            v >= minAlertMinutes &&
            v <= maxAlertMinutes &&
            v % alertMinuteStep == 0
        ? v
        : null;
    final alerts = <PrayerTime, PrayerAlert>{};
    final raw = json['alerts'];
    if (raw is Map) {
      for (final t in PrayerTime.values) {
        final a = raw[t.name];
        if (a is! Map) continue;
        final d = _defaultFor(t);
        var row = PrayerAlert(
          enabled: a['enabled'] is bool ? a['enabled'] as bool : d.enabled,
          atSound: sound(a['at']) ?? d.atSound,
          beforeSound: sound(a['before']) ?? d.beforeSound,
          beforeMinutes: minutes(a['minutes']) ?? d.beforeMinutes,
        );
        // Version 1 saved every row with the early alert off, the default
        // then. A row still equal to that old default was never touched:
        // it gets today's default (early alert on, owner 2026-11-30).
        if (version == 1 &&
            row.enabled == d.enabled &&
            row.atSound == AlertSound.system &&
            row.beforeSound == AlertSound.off &&
            row.beforeMinutes == 30) {
          row = row.copyWith(beforeSound: d.beforeSound);
        }
        alerts[t] = row;
      }
    }
    bool flag(String k) => json[k] is bool && json[k] as bool;
    return PrayerAlertSettings(
      alerts: alerts,
      fridaySkipNoon: flag('fridaySkipNoon'),
      fridayReminder: flag('fridayReminder'),
      fridayMinutes: minutes(json['fridayMinutes']) ?? 45,
      asked: flag('asked'),
    );
  }
}

/// "Wagtynda we 30 minut öň", "Diňe 30 minut öň", "Wagtynda" or "Öçük".
String alertSummary(PrayerAlert a) {
  final at = a.atSound != AlertSound.off;
  final before = a.beforeSound != AlertSound.off;
  if (!a.enabled || (!at && !before)) return 'Öçük';
  if (at && before) return 'Wagtynda we ${a.beforeMinutes} minut öň';
  return at ? 'Wagtynda' : 'Diňe ${a.beforeMinutes} minut öň';
}

enum AlertKind { at, before, friday }

class PlannedAlert {
  const PlannedAlert({
    required this.id,
    required this.at,
    required this.time,
    required this.kind,
    required this.sound,
    required this.title,
    required this.body,
  });

  /// Stable per day/time/kind, so rescheduling replaces the same alarms.
  final int id;

  /// UTC instant.
  final DateTime at;
  final PrayerTime time;
  final AlertKind kind;
  final AlertSound sound;
  final String title, body;
}

/// Days of alarms kept scheduled; renewed whenever the app opens.
const alertHorizonDays = 14;

/// Every alert from [now] (UTC instant) for [days] Türkmenistan days.
List<PlannedAlert> planPrayerAlerts({
  required PrayerProvince province,
  required PrayerAlertSettings settings,
  required DateTime now,
  int days = alertHorizonDays,
}) {
  final out = <PlannedAlert>[];
  final today = turkmenistanNow(now);
  for (var d = 0; d < days; d++) {
    final date = DateTime.utc(today.year, today.month, today.day + d);
    final times = province.timesOn(date);
    final friday = date.weekday == DateTime.friday;
    // Day number since 2020 keeps ids stable and unique for decades.
    final dayId = date.difference(DateTime.utc(2020)).inDays;
    void add(
      AlertKind kind,
      PrayerTime t,
      DateTime wall,
      AlertSound sound,
      String title,
      String body,
    ) {
      final at = wall.subtract(turkmenistanOffset);
      if (!at.isAfter(now)) return;
      out.add(
        PlannedAlert(
          id: dayId * 32 + t.index * 3 + kind.index,
          at: at,
          time: t,
          kind: kind,
          sound: sound,
          title: title,
          body: body,
        ),
      );
    }

    for (final t in PrayerTime.values) {
      final a = settings.of(t);
      if (!a.enabled) continue;
      if (friday && settings.fridaySkipNoon && t == PrayerTime.oyle) continue;
      final wall = times[t.index];
      final title = '${t.label} ${clockText(wall)}';
      if (a.beforeSound != AlertSound.off) {
        add(
          AlertKind.before,
          t,
          wall.subtract(Duration(minutes: a.beforeMinutes)),
          a.beforeSound,
          title,
          '${a.beforeMinutes} minut galdy · ${province.name}',
        );
      }
      if (a.atSound != AlertSound.off) {
        add(
          AlertKind.at,
          t,
          wall,
          a.atSound,
          title,
          'Wagt girdi · ${province.name}',
        );
      }
    }
    if (friday && settings.fridayReminder) {
      final noon = times[PrayerTime.oyle.index];
      add(
        AlertKind.friday,
        PrayerTime.oyle,
        noon.subtract(Duration(minutes: settings.fridayMinutes)),
        AlertSound.system,
        'Juma namazy',
        'Öýle ${clockText(noon)} · ${settings.fridayMinutes} minut galdy',
      );
    }
  }
  out.sort((a, b) => a.at.compareTo(b.at));
  return out;
}
