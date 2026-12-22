import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kuran_kitaphanasy/main.dart';
import 'package:kuran_kitaphanasy/reader/domain/quran_juz.dart';
import 'package:kuran_kitaphanasy/reader/presentation/quran_navigation_sheet.dart';
import 'package:kuran_kitaphanasy/reader_data.dart';

import 'reader_fixture.dart';

void main() {
  test('Türkmen ordinals follow the last spoken word', () {
    final shown = {
      for (final n in [1, 2, 6, 9, 10, 16, 20, 29, 30, 40, 50, 60, 90, 100])
        n: turkmenOrdinal(n),
    };
    expect(shown, {
      1: '1-nji',
      2: '2-nji',
      6: '6-njy',
      9: '9-njy',
      10: '10-njy',
      16: '16-njy',
      20: '20-nji',
      29: '29-njy',
      30: '30-njy',
      40: '40-njy',
      50: '50-nji',
      60: '60-njy',
      90: '90-njy',
      100: '100-nji',
    });
  });

  test('Juz begin on the Diyanet 20-page grid of the real pages', () async {
    final data = await ReaderData.load();
    final starts = juzStartPages(data.pages)!;
    expect(starts, hasLength(30));
    expect(starts.first, 0);
    // Reader "Sahypa N" is printed page N: juz n opens on page 20n - 19.
    for (var n = 2; n <= 30; n++) {
      expect(starts[n - 1] + 1, 20 * n - 19, reason: 'juz $n');
    }
    String first(int juz) {
      final v = data.pages[starts[juz - 1]].verses.first;
      return '${v.surah}:${v.ayah}';
    }

    expect(first(1), '1:1');
    expect(first(2), '2:142');
    expect(first(15), '17:1');
    expect(first(30), '78:1');
    expect(juzOfPage(starts, 0), 1);
    expect(juzOfPage(starts, 19), 1);
    expect(juzOfPage(starts, 20), 2);
    expect(juzOfPage(starts, data.pages.length - 1), 30);
  });

  test('Pages without the printed grid give no juz (fail-closed)', () {
    expect(juzStartPages(fixture().pages), isNull);
  });

  Future<void> openNavigation(WidgetTester t) async {
    final data = (await t.runAsync(() => ReaderData.load()))!;
    await t.pumpWidget(QuranApp(data: Future.value(data)));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('book-quran')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('surah-menu')));
    await t.pumpAndSettle();
  }

  testWidgets('Juz tab opens a juz at its first page', (t) async {
    await openNavigation(t);
    // Süreler stays the first tab.
    expect(find.byKey(const Key('surah-name-search')), findsOneWidget);
    await t.tap(find.byKey(const Key('tab-juz')));
    await t.pumpAndSettle();
    expect(find.text('1-nji para'), findsOneWidget);
    expect(find.text('sah. 001–020'), findsOneWidget);
    await t.scrollUntilVisible(
      find.byKey(const Key('juz-15')),
      200,
      scrollable: find.descendant(
        of: find.byKey(const Key('juz-list')),
        matching: find.byType(Scrollable),
      ),
    );
    await t.tap(find.byKey(const Key('juz-15')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('surah-sheet')), findsNothing);
    expect(find.text('Sahypa 281 (281/604)'), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets('Page tab rejects a wrong number and opens a valid one', (
    t,
  ) async {
    await openNavigation(t);
    await t.tap(find.byKey(const Key('tab-page')));
    await t.pumpAndSettle();
    final field = find.byKey(const Key('page-jump-field'));
    await t.enterText(field, '700');
    await t.tap(find.byKey(const Key('page-jump-go')));
    await t.pumpAndSettle();
    expect(find.text('1-den 604-e çenli san ýazyň.'), findsOneWidget);
    expect(find.byKey(const Key('surah-sheet')), findsOneWidget);
    await t.enterText(field, '302');
    await t.pump();
    expect(
      find.descendant(
        of: find.byKey(const Key('page-jump-preview')),
        matching: find.textContaining('16-njy para'),
      ),
      findsOneWidget,
    );
    await t.tap(find.byKey(const Key('page-jump-go')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('surah-sheet')), findsNothing);
    expect(find.text('Sahypa 302 (302/604)'), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets('Tabs fit a narrow phone without overflow', (t) async {
    t.view.physicalSize = const Size(320, 640);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    await openNavigation(t);
    for (final tab in ['tab-juz', 'tab-page', 'tab-surahs']) {
      await t.tap(find.byKey(Key(tab)));
      await t.pumpAndSettle();
      expect(t.takeException(), isNull, reason: tab);
    }
  });

  testWidgets('Fixture without page grid says juz are unavailable', (t) async {
    await openReader(t);
    await t.tap(find.byKey(const Key('surah-menu')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('tab-juz')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('juz-unavailable')), findsOneWidget);
  });

  testWidgets('Every reader sheet is rounded, clipped and has a handle', (
    t,
  ) async {
    await openReader(t);
    for (final key in ['surah-menu', 'bookmarks-menu', 'reader-search']) {
      await t.tap(find.byKey(Key(key)));
      await t.pumpAndSettle();
      final sheet = find.byType(BottomSheet);
      final widget = t.widget<BottomSheet>(sheet);
      final theme = Theme.of(t.element(sheet)).bottomSheetTheme;
      expect(widget.shape ?? theme.shape, isA<RoundedRectangleBorder>());
      expect(widget.clipBehavior ?? theme.clipBehavior, Clip.antiAlias);
      expect(
        widget.showDragHandle ?? theme.showDragHandle,
        isTrue,
        reason: key,
      );
      await t.tapAt(const Offset(10, 10)); // the barrier closes it
      await t.pumpAndSettle();
    }
  });
}
