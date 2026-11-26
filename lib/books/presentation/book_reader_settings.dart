import '../../reader/settings/reading_look.dart';

export '../../reader/settings/reading_look.dart' show ReadingLook;

/// How pages are turned in a shelf book.
enum BookScrollMode {
  /// One printed page at a time, swiped left/right.
  pages,

  /// All pages as one top-to-bottom list, like the Quran reader.
  scroll,
}

const bookMinFont = 14.0, bookMaxFont = 30.0, bookDefaultFont = 18.0;

/// Reader settings shared by every shelf book (stored once, not per book).
class BookReaderSettings {
  const BookReaderSettings({
    this.fontSize = bookDefaultFont,
    this.mode = BookScrollMode.pages,
    this.look = ReadingLook.app,
  });
  final double fontSize;
  final BookScrollMode mode;
  final ReadingLook look;

  static const storeKey = 'kitap-sazlamalar';

  BookReaderSettings copyWith({
    double? fontSize,
    BookScrollMode? mode,
    ReadingLook? look,
  }) => BookReaderSettings(
    fontSize: fontSize ?? this.fontSize,
    mode: mode ?? this.mode,
    look: look ?? this.look,
  );

  Map<String, dynamic> toJson() => {
    'version': 1,
    'fontSize': fontSize,
    'mode': mode.name,
    'look': look.name,
  };

  /// Unknown or damaged values fall back to defaults one by one.
  factory BookReaderSettings.fromJson(Map<String, dynamic>? json) {
    if (json == null || json['version'] != 1) return const BookReaderSettings();
    final font = json['fontSize'];
    return BookReaderSettings(
      fontSize: font is num
          ? font.toDouble().clamp(bookMinFont, bookMaxFont)
          : bookDefaultFont,
      mode: BookScrollMode.values.firstWhere(
        (m) => m.name == json['mode'],
        orElse: () => BookScrollMode.pages,
      ),
      look: ReadingLook.parse(json['look']) ?? ReadingLook.app,
    );
  }
}
