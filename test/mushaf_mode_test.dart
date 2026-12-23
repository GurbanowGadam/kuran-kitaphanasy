import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kuran_kitaphanasy/main.dart';
import 'package:kuran_kitaphanasy/reader/presentation/mushaf_page.dart';
import 'package:kuran_kitaphanasy/reader/settings/reader_preferences.dart';
import 'package:kuran_kitaphanasy/reader_data.dart';

import 'reader_fixture.dart';

void main() {
  test('Reader pages map to the printed mushaf pages of the PDF', () async {
    final data = await ReaderData.load();
    // The merged first page is the opening spread: Fatiha and Bakara 1.
    expect(mushafPdfPages(data, data.pages[0]), [2, 3]);
    expect(mushafPdfPages(data, data.pages[1]), [4]);
    expect(mushafPdfPages(data, data.pages.last), [606]);
    expect(mushafAsset(5), 'assets/mushaf/pages/p005.webp');
  });

  test('Mushaf is a remembered mode', () {
    expect(
      ReaderPreferences.restore({
        ...ReaderPreferences().toJson(),
        'mode': 'mushaf',
      }, 604).mode,
      'mushaf',
    );
  });

  testWidgets('Mushaf mode shows the page picture and does not zoom', (
    t,
  ) async {
    final data = (await t.runAsync(() => ReaderData.load()))!;
    await t.pumpWidget(QuranApp(data: Future.value(data)));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('book-quran')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('mode-dropdown')));
    await t.pumpAndSettle();
    // The menu has the bars' colour, not a separate tone.
    final bar = t.widget<AppBar>(find.byType(AppBar)).backgroundColor;
    final menu = find.ancestor(
      of: find.byKey(const Key('mode-mushaf')),
      matching: find.byType(Material),
    );
    expect(t.widget<Material>(menu.last).color, bar);
    await t.tap(find.byKey(const Key('mode-mushaf')));
    await t.pumpAndSettle();
    expect(find.text('Mushaf'), findsOneWidget);
    expect(find.byKey(const Key('mushaf-image-2')), findsOneWidget);
    expect(find.byKey(const Key('mushaf-image-3')), findsOneWidget);
    expect(find.byKey(const Key('reading-surface-1')), findsNothing);
  });

  testWidgets('Without page pictures the mushaf says so (fail-closed)', (
    t,
  ) async {
    await openReader(t);
    await setMode(t, 'mushaf');
    expect(find.byKey(const Key('mushaf-missing')), findsWidgets);
    expect(t.takeException(), isNull);
  });

  testWidgets(
    'Mushaf pages keep the divider but drop the page label (owner)',
    (t) async {
      defaultVerticalPages = true;
      addTearDown(() => defaultVerticalPages = false);
      await openReader(t);
      expect(find.byKey(const Key('page-end-1')), findsOneWidget);
      await setMode(t, 'mushaf');
      expect(find.byKey(const Key('vertical-pages')), findsOneWidget);
      expect(find.byKey(const Key('page-divider-1')), findsOneWidget);
      expect(find.byKey(const Key('page-end-1')), findsNothing);
    },
  );
}
