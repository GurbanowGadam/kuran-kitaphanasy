import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kuran_kitaphanasy/reader/presentation/pinch_text_size.dart';

/// Two fingers start [start] apart around [center] and spread to [end] apart.
/// Returns the fingers still pressed.
Future<List<TestGesture>> spread(
  WidgetTester t,
  Offset center, {
  double start = 100,
  double end = 200,
}) async {
  final a = await t.startGesture(center - Offset(start / 2, 0), pointer: 7);
  final b = await t.startGesture(center + Offset(start / 2, 0), pointer: 8);
  for (var i = 1; i <= 5; i++) {
    final half = (start + (end - start) * i / 5) / 2;
    await a.moveTo(center - Offset(half, 0));
    await b.moveTo(center + Offset(half, 0));
    await t.pump();
  }
  return [a, b];
}

Future<void> pinch(
  WidgetTester t,
  Offset center, {
  double start = 100,
  double end = 200,
}) async {
  for (final g in await spread(t, center, start: start, end: end)) {
    await g.up();
  }
  await t.pump();
}

void main() {
  testWidgets('pinch reports one factor when the fingers lift', (t) async {
    final factors = <double>[];
    await t.pumpWidget(
      MaterialApp(
        home: PinchTextSize(
          onScale: factors.add,
          preview: (f) => '${(18 * f).round()}',
          child: const SizedBox.expand(),
        ),
      ),
    );
    final center = t.getCenter(find.byType(PinchTextSize));
    final fingers = await spread(t, center);
    expect(factors, isEmpty, reason: 'not live: applied only at the end');
    expect(find.text('Harplar: 36'), findsOneWidget);
    for (final g in fingers) {
      await g.up();
    }
    await t.pump();
    expect(factors, hasLength(1));
    expect(factors.single, closeTo(2, .01));
    expect(find.textContaining('Harplar'), findsNothing);

    // Pinching in shrinks; a tiny wobble changes nothing.
    await pinch(t, center, start: 200, end: 100);
    expect(factors.last, closeTo(.5, .01));
    await pinch(t, center, start: 100, end: 104);
    expect(factors, hasLength(2));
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
}
