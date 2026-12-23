import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:just_audio/just_audio.dart';

import '../../reader/settings/reader_preferences.dart';
import '../domain/prayer_location.dart';
import '../domain/prayer_place.dart';
import '../domain/prayer_timetable.dart';
import '../location/prayer_location_controller.dart' show PrayerLocation;
import '../presentation/prayer_times_card.dart' show loadBundledPrayerTimetable;
import 'prayer_alerts.dart';
import 'prayer_notifier.dart';

/// Owns the alert settings, the permission state and the scheduled alarms.
/// Alarms are renewed on start, on every change and whenever the app
/// returns to the foreground, so the 14-day window keeps rolling.
class PrayerAlerts extends ChangeNotifier with WidgetsBindingObserver {
  PrayerAlerts({
    required this.store,
    required this.notifier,
    Future<List<PrayerProvince>> Function()? loadTimetable,
    DateTime Function()? now,
  }) : loadTimetable = loadTimetable ?? loadBundledPrayerTimetable,
       now = now ?? DateTime.now;

  static const storeKey = '_namaz_bildiris';

  final ReaderStore store;
  final PrayerNotifier notifier;
  final Future<List<PrayerProvince>> Function() loadTimetable;
  final DateTime Function() now;

  PrayerAlertSettings settings = const PrayerAlertSettings();
  bool loaded = false, allowed = false, exact = false;

  /// The last scheduling attempt failed (shown in the sheet, in Türkmen).
  bool scheduleFailed = false;
  int scheduledCount = 0;

  List<PrayerProvince>? _provinces;
  Timer? _debounce;
  bool _disposed = false, _observing = false;

  /// The place chosen on the prayer card (same store key).
  Future<PrayerPlace?> place() async {
    final all = _provinces ??= await loadTimetable();
    var saved = const PrayerLocationSettings();
    try {
      saved = PrayerLocationSettings.fromJson(
        await store.read(PrayerLocation.storeKey),
      );
    } catch (_) {}
    return resolvePrayerPlace(saved, all);
  }

  /// Loads settings; on the very first start asks for the notification
  /// permission once, then schedules.
  Future<void> start() async {
    try {
      settings = PrayerAlertSettings.fromJson(await store.read(storeKey));
    } catch (_) {}
    loaded = true;
    if (!_observing) {
      WidgetsBinding.instance.addObserver(this);
      _observing = true;
    }
    try {
      await notifier.init();
      if (!settings.asked) {
        await notifier.requestNotifications();
        settings = settings.copyWith(asked: true);
        await _save();
      }
    } catch (_) {}
    await refresh();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // The user may have granted a permission in system settings meanwhile.
    if (state == AppLifecycleState.resumed) unawaited(refresh());
  }

  /// Re-reads permissions and reschedules.
  Future<void> refresh() async {
    try {
      allowed = await notifier.notificationsAllowed();
      exact = await notifier.exactAllowed();
    } catch (_) {}
    await reschedule();
  }

  Future<void> reschedule() async {
    try {
      final p = await place();
      final at = now();
      final plan = p == null
          ? const <PlannedAlert>[]
          : planPrayerAlerts(place: p, settings: settings, now: at);
      final pinned = p == null
          ? const <PinnedLine>[]
          : planPinned(place: p, settings: settings, now: at);
      await notifier.replaceAll(plan, exact: exact, pinned: pinned);
      scheduledCount = plan.length;
      scheduleFailed = false;
    } catch (_) {
      scheduleFailed = true;
    }
    if (!_disposed) notifyListeners();
  }

  void update(PrayerAlertSettings next) {
    settings = next;
    notifyListeners();
    unawaited(_save());
    // Stepper taps come quickly: schedule once they settle.
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 400), reschedule);
  }

  Future<void> requestNotifications() async {
    try {
      await notifier.requestNotifications();
    } catch (_) {}
    await refresh();
  }

  Future<void> requestExact() async {
    try {
      await notifier.requestExact();
    } catch (_) {}
    await refresh();
  }

  Future<void> _save() async {
    try {
      await store.write(storeKey, settings.toJson());
    } catch (_) {}
  }

  @override
  void dispose() {
    _disposed = true;
    _debounce?.cancel();
    if (_observing) WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }
}

/// Plays a bundled short sound in the settings sheet.
abstract interface class AlertSoundPreview {
  Future<void> play(AlertSound sound);
  Future<void> stop();
}

class JustAudioSoundPreview implements AlertSoundPreview {
  AudioPlayer? _player;

  @override
  Future<void> play(AlertSound sound) async {
    final asset = sound.previewAsset;
    if (asset == null) return;
    final player = _player ??= AudioPlayer();
    await player.stop();
    await player.setAsset(asset);
    unawaited(player.play());
  }

  @override
  Future<void> stop() async => _player?.stop();
}
