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

/// Loads once, then writes every change in order (latest wins).
class TesbihBook {
  TesbihBook(this.store);
  final TesbihStore store;
  Future<void> _writing = Future.value();

  Future<TesbihState> load() async {
    try {
      final raw = await store.load();
      return TesbihState.fromJson(raw == null ? null : jsonDecode(raw));
    } catch (_) {
      return const TesbihState();
    }
  }

  void save(TesbihState state) {
    final text = jsonEncode(state.toJson());
    _writing = _writing.then((_) => store.save(text)).catchError((Object _) {});
  }

  Future<void> flush() => _writing;
}
