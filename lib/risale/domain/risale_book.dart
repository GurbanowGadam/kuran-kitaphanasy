/// Risale-i Nur collection: bundled, offline, source-faithful books.
///
/// Content is produced only by `tools/risale/build_risale_book.py`; the app
/// never edits, normalizes or guesses missing text.
library;

const risaleSchema = 'kuran_kitaphanasy.risale.v1';

/// A catalog entry shown in Kitaphana before the book itself is loaded.
class RisaleBookInfo {
  const RisaleBookInfo({
    required this.id,
    required this.title,
    required this.author,
    required this.pageCount,
  });
  final String id, title, author;
  final int pageCount;
  String get asset => 'assets/risale/$id.json';
}

const risaleBooks = [
  RisaleBookInfo(
    id: 'tebigat',
    title: 'Tebigat hakda hakykat',
    author: 'Bediüzzaman Said Nursi',
    pageCount: 45,
  ),
];

class RisaleSpan {
  const RisaleSpan.text(this.text, {this.bold = false, this.arabic = false})
    : note = null;
  const RisaleSpan.note(this.note) : text = '', bold = false, arabic = false;
  final String text;
  final bool bold, arabic;

  /// Footnote id when this span is a "Bellik" marker.
  final String? note;
}

sealed class RisaleBlock {
  const RisaleBlock();
}

class RisaleHeading extends RisaleBlock {
  const RisaleHeading(this.text);
  final String text;
}

class RisaleArabic extends RisaleBlock {
  const RisaleArabic(this.text);
  final String text;
}

class RisaleParagraph extends RisaleBlock {
  const RisaleParagraph(this.spans, {required this.continues});
  final List<RisaleSpan> spans;

  /// True when the paragraph started on the previous source page.
  final bool continues;
}

class RisalePage {
  const RisalePage(this.number, this.blocks);
  final int number;
  final List<RisaleBlock> blocks;
}

class RisaleNote {
  const RisaleNote(this.id, this.page, this.spans);
  final String id;
  final int page;
  final List<RisaleSpan> spans;
}

class RisaleTocEntry {
  const RisaleTocEntry(this.title, this.level, this.page);
  final String title;
  final int level, page;
}

class RisaleDocument {
  const RisaleDocument({
    required this.id,
    required this.title,
    required this.author,
    required this.pages,
    required this.toc,
    required this.notes,
  });
  final String id, title, author;
  final List<RisalePage> pages;
  final List<RisaleTocEntry> toc;
  final Map<String, RisaleNote> notes;
}
