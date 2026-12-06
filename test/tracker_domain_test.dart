import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:kuran_kitaphanasy/trackers/data/tracker_book.dart';
import 'package:kuran_kitaphanasy/trackers/domain/tracker.dart';

Tracker kaza({int days = 10}) => Tracker(
  id: 'k',
  name: 'Kaza namazlary',
  kind: TrackerKind.debt,
  unit: 'namaz',
  items: [
    for (final p in kazaPrayers)
      TrackerItem(label: p, value: days, target: days),
  ],
);

void main() {
  final day1 = DateTime(2026, 11, 20, 9);
  final day2 = DateTime(2026, 11, 21, 23, 59);
  final day3 = DateTime(2026, 11, 22, 0, 1);

  test('debt counts down, never below zero, and logs the day', () {
    var t = kaza(days: 2);
    t = t.record(0, 1, day1).record(0, 1, day1).record(0, 1, day1);
    expect(t.items[0].value, 0);
    expect(t.today(day1), 2);
    expect(t.total, 10);
    expect(t.fraction, closeTo(2 / 12, 1e-9));
    // Correction adds the prayer back and reduces today's log.
    t = t.record(0, -1, day1);
    expect(t.items[0].value, 1);
    expect(t.today(day1), 1);
    // Corrections cannot exceed the initial total (that would make the
    // saved data invalid); new debt goes through adjustDebt.
    t = t.record(1, -5, day1);
    expect(t.items[1].value, 2);
    expect(Tracker.problem(t), isNull);
    t = t.adjustDebt(1, 5, day1);
    expect((t.items[1].value, t.items[1].target), (7, 7));
    expect(t.today(day1), 1);
    // Lowering the count by hand keeps the made-up count, never below 0.
    t = t.adjustDebt(0, -10, day1);
    expect((t.items[0].value, t.items[0].target), (0, 1));
    expect(Tracker.problem(t), isNull);
  });

  test('kaza history merges taps, keeps 31 days and round trips', () {
    var k = Tracker.kaza(day1).withRemaining(List.filled(6, 50), day1);
    expect(k.log.length, 6);
    final t0 = DateTime(2026, 11, 20, 10);
    k = k
        .record(0, 1, t0)
        .record(0, 1, t0.add(const Duration(minutes: 3)))
        .record(0, -1, t0.add(const Duration(minutes: 4)))
        .record(0, 1, t0.add(const Duration(minutes: 30)))
        .record(1, 2, t0.add(const Duration(minutes: 31)));
    expect(k.log.skip(6).map((e) => (e.item, e.kind.id, e.amount)), [
      (0, 'done', 2),
      (0, 'undo', 1),
      (0, 'done', 1),
      (1, 'done', 2),
    ]);
    expect(k.today(t0), 4);
    expect(k.lastDays(t0, 30), 4);
    // Plain debt trackers keep no history.
    expect(kaza().record(0, 1, day1).log, isEmpty);

    final json = jsonDecode(jsonEncode(encodeTrackers([k])));
    expect(jsonEncode(encodeTrackers(decodeTrackers(json))), jsonEncode(json));
    // Older than 31 days falls out on the next change.
    final later = k.record(2, 1, DateTime(2026, 12, 25, 8));
    expect(later.log.map((e) => e.item), [2]);
    expect(later.days['2026-11-20'], 4);
  });

  test('version 1 data is read; kaza must keep its six prayers', () {
    final v1 = {
      'format': trackerFormat,
      'version': 1,
      'trackers': [kaza().toJson()..remove('log')],
    };
    expect(decodeTrackers(v1).single.log, isEmpty);
    final withLog = {
      ...v1,
      'trackers': [kaza().toJson()],
    };
    expect(() => decodeTrackers(withLog), throwsFormatException);

    final wrong = Tracker.kaza(
      day1,
    ).copyWith(items: [const TrackerItem(label: 'Ertir', value: 0, target: 0)]);
    expect(Tracker.problem(wrong), 'kaza');
    final history = Tracker.kaza(day1).adjustDebt(0, 3, day1);
    expect(Tracker.problem(history.copyWith(id: 'other')), 'log');
  });

  test('withKazaFirst adopts the old template tracker or adds one', () {
    const habit = Tracker(id: 'h', name: 'Oraza', kind: TrackerKind.habit);
    final fresh = withKazaFirst([habit], day1);
    expect(fresh.map((t) => t.id), [kazaTrackerId, 'h']);
    expect(fresh.first.total, 0);
    final adopted = withKazaFirst([habit, kaza(days: 4)], day1);
    expect(adopted.map((t) => t.id), [kazaTrackerId, 'h']);
    expect(adopted.first.total, 24);
    expect(adopted.first.name, kazaTrackerName);
    // The owner's phone: a kaza named tracker that kept only one row.
    final partial = kaza(days: 60)
        .copyWith(
          id: 't1',
          items: [const TrackerItem(label: 'Ertir', value: 44, target: 60)],
        )
        .record(0, 1, day1);
    final fromPartial = withKazaFirst([partial, habit], day1);
    expect(fromPartial.map((t) => t.id), [kazaTrackerId, 'h']);
    expect(fromPartial.first.items.map((i) => (i.label, i.value, i.target)), [
      ('Ertir', 43, 60),
      for (final p in kazaPrayers.skip(1)) (p, 0, 0),
    ]);
    expect(fromPartial.first.today(day1), 1);
    expect(Tracker.problem(fromPartial.first), isNull);
    // Unknown rows or another name: kept as a separate tracker, untouched.
    final other = kaza().copyWith(
      id: 'o',
      name: 'Bergiler',
      items: [const TrackerItem(label: 'Ertir', value: 1, target: 1)],
    );
    expect(withKazaFirst([other], day1).map((t) => t.id), [kazaTrackerId, 'o']);
    final odd = partial.copyWith(
      items: [const TrackerItem(label: 'Dost', value: 1, target: 1)],
    );
    expect(withKazaFirst([odd], day1).map((t) => t.id), [kazaTrackerId, 't1']);
    final moved = withKazaFirst([habit, ...fresh.take(1)], day1);
    expect(moved.map((t) => t.id), [kazaTrackerId, 'h']);
  });

  test('the book keeps kaza first and never deletes it', () async {
    final book = TrackerBook(store: MemoryTrackerStore(), clock: () => day1);
    await book.load();
    expect(book.trackers.single.id, kazaTrackerId);
    book.add(const Tracker(id: 'a', name: 'A', kind: TrackerKind.habit));
    book.add(const Tracker(id: 'b', name: 'B', kind: TrackerKind.habit));
    book.remove(kazaTrackerId);
    book.move(1, 0);
    expect(book.trackers.map((t) => t.id), [kazaTrackerId, 'b', 'a']);
    book.replaceWith([
      const Tracker(id: 'c', name: 'C', kind: TrackerKind.habit),
    ]);
    expect(book.trackers.map((t) => t.id), [kazaTrackerId, 'c']);
  });

  test('progress clamps to target; counter rounds wrap', () {
    var book = const Tracker(
      id: 'b',
      name: 'Kitap',
      kind: TrackerKind.progress,
      items: [TrackerItem(label: '', value: 290, target: 300)],
    );
    book = book.record(0, 25, day1);
    expect(book.items.first.value, 300);
    expect(book.today(day1), 10);
    expect(book.fraction, 1);

    var tesbih = const Tracker(
      id: 't',
      name: 'Tesbih',
      kind: TrackerKind.counter,
      items: [TrackerItem(label: '', value: 0, target: 33)],
    );
    for (var i = 0; i < 33; i++) {
      tesbih = tesbih.record(0, 1, day1);
    }
    expect(tesbih.fraction, 1);
    tesbih = tesbih.record(0, 1, day1);
    expect(tesbih.fraction, closeTo(1 / 33, 1e-9));
    expect(tesbih.resetCount().items.first.value, 0);
    expect(tesbih.resetCount().today(day1), 34);
  });

  test('habit streak counts consecutive local days', () {
    var habit = const Tracker(id: 'h', name: 'Oraza', kind: TrackerKind.habit);
    habit = habit.toggleDay(day1).toggleDay(day2);
    expect(habit.streak(day2), 2);
    // Today still open: yesterday's streak is kept.
    expect(habit.streak(day3), 2);
    habit = habit.toggleDay(day3);
    expect(habit.streak(day3), 3);
    habit = habit.toggleDay(day2);
    expect(habit.streak(day3), 1);
  });

  test('encode/decode round trips and rejects anything inexact', () {
    final list = [kaza().record(2, 3, day1)];
    final json = jsonDecode(jsonEncode(encodeTrackers(list)));
    final back = decodeTrackers(json);
    expect(jsonEncode(encodeTrackers(back)), jsonEncode(encodeTrackers(list)));

    Map<String, dynamic> mutate(void Function(Map<String, dynamic>) f) {
      final copy = jsonDecode(jsonEncode(json)) as Map<String, dynamic>;
      f(copy);
      return copy;
    }

    for (final bad in [
      mutate((j) => j['version'] = 3),
      mutate((j) => j['trackers'][0]['log'] = {}),
      mutate((j) => j['format'] = 'other'),
      mutate((j) => j['trackers'][0]['kind'] = 'mystery'),
      mutate((j) => j['trackers'][0]['items'][0]['value'] = -1),
      mutate((j) => j['trackers'][0]['items'][0]['value'] = 99),
      mutate((j) => j['trackers'][0]['items'][0]['value'] = '3'),
      mutate((j) => j['trackers'][0]['days'] = {'yesterday': 1}),
      mutate((j) => j['trackers'][0]['name'] = ' '),
      mutate((j) => j['trackers'].add(j['trackers'][0])),
    ]) {
      expect(() => decodeTrackers(bad), throwsFormatException);
    }
  });

  test('corrupt storage stays untouched and the book is read-only', () async {
    final store = MemoryTrackerStore('{"format": broken');
    final book = TrackerBook(store: store);
    await book.load();
    expect(book.state, TrackerBookState.failed);
    book.add(kaza());
    await book.flush();
    expect(store.saves, 0);
    expect(store.value, '{"format": broken');
  });

  test('rapid edits are coalesced and persisted in order', () async {
    final store = MemoryTrackerStore();
    final book = TrackerBook(store: store, clock: () => day1);
    await book.load();
    expect(book.state, TrackerBookState.ready);
    book.add(
      const Tracker(
        id: 't',
        name: 'Tesbih',
        kind: TrackerKind.counter,
        items: [TrackerItem(label: '', value: 0, target: 33)],
      ),
    );
    for (var i = 0; i < 50; i++) {
      book.record('t', 0, 1);
    }
    await book.flush();
    expect(store.saves, lessThan(51));
    final restored = TrackerBook(store: store);
    await restored.load();
    expect(restored.byId('t')!.items.single.value, 50);
    expect(restored.byId('t')!.today(day1), 50);
  });

  test('templates all produce valid trackers', () {
    for (final t in trackerTemplates) {
      final tracker = Tracker(
        id: t.key,
        name: t.name,
        kind: t.kind,
        unit: t.unit,
        step: t.step,
        items: switch (t.kind) {
          TrackerKind.debt => [
            for (final l in t.labels)
              TrackerItem(label: l, value: 0, target: 0),
          ],
          TrackerKind.habit => const [],
          _ => [TrackerItem(label: '', value: 0, target: t.target)],
        },
      );
      expect(Tracker.problem(tracker), isNull, reason: t.key);
    }
  });
}
