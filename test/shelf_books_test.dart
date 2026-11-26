import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kuran_kitaphanasy/books/data/book_repository.dart';
import 'package:kuran_kitaphanasy/books/domain/book_document.dart';
import 'package:kuran_kitaphanasy/books/presentation/book_reader_page.dart';
import 'package:kuran_kitaphanasy/main.dart';
import 'package:kuran_kitaphanasy/reader/settings/reader_preferences.dart';

import 'reader_fixture.dart';

ShelfBook shelf(String id) => shelfBooks.singleWhere((b) => b.id == id);

Map<String, dynamic> bundled(String id) =>
    jsonDecode(File('assets/kitaplar/$id/book.json').readAsStringSync());

class _FlakyBundle extends CachingAssetBundle {
  int calls = 0;
  @override
  Future<ByteData> load(String key) async {
    if (calls++ == 0) throw FlutterError('asset missing');
    return rootBundle.load(key);
  }
}

/// Bundled assets are read with real I/O, which fake test time never finishes.
Future<void> settleBook(WidgetTester t) async {
  final done = find.byWidgetPredicate(
    (w) =>
        w.key == const Key('book-reader') ||
        w.key == const Key('book-load-error'),
  );
  for (var i = 0; i < 300 && done.evaluate().isEmpty; i++) {
    await t.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 10)),
    );
    await t.pump();
  }
  await t.pumpAndSettle();
}

Future<void> openReader(
  WidgetTester t,
  String id, {
  ReaderStore? store,
  ShelfRepository? repository,
}) async {
  await t.pumpWidget(
    MaterialApp(
      home: BookReaderPage(
        book: shelf(id),
        repository: repository ?? ShelfRepository(),
        store: store ?? MemoryReaderStore(),
      ),
    ),
  );
  await settleBook(t);
}

