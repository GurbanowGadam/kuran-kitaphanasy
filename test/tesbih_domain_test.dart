import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:kuran_kitaphanasy/tesbih/data/tesbih_store.dart';
import 'package:kuran_kitaphanasy/tesbih/domain/tesbih.dart';

void main() {
  final day1 = DateTime(2026, 11, 29, 21);
  final day2 = DateTime(2026, 11, 30, 6);

  test('a tap counts; reaching the target completes a round', () {
    var s = const TesbihState();
    expect(s.dhikr, dhikrs.first.id);
    expect(s.target, 33);
    for (var i = 0; i < 32; i++) {
      s = s.tap(day1).state;
    }
    expect(s.current.count, 32);
    final last = s.tap(day1);
    expect(last.roundDone, isTrue);
    expect(last.state.current.count, 0);
    expect(last.state.current.rounds, 1);
    expect(last.state.today(day1), 33);
    expect(last.state.total, 33);
  });

  test('each dhikr keeps its own count and rounds', () {
    var s = const TesbihState().tap(day1).state.tap(day1).state;
    s = s.select('elhamdulilla').tap(day1).state;
    expect(s.current.count, 1);
    expect(s.select('subhanalla').current.count, 2);
    expect(s.total, 3);
  });

  test('infinite target never completes a round', () {
    var s = const TesbihState().withTarget(0);
    for (var i = 0; i < 150; i++) {
      final r = s.tap(day1);
      expect(r.roundDone, isFalse);
      s = r.state;
    }
    expect(s.current.count, 150);
  });

  test('undo steps back, also across a finished round, never below zero', () {
    var s = const TesbihState();
    expect(s.undo(day1).current.count, 0);
    for (var i = 0; i < 33; i++) {
      s = s.tap(day1).state;
    }
    s = s.undo(day1);
    expect(s.current.rounds, 0);
    expect(s.current.count, 32);
    expect(s.today(day1), 32);
    expect(s.total, 32);
  });

  test("today's count starts over on a new day; total keeps growing", () {
    var s = const TesbihState().tap(day1).state.tap(day1).state;
    expect(s.today(day2), 0);
    s = s.tap(day2).state;
    expect(s.today(day2), 1);
    expect(s.total, 3);
  });

  test('reset clears only the current dhikr', () {
    var s = const TesbihState().tap(day1).state;
    s = s.select('allahu-ekber').tap(day1).state.reset();
    expect(s.current.count, 0);
    expect(s.select('subhanalla').current.count, 1);
    expect(s.total, 2);
  });

  test('json round trip; damaged or unknown data falls back safely', () {
    final s = const TesbihState()
        .tap(day1)
        .state
        .withTarget(99)
        .withHaptics(false)
        .select('salawat')
        .tap(day1)
        .state;
    final back = TesbihState.fromJson(s.toJson());
    expect(back.toJson(), s.toJson());
    expect(back.haptics, isFalse);
    for (final bad in [
      null,
      'x',
      {'version': 2},
      {'version': 1, 'counts': 'x'},
    ]) {
      expect(TesbihState.fromJson(bad).toJson(), const TesbihState().toJson());
    }
    final partly = TesbihState.fromJson({
      'version': 1,
      'dhikr': 'unknown',
      'target': 7,
      'counts': {
        'subhanalla': [5, 2],
        'nope': [1, 1],
        'elhamdulilla': [-1, 0],
      },
      'total': -4,
    });
    expect(partly.dhikr, dhikrs.first.id);
    expect(partly.target, 33);
    expect(partly.current.count, 5);
    expect(partly.select('elhamdulilla').current.count, 0);
    expect(partly.total, 0);
  });

  test('fast taps: saves coalesce, the last state is always written', () async {
    final store = _SlowStore();
    final book = TesbihBook(store);
    var s = const TesbihState();
    for (var i = 0; i < 50; i++) {
      s = s.tap(day1).state;
      book.save(s);
    }
    // One write is running; the 49 states behind it collapse into one.
    store.release();
    await Future<void>.delayed(Duration.zero);
    store.release();
    await book.flush();
    expect(store.writes.length, 2);
    expect(jsonDecode(store.writes.last)['total'], 50);
  });
}

class _SlowStore implements TesbihStore {
  final writes = <String>[];
  final _gates = <Completer<void>>[];
  void release() {
    for (final g in _gates) {
      if (!g.isCompleted) g.complete();
    }
  }

  @override
  Future<String?> load() async => null;
  @override
  Future<void> save(String value) async {
    final gate = Completer<void>();
    _gates.add(gate);
    await gate.future;
    writes.add(value);
  }
}
