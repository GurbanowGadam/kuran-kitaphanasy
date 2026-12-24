import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kuran_kitaphanasy/reader/settings/reader_preferences.dart';

import 'reader_fixture.dart';

/// Mushaf (printed page pictures) was taken out on 2026-12-24 (owner: to be
/// researched again later); see docs/MUSHAF.md.
void main() {
  test('a remembered Mushaf mode opens as Arapça + Türkmençe', () {
    expect(
      ReaderPreferences.restore({
        ...ReaderPreferences().toJson(),
        'mode': 'mushaf',
      }, 604).mode,
      'both',
    );
  });

  test('the page pictures are not bundled', () {
    expect(File('pubspec.yaml').readAsStringSync(), isNot(contains('mushaf')));
    expect(Directory('assets/mushaf').existsSync(), isFalse);
  });

  testWidgets('the mode menu offers the three text views only', (t) async {
    await openReader(t);
    await t.tap(find.byKey(const Key('mode-dropdown')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('mode-mushaf')), findsNothing);
    for (final mode in ['both', 'arabic', 'translation']) {
      expect(find.byKey(Key('mode-$mode')), findsOneWidget);
    }
  });
}
