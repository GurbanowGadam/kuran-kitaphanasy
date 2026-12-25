import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/timezone.dart' as tz;

import 'notification_diff.dart';
import 'prayer_alerts.dart';

/// The platform side of prayer alerts. Tests use a fake.
abstract interface class PrayerNotifier {
  Future<void> init();
  Future<bool> notificationsAllowed();

  /// Shows the system permission dialog (Android 13+); true when allowed.
  Future<bool> requestNotifications();

  /// Android 12+: exact alarms need a separate user grant.
  Future<bool> exactAllowed();

  /// Opens the system screen for exact alarms.
  Future<void> requestExact();

  /// Cancels every scheduled alert and schedules [alerts]; shows the first
  /// [pinned] line now and schedules the rest (empty: no pinned line).
  Future<void> replaceAll(
    List<PlannedAlert> alerts, {
    required bool exact,
    List<PinnedLine> pinned = const [],
  });
}

/// Does nothing; for widget tests and platforms without notifications.
class NoopPrayerNotifier implements PrayerNotifier {
  @override
  Future<void> init() async {}
  @override
  Future<bool> notificationsAllowed() async => false;
  @override
  Future<bool> requestNotifications() async => false;
  @override
  Future<bool> exactAllowed() async => false;
  @override
  Future<void> requestExact() async {}
  @override
  Future<void> replaceAll(
    List<PlannedAlert> alerts, {
    required bool exact,
    List<PinnedLine> pinned = const [],
  }) => Future.value();
}

/// Android notifications through flutter_local_notifications. Each sound is
/// its own channel, because Android fixes a channel's sound at creation.
class LocalPrayerNotifier implements PrayerNotifier {
  final _plugin = FlutterLocalNotificationsPlugin();
  bool _ready = false;

  /// Whether this process already made one full pass. Only then are the
  /// pending payloads trusted: a force stop clears Android's alarms but not
  /// the plugin's list, and it also ends the process, so every cold start
  /// schedules everything again.
  bool _fullPassDone = false;

  AndroidFlutterLocalNotificationsPlugin? get _android => _plugin
      .resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin
      >();

  /// Android keeps a channel's first sound, so new sounds need new channel
  /// ids ([alertSoundVersion]).
  static String channelId(AlertSound s) => s.file == null
      ? 'namaz_wagty_${s.name}'
      : 'namaz_wagty_${s.name}_v$alertSoundVersion';

  /// Channels of the earlier placeholder sounds (Ses 1–5), deleted at start
  /// so the phone's notification settings list only live channels.
  static const retiredChannels = [
    'namaz_wagty_ses1',
    'namaz_wagty_ses2',
    'namaz_wagty_ses3',
    'namaz_wagty_ses4',
    'namaz_wagty_ses5',
  ];

  /// Silent channel of the pinned "next time" line.
  static const pinnedChannel = AndroidNotificationChannel(
    'namaz_wagty_panel',
    'Indiki wagt (bildiriş paneli)',
    description: 'Indiki namaz wagty we galan wagt; ses çykarmaýar',
    importance: Importance.low,
    playSound: false,
    enableVibration: false,
    showBadge: false,
  );

  /// The pinned line: no sound, stays, counts down to [PinnedLine.until]
  /// (drawn by Android, so no running app is needed) and removes itself
  /// then, when the next line appears.
  static NotificationDetails pinnedDetails(PinnedLine line, DateTime from) =>
      NotificationDetails(
        android: AndroidNotificationDetails(
          pinnedChannel.id,
          pinnedChannel.name,
          channelDescription: pinnedChannel.description,
          importance: Importance.low,
          priority: Priority.low,
          icon: 'ic_stat_app',
          ongoing: true,
          autoCancel: false,
          onlyAlertOnce: true,
          silent: true,
          playSound: false,
          enableVibration: false,
          showWhen: true,
          when: line.until.millisecondsSinceEpoch,
          usesChronometer: true,
          chronometerCountDown: true,
          timeoutAfter: line.until.difference(from).inMilliseconds,
          category: AndroidNotificationCategory.status,
          visibility: NotificationVisibility.public,
        ),
      );

