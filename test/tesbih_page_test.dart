import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kuran_kitaphanasy/main.dart';
import 'package:kuran_kitaphanasy/tesbih/data/tesbih_store.dart';
import 'package:kuran_kitaphanasy/tesbih/domain/tesbih.dart';

import 'reader_fixture.dart';

Future<MemoryTesbihStore> openTesbih(
  WidgetTester t, {
  MemoryTesbihStore? store,
}) async {
  final s = store ?? MemoryTesbihStore();
  await t.pumpWidget(QuranApp(data: Future.value(fixture()), tesbihStore: s));
  await t.pumpAndSettle();
  await t.tap(find.byKey(const Key('tab-tesbih')));
  await t.pumpAndSettle();
  return s;
}

String text(WidgetTester t, String key) =>
    t.widget<Text>(find.byKey(Key(key))).data!;

Future<void> tapBead(WidgetTester t, [int times = 1]) async {
  await t.ensureVisible(find.byKey(const Key('tesbih-tap')));
  await t.pumpAndSettle();
  for (var i = 0; i < times; i++) {
    await t.tap(find.byKey(const Key('tesbih-tap')));
  }
  await t.pumpAndSettle();
}

Future<void> tapVisible(WidgetTester t, Finder f) async {
  await t.ensureVisible(f);
  await t.pumpAndSettle();
  await t.tap(f);
  await t.pumpAndSettle();
}

Map<String, dynamic> saved(MemoryTesbihStore s) => jsonDecode(s.value!);

void main() {
  late List<String> haptics;
  setUp(() {
    haptics = [];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (call) async {
          if (call.method == 'HapticFeedback.vibrate') {
            haptics.add(call.arguments as String);
          }
          return null;
        });
  });

  testWidgets('taps count, a round of 33 completes with a strong vibration', (
    t,
  ) async {
    final store = await openTesbih(t);
    expect(text(t, 'tesbih-name'), 'Subhanalla');
    expect(find.byKey(const Key('tesbih-arabic')), findsOneWidget);
    expect(text(t, 'tesbih-count'), '0');

    await tapBead(t, 3);
    expect(text(t, 'tesbih-count'), '3');
    expect(haptics, everyElement('HapticFeedbackType.lightImpact'));

    await tapBead(t, 30);
    expect(text(t, 'tesbih-count'), '0');
    expect(text(t, 'tesbih-rounds'), 'Tegelek: 1');
    expect(haptics.last, 'HapticFeedbackType.heavyImpact');
    expect(text(t, 'tesbih-stats'), 'Bu gün: 33 · Jemi: 33');
    await t.pump(const Duration(seconds: 1));
    expect(saved(store)['total'], 33);
  });

  testWidgets('dhikrs keep separate counts; undo and target work', (t) async {
    await openTesbih(t);
    await tapBead(t, 2);
    await tapVisible(t, find.byKey(const Key('tesbih-dhikr-elhamdulilla')));
    expect(text(t, 'tesbih-name'), 'Elhamdulilla');
    expect(text(t, 'tesbih-count'), '0');
    await tapBead(t);
    await tapVisible(t, find.byKey(const Key('tesbih-dhikr-subhanalla')));
    expect(text(t, 'tesbih-count'), '2');

    await t.ensureVisible(find.byKey(const Key('tesbih-undo')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('tesbih-undo')));
    await t.pumpAndSettle();
    expect(text(t, 'tesbih-count'), '1');

    await tapVisible(t, find.text('∞'));
    await tapBead(t, 40);
    expect(text(t, 'tesbih-count'), '41');
    expect(text(t, 'tesbih-rounds'), 'Tegelek: 0');

    // The free counter has no Arabic phrase.
    await tapVisible(t, find.byKey(const Key('tesbih-dhikr-erkin')));
    expect(find.byKey(const Key('tesbih-arabic')), findsNothing);
  });

  testWidgets('reset asks first; vibration can be turned off', (t) async {
    final store = await openTesbih(t);
    await tapBead(t, 5);
    await t.tap(find.byKey(const Key('tesbih-reset')));
    await t.pumpAndSettle();
    await t.tap(find.text('Ýatyr'));
    await t.pumpAndSettle();
    expect(text(t, 'tesbih-count'), '5');
    await t.tap(find.byKey(const Key('tesbih-reset')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('tesbih-reset-confirm')));
    await t.pumpAndSettle();
    expect(text(t, 'tesbih-count'), '0');
    expect(text(t, 'tesbih-stats'), 'Bu gün: 5 · Jemi: 5');

    await t.tap(find.byKey(const Key('tesbih-haptics')));
    await t.pumpAndSettle();
    haptics.clear();
    await tapBead(t, 2);
    expect(haptics, isEmpty);
    await t.pump(const Duration(seconds: 1));
    expect(saved(store)['haptics'], isFalse);
  });

  testWidgets('state is restored on the next start', (t) async {
    final store = MemoryTesbihStore(
      jsonEncode(
        const TesbihState()
            .select('salawat')
            .withTarget(100)
            .tap(DateTime.now())
            .state
            .toJson(),
      ),
    );
    await openTesbih(t, store: store);
    expect(text(t, 'tesbih-name'), 'Salawat');
    expect(text(t, 'tesbih-count'), '1');
    expect(find.text('/ 100'), findsOneWidget);
  });

  testWidgets('fits a small phone with large text', (t) async {
    t.view.physicalSize = const Size(320, 568);
    t.view.devicePixelRatio = 1;
    t.platformDispatcher.textScaleFactorTestValue = 1.3;
    addTearDown(t.view.reset);
    addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
    await openTesbih(t);
    expect(t.takeException(), isNull);
    await t.ensureVisible(find.byKey(const Key('tesbih-tap')));
    await tapBead(t);
    expect(text(t, 'tesbih-count'), '1');
  });
}
