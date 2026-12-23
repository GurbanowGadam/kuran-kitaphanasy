/// Prayer-time notifications: settings and the pure scheduling plan.
/// No Flutter or plugin code here, so it is fully unit-tested.
library;

import '../domain/prayer_location.dart';
import '../domain/prayer_place.dart';
import '../domain/prayer_timetable.dart';

/// What plays when an alert fires. [off] means no alert at all.
enum AlertSound {
  off('Öçük', 'Bu duýduryş gelmeýär'),
  silent('Sessiz', 'Bildiriş gelýär, ýöne ses çykmaýar'),
  system('Ulgam sesi', 'Telefonyň adaty bildiriş sesi'),
  ses1('Ses 1', null),
  ses2('Ses 2', null),
  ses3('Ses 3', null);

  const AlertSound(this.label, this.description);
  final String label;
  final String? description;

  /// The bundled short sounds, chosen by the owner 2026-12-06
  /// (tools/sounds/build_notification_sounds.py). Saved settings that still
  /// name the removed Ses 4–5 fall back to the default sound.
  static const short = [ses1, ses2, ses3];

  /// Raw resource / asset base name of a short sound.
  String? get file => short.contains(this) ? 'wagt_ses_${index - 2}' : null;

  /// In-app preview file. Its folder follows [alertSoundVersion]: just_audio
  /// keeps a copy of each asset it played under the asset's path and does
  /// not refresh it, so changed sounds need a new path.
  String? get previewAsset =>
      file == null ? null : 'assets/sounds/v$alertSoundVersion/$file.wav';
}

/// Raised whenever the bundled sounds change (owner's sounds: 2). It renames
/// the Android channels and the preview folder, both of which keep old sounds.
const alertSoundVersion = 2;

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

/// Juma namazy, a row of its own (owner 2026-11-30). On Fridays it takes the
/// place of the Öýle alerts; switched off, nothing sounds at that time.
const jumaLabel = 'Juma namazy';

class PrayerAlertSettings {
  const PrayerAlertSettings({
    this.alerts = const {},
    this.juma = const PrayerAlert(),
    this.pinned = false,
    this.asked = false,
  });

  /// Only changed rows are stored; [of] fills in the defaults.
  final Map<PrayerTime, PrayerAlert> alerts;

  /// Friday noon: the Juma prayer's own alerts instead of Öýle's.
  final PrayerAlert juma;

  /// A silent "next time" line kept in the notification shade.
  final bool pinned;

  /// The notification permission was requested once on first start.
  final bool asked;

  PrayerAlert of(PrayerTime t) => alerts[t] ?? _defaultFor(t);

  PrayerAlertSettings update(PrayerTime t, PrayerAlert a) =>
      copyWith(alerts: {...alerts, t: a});

  PrayerAlertSettings copyWith({
    Map<PrayerTime, PrayerAlert>? alerts,
    PrayerAlert? juma,
    bool? pinned,
    bool? asked,
  }) => PrayerAlertSettings(
    alerts: alerts ?? this.alerts,
    juma: juma ?? this.juma,
    pinned: pinned ?? this.pinned,
    asked: asked ?? this.asked,
  );

  Map<String, dynamic> toJson() => {
    'version': 3,
    'alerts': {for (final t in PrayerTime.values) t.name: of(t).toJson()},
    'juma': juma.toJson(),
    'pinned': pinned,
    'asked': asked,
  };

