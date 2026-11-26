/// Bundled, offline books shown under the Kurany Kerim card (Namaz, Oraza).
///
/// Content is produced only by `tools/kitaplar/build_book.py` from the source
/// PDF; the app never edits, normalizes or guesses missing text. Arabic text
/// is shown as images cut from the PDF because its text layer is unreliable.
library;

const bookSchema = 'kuran_kitaphanasy.book.v1';

/// A catalog entry shown in Kitaphana before the book itself is loaded.
class ShelfBook {
  const ShelfBook({
    required this.id,
    required this.title,
    required this.author,
    required this.year,
    required this.printedPages,
  });
  final String id, title, author;

  /// Page count of the paper edition (the last printed page number).
  final int year, printedPages;
  String get folder => 'assets/kitaplar/$id';
  String get asset => '$folder/book.json';
}

/// Shelf heading in Kitaphana.
const shelfTitle = 'Namaz we oraza';

const shelfBooks = [
  ShelfBook(
    id: 'namaz',
    title: 'Namaz kitaby',
    author: 'Türkmenistanyň Müftüsiniň müdiriýeti',
    year: 2013,
    printedPages: 186,
  ),
  ShelfBook(
    id: 'oraza',
    title: 'Oraza kitaby',
    author: 'Türkmenistanyň Müftüsiniň müdiriýeti',
    year: 2019,
    printedPages: 128,
  ),
];

class BookSpan {
  const BookSpan(
    this.text, {
    this.bold = false,
    this.italic = false,
    this.sup = false,
  });
  final String text;
  final bool bold, italic;

  /// Footnote marker (raised number) that refers to a [BookNote.label].
  final bool sup;
}

sealed class BookBlock {
  const BookBlock();

  /// Searchable plain text of this block.
  String get plainText;
}

class BookHeading extends BookBlock {
  const BookHeading(this.text, {required this.size});
  final String text;

  /// Source font size in points; larger means a higher-level heading.
  final double size;
  @override
  String get plainText => text;
}

enum BookAlign { justify, center, verse }

class BookParagraph extends BookBlock {
  const BookParagraph(
    this.spans, {
    required this.continues,
    this.align = BookAlign.justify,
  });
  final List<BookSpan> spans;

  /// True when the paragraph has no first-line indent in the source (it
  /// continues the previous page or the text around an image).
  final bool continues;
  final BookAlign align;
  @override
  String get plainText => spans.map((s) => s.text).join();
}

enum BookImageKind {
  /// Black writing on paper; tinted with the theme colour.
  ink,

  /// Photograph; shown as is.
  photo,
}

class BookImage extends BookBlock {
  const BookImage({
    required this.asset,
    required this.kind,
    required this.width,
    required this.height,
    this.alt = '',
  });

  /// Full asset path.
  final String asset;
  final BookImageKind kind;

  /// Size in source points.
  final double width, height;

  /// Non-Arabic text printed inside the image (captions, titles).
  final String alt;
  @override
  String get plainText => alt;
}

class BookNote {
  const BookNote(this.label, this.blocks);
  final String label;
  final List<BookBlock> blocks;
  String get plainText => blocks.map((b) => b.plainText).join(' ');
}

class BookPage {
  const BookPage(this.number, this.blocks, this.notes);

  /// Printed page number (same as in the paper book).
  final int number;
  final List<BookBlock> blocks;
  final List<BookNote> notes;
}

class BookTocEntry {
  const BookTocEntry(this.title, this.level, this.page, {this.subtitle});
  final String title;

  /// Nesting depth 0-3, taken from the book's own heading styles.
  final int level, page;

  /// Part name printed with a "I BÖLÜM" line ("Iman-ynanç esaslary").
  final String? subtitle;
}

/// Contents entry with its children, for the collapsible contents tree.
class BookTocNode {
  BookTocNode(this.index, this.entry);

  /// Position in [BookDocument.toc].
  final int index;
  final BookTocEntry entry;
  final children = <BookTocNode>[];
}

/// Builds the contents tree from the flat, level-annotated list.
List<BookTocNode> buildTocTree(List<BookTocEntry> toc) {
  final roots = <BookTocNode>[];
  final stack = <BookTocNode>[];
  for (final (i, entry) in toc.indexed) {
    final node = BookTocNode(i, entry);
    while (stack.isNotEmpty && stack.last.entry.level >= entry.level) {
      stack.removeLast();
    }
    (stack.isEmpty ? roots : stack.last.children).add(node);
    stack.add(node);
  }
  return roots;
}

class BookDocument {
  const BookDocument({
    required this.id,
    required this.title,
    required this.author,
    required this.bodySize,
    required this.pages,
    required this.toc,
  });
  final String id, title, author;

  /// Body text size in source points; images scale relative to it.
  final double bodySize;
  final List<BookPage> pages;
  final List<BookTocEntry> toc;

  /// Index into [pages] for a printed page number, or null.
  int? indexOf(int number) {
    final i = pages.indexWhere((p) => p.number == number);
    return i < 0 ? null : i;
  }
}
