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

  test('kaza history merges taps, keeps old lines and round trips', () {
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
    // Owner 2026-12-24: the written history keeps old lines (no 31 days).
    final later = k.record(2, 1, DateTime(2027, 3, 25, 8));
    expect(later.log.length, k.log.length + 1);
    expect(later.log.first.time, k.log.first.time);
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

  test('loading keeps only kaza and deletes the other trackers', () async {
    // Owner 2026-12-24: the Hasaplar tab and every tracker but kaza go.
    final store = MemoryTrackerStore(
      jsonEncode(
        encodeTrackers([
          const Tracker(id: 'h', name: 'Oraza', kind: TrackerKind.habit),
          kaza(days: 4),
          const Tracker(
            id: 'b',
            name: 'Kitap',
            kind: TrackerKind.progress,
            items: [TrackerItem(label: '', value: 3, target: 300)],
          ),
        ]),
      ),
    );
    final book = TrackerBook(store: store, clock: () => day1);
    await book.load();
    await book.flush();
    expect(book.trackers.map((t) => t.id), [kazaTrackerId]);
    // The old template kaza was adopted with its numbers.
    expect(book.kaza!.total, 24);
    final saved = decodeTrackers(jsonDecode(store.value!));
    expect(saved.map((t) => t.id), [kazaTrackerId]);
    expect(jsonDecode(store.value!)['version'], 3);

    // Nothing to delete: nothing written.
    final quiet = MemoryTrackerStore(store.value);
    await TrackerBook(store: quiet, clock: () => day1).load();
    expect(quiet.saves, 0);
  });

  test('the user adds, renames and deletes kinds of their own', () {
    var k = Tracker.kaza(day1);
    expect(k.rowLabelProblem('Ertir'), isNotNull);
    expect(k.rowLabelProblem(' '), isNotNull);
    k = k.addKazaRow('Oraza kazasy', 30, day1);
    expect(k.items.map((i) => i.label).last, 'Oraza kazasy');
    expect((k.items[6].value, k.items[6].target), (30, 30));
    expect(k.isCustomRow(6), isTrue);
    expect(k.isCustomRow(5), isFalse);
    // Same name (any case) is refused.
    expect(k.addKazaRow('oraza KAZASY', 1, day1).items.length, 7);
    k = k.addKazaRow('Tilawat sejdesi', 0, day1);
    k = k.record(6, 2, day1).adjustDebt(7, 5, day1).adjustDebt(0, 3, day1);
    expect(Tracker.problem(k), isNull);
    // Round trip at version 3.
    final json = jsonDecode(jsonEncode(encodeTrackers([k])));
    expect(json['version'], 3);
    expect(decodeTrackers(json).single.items.length, 8);

    k = k.renameKazaRow(6, 'Oraza');
    expect(k.items[6].label, 'Oraza');
    expect(k.renameKazaRow(0, 'Sabah').items[0].label, 'Ertir');
    expect(k.renameKazaRow(6, 'Öýle').items[6].label, 'Oraza');

    // Deleting row 6 drops its history and shifts row 7's lines down.
    final before = k.log.where((e) => e.item == 7).length;
    k = k.removeKazaRow(6);
    expect(k.items.map((i) => i.label).skip(6), ['Tilawat sejdesi']);
    expect(k.log.where((e) => e.item == 6).length, before);
    expect(k.log.any((e) => e.item >= k.items.length), isFalse);
    expect(k.removeKazaRow(2).items.length, 7);
    expect(Tracker.problem(k), isNull);

    // Typing a number sets the remaining count, written as a change.
    k = k.setRemaining(1, 12, day1);
    expect(k.items[1].value, 12);
    expect(k.log.last.kind, TrackerEventKind.debt);
  });

  test('kaza rows: six prayers first, unique names', () {
    final k = Tracker.kaza(day1).addKazaRow('Oraza', 1, day1);
    expect(
      Tracker.problem(
        k.copyWith(
          items: [
            ...k.items,
            const TrackerItem(label: 'oraza', value: 0, target: 0),
          ],
        ),
      ),
      'kaza',
    );
    expect(
      Tracker.problem(k.copyWith(items: [...k.items.skip(1), k.items.first])),
      'kaza',
    );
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
      mutate((j) => j['version'] = 4),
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
    book.adjustDebt(0, 3);
    await book.flush();
    expect(store.saves, 0);
    expect(store.value, '{"format": broken');
  });

  test('rapid edits are coalesced and persisted in order', () async {
    final store = MemoryTrackerStore();
    final book = TrackerBook(store: store, clock: () => day1);
    await book.load();
    expect(book.state, TrackerBookState.ready);
    book.setRemaining(0, 100);
    for (var i = 0; i < 50; i++) {
      book.record(0, 1);
    }
    await book.flush();
    expect(store.saves, lessThan(52));
    final restored = TrackerBook(store: store);
    await restored.load();
    expect(restored.kaza!.items.first.value, 50);
    expect(restored.kaza!.today(day1), 50);
  });
}