  /// Unknown or damaged values fall back one by one to the defaults.
  ///
  /// Older versions: v1 stored rows with the early alert off (then the
  /// default), v1–v2 had two Friday switches instead of the Juma row.
  factory PrayerAlertSettings.fromJson(Object? json) {
    final version = json is Map ? json['version'] : null;
    if (json is! Map || (version != 1 && version != 2 && version != 3)) {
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
    PrayerAlert row(Object? a, PrayerAlert d) => a is Map
        ? PrayerAlert(
            enabled: a['enabled'] is bool ? a['enabled'] as bool : d.enabled,
            atSound: sound(a['at']) ?? d.atSound,
            beforeSound: sound(a['before']) ?? d.beforeSound,
            beforeMinutes: minutes(a['minutes']) ?? d.beforeMinutes,
          )
        : d;
    final alerts = <PrayerTime, PrayerAlert>{};
    final raw = json['alerts'];
    if (raw is Map) {
      for (final t in PrayerTime.values) {
        if (raw[t.name] is! Map) continue;
        final d = _defaultFor(t);
        var r = row(raw[t.name], d);
        // A v1 row still equal to the old default was never touched: it
        // gets today's default (early alert on, owner 2026-11-30).
        if (version == 1 &&
            r.enabled == d.enabled &&
            r.atSound == AlertSound.system &&
            r.beforeSound == AlertSound.off &&
            r.beforeMinutes == 30) {
          r = r.copyWith(beforeSound: d.beforeSound);
        }
        alerts[t] = r;
      }
    }
    bool flag(String k) => json[k] is bool && json[k] as bool;
    var juma = const PrayerAlert();
    if (version == 3) {
      juma = row(json['juma'], juma);
    } else {
      // "No sound during Juma" becomes the row switch; a Friday reminder's
      // minutes become the row's early alert.
      juma = juma.copyWith(
        enabled: !flag('fridaySkipNoon'),
        beforeMinutes: flag('fridayReminder')
            ? minutes(json['fridayMinutes'])
            : null,
      );
    }
    return PrayerAlertSettings(
      alerts: alerts,
      juma: juma,
      pinned: flag('pinned'),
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

enum AlertKind { at, before }

class PlannedAlert {
  const PlannedAlert({
    required this.id,
    required this.at,
    required this.time,
    required this.kind,
    required this.sound,
    required this.title,
    required this.body,
    this.juma = false,
  });

  /// Stable per day/time/kind, so rescheduling replaces the same alarms.
  final int id;

  /// UTC instant.
  final DateTime at;
  final PrayerTime time;
  final AlertKind kind;
  final AlertSound sound;
  final String title, body;

  /// A Friday Juma alert (at Öýle's time).
  final bool juma;
}

/// Days of alarms kept scheduled; renewed whenever the app opens.
const alertHorizonDays = 14;

/// The next Friday on or after the civil day of [wall].
DateTime nextFriday(DateTime wall) {
  final day = DateTime.utc(wall.year, wall.month, wall.day);
  return day.add(Duration(days: (DateTime.friday - day.weekday) % 7));
}

/// Every alert from [now] (UTC instant) for [days] days of the place.
/// Where Agyz beklemek is Ertir itself, only Ertir's row counts.
List<PlannedAlert> planPrayerAlerts({
  required PrayerPlace place,
  required PrayerAlertSettings settings,
  required DateTime now,
  int days = alertHorizonDays,
}) {
  final out = <PlannedAlert>[];
  final today = place.wallNow(now);
  final shown = shownTimes(place);
  for (var d = 0; d < days; d++) {
    final date = DateTime.utc(today.year, today.month, today.day + d);
    final times = place.timesOn(date);
    final friday = date.weekday == DateTime.friday;
    // Day number since 2020 keeps ids stable and unique for decades.
    final dayId = date.difference(DateTime.utc(2020)).inDays;
    void plan(PrayerTime t, PrayerAlert a, String label, int slot) {
      if (!a.enabled) return;
      final wall = times[t.index];
      final title = '$label ${clockText(wall)}';
      void add(AlertKind kind, DateTime when, AlertSound sound, String body) {
        final at = place.toInstant(when);
        if (!at.isAfter(now)) return;
        out.add(
          PlannedAlert(
            id: dayId * 32 + slot * 3 + kind.index,
            at: at,
            time: t,
            kind: kind,
            sound: sound,
            title: title,
            body: body,
            juma: slot == PrayerTime.values.length,
          ),
        );
      }

      if (a.beforeSound != AlertSound.off) {
        add(
          AlertKind.before,
          wall.subtract(Duration(minutes: a.beforeMinutes)),
          a.beforeSound,
          '${a.beforeMinutes} minut galdy · ${place.name}',
        );
      }
      if (a.atSound != AlertSound.off) {
        add(AlertKind.at, wall, a.atSound, 'Wagt girdi · ${place.name}');
      }
    }

    for (final t in shown) {
      if (friday && t == PrayerTime.oyle) {
        // Juma replaces Öýle on Fridays; slot 7 keeps its ids apart.
        plan(t, settings.juma, jumaLabel, PrayerTime.values.length);
      } else {
        plan(t, settings.of(t), prayerLabel(t, place), t.index);
      }
    }
  }
  out.sort((a, b) => a.at.compareTo(b.at));
  return out;
}

/// One "next time" line of the notification shade. It appears at [start]
/// (null: right now) and disappears at [until], when the next line appears.
class PinnedLine {
  const PinnedLine({
    required this.id,
    required this.start,
    required this.until,
    required this.title,
    required this.body,
  });
  final int id;
  final DateTime? start;

  /// UTC instant of the next time; the line counts down to it.
  final DateTime until;
  final String title, body;
}

/// The "now" line's id; scheduled lines use slots 23–29 of their day.
const pinnedNowId = 23;

/// Lines for the pinned "next time" notification, [days] ahead.
List<PinnedLine> planPinned({
  required PrayerPlace place,
  required PrayerAlertSettings settings,
  required DateTime now,
  int days = alertHorizonDays,
}) {
  if (!settings.pinned) return const [];
  final today = place.wallNow(now);
  final shown = shownTimes(place);
  // Every time from today until one day past the window, in order.
  final marks = <({DateTime at, String label, int id})>[];
  for (var d = 0; d <= days; d++) {
    final date = DateTime.utc(today.year, today.month, today.day + d);
    final times = place.timesOn(date);
    final friday = date.weekday == DateTime.friday;
    final dayId = date.difference(DateTime.utc(2020)).inDays;
    for (final t in shown) {
      final wall = times[t.index];
      final label = friday && t == PrayerTime.oyle
          ? jumaLabel
          : prayerLabel(t, place);
      marks.add((
        at: place.toInstant(wall),
        label: '$label ${clockText(wall)}',
        id: dayId * 32 + pinnedNowId + t.index,
      ));
    }
  }
  final end = place.toInstant(
    DateTime.utc(today.year, today.month, today.day + days),
  );
  final next = marks.indexWhere((m) => m.at.isAfter(now));
  final out = <PinnedLine>[
    PinnedLine(
      id: pinnedNowId,
      start: null,
      until: marks[next].at,
      title: marks[next].label,
      body: place.name,
    ),
  ];
  for (var i = next; i + 1 < marks.length && marks[i].at.isBefore(end); i++) {
    out.add(
      PinnedLine(
        id: marks[i].id,
        start: marks[i].at,
        until: marks[i + 1].at,
        title: marks[i + 1].label,
        body: place.name,
      ),
    );
  }
  return out;
}