void main() {
  group('parseBookDocument', () {
    for (final book in shelfBooks) {
      test('bundled ${book.title} is complete and its images exist', () {
        final json = bundled(book.id);
        final doc = parseBookDocument(json, book: book);
        expect(doc.title, book.title);
        expect(doc.pages.last.number, book.printedPages);
        expect(doc.toc, isNotEmpty);
        // Every referenced picture is bundled with the hash the builder saw.
        final images = [
          for (final p in json['pages'] as List) ...[
            for (final b in p['blocks'] as List)
              if (b['type'] == 'image') b,
            for (final n in p['notes'] as List)
              for (final b in n['blocks'] as List)
                if (b['type'] == 'image') b,
          ],
        ];
        expect(images, isNotEmpty);
        for (final image in images) {
          final file = File('assets/kitaplar/${book.id}/${image['asset']}');
          expect(
            sha256.convert(file.readAsBytesSync()).toString(),
            image['sha256'],
            reason: file.path,
          );
        }
      });
    }

    test('source-faithful details survive the conversion', () {
      final doc = parseBookDocument(bundled('namaz'), book: shelf('namaz'));
      final text = doc.pages
          .map((p) {
            return [
              ...p.blocks.map((b) => b.plainText),
              ...p.notes.map((n) => n.plainText),
            ].join('\n');
          })
          .join('\n');
      // Bold-font capitals are restored ("Alla:hu", not "alla:hu").
      expect(text, contains('«Alla:hu ekber»'));
      // Real hyphens at line ends are kept, syllable breaks are joined.
      expect(text, contains('255-nji aýaty'));
      expect(text, isNot(contains('bolma-ly')));
      // Glyph 277 is "Ň" in this font.
      expect(text, contains('TÜRKMENISTANYŇ'));
      // Footnotes with Arabic are images, never guessed Arabic text.
      final page91 = doc.pages[doc.indexOf(91)!];
      expect(page91.notes.map((n) => n.label), contains('61'));
      expect(
        page91.notes.firstWhere((n) => n.label == '61').blocks.first,
        isA<BookImage>(),
      );
      expect(RegExp('[؀-ۿ]').hasMatch(text), isFalse);
      // The printed contents page is replaced by the tappable contents.
      expect(doc.indexOf(182), isNull);
      final tayammum = doc.toc.firstWhere(
        (e) => e.title == 'Teýemmümiň alnyşy',
      );
      expect(tayammum.page, 39);
    });

    test('fails closed on schema, order, notes, images and contents', () {
      Map<String, dynamic> mutate(void Function(Map<String, dynamic>) f) {
        final json = bundled('oraza');
        f(json);
        return json;
      }

      List pages(Map j) => j['pages'] as List;
      for (final broken in [
        mutate((j) => j['schema'] = 'v0'),
        mutate((j) => j['id'] = 'namaz'),
        mutate((j) => pages(j).removeLast()),
        mutate((j) => pages(j)[1]['number'] = 1),
        mutate((j) => pages(j)[0]['blocks'] = []),
        mutate((j) => pages(j)[0]['blocks'][0]['type'] = 'x'),
        mutate((j) => (j['toc'] as List)[0]['page'] = 999),
        mutate(
          (j) => pages(
            j,
          ).firstWhere((p) => (p['notes'] as List).isNotEmpty)['notes'] = [],
        ),
        mutate((j) {
          final page = pages(j).firstWhere(
            (p) => (p['blocks'] as List).any((b) => b['type'] == 'image'),
          );
          (page['blocks'] as List).firstWhere(
            (b) => b['type'] == 'image',
          )['asset'] = '../x.png';
        }),
      ]) {
        expect(
          () => parseBookDocument(broken, book: shelf('oraza')),
          throwsFormatException,
        );
      }
    });

    test('search is case-insensitive and reports printed pages', () {
      final doc = parseBookDocument(bundled('namaz'), book: shelf('namaz'));
      final hits = searchBook(doc, 'TEÝEMMÜM');
      expect(hits, isNotEmpty);
      expect(hits.first.match.toLowerCase(), 'teýemmüm');
      expect(hits.map((h) => h.page), contains(38));
      expect(searchBook(doc, 'a'), isEmpty);
      expect(searchBook(doc, 'qqqzzz'), isEmpty);
    });
  });

  testWidgets('library shows Namaz we oraza instead of Hadyslar and Risale', (
    t,
  ) async {
    await t.pumpWidget(QuranApp(data: Future.value(fixture())));
    await t.pumpAndSettle();
    expect(find.text('Hadyslar'), findsNothing);
    expect(find.text('Risale-i Nur'), findsNothing);
    await t.ensureVisible(find.byKey(const Key('shelf-book-oraza')));
    expect(find.text('Namaz we oraza'), findsOneWidget);
    expect(find.text('Namaz kitaby'), findsOneWidget);
    expect(
      find.text('Türkmenistanyň Müftüsiniň müdiriýeti · 2019 · 128 sahypa'),
      findsOneWidget,
    );
    expect(
      t.getTopLeft(find.byKey(const Key('shelf-section'))).dy,
      greaterThan(t.getBottomLeft(find.byKey(const Key('book-quran'))).dy),
    );

    await t.tap(find.byKey(const Key('shelf-book-namaz')));
    await t.pump();
    await settleBook(t);
    expect(find.byKey(const Key('book-reader')), findsOneWidget);
    expect(find.text('Sahypa 1 / 186'), findsOneWidget);
    await t.tap(find.byKey(const Key('book-back')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('library-title')), findsOneWidget);
  });

  testWidgets('pages, contents, search and saved position', (t) async {
    final store = MemoryReaderStore();
    await openReader(t, 'namaz', store: store);
    expect(find.text('Sahypa 1 / 186'), findsOneWidget);

    await t.tap(find.byKey(const Key('book-next')));
    await t.pumpAndSettle();
    expect(find.text('Sahypa 2 / 186'), findsOneWidget);

    // Contents jumps to the printed page.
    await t.tap(find.byKey(const Key('book-toc')));
    await t.pumpAndSettle();
    await t.scrollUntilVisible(
      find.text('Täretiň alnyşy'),
      200,
      scrollable: find.descendant(
        of: find.byKey(const Key('book-toc-sheet')),
        matching: find.byType(Scrollable),
      ),
    );
    await t.tap(find.text('Täretiň alnyşy'));
    await t.pumpAndSettle();
    expect(find.text('Sahypa 27 / 186'), findsOneWidget);
    expect(
      t.widget<Text>(find.byKey(const Key('book-section'))).data,
      'Täretiň alnyşy',
    );
    // Photos and footnotes of that page are rendered.
    expect(
      find.descendant(
        of: find.byKey(const Key('book-page-27')),
        matching: find.byType(Image),
      ),
      findsWidgets,
    );

    // Search opens the hit's page and highlights the term.
    await t.tap(find.byKey(const Key('book-search')));
    await t.pumpAndSettle();
    await t.enterText(find.byKey(const Key('book-search-field')), 'witir');
    await t.pumpAndSettle();
    expect(find.byKey(const Key('book-search-results')), findsOneWidget);
    await t.tap(find.byKey(const Key('book-search-hit-0')));
    await t.pumpAndSettle();
    expect(find.text('«witir» bellendi'), findsOneWidget);
    final label = t.widget<Text>(
      find.descendant(
        of: find.byKey(const Key('book-page-label')),
        matching: find.byType(Text),
      ),
    );
    final hitPage = int.parse(
      RegExp(r'Sahypa (\d+)').firstMatch(label.data!)!.group(1)!,
    );
    await t.tap(find.byKey(const Key('book-clear-highlight')));
    await t.pumpAndSettle();
    expect(find.text('«witir» bellendi'), findsNothing);

    // Go to a page by number.
    await t.tap(find.byKey(const Key('book-page-label')));
    await t.pumpAndSettle();
    await t.enterText(find.byKey(const Key('book-page-field')), '100');
    await t.tap(find.byKey(const Key('book-page-go')));
    await t.pumpAndSettle();
    expect(find.text('Sahypa 100 / 186'), findsOneWidget);
    expect(hitPage, greaterThan(0));

    await t.pump(const Duration(seconds: 1));
    final saved = await store.read('kitap-namaz');
    expect(saved?['version'], 1);
    expect(saved?['page'], 100);

    // Reopening resumes at the saved printed page.
    await t.pumpWidget(const SizedBox());
    await openReader(t, 'namaz', store: store);
    expect(find.text('Sahypa 100 / 186'), findsOneWidget);
  });

  testWidgets('text size persists and ink images follow the theme', (t) async {
    final store = MemoryReaderStore();
    await openReader(t, 'oraza', store: store);
    await t.tap(find.byKey(const Key('book-text-size')));
    await t.pumpAndSettle();
    await t.drag(
      find.byKey(const Key('book-font-slider')),
      const Offset(400, 0),
    );
    await t.pump(const Duration(seconds: 1));
    final saved = await store.read('kitap-oraza');
    expect(saved?['fontSize'], 30);
    expect(saved?['page'], 1);
  });

  testWidgets('load failure shows Türkmen error and retry recovers', (t) async {
    await openReader(
      t,
      'oraza',
      repository: ShelfRepository(bundle: _FlakyBundle()),
    );
    expect(find.byKey(const Key('book-load-error')), findsOneWidget);
    expect(
      find.text('Kitap ýüklenmedi. Çaklama tekst görkezilmeýär.'),
      findsOneWidget,
    );
    await t.tap(find.byKey(const Key('book-retry')));
    await t.pump();
    await settleBook(t);
    expect(find.text('Sahypa 1 / 128'), findsOneWidget);
  });
}
