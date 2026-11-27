import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kuran_kitaphanasy/reader/presentation/pinch_text_size.dart';

/// Two fingers start [start] apart around [center] and spread to [end] apart,
/// drifting by [drift] on the way. Returns the fingers still pressed.
Future<List<TestGesture>> spread(
  WidgetTester t,
  Offset center, {
  double start = 100,
  double end = 200,
  Offset drift = Offset.zero,
}) async {
  final a = await t.startGesture(center - Offset(start / 2, 0), pointer: 7);
  await t.pump();
  final b = await t.startGesture(center + Offset(start / 2, 0), pointer: 8);
  await t.pump();
  for (var i = 1; i <= 5; i++) {
    final half = (start + (end - start) * i / 5) / 2;
    final d = drift * (i / 5);
    await a.moveTo(center - Offset(half, 0) + d);
    await b.moveTo(center + Offset(half, 0) + d);
    await t.pump();
  }
  return [a, b];
}

Future<void> lift(WidgetTester t, List<TestGesture> fingers) async {
  for (final g in fingers) {
    await g.up();
  }
  await t.pump();
}

void main() {
  testWidgets('pinch reports the size live while the fingers move', (t) async {
    final factors = <double>[];
    var starts = 0;
    await t.pumpWidget(
      MaterialApp(
        home: PinchTextSize(
          onStart: () => starts++,
          onScale: factors.add,
          label: () => '${(18 * (factors.lastOrNull ?? 1)).round()}',
          child: const SizedBox.expand(),
        ),
      ),
    );
    final center = t.getCenter(find.byType(PinchTextSize));
    final fingers = await spread(t, center);
    expect(starts, 1);
    expect(factors.length, greaterThan(2), reason: 'live, not only at the end');
    expect(factors.last, closeTo(2, .01));
    expect(find.text('Harplar: 36'), findsOneWidget);
    await lift(t, fingers);
    expect(find.textContaining('Harplar'), findsNothing);

    // Pinching in shrinks; a tiny wobble keeps the starting size.
    factors.clear();
    await lift(t, await spread(t, center, start: 200, end: 100));
    expect(factors.last, closeTo(.5, .01));
    factors.clear();
    await lift(t, await spread(t, center, start: 100, end: 104));
    expect(factors.every((f) => f == 1), isTrue);
  });

  testWidgets('one finger never counts as a pinch', (t) async {
    final factors = <double>[];
    await t.pumpWidget(
      MaterialApp(
        home: PinchTextSize(
          onScale: factors.add,
          child: const SizedBox.expand(),
        ),
      ),
    );
    await t.dragFrom(const Offset(100, 100), const Offset(200, 0));
    await t.pump();
    expect(factors, isEmpty);
  });

  testWidgets('pages and lists stay still while two fingers are down', (
    t,
  ) async {
    final pages = PageController();
    final list = ScrollController();
    addTearDown(pages.dispose);
    addTearDown(list.dispose);
    await t.pumpWidget(
      MaterialApp(
        home: PinchTextSize(
          onScale: (_) {},
          child: PageView(
            controller: pages,
            children: [
              ListView(
                controller: list,
                children: [
                  for (var i = 0; i < 80; i++)
                    SizedBox(height: 40, child: Text('$i')),
                ],
              ),
              const SizedBox.expand(),
            ],
          ),
        ),
      ),
    );
    final center = t.getCenter(find.byType(PageView));
    // Fingers drift sideways and up while pinching.
    await lift(t, await spread(t, center, drift: const Offset(-150, -150)));
    await t.pumpAndSettle();
    expect(pages.page, 0);
    expect(list.offset, 0);

    // One finger scrolls as before once the pinch is over.
    await t.drag(find.byType(ListView), const Offset(0, -200));
    await t.pumpAndSettle();
    expect(list.offset, greaterThan(100));
  });
}
