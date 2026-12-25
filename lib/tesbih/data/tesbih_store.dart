import 'dart:async';
import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../domain/tesbih.dart';

/// Raw text storage for the tesbih state (local only).
abstract interface class TesbihStore {
  Future<String?> load();
  Future<void> save(String value);
}

class MemoryTesbihStore implements TesbihStore {
  MemoryTesbihStore([this.value]);
  String? value;
  @override
  Future<String?> load() async => value;
  @override
  Future<void> save(String v) async => value = v;
}

class SharedPreferencesTesbihStore implements TesbihStore {
  static const key = 'kuran_kitaphanasy.tesbih';
  @override
  Future<String?> load() async =>
      (await SharedPreferences.getInstance()).getString(key);
  @override
  Future<void> save(String value) async {
    final ok = await (await SharedPreferences.getInstance()).setString(
      key,
      value,
    );
    if (!ok) throw StateError('Tesbih could not be saved');
  }
}

/// Loads once, then writes changes in order (latest wins). States that
/// arrive while a write is running collapse into one: fast counting makes
/// one disk write at a time, never a queue, and the last state always lands.
class TesbihBook {
  TesbihBook(this.store);
  final TesbihStore store;
  Future<void> _writing = Future.value();
  String? _pending;
  bool _busy = false;

  Future<TesbihState> load() async {
    try {
      final raw = await store.load();
      return TesbihState.fromJson(raw == null ? null : jsonDecode(raw));
    } catch (_) {
      return const TesbihState();
    }
  }

  void save(TesbihState state) {
    _pending = jsonEncode(state.toJson());
    if (!_busy) _writing = _drain();
  }

  Future<void> _drain() async {
    _busy = true;
    try {
      while (_pending != null) {
        final text = _pending!;
        _pending = null;
        try {
          await store.save(text);
        } catch (_) {}
      }
    } finally {
      _busy = false;
    }
  }

  Future<void> flush() => _writing;
}
