import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../domain/tracker.dart';

/// Raw text storage. Unlike the reader preference store it never hides a read
/// failure as "nothing saved": that would let an empty list overwrite data.
abstract interface class TrackerStore {
  Future<String?> load();
  Future<void> save(String value);
}

class MemoryTrackerStore implements TrackerStore {
  MemoryTrackerStore([this.value]);
  String? value;
  int saves = 0;
  @override
  Future<String?> load() async => value;
  @override
  Future<void> save(String v) async {
    saves++;
    value = v;
  }
}

class SharedPreferencesTrackerStore implements TrackerStore {
  static const key = 'kuran_kitaphanasy.trackers';
  @override
  Future<String?> load() async =>
      (await SharedPreferences.getInstance()).getString(key);
  @override
  Future<void> save(String value) async {
    final ok = await (await SharedPreferences.getInstance()).setString(
      key,
      value,
    );
    if (!ok) throw StateError('Trackers could not be saved');
  }
}

enum TrackerBookState { loading, ready, failed }

/// The kaza tracker plus serialized persistence. While loading failed the book
/// is read-only, so a corrupt save is kept for a retry instead of being
/// replaced.
class TrackerBook extends ChangeNotifier {
  TrackerBook({required this.store, DateTime Function()? clock})
    : clock = clock ?? DateTime.now;

  final TrackerStore store;
  final DateTime Function() clock;

  TrackerBookState _state = TrackerBookState.loading;
  List<Tracker> _trackers = const [];
  bool _saveFailed = false, _writing = false, _dirty = false, _disposed = false;
  Future<void>? _loading, _flush;

  TrackerBookState get state => _state;
  List<Tracker> get trackers => _trackers;
  bool get saveFailed => _saveFailed;

  Future<void> load() => _loading ??= _load();
  Future<void> _load() async {
    _state = TrackerBookState.loading;
    _emit();
    try {
      final raw = await store.load();
      final saved = raw == null
          ? const <Tracker>[]
          : decodeTrackers(jsonDecode(raw));
      _trackers = List.unmodifiable(kazaOnly(saved, clock()));
      _state = TrackerBookState.ready;
      // Owner 2026-12-24: trackers other than kaza are deleted. Only after a
      // successful read, so a corrupt save is never overwritten.
      if (saved.any((t) => !t.isKaza)) unawaited(_persist());
    } catch (e) {
      debugPrint('Trackers load failed: $e');
      _state = TrackerBookState.failed;
    }
    _loading = null;
    _emit();
  }

  void _emit() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  Tracker? byId(String id) {
    for (final t in _trackers) {
      if (t.id == id) return t;
    }
    return null;
  }

  /// The kaza tracker (always present once loaded).
  Tracker? get kaza => byId(kazaTrackerId);

  void _replaceAll(List<Tracker> next) {
    if (_state != TrackerBookState.ready) return;
    _trackers = List.unmodifiable(next);
    _emit();
    unawaited(_persist());
  }

  void update(Tracker t) =>
      _replaceAll([for (final x in _trackers) x.id == t.id ? t : x]);

  void _kaza(Tracker Function(Tracker k, DateTime now) change) {
    final k = kaza;
    if (k != null) update(change(k, clock()));
  }

  /// Up arrow: one more missed (or [delta] added); negative corrects.
  void adjustDebt(int item, int delta) =>
      _kaza((k, now) => k.adjustDebt(item, delta, now));

  /// Down arrow: [amount] made up (negative takes it back).
  void record(int item, int amount) =>
      _kaza((k, now) => k.record(item, amount, now));

  /// The count typed on a row.
  void setRemaining(int item, int value) =>
      _kaza((k, now) => k.setRemaining(item, value, now));

  void addRow(String label, int count) =>
      _kaza((k, now) => k.addKazaRow(label, count, now));

  void renameRow(int item, String label) =>
      _kaza((k, _) => k.renameKazaRow(item, label));

  void removeRow(int item) => _kaza((k, _) => k.removeKazaRow(item));

  /// Coalesces rapid taps into sequential whole-list writes.
  Future<void> _persist() {
    _dirty = true;
    if (_writing) return _flush!;
    _writing = true;
    return _flush = () async {
      while (_dirty) {
        _dirty = false;
        try {
          await store.save(jsonEncode(encodeTrackers(_trackers)));
          if (_saveFailed) {
            _saveFailed = false;
            _emit();
          }
        } catch (e) {
          debugPrint('Trackers save failed: $e');
          _saveFailed = true;
          _emit();
        }
      }
      _writing = false;
    }();
  }

  /// Completes once every pending change has been written (or failed).
  Future<void> flush() => _flush ?? Future.value();
}
