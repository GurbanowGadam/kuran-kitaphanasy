import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kuran_kitaphanasy/main.dart';
import 'package:kuran_kitaphanasy/reader/settings/reader_preferences.dart';
import 'package:kuran_kitaphanasy/reader/settings/reading_look.dart';

import 'reader_fixture.dart';
import 'reader_settings_test.dart' show choose, settings;

void main() {
  test('older saves keep their meaning; new saves keep sepia', () {
    ReaderPreferences restore(Map<String, dynamic> raw) =>
        ReaderPreferences.restore({'version': 1, ...raw}, 10);
    expect(restore({'dark': true}).look, ReadingLook.dark);
    expect(restore({'dark': false}).look, ReadingLook.light);
    expect(restore({}).look, ReadingLook.app);
    final sepia = restore({'dark': false, 'look': 'sepia'});
    expect(sepia.look, ReadingLook.sepia);
    expect(sepia.toJson()['look'], 'sepia');
    expect(sepia.toJson()['dark'], false);
    expect(restore({'look': 'x', 'dark': true}).look, ReadingLook.dark);
  });

  test('every reader uses the same look names and colours', () {
    expect(ReadingLook.values.map((l) => l.label), [
      'Programma',
      'Ýagty',
      'Krem',
      'Garaňky',
    ]);
    final base = ThemeData();
    expect(identical(readingTheme(base, ReadingLook.app), base), isTrue);
    expect(
      readingTheme(base, ReadingLook.sepia).colorScheme.surface,
      const Color(0xfff3e7cf),
    );
    expect(readingTheme(base, ReadingLook.dark).brightness, Brightness.dark);
  });

  testWidgets('Kurany Kerim sheet offers the shared looks and page turning', (
    t,
  ) async {
    final store = MemoryReaderStore();
    await t.pumpWidget(QuranApp(data: Future.value(fixture()), store: store));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('book-quran')));
    await t.pumpAndSettle();
    await settings(t);
    expect(find.text('Görnüş'), findsOneWidget);
    expect(find.text('Tema'), findsNothing);
    expect(find.text('Sahypalaryň geçişi'), findsOneWidget);
    for (final look in ReadingLook.choices) {
      expect(find.byKey(Key('theme-${look.name}')), findsOneWidget);
      expect(find.text(look.label), findsOneWidget);
    }
    // "Programma" is no longer offered.
    expect(find.byKey(const Key('theme-app')), findsNothing);
    expect(find.text('Programma'), findsNothing);
    expect(ReadingLook.choices, [
      ReadingLook.light,
      ReadingLook.sepia,
      ReadingLook.dark,
    ]);
    expect(find.text('Saga-çepe'), findsOneWidget);
    expect(find.text('Aşak-ýokary'), findsOneWidget);

    await choose(t, 'theme-sepia');
    final sheet = find.byKey(const Key('settings-sheet'));
    expect(
      Theme.of(t.element(sheet)).colorScheme.surface,
      const Color(0xfff3e7cf),
    );
    await t.pump(const Duration(seconds: 1));
    expect((await store.read('quran'))?['look'], 'sepia');
    await t.tap(find.byTooltip('Ýap'));
    await t.pumpAndSettle();

    // The "Arapça + Türkmençe" menu opens in the cream of the bars.
    await t.tap(find.byKey(const Key('mode-dropdown')));
    await t.pumpAndSettle();
    final item = find.byKey(const Key('mode-arabic'));
    final menu = t.widget<Material>(
      find.ancestor(of: item, matching: find.byType(Material)).last,
    );
    expect(menu.color, const Color(0xffe6d6b6));
    expect(menu.color, t.widget<AppBar>(find.byType(AppBar)).backgroundColor);
  });

  testWidgets('saved Krem look is used from the first frame of the reader', (
    t,
  ) async {
    final store = MemoryReaderStore();
    await store.write(
      'quran',
      ReaderPreferences(look: ReadingLook.sepia).toJson(),
    );
    await t.pumpWidget(QuranApp(data: Future.value(fixture()), store: store));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('book-quran')));
    await t.pumpAndSettle();
    // Without any change in the reader, everything inside is already Krem.
    for (final key in ['quran-pages', 'reader-gestures']) {
      expect(
        Theme.of(t.element(find.byKey(Key(key)))).colorScheme.surface,
        const Color(0xfff3e7cf),
        reason: key,
      );
    }
  });

  for (final dark in [false, true]) {
    testWidgets(
      'no saved look (or old Programma) shows as the app ${dark ? 'dark' : 'light'} look',
      (t) async {
        final store = MemoryReaderStore();
        await store.write('quran', {'version': 1, 'page': 0, 'look': 'app'});
        await store.write('_library', {'version': 1, 'dark': dark});
        await t.pumpWidget(
          QuranApp(data: Future.value(fixture()), store: store),
        );
        await t.pumpAndSettle();
        await t.tap(find.byKey(const Key('book-quran')));
        await t.pumpAndSettle();
        final expected = dark ? ReadingLook.dark : ReadingLook.light;
        expect(
          Theme.of(t.element(find.byKey(const Key('quran-pages'))))
              .colorScheme
              .surface,
          readingTheme(ThemeData(), expected).colorScheme.surface,
        );
        await settings(t);
        expect(
          t
              .widget<ChoiceChip>(find.byKey(Key('theme-${expected.name}')))
              .selected,
          isTrue,
        );
        // Resetting shows the same look again, never a "Programma" chip.
        await choose(t, 'theme-sepia');
        await choose(t, 'settings-reset');
        expect(
          t
              .widget<ChoiceChip>(find.byKey(Key('theme-${expected.name}')))
              .selected,
          isTrue,
        );
        expect(find.text('Programma'), findsNothing);
      },
    );
  }
}
