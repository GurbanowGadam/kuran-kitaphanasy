import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'reader_fixture.dart';

String counter(WidgetTester t) =>
    t.widget<Text>(find.byKey(const Key('page-counter'))).data!;

Future<void> openSearch(WidgetTester t) async {
  await t.tap(find.byKey(const Key('reader-search')));
  await t.pumpAndSettle();
  expect(find.byKey(const Key('quran-search-sheet')), findsOneWidget);
}

Future<void> type(WidgetTester t, String text) async {
  await t.enterText(find.byKey(const Key('quran-search-field')), text);
  await t.pumpAndSettle();
}

/// Results are built lazily; scroll the hit into view, then open it.
Future<void> tapHit(WidgetTester t, int n) async {
  final hit = find.byKey(Key('quran-search-hit-$n'));
  await t.scrollUntilVisible(
    hit,
    200,
    scrollable: find
        .descendant(
          of: find.byKey(const Key('quran-search-results')),
          matching: find.byType(Scrollable),
        )
        .first,
  );
  await t.pumpAndSettle();
  await t.tap(hit);
  await t.pumpAndSettle();
}

/// Text spans drawn with the search mark (a background color).
Iterable<String> markedIn(WidgetTester t, Finder f) sync* {
  for (final e in f.evaluate()) {
    final w = e.widget;
    final span = w is RichText ? w.text : null;
    if (span == null) continue;
    final out = <String>[];
    span.visitChildren((s) {
      if (s is TextSpan && s.style?.backgroundColor != null && s.text != null) {
        out.add(s.text!);
      }
      return true;
    });
    yield* out;
  }
}

void main() {
  testWidgets('search without Türkmen letters, open a result, mark, clear', (
    t,
  ) async {
    await openReader(t);
    expect(find.byKey(const Key('reader-search-bar')), findsNothing);
    await openSearch(t);
    // Before typing: tips.
    expect(find.byKey(const Key('quran-search-help')), findsOneWidget);
    await type(t, 'turkmence');
    expect(
      t.widget<Text>(find.byKey(const Key('quran-search-summary'))).data,
      '10 ýerde, jemi 350 gezek · terjime 10, düşündiriş 0 · 2 sürede',
    );
    expect(find.byKey(const Key('quran-search-hit-0')), findsOneWidget);
    // "N gezek" sits at the right edge of its result (fixture: 35 per group).
    final count = find.byKey(const Key('quran-search-count-0'));
    expect(t.widget<Text>(count).data, '35 gezek');
    expect(
      t.getTopRight(find.byKey(const Key('quran-search-hit-0'))).dx -
          t.getTopRight(count).dx,
      lessThanOrEqualTo(17),
    );
    expect(
      markedIn(
        t,
        find.descendant(
          of: find.byKey(const Key('quran-search-hit-0')),
          matching: find.byType(RichText),
        ),
      ),
      contains('Türkmençe'),
    );
    // The surah filter lists where the word occurs.
    await t.tap(find.byKey(const Key('quran-search-surah')));
    await t.pumpAndSettle();
    expect(find.text('2. Bakara (9)'), findsOneWidget);
    await t.tap(find.text('2. Bakara (9)'));
    await t.pumpAndSettle();
    expect(
      t.widget<Text>(find.byKey(const Key('quran-search-summary'))).data,
      startsWith('Bakara süresinde: 9 ýerde'),
    );
    // Whole word: "turkmen" is only the start of "Türkmençe".
    await type(t, 'turkmen');
    await t.tap(find.byKey(const Key('quran-search-match')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('quran-search-match-wholeWord')).last);
    await t.pumpAndSettle();
    expect(find.textContaining('Hiç zat tapylmady.'), findsOneWidget);
    await t.tap(find.byKey(const Key('quran-search-match')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('quran-search-match-wordStart')).last);
    await t.pumpAndSettle();

    await tapHit(t, 4);
    expect(find.byKey(const Key('quran-search-sheet')), findsNothing);
    expect(counter(t), 'Sahypa 5 (5/9)');
    expect(find.byKey(const Key('reader-search-bar')), findsOneWidget);
    expect(
      markedIn(t, find.byKey(const Key('translation-t6'))),
      everyElement('Türkmen'),
    );

    // The bar reopens the search as it was left.
    await t.tap(find.byKey(const Key('reader-search-again')));
    await t.pumpAndSettle();
    expect(find.text('turkmen'), findsOneWidget);
    expect(find.text('2. Bakara'), findsOneWidget);
    await t.tapAt(const Offset(10, 10));
    await t.pumpAndSettle();

    await t.tap(find.byKey(const Key('reader-search-clear')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('reader-search-bar')), findsNothing);
    expect(markedIn(t, find.byKey(const Key('translation-t6'))), isEmpty);
  });

  testWidgets('a note result opens its note with the words marked', (t) async {
    await openReader(t);
    await openSearch(t);
    await type(t, 'doly tekst');
    await t.tap(find.byKey(const Key('quran-search-scope-notes')));
    await t.pumpAndSettle();
    expect(find.text('Düşündiriş'), findsWidgets);
    await tapHit(t, 0);
    expect(find.byKey(const Key('detail-sheet')), findsOneWidget);
    expect(
      markedIn(
        t,
        find.descendant(
          of: find.byKey(const Key('detail-sheet')),
          matching: find.byType(RichText),
        ),
      ),
      containsAll(['doly', 'tekst']),
    );
  });

  testWidgets('verse reference and surah name go there directly', (t) async {
    await openReader(t);
    await openSearch(t);
    await type(t, '2:7');
    await t.tap(find.byKey(const Key('quran-search-verse')));
    await t.pumpAndSettle();
    expect(counter(t), 'Sahypa 7 (7/9)');
    expect(find.byKey(const Key('reader-search-bar')), findsNothing);

    await openSearch(t);
    await type(t, 'bakar');
    await t.tap(find.byKey(const Key('quran-search-open-surah-2')));
    await t.pumpAndSettle();
    expect(counter(t), 'Sahypa 1 (1/9)');
  });

  testWidgets('Arabic-only mode shows the meal for a result', (t) async {
    await openReader(t);
    await setMode(t, 'arabic');
    expect(find.byKey(const Key('translation-t4')), findsNothing);
    await openSearch(t);
    // Hits: t1, its note, t2, t3, t4 (2:3).
    await type(t, 'tekst');
    await tapHit(t, 4);
    expect(find.byKey(const Key('translation-t4')), findsOneWidget);
  });

  testWidgets('search sheet fits a small phone with large text', (t) async {
    t.view.physicalSize = const Size(320, 640);
    t.view.devicePixelRatio = 1;
    t.platformDispatcher.textScaleFactorTestValue = 1.3;
    addTearDown(t.view.reset);
    addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
    await openReader(t);
    await openSearch(t);
    await type(t, 'turkmence');
    await tapHit(t, 0);
    expect(find.byKey(const Key('reader-search-bar')), findsOneWidget);
    expect(t.takeException(), isNull);
  });
}
