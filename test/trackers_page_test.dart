import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kuran_kitaphanasy/main.dart';
import 'package:kuran_kitaphanasy/trackers/data/tracker_book.dart';
import 'package:kuran_kitaphanasy/trackers/domain/tracker.dart';

import 'reader_fixture.dart';

Future<MemoryTrackerStore> openTrackers(
  WidgetTester t, {
  MemoryTrackerStore? store,
}) async {
  final s = store ?? MemoryTrackerStore();
  await t.pumpWidget(QuranApp(data: Future.value(fixture()), trackerStore: s));
  await t.pumpAndSettle();
  await t.tap(find.byKey(const Key('tab-trackers')));
  await t.pumpAndSettle();
  return s;
}

Future<void> chooseTemplate(WidgetTester t, String key) async {
  await t.tap(find.byKey(const Key('tracker-add')));
  await t.pumpAndSettle();
  await t.ensureVisible(find.byKey(Key('template-$key')));
  await t.pumpAndSettle();
  await t.tap(find.byKey(Key('template-$key')));
  await t.pumpAndSettle();
}

Future<void> save(WidgetTester t) async {
  await t.tap(find.byKey(const Key('editor-save')));
  await t.pumpAndSettle();
}

List<Tracker> saved(MemoryTrackerStore s) =>
    decodeTrackers(jsonDecode(s.value!));

/// The single tracker besides the pinned kaza.
Tracker only(MemoryTrackerStore s) => saved(s).where((t) => !t.isKaza).single;

Tracker kazaOf(MemoryTrackerStore s) => saved(s).firstWhere((t) => t.isKaza);

Future<void> openKaza(WidgetTester t) async {
  await t.tap(find.byKey(const Key('kaza-open')));
  await t.pumpAndSettle();
}

String valueText(WidgetTester t, String id) {
  final w = t.widget(find.byKey(Key('tracker-value-$id')));
  return w is Text ? (w.data ?? w.textSpan!.toPlainText()) : '';
}

