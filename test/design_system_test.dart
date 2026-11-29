import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kuran_kitaphanasy/app/app_ui.dart';
import 'package:kuran_kitaphanasy/main.dart';
import 'package:kuran_kitaphanasy/trackers/data/tracker_book.dart';
import 'package:kuran_kitaphanasy/trackers/domain/tracker.dart';

import 'reader_fixture.dart';

double contrast(Color a, Color b) {
  final x = a.computeLuminance(), y = b.computeLuminance();
  return (x > y ? x + .05 : y + .05) / (x > y ? y + .05 : x + .05);
}

void main() {
  test('one six-step type scale in both themes', () {
    for (final dark in [false, true]) {
      final text = buildAppTheme(dark: dark).textTheme;
      expect(
        [
          text.titleLarge,
          text.titleMedium,
          text.titleSmall,
          text.bodyLarge,
          text.bodyMedium,
          text.bodySmall,
          text.labelLarge,
          text.labelSmall,
        ].map((s) => s!.fontSize),
        [22, 18, 16, 16, 14, 12, 14, 11],
      );
      final theme = buildAppTheme(dark: dark);
      expect(theme.extension<AppPalette>(), isNotNull);
      // Sheets and low containers use the one card color.
      final palette = theme.extension<AppPalette>()!;
      expect(theme.colorScheme.surfaceContainerLow, palette.card);
      expect(theme.bottomSheetTheme.backgroundColor, palette.card);
      // The gold accent (prayer card highlights) is readable on cards.
      expect(contrast(palette.accent, palette.card), greaterThan(4.5));
    }
  });

  Color cardColor(WidgetTester t, Finder inside) => t
      .widget<Material>(
        find
            .ancestor(of: inside, matching: find.byType(Material))
            .evaluate()
            .map((e) => find.byWidget(e.widget))
            .firstWhere(
              (f) => (t.widget<Material>(f).shape is RoundedRectangleBorder),
            ),
      )
      .color!;

  testWidgets('main pages share one header and cards share one color', (
    t,
  ) async {
    final store = MemoryTrackerStore(
      jsonEncode(
        encodeTrackers([
          const Tracker(id: 'a', name: 'Oraza', kind: TrackerKind.habit),
        ]),
      ),
    );
    await t.pumpWidget(
      QuranApp(data: Future.value(fixture()), trackerStore: store),
    );
    await t.pumpAndSettle();
    final palette = AppPalette.light;

    final headers = <Size>[];
    final titles = <double?>[];
    Future<void> visit(String? tab) async {
      if (tab != null) {
        await t.tap(find.byKey(Key(tab)));
        await t.pumpAndSettle();
      }
      final header = find.byType(AppPageHeader).hitTestable();
      expect(header, findsOneWidget);
      headers.add(t.getSize(header));
      final title = find.descendant(of: header, matching: find.byType(Text));
      titles.add(t.widget<Text>(title).style?.fontSize);
    }

    await visit(null);
    expect(cardColor(t, find.text('Kurany Kerim')), palette.card);
    // The prayer card is an ordinary card too: same color and border.
    final prayer = t.widget<Material>(
      find
          .descendant(
            of: find.byKey(const Key('prayer-card')),
            matching: find.byType(Material),
          )
          .first,
    );
    expect(prayer.color, palette.card);
    expect(
      (prayer.shape! as RoundedRectangleBorder).side.color,
      palette.cardBorder,
    );
    await t.ensureVisible(find.byKey(const Key('shelf-book-namaz')));
    expect(cardColor(t, find.text('Namaz kitaby')), palette.card);

    await visit('tab-trackers');
    expect(cardColor(t, find.text('Oraza')), palette.card);

    await visit('tab-settings');
    expect(cardColor(t, find.text('Garaňky görnüş')), palette.card);

    expect(headers.toSet(), hasLength(1));
    expect(titles, [22, 22, 22]);
  });
}
