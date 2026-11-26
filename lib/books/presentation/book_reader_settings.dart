import 'package:flutter/material.dart';

/// How pages are turned in a shelf book.
enum BookScrollMode {
  /// One printed page at a time, swiped left/right.
  pages,

  /// All pages as one top-to-bottom list, like the Quran reader.
  scroll,
}

/// Reading colours, independent of the app theme when not [app].
enum BookLook { app, light, sepia, dark }

const bookMinFont = 14.0, bookMaxFont = 30.0, bookDefaultFont = 18.0;

/// Reader settings shared by every shelf book (stored once, not per book).
class BookReaderSettings {
  const BookReaderSettings({
    this.fontSize = bookDefaultFont,
    this.mode = BookScrollMode.pages,
    this.look = BookLook.app,
  });
  final double fontSize;
  final BookScrollMode mode;
  final BookLook look;

  static const storeKey = 'kitap-sazlamalar';

  BookReaderSettings copyWith({
    double? fontSize,
    BookScrollMode? mode,
    BookLook? look,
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
      look: BookLook.values.firstWhere(
        (l) => l.name == json['look'],
        orElse: () => BookLook.app,
      ),
    );
  }
}

/// Theme for [look]; [app] keeps the surrounding theme.
ThemeData bookTheme(ThemeData app, BookLook look) {
  ColorScheme scheme(Brightness b, Color surface, [Color? onSurface]) =>
      ColorScheme.fromSeed(
        seedColor: const Color(0xff18685f),
        brightness: b,
        surface: surface,
        onSurface: onSurface,
      );
  final colors = switch (look) {
    BookLook.app => null,
    BookLook.light => scheme(Brightness.light, const Color(0xfffaf7ef)),
    BookLook.sepia => scheme(
      Brightness.light,
      const Color(0xfff3e7cf),
      const Color(0xff3b2e1f),
    ),
    BookLook.dark => scheme(Brightness.dark, const Color(0xff101b19)),
  };
  if (colors == null) return app;
  return app.copyWith(
    colorScheme: colors,
    scaffoldBackgroundColor: colors.surface,
    canvasColor: colors.surface,
    appBarTheme: app.appBarTheme.copyWith(
      backgroundColor: colors.surface,
      foregroundColor: colors.onSurface,
      surfaceTintColor: Colors.transparent,
    ),
    bottomSheetTheme: app.bottomSheetTheme.copyWith(
      backgroundColor: colors.surfaceContainerLow,
    ),
  );
}