void main() {
  testWidgets(
    'bottom navigation shows Kitaphana, Hasaplar, Tesbih, Sazlamalar as icons',
    (t) async {
      await t.pumpWidget(QuranApp(data: Future.value(fixture())));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('main-navigation')), findsOneWidget);
      expect(find.byKey(const Key('library-title')), findsOneWidget);
      // Four tabs, Tesbih to the right of Hasaplar.
      final tabs = ['library', 'trackers', 'tesbih', 'settings'];
      final xs = [
        for (final k in tabs) t.getCenter(find.byKey(Key('tab-$k'))).dx,
      ];
      expect(xs, [...xs]..sort());
      for (final label in ['Kitaphana', 'Hasaplar', 'Tesbih', 'Sazlamalar']) {
        // Icons only: the name is a tooltip, never a visible label.
        expect(
          find.descendant(
            of: find.byKey(const Key('main-navigation')),
            matching: find.byTooltip(label),
          ),
          findsOneWidget,
        );
      }
      expect(
        t
            .widget<NavigationBar>(find.byKey(const Key('main-navigation')))
            .labelBehavior,
        NavigationDestinationLabelBehavior.alwaysHide,
      );
      await t.tap(find.byKey(const Key('tab-trackers')));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('trackers-empty')), findsOneWidget);
      // System back from another tab returns to the library, not out of the app.
      await t.binding.handlePopRoute();
      await t.pumpAndSettle();
      expect(
        find.byKey(const Key('library-title')).hitTestable(),
        findsOneWidget,
      );
      // The reader stays full screen without the bottom navigation.
      await t.tap(find.byKey(const Key('book-quran')));
      await t.pumpAndSettle();
      expect(
        find.byKey(const Key('main-navigation')).hitTestable(),
        findsNothing,
      );
    },
  );

  testWidgets('kaza is pinned first, not a template, and cannot be deleted', (
    t,
  ) async {
    final store = await openTrackers(t);
    expect(find.byKey(const Key('kaza-card')), findsOneWidget);
    expect(valueText(t, 'kaza'), 'Galan namazlaryňyzy giriziň');
    // Other trackers still start from the hint below the pinned card.
    expect(find.byKey(const Key('trackers-empty')), findsOneWidget);
    await t.tap(find.byKey(const Key('tracker-add')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('template-kaza')), findsNothing);
    expect(trackerTemplates.map((t) => t.key), isNot(contains('kaza')));
    await t.tap(find.byKey(const Key('template-habit')));
    await t.pumpAndSettle();
    await t.enterText(find.byKey(const Key('editor-name')), 'Oraza');
    await save(t);
    final id = only(store).id;
    // The new tracker sits below kaza and cannot be moved above it.
    expect(
      t.getTopLeft(find.byKey(const Key('kaza-card'))).dy,
      lessThan(t.getTopLeft(find.byKey(Key('tracker-$id'))).dy),
    );
    await t.tap(find.byKey(Key('tracker-menu-$id')));
    await t.pumpAndSettle();
    expect(find.text('Ýokary süýşür'), findsNothing);
    await t.tapAt(Offset.zero);
    await t.pumpAndSettle();
    expect(saved(store).first.id, kazaTrackerId);
    expect(find.byKey(const Key('tracker-menu-kaza')), findsNothing);
  });

  testWidgets('kaza detail: set up, make up, history and 30-day chart', (
    t,
  ) async {
    final store = await openTrackers(t);
    await openKaza(t);
    await t.scrollUntilVisible(
      find.byKey(const Key('kaza-history-empty')),
      200,
      scrollable: find.byType(Scrollable).last,
    );
    await t.drag(find.byKey(const Key('kaza-page')), const Offset(0, 2000));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('kaza-setup')));
    await t.pumpAndSettle();
    // Fixed rows: no name, no adding or removing prayers.
    expect(find.byKey(const Key('editor-name')), findsNothing);
    expect(find.byKey(const Key('editor-item-add')), findsNothing);
    expect(find.byKey(const Key('editor-item-remove-0')), findsNothing);
    await t.enterText(find.byKey(const Key('editor-years')), '1');
    await t.enterText(find.byKey(const Key('editor-days')), '10');
    await t.tap(find.byKey(const Key('editor-fill')));
    await t.pumpAndSettle();
    await save(t);
    var k = kazaOf(store);
    expect(k.items.map((i) => i.label), kazaPrayers);
    expect(k.items.every((i) => i.value == 375 && i.target == 375), isTrue);
    expect(k.log.map((e) => (e.kind, e.amount)), [
      for (var i = 0; i < 6; i++) (TrackerEventKind.debt, 375),
    ]);

    await t.tap(find.byKey(const Key('kaza-done-0')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('kaza-done-0')));
    await t.tap(find.byKey(const Key('kaza-undo-0')));
    await t.pumpAndSettle();
    // Several at once through the amount dialog.
    await t.tap(find.byKey(const Key('kaza-amount-1')));
    await t.pumpAndSettle();
    await t.enterText(find.byKey(const Key('amount-field')), '5');
    await t.tap(find.byKey(const Key('amount-add')));
    await t.pumpAndSettle();
    // New debt raises the remaining count without touching progress.
    await t.tap(find.byKey(const Key('kaza-amount-2')));
    await t.pumpAndSettle();
    await t.enterText(find.byKey(const Key('amount-field')), '4');
    // For namaz the word is kaza, never bergi.
    expect(find.text('Kaza goş'), findsOneWidget);
    expect(find.text('Bergä goş'), findsNothing);
    await t.tap(find.byKey(const Key('amount-subtract')));
    await t.pumpAndSettle();

    k = kazaOf(store);
    expect(k.items[0].value, 374);
    expect(k.items[1].value, 370);
    expect(k.items[2].value, 379);
    expect(k.items[2].target, 379);
    expect(k.today(DateTime.now()), 6);
    // Totals live on the Hasaplar card only; the page starts with prayers.
    expect(find.byKey(const Key('kaza-done-total')), findsNothing);
    expect(find.byKey(const Key('kaza-total')), findsNothing);
    expect(find.byKey(const Key('kaza-setup')), findsNothing);
    expect(
      t.widget<Text>(find.byKey(const Key('kaza-30-total'))).data,
      'Jemi: 6 namaz',
    );
    expect(find.byKey(const Key('kaza-estimate')), findsOneWidget);
    // History: two taps merged, the undo, the dialog amount, the new debt.
    for (final line in [
      'Ikindi  Kaza 4 goşuldy',
      'Öýle  +5 kaza edildi',
      'Ertir  1 yza alyndy',
      'Ertir  +2 kaza edildi',
    ]) {
      await t.scrollUntilVisible(
        find.text(line, findRichText: true),
        100,
        scrollable: find.byType(Scrollable).last,
      );
    }
    expect(
      find.text('Ertir  +2 kaza edildi', findRichText: true),
      findsOneWidget,
    );

    expect(k.log.map((e) => (e.item, e.kind, e.amount)).skip(6), [
      (0, TrackerEventKind.done, 2),
      (0, TrackerEventKind.undo, 1),
      (1, TrackerEventKind.done, 5),
      (2, TrackerEventKind.debt, 4),
    ]);

    // Back on Hasaplar the short card shows the same totals.
    await t.pageBack();
    await t.pumpAndSettle();
    expect(valueText(t, 'kaza'), 'Galan: 2248 namaz');
    expect(find.text('Bu gün: 6 · Tamamlanan: 0%'), findsOneWidget);
  });

  testWidgets('a kaza tracker from the old template is adopted, not lost', (
    t,
  ) async {
    final old = {
      'format': trackerFormat,
      'version': 1,
      'trackers': [
        {
          'id': 'tabc0',
          'name': 'Meniň kazam',
          'kind': 'debt',
          'unit': 'namaz',
          'step': 1,
          'createdAt': 0,
          'items': [
            for (final p in kazaPrayers)
              {'label': p, 'value': 90, 'target': 100},
          ],
          'days': {'2026-11-20': 60},
        },
      ],
    };
    final store = await openTrackers(
      t,
      store: MemoryTrackerStore(jsonEncode(old)),
    );
    expect(valueText(t, 'kaza'), 'Galan: 540 namaz');
    expect(find.byKey(const Key('trackers-empty')), findsOneWidget);
    await openKaza(t);
    await t.tap(find.byKey(const Key('kaza-done-5')));
    await t.pumpAndSettle();
    final all = saved(store);
    expect(all.single.id, kazaTrackerId);
    expect(all.single.items[5].value, 89);
    expect(all.single.days['2026-11-20'], 60);
  });

  testWidgets('Hasaplar no longer offers a tesbih template', (t) async {
    await openTrackers(t);
    await t.tap(find.byKey(const Key('tracker-add')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('template-tesbih')), findsNothing);
    expect(trackerTemplates.map((t) => t.key), isNot(contains('tesbih')));
  });

  testWidgets('an existing counter (old tesbih) still counts and resets', (
    t,
  ) async {
    final store = await openTrackers(
      t,
      store: MemoryTrackerStore(
        jsonEncode(
          encodeTrackers([
            const Tracker(
              id: 'old',
              name: 'Tesbih',
              kind: TrackerKind.counter,
              unit: 'gezek',
              items: [TrackerItem(label: '', value: 0, target: 33)],
            ),
          ]),
        ),
      ),
    );
    final id = only(store).id;
    for (var i = 0; i < 3; i++) {
      await t.tap(find.byKey(Key('tracker-inc-$id')));
    }
    await t.pumpAndSettle();
    expect(valueText(t, id), '3 / 33');
    expect(find.text('Bu gün: 3 gezek'), findsOneWidget);
    await t.tap(find.byKey(Key('tracker-menu-$id')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('tracker-reset')));
    await t.pumpAndSettle();
    expect(valueText(t, id), '0 / 33');
    expect(find.text('Bu gün: 3 gezek'), findsOneWidget);
  });

  testWidgets('custom progress tracker, edit and delete', (t) async {
    final store = await openTrackers(t);
    await chooseTemplate(t, 'custom');
    await t.tap(find.byKey(const Key('editor-kind')));
    await t.pumpAndSettle();
    await t.tap(find.text('Maksada çenli').last);
    await t.pumpAndSettle();
    await t.enterText(find.byKey(const Key('editor-name')), 'Riýazus-salihin');
    await t.enterText(find.byKey(const Key('editor-unit')), 'sahypa');
    await save(t);
    // Target is required for progress: fail closed, stay on the form.
    expect(find.text('San giriziň'), findsOneWidget);
    await t.enterText(find.byKey(const Key('editor-target')), '400');
    await t.enterText(find.byKey(const Key('editor-value')), '500');
    await save(t);
    expect(find.text('Maksatdan köp bolup bilmez'), findsOneWidget);
    await t.enterText(find.byKey(const Key('editor-value')), '20');
    await save(t);
    final id = only(store).id;
    expect(valueText(t, id), '20 / 400 sahypa · 5%');
    await t.tap(find.byKey(Key('tracker-amount-$id-0')));
    await t.pumpAndSettle();
    await t.enterText(find.byKey(const Key('amount-field')), '25');
    await t.tap(find.byKey(const Key('amount-add')));
    await t.pumpAndSettle();
    expect(valueText(t, id), '45 / 400 sahypa · 11%');

    await t.tap(find.byKey(Key('tracker-menu-$id')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('tracker-edit')));
    await t.pumpAndSettle();
    await t.enterText(find.byKey(const Key('editor-name')), 'Hadys kitaby');
    await save(t);
    expect(find.text('Hadys kitaby'), findsOneWidget);
    expect(only(store).today(DateTime.now()), 25);

    await t.tap(find.byKey(Key('tracker-menu-$id')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('tracker-delete')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('tracker-delete-confirm')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('trackers-empty')), findsOneWidget);
    expect(saved(store).map((t) => t.id), [kazaTrackerId]);
  });

  testWidgets('habit marks today and shows the streak', (t) async {
    final store = await openTrackers(t);
    await chooseTemplate(t, 'habit');
    await t.enterText(find.byKey(const Key('editor-name')), 'Oraza');
    await save(t);
    final id = only(store).id;
    expect(valueText(t, id), 'Yzygiderlilik: 0 gün');
    await t.tap(find.byKey(Key('tracker-today-$id')));
    await t.pumpAndSettle();
    expect(valueText(t, id), 'Yzygiderlilik: 1 gün');
    expect(find.text('Bu gün edildi'), findsOneWidget);
    final yesterday = DateTime.now().subtract(const Duration(days: 1));
    await t.tap(find.byKey(Key('tracker-day-$id-${dayKey(yesterday)}')));
    await t.pumpAndSettle();
    expect(valueText(t, id), 'Yzygiderlilik: 2 gün');
  });

  testWidgets('corrupt saved trackers are shown as an error, never replaced', (
    t,
  ) async {
    final store = await openTrackers(t, store: MemoryTrackerStore('[oops'));
    expect(find.byKey(const Key('trackers-load-error')), findsOneWidget);
    expect(find.byKey(const Key('tracker-add')), findsNothing);
    await t.tap(find.byKey(const Key('trackers-retry')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('trackers-load-error')), findsOneWidget);
    expect(store.saves, 0);
    expect(store.value, '[oops');
  });

  testWidgets('Sazlamalar exports and restores trackers through clipboard', (
    t,
  ) async {
    String? clipboard;
    t.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.setData') {
          clipboard = (call.arguments as Map)['text'] as String;
        }
        if (call.method == 'Clipboard.getData') return {'text': clipboard};
        return null;
      },
    );
    addTearDown(
      () => t.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );
    final backup = jsonEncode(
      encodeTrackers([
        const Tracker(id: 'a', name: 'Oraza', kind: TrackerKind.habit),
      ]),
    );
    final store = MemoryTrackerStore(backup);
    await t.pumpWidget(
      QuranApp(data: Future.value(fixture()), trackerStore: store),
    );
    await t.pumpAndSettle();
    // Export works before the Hasaplar tab was ever opened.
    await t.tap(find.byKey(const Key('tab-settings')));
    await t.pumpAndSettle();
    await t.ensureVisible(find.byKey(const Key('settings-export')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('settings-export')));
    await t.pumpAndSettle();
    expect(decodeTrackers(jsonDecode(clipboard!)).map((t) => t.name), [
      kazaTrackerName,
      'Oraza',
    ]);

    await t.ensureVisible(find.byKey(const Key('settings-import')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('settings-import')));
    await t.pumpAndSettle();
    await t.enterText(find.byKey(const Key('import-field')), '{"x": 1}');
    await t.tap(find.byKey(const Key('import-confirm')));
    await t.pumpAndSettle();
    expect(
      find.text('Ätiýaçlyk nusga nädogry. Hiç zat üýtgedilmedi.'),
      findsOneWidget,
    );
    clipboard = jsonEncode(
      encodeTrackers([
        const Tracker(id: 'b', name: 'Sadaka', kind: TrackerKind.habit),
        const Tracker(id: 'c', name: 'Zikir', kind: TrackerKind.habit),
      ]),
    );
    await t.tap(find.byKey(const Key('import-paste')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('import-confirm')));
    await t.pumpAndSettle();
    expect(
      find.text(
        'Häzirki 2 hasap ätiýaçlyk nusgadaky 2 hasap bilen çalşyrylar.',
      ),
      findsOneWidget,
    );
    await t.tap(find.byKey(const Key('import-replace')));
    await t.pumpAndSettle();
    expect(decodeTrackers(jsonDecode(store.value!)).map((t) => t.name), [
      kazaTrackerName,
      'Sadaka',
      'Zikir',
    ]);
  });

  testWidgets('every tracker kind fits 320px at 1.8x text', (t) async {
    t.view.physicalSize = const Size(320, 640);
    t.view.devicePixelRatio = 1;
    t.platformDispatcher.textScaleFactorTestValue = 1.8;
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
    final store = MemoryTrackerStore(
      jsonEncode(
        encodeTrackers([
          Tracker.kaza(DateTime(2026))
              .withRemaining(List.filled(6, 20000), DateTime.now())
              .record(0, 7655, DateTime.now())
              .record(3, 12, DateTime.now()),
          for (final tpl in trackerTemplates)
            Tracker(
              id: tpl.key,
              name: tpl.name,
              kind: tpl.kind,
              unit: tpl.unit,
              step: tpl.step,
              items: switch (tpl.kind) {
                TrackerKind.debt => [
                  for (final l in tpl.labels)
                    TrackerItem(label: l, value: 12345, target: 20000),
                ],
                TrackerKind.habit => const [],
                _ => [TrackerItem(label: '', value: 7, target: tpl.target)],
              },
            ),
        ]),
      ),
    );
    await openTrackers(t, store: store);
    expect(t.takeException(), isNull);
    for (final tpl in trackerTemplates) {
      await t.scrollUntilVisible(
        find.byKey(Key('tracker-${tpl.key}')),
        200,
        scrollable: find.byType(Scrollable).last,
      );
      await t.pumpAndSettle();
      expect(t.takeException(), isNull, reason: tpl.key);
    }
    await t.scrollUntilVisible(
      find.byKey(const Key('kaza-open')),
      -200,
      scrollable: find.byType(Scrollable).last,
    );
    await openKaza(t);
    expect(t.takeException(), isNull);
    await t.scrollUntilVisible(
      find.text('Agşam  +12 kaza edildi', findRichText: true),
      200,
      scrollable: find.byType(Scrollable).last,
    );
    expect(t.takeException(), isNull);
    await t.pageBack();
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('tab-settings')));
    await t.pumpAndSettle();
    expect(t.takeException(), isNull);
  });
}
