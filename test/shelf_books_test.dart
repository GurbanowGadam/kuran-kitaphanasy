import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kuran_kitaphanasy/books/data/book_repository.dart';
import 'package:kuran_kitaphanasy/books/domain/book_document.dart';
import 'package:kuran_kitaphanasy/books/presentation/book_reader_page.dart';
import 'package:kuran_kitaphanasy/books/presentation/book_reader_settings.dart';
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

    test('contents keep the book order and nest as the book does', () {
      final doc = parseBookDocument(bundled('namaz'), book: shelf('namaz'));
      final roots = buildTocTree(doc.toc);
      expect(roots.map((n) => n.entry.title), [
        'I BÖLÜM',
        'II BÖLÜM',
        'III BÖLÜM',
      ]);
      expect(roots.first.entry.subtitle, 'Iman-ynanç esaslary');
      final taret = roots[1].children.firstWhere(
        (n) => n.entry.title == 'Täret',
      );
      expect(
        taret.children.map((n) => n.entry.title),
        contains('Täretiň alnyşy'),
      );
      final namaz = roots[2].children.firstWhere(
        (n) => n.entry.title == 'Namaz',
      );
      final times = namaz.children.single;
      expect(times.entry.title, 'Namaz wagtlary barada');
      expect(
        times.children.map((n) => n.entry.title).first,
        '1. Ertir namazynyň wagty',
      );
      expect(times.children.first.entry.level, 3);
      // The Oraza book prints all headings alike: one level only.
      final oraza = parseBookDocument(bundled('oraza'), book: shelf('oraza'));
      expect(oraza.toc.every((e) => e.level == 0), isTrue);
      expect(
        buildTocTree(oraza.toc).map((n) => n.entry.title),
        oraza.toc.map((e) => e.title),
      );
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
        mutate((j) => (j['toc'] as List)[0]['level'] = 1),
        mutate((j) => (j['toc'] as List)[3]['level'] = 4),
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
      greaterThanOrEqualTo(
        t.getBottomLeft(find.byKey(const Key('book-quran'))).dy,
      ),
    );
    for (final id in ['namaz', 'oraza']) {
      final cover = t.widget<Image>(find.byKey(Key('shelf-cover-$id')));
      expect(
        (cover.image as AssetImage).assetName,
        'assets/images/$id-kitaby-cover.jpg',
      );
      expect(File('assets/images/$id-kitaby-cover.jpg').existsSync(), isTrue);
    }

    await t.tap(find.byKey(const Key('shelf-book-namaz')));
    await t.pump();
    await settleBook(t);
    expect(find.byKey(const Key('book-reader')), findsOneWidget);
    expect(find.byKey(const Key('book-page-1')), findsOneWidget);
    await t.tap(find.byKey(const Key('book-back')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('library-title')), findsOneWidget);
  });

  Finder inToc(String text) => find.descendant(
    of: find.byKey(const Key('book-toc-sheet')),
    matching: find.text(text),
  );

  Future<void> openToc(WidgetTester t) async {
    await t.tap(find.byKey(const Key('book-toc')));
    await t.pumpAndSettle();
  }

  int savedPage(Map<String, dynamic>? saved) => saved!['page'] as int;

  testWidgets('no bottom bar; contents tree opens, closes and jumps', (
    t,
  ) async {
    final store = MemoryReaderStore();
    await openReader(t, 'namaz', store: store);
    expect(find.byKey(const Key('book-page-1')), findsOneWidget);
    for (final gone in ['book-prev', 'book-next', 'book-page-label']) {
      expect(find.byKey(Key(gone)), findsNothing);
    }
    expect(find.textContaining('Sahypa 1 /'), findsNothing);

    // Collapsed: only the three parts at first.
    await openToc(t);
    expect(inToc('I BÖLÜM'), findsOneWidget);
    expect(inToc('Iman-ynanç esaslary'), findsOneWidget);
    expect(inToc('III BÖLÜM'), findsOneWidget);
    expect(inToc('Täret'), findsNothing);

    // II BÖLÜM -> Täret -> Täretiň alnyşy.
    final doc = parseBookDocument(bundled('namaz'), book: shelf('namaz'));
    int at(String title) => doc.toc.indexWhere((e) => e.title == title);
    await t.tap(find.byKey(Key('book-toc-toggle-${at('II BÖLÜM')}')));
    await t.pumpAndSettle();
    expect(inToc('Täret'), findsOneWidget);
    expect(inToc('Täretiň alnyşy'), findsNothing);
    await t.tap(find.byKey(Key('book-toc-toggle-${at('Täret')}')));
    await t.pumpAndSettle();
    expect(inToc('Täretiň alnyşy'), findsOneWidget);
    // Closing a parent hides its whole branch.
    await t.tap(find.byKey(Key('book-toc-toggle-${at('II BÖLÜM')}')));
    await t.pumpAndSettle();
    expect(inToc('Täret'), findsNothing);
    await t.tap(find.byKey(Key('book-toc-toggle-${at('II BÖLÜM')}')));
    await t.pumpAndSettle();
    expect(inToc('Täretiň alnyşy'), findsOneWidget);

    await t.tap(inToc('Täretiň alnyşy'));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('book-page-27')), findsOneWidget);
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

    // Reopened, the tree shows the path to the current section.
    await openToc(t);
    expect(inToc('Täretiň alnyşy'), findsOneWidget);
    await t.tap(find.byKey(const Key('book-toc-collapse')));
    await t.pumpAndSettle();
    expect(inToc('Täret'), findsNothing);

    // Go to a page by number from the contents sheet.
    await t.tap(find.byKey(const Key('book-go-to-page')));
    await t.pumpAndSettle();
    await t.enterText(find.byKey(const Key('book-page-field')), '100');
    await t.tap(find.byKey(const Key('book-page-go')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('book-page-100')), findsOneWidget);

    await t.pump(const Duration(seconds: 1));
    expect(savedPage(await store.read('kitap-namaz')), 100);
    await t.pumpWidget(const SizedBox());
    await openReader(t, 'namaz', store: store);
    expect(find.byKey(const Key('book-page-100')), findsOneWidget);
  });

  testWidgets('app bar is a shade apart from the page in every look', (
    t,
  ) async {
    for (final look in ReadingLook.choices) {
      final store = MemoryReaderStore();
      await store.write('kitap-sazlamalar', {'version': 1, 'look': look.name});
      await t.pumpWidget(const SizedBox());
      await openReader(t, 'namaz', store: store);
      final bar = t.widget<AppBar>(find.byKey(const Key('book-app-bar')));
      final page = Theme.of(t.element(find.byKey(const Key('book-pages'))))
          .scaffoldBackgroundColor;
      expect(bar.backgroundColor, isNot(page), reason: look.name);
      expect(bar.elevation, 2);
    }
  });

  testWidgets('contents and search sheets follow the Krem look', (t) async {
    final store = MemoryReaderStore();
    await store.write('kitap-sazlamalar', {'version': 1, 'look': 'sepia'});
    await openReader(t, 'namaz', store: store);
    Color? sheetColor() => t
        .widget<Material>(
          find
              .descendant(
                of: find.byType(BottomSheet),
                matching: find.byType(Material),
              )
              .first,
        )
        .color;
    await openToc(t);
    expect(sheetColor(), const Color(0xfff6ecd8));
    Navigator.of(t.element(find.byKey(const Key('book-toc-sheet')))).pop();
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('book-search')));
    await t.pumpAndSettle();
    expect(sheetColor(), const Color(0xfff6ecd8));
  });

  testWidgets('contents list clears the system navigation bar', (t) async {
    t.view.padding = const FakeViewPadding(bottom: 144);
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.resetPadding);
    addTearDown(t.view.resetDevicePixelRatio);
    await openReader(t, 'namaz');
    await openToc(t);
    final list = t.widget<ListView>(find.byKey(const Key('book-toc-sheet')));
    expect((list.padding! as EdgeInsets).bottom, greaterThanOrEqualTo(48 + 24));
    // The last part is fully above the 48 dp navigation bar.
    final last = t.getRect(inToc('III BÖLÜM'));
    expect(last.bottom, lessThan(t.view.physicalSize.height / 3 - 48));
  });

  testWidgets('search opens the hit page and highlights the term', (t) async {
    await openReader(t, 'namaz');
    await t.tap(find.byKey(const Key('book-search')));
    await t.pumpAndSettle();
    await t.enterText(find.byKey(const Key('book-search-field')), 'witir');
    await t.pumpAndSettle();
    expect(find.byKey(const Key('book-search-results')), findsOneWidget);
    await t.tap(find.byKey(const Key('book-search-hit-0')));
    await t.pumpAndSettle();
    expect(find.text('«witir» bellendi'), findsOneWidget);
    await t.tap(find.byKey(const Key('book-clear-highlight')));
    await t.pumpAndSettle();
    expect(find.text('«witir» bellendi'), findsNothing);
  });

  testWidgets('page number stays at the foot of a short page', (t) async {
    await openReader(t, 'namaz');
    // Page 1 (title page) has little text.
    final number = t.getRect(find.byKey(const Key('book-page-number-1')));
    final view = t.getRect(find.byKey(const Key('book-pages')));
    expect(view.bottom - number.bottom, lessThan(40));
    expect(number.top - view.top, greaterThan(view.height / 2));
  });

  testWidgets('settings: text size, top-to-bottom mode and colours persist', (
    t,
  ) async {
    final store = MemoryReaderStore();
    await store.write('kitap-namaz', {'version': 1, 'page': 27});
    await openReader(t, 'namaz', store: store);
    expect(find.byKey(const Key('book-text-size')), findsNothing);
    await t.tap(find.byKey(const Key('book-settings')));
    await t.pumpAndSettle();
    expect(find.text('Namaz we oraza kitaplary üçin'), findsOneWidget);
    await t.drag(
      find.byKey(const Key('book-font-slider')),
      const Offset(400, 0),
    );
    await t.pumpAndSettle();

    // Top-to-bottom keeps the page being read.
    await t.tap(find.byKey(const Key('book-mode-scroll')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('book-pages')), findsNothing);
    expect(find.byKey(const Key('book-scroll')), findsOneWidget);
    expect(find.byKey(const Key('book-page-27')), findsOneWidget);

    await t.tap(find.byKey(const Key('book-look-dark')));
    await t.pumpAndSettle();
    // The open sheet recolours at once, not only after reopening.
    expect(
      Theme.of(t.element(find.byKey(const Key('book-settings-sheet'))))
          .brightness,
      Brightness.dark,
    );
    await t.tap(find.byKey(const Key('book-look-sepia')));
    await t.pumpAndSettle();
    expect(
      t.widget<Material>(find.byKey(const Key('book-settings-surface'))).color,
      const Color(0xfff3e7cf),
    );
    await t.tap(find.byKey(const Key('book-look-dark')));
    await t.pumpAndSettle();
    expect(find.text('Sahypalaryň geçişi'), findsOneWidget);
    expect(find.text('Görnüş'), findsOneWidget);
    await t.tap(find.byKey(const Key('book-settings-close')));
    await t.pumpAndSettle();
    final scaffold = t.widget<Scaffold>(find.byKey(const Key('book-reader')));
    expect(scaffold.key, const Key('book-reader'));
    expect(
      Theme.of(t.element(find.byKey(const Key('book-scroll')))).brightness,
      Brightness.dark,
    );

    // Scrolling down moves to later pages and is saved.
    await t.drag(find.byKey(const Key('book-scroll')), const Offset(0, -4000));
    await t.pumpAndSettle();
    await t.pump(const Duration(seconds: 1));
    expect(savedPage(await store.read('kitap-namaz')), greaterThan(27));

    final settings = await store.read('kitap-sazlamalar');
    expect(settings, {
      'version': 1,
      'fontSize': 30.0,
      'mode': 'scroll',
      'look': 'dark',
    });

    // Contents jump works in top-to-bottom mode too.
    await openToc(t);
    await t.tap(find.byKey(const Key('book-toc-collapse')));
    await t.pumpAndSettle();
    await t.tap(inToc('III BÖLÜM'));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('book-page-45')), findsOneWidget);
    expect(
      t.widget<Text>(find.byKey(const Key('book-section'))).data,
      'III BÖLÜM',
    );

    // Settings are shared by the other book.
    await t.pumpWidget(const SizedBox());
    await openReader(t, 'oraza', store: store);
    expect(find.byKey(const Key('book-scroll')), findsOneWidget);
  });

  test('damaged settings fall back to defaults', () {
    final s = BookReaderSettings.fromJson({
      'version': 1,
      'fontSize': 99,
      'mode': 'x',
      'look': 'sepia',
    });
    expect(s.fontSize, bookMaxFont);
    expect(s.mode, BookScrollMode.pages);
    expect(s.look, ReadingLook.sepia);
    expect(BookReaderSettings.fromJson({'version': 2}).look, ReadingLook.app);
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
    expect(find.byKey(const Key('book-page-1')), findsOneWidget);
  });

  testWidgets('shelf look picker has no Programma; default follows the app', (
    t,
  ) async {
    await openReader(t, 'namaz');
    await t.tap(find.byKey(const Key('book-settings')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('book-look-app')), findsNothing);
    expect(find.text('Programma'), findsNothing);
    expect(
      t.widget<ChoiceChip>(find.byKey(const Key('book-look-light'))).selected,
      isTrue,
    );
  });

  testWidgets('two-finger pinch resizes the text and is saved', (t) async {
    final store = MemoryReaderStore();
    await openReader(t, 'namaz', store: store);
    final center = t.getCenter(find.byKey(const Key('book-pages')));
    await pinchFingers(t, center, 100, 150);
    await t.pumpAndSettle();
    expect(
      t.widget<BookPageView>(find.byKey(const Key('book-page-1'))).fontSize,
      27,
    );
    await pinchFingers(t, center, 200, 50);
    await t.pumpAndSettle();
    expect(
      t.widget<BookPageView>(find.byKey(const Key('book-page-1'))).fontSize,
      bookMinFont,
    );
    await t.pump(const Duration(seconds: 1));
    expect((await store.read('kitap-sazlamalar'))!['fontSize'], bookMinFont);
  });
}

Future<void> pinchFingers(
  WidgetTester t,
  Offset center,
  double start,
  double end,
) async {
  final a = await t.startGesture(center - Offset(start / 2, 0), pointer: 7);
  final b = await t.startGesture(center + Offset(start / 2, 0), pointer: 8);
  for (var i = 1; i <= 5; i++) {
    final half = (start + (end - start) * i / 5) / 2;
    await a.moveTo(center - Offset(half, 0));
    await b.moveTo(center + Offset(half, 0));
    await t.pump();
  }
  await a.up();
  await b.up();
  await t.pump();
}
