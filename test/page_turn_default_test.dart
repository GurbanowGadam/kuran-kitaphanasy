import 'package:flutter_test/flutter_test.dart';
import 'package:kuran_kitaphanasy/books/presentation/book_reader_settings.dart';
import 'package:kuran_kitaphanasy/reader/settings/reader_preferences.dart';

/// Owner (2026-11-29): every book turns pages top-to-bottom by default.
/// Saves made before this choice only ever stored the old default, so they
/// are read as top-to-bottom once; a choice made afterwards is kept.
void main() {
  // flutter_test_config.dart switches older tests to left-right paging.
  setUp(() => defaultVerticalPages = verticalPagesByDefault);
  tearDown(() => defaultVerticalPages = false);

  test('the app default is top-to-bottom', () {
    expect(verticalPagesByDefault, isTrue);
  });

  group('Kurany Kerim', () {
    test('defaults to top-to-bottom, fresh or from an older save', () {
      expect(ReaderPreferences().vertical, isTrue);
      expect(ReaderPreferences.restore(null, 604).vertical, isTrue);
      expect(
        ReaderPreferences.restore({
          'version': 1,
          'vertical': false,
        }, 604).vertical,
        isTrue,
      );
    });

    test('a page-turn choice made now is remembered', () {
      for (final vertical in [true, false]) {
        final saved = ReaderPreferences(vertical: vertical).toJson();
        expect(saved['pageTurn'], vertical ? 'vertical' : 'horizontal');
        expect(ReaderPreferences.restore(saved, 604).vertical, vertical);
      }
    });
  });

  group('shelf books', () {
    test('default to top-to-bottom, fresh or from an older save', () {
      expect(BookReaderSettings().mode, BookScrollMode.scroll);
      expect(BookReaderSettings.fromJson(null).mode, BookScrollMode.scroll);
      expect(
        BookReaderSettings.fromJson({'version': 1, 'mode': 'pages'}).mode,
        BookScrollMode.scroll,
      );
    });

    test('a page-turn choice made now is remembered', () {
      for (final mode in BookScrollMode.values) {
        final saved = BookReaderSettings(mode: mode).toJson();
        expect(saved['turn'], mode.name);
        expect(BookReaderSettings.fromJson(saved).mode, mode);
      }
    });
  });
}