  static AndroidNotificationChannel channel(AlertSound s) =>
      AndroidNotificationChannel(
        channelId(s),
        s == AlertSound.silent
            ? 'Namaz wagty (sessiz)'
            : 'Namaz wagty · ${s.label}',
        description: 'Namaz wagtlarynyň bildirişleri',
        importance: s == AlertSound.silent
            ? Importance.defaultImportance
            : Importance.high,
        playSound: s != AlertSound.silent,
        sound: s.file == null
            ? null
            : RawResourceAndroidNotificationSound(s.file),
      );

  @override
  Future<void> init() async {
    if (_ready || defaultTargetPlatform != TargetPlatform.android) return;
    await _plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('ic_stat_wagt'),
      ),
    );
    for (final s in AlertSound.values) {
      if (s != AlertSound.off) {
        await _android?.createNotificationChannel(channel(s));
      }
    }
    await _android?.createNotificationChannel(pinnedChannel);
    for (final id in retiredChannels) {
      await _android?.deleteNotificationChannel(channelId: id);
    }
    _ready = true;
  }

  @override
  Future<bool> notificationsAllowed() async =>
      await _android?.areNotificationsEnabled() ?? false;

  @override
  Future<bool> requestNotifications() async =>
      await _android?.requestNotificationsPermission() ?? false;

  @override
  Future<bool> exactAllowed() async =>
      await _android?.canScheduleExactNotifications() ?? false;

  @override
  Future<void> requestExact() async {
    await _android?.requestExactAlarmsPermission();
  }

  @override
  Future<void> replaceAll(
    List<PlannedAlert> alerts, {
    required bool exact,
    List<PinnedLine> pinned = const [],
  }) async {
    await init();
    if (!_ready) return;
    // Remove the pinned line on screen; a fresh one follows when enabled.
    // (Before reading the pending list: cancelling an id also cancels a
    // pending alarm with that id.)
    for (final n in await _plugin.getActiveNotifications()) {
      if (n.channelId == pinnedChannel.id && n.id != null) {
        await _plugin.cancel(id: n.id!);
      }
    }
    final mode = exact
        ? AndroidScheduleMode.exactAllowWhileIdle
        : AndroidScheduleMode.inexactAllowWhileIdle;
    final wanted = <int, String>{
      for (final line in pinned)
        if (line.start != null) line.id: pinnedSignature(line, exact: exact),
      for (final a in alerts)
        a.id: alertSignature(a, channelId: channel(a.sound).id, exact: exact),
    };
    final Set<int> toSchedule;
    if (_fullPassDone) {
      // Same process: change only what differs (usually nothing, or the
      // alerts at the end of the 14-day window).
      final diff = notificationDiff(
        pending: {
          for (final p in await _plugin.pendingNotificationRequests())
            p.id: p.payload,
        },
        wanted: wanted,
      );
      for (final id in diff.cancel) {
        await _plugin.cancel(id: id);
      }
      toSchedule = diff.schedule;
    } else {
      await _plugin.cancelAllPendingNotifications();
      toSchedule = wanted.keys.toSet();
    }
    for (final line in pinned) {
      final start = line.start;
      if (start == null) {
        await _plugin.show(
          id: line.id,
          title: line.title,
          body: line.body,
          notificationDetails: pinnedDetails(line, DateTime.now().toUtc()),
        );
      } else if (toSchedule.contains(line.id)) {
        await _plugin.zonedSchedule(
          id: line.id,
          scheduledDate: tz.TZDateTime.from(start, tz.UTC),
          title: line.title,
          body: line.body,
          androidScheduleMode: mode,
          notificationDetails: pinnedDetails(line, start),
          payload: wanted[line.id],
        );
      }
    }
    for (final a in alerts) {
      if (!toSchedule.contains(a.id)) continue;
      final c = channel(a.sound);
      await _plugin.zonedSchedule(
        id: a.id,
        scheduledDate: tz.TZDateTime.from(a.at, tz.UTC),
        title: a.title,
        body: a.body,
        androidScheduleMode: mode,
        payload: wanted[a.id],
        notificationDetails: NotificationDetails(
          android: AndroidNotificationDetails(
            c.id,
            c.name,
            channelDescription: c.description,
            importance: c.importance,
            priority: a.sound == AlertSound.silent
                ? Priority.defaultPriority
                : Priority.high,
            playSound: c.playSound,
            sound: c.sound,
            category: AndroidNotificationCategory.reminder,
            visibility: NotificationVisibility.public,
          ),
        ),
      );
    }
    _fullPassDone = true;
  }
}
