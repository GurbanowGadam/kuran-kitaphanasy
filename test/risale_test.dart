import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kuran_kitaphanasy/main.dart';
import 'package:kuran_kitaphanasy/reader/settings/reader_preferences.dart';
import 'package:kuran_kitaphanasy/risale/data/risale_repository.dart';
import 'package:kuran_kitaphanasy/risale/domain/risale_book.dart';
import 'package:kuran_kitaphanasy/risale/presentation/risale_reader_page.dart';

import 'reader_fixture.dart';

Map<String, dynamic> bundled() =>
    jsonDecode(File('assets/risale/tebigat.json').readAsStringSync());

class _FlakyBundle extends CachingAssetBundle {
  int calls = 0;
  @override
  Future<ByteData> load(String key) async {
    if (calls++ == 0) throw FlutterError('asset missing');
    return rootBundle.load(key);
  }
}

/// Bundled assets are read with real I/O, which fake test time never finishes.
Future<void> settleRisale(WidgetTester t) async {
  final done = find.byWidgetPredicate(
    (w) =>
        w.key == const Key('risale-reader') ||
        w.key == const Key('risale-load-error'),
  );
  for (var i = 0; i < 200 && done.evaluate().isEmpty; i++) {
    await t.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 10)),
    );
    await t.pump();
  }
  await t.pumpAndSettle();
}

Future<void> openTebigat(WidgetTester t) async {
  await t.pumpWidget(QuranApp(data: Future.value(fixture())));
  await t.pumpAndSettle();
  await t.ensureVisible(find.byKey(const Key('risale-book-tebigat')));
  await t.tap(find.byKey(const Key('risale-book-tebigat')));
  await t.pump();
  await settleRisale(t);
}

void main() {
  group('parseRisaleDocument', () {
    test('bundled Tebigat hakda hakykat is complete and faithful', () {
      final doc = parseRisaleDocument(bundled(), expectedId: 'tebigat');
      expect(doc.title, 'Tebigat hakda hakykat');
      expect(doc.pages.length, risaleBooks.single.pageCount);
      expect(doc.toc.first.title, 'TEBIGAT HAKDA HAKYKAT');
      expect(doc.notes.keys, ['p3-1', 'p22-1']);
      final first = doc.pages.first.blocks.first as RisaleArabic;
      expect(first.text, startsWith('بِاسْمِهِ سُبْحَانَهُ'));
      final page9 = doc.pages[8].blocks.first as RisaleParagraph;
      expect(page9.continues, isTrue);
    });

    test('fails closed on schema, page order and note mismatches', () {
      Map<String, dynamic> mutate(void Function(Map<String, dynamic>) f) =>
          bundled()..let(f);
      for (final broken in [
        mutate((j) => j['schema'] = 'v0'),
        mutate((j) => j['id'] = 'other'),
        mutate((j) => (j['pages'] as List).removeLast()),
        mutate((j) => (j['pages'] as List)[1]['number'] = 7),
        mutate((j) => (j['notes'] as List).removeLast()),
        mutate((j) => (j['pages'] as List)[0]['blocks'] = []),
        mutate((j) => (j['pages'] as List)[0]['blocks'][0]['type'] = 'x'),
        mutate((j) => (j['toc'] as List)[0]['page'] = 99),
      ]) {
        expect(
          () => parseRisaleDocument(broken, expectedId: 'tebigat'),
          throwsFormatException,
        );
      }
    });
  });

  testWidgets('Risale-i Nur section sits directly under Hadyslar', (t) async {
    await t.pumpWidget(QuranApp(data: Future.value(fixture())));
    await t.pumpAndSettle();
    await t.ensureVisible(find.byKey(const Key('risale-book-tebigat')));
    expect(find.text('Risale-i Nur'), findsOneWidget);
    expect(find.text('Tebigat hakda hakykat'), findsOneWidget);
    expect(find.text('Bediüzzaman Said Nursi · 45 sahypa'), findsOneWidget);
    expect(
      t.getTopLeft(find.byKey(const Key('risale-section'))).dy,
      greaterThan(t.getBottomLeft(find.text('Sahih Buhari')).dy),
    );
  });

  testWidgets('reader pages, contents, notes and saved position', (t) async {
    await openTebigat(t);
    expect(find.byKey(const Key('risale-reader')), findsOneWidget);
    expect(find.text('Sahypa 1 / 45'), findsOneWidget);

    await t.tap(find.byKey(const Key('risale-next')));
    await t.pumpAndSettle();
    expect(find.text('Sahypa 2 / 45'), findsOneWidget);

    await t.tap(find.byKey(const Key('risale-next')));
    await t.pumpAndSettle();
    await t.dragUntilVisible(
      find.byKey(const Key('risale-note-p3-1')),
      find.byKey(const Key('risale-page-3')),
      const Offset(0, -200),
    );
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('risale-note-p3-1')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('risale-note-sheet')), findsOneWidget);
    expect(find.textContaining('eseriň ýazylmagynyň sebäbi'), findsOneWidget);
    Navigator.of(t.element(find.byKey(const Key('risale-note-sheet')))).pop();
    await t.pumpAndSettle();

    await t.tap(find.byKey(const Key('risale-toc')));
    await t.pumpAndSettle();
    await t.scrollUntilVisible(
      find.text('SOŇLAMA'),
      200,
      scrollable: find.descendant(
        of: find.byKey(const Key('risale-toc-sheet')),
        matching: find.byType(Scrollable),
      ),
    );
    await t.tap(find.text('SOŇLAMA'));
    await t.pumpAndSettle();
    expect(find.text('Sahypa 35 / 45'), findsOneWidget);

    await t.tap(find.byKey(const Key('risale-back')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('risale-reader')), findsNothing);
    expect(find.byKey(const Key('library-title')), findsOneWidget);

    await t.pump(const Duration(seconds: 1));
    await t.tap(find.byKey(const Key('risale-book-tebigat')));
    await t.pump();
    await settleRisale(t);
    expect(find.text('Sahypa 35 / 45'), findsOneWidget);
  });

  testWidgets('text size slider persists with the reading position', (t) async {
    final store = MemoryReaderStore();
    await t.pumpWidget(
      MaterialApp(
        home: RisaleReaderPage(
          book: risaleBooks.single,
          repository: RisaleRepository(),
          store: store,
        ),
      ),
    );
    await settleRisale(t);
    await t.tap(find.byKey(const Key('risale-text-size')));
    await t.pumpAndSettle();
    await t.drag(
      find.byKey(const Key('risale-font-slider')),
      const Offset(400, 0),
    );
    await t.pump(const Duration(seconds: 1));
    final saved = await store.read('risale-tebigat');
    expect(saved?['version'], 1);
    expect(saved?['fontSize'], 30);
    expect(saved?['page'], 1);
  });

  testWidgets('load failure shows Türkmen error and retry recovers', (t) async {
    final bundle = _FlakyBundle();
    await t.pumpWidget(
      MaterialApp(
        home: RisaleReaderPage(
          book: risaleBooks.single,
          repository: RisaleRepository(bundle: bundle),
          store: MemoryReaderStore(),
        ),
      ),
    );
    await settleRisale(t);
    expect(find.byKey(const Key('risale-load-error')), findsOneWidget);
    expect(
      find.text('Kitap ýüklenmedi. Çaklama tekst görkezilmeýär.'),
      findsOneWidget,
    );
    await t.tap(find.byKey(const Key('risale-retry')));
    await t.pump();
    await settleRisale(t);
    expect(find.text('Sahypa 1 / 45'), findsOneWidget);
  });
}

extension<T> on T {
  void let(void Function(T) f) => f(this);
}
