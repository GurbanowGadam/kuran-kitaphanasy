import 'package:flutter/material.dart';

import '../../app/app_ui.dart';

import '../../books/domain/book_document.dart';
import '../../prayer_times/presentation/monthly_times_page.dart'
    show monthlyTimesTitle;
import '../../tesbih/presentation/tesbih_page.dart' show TesbihIcon;
import '../domain/book.dart';
import 'book_cover.dart';

export 'book_cover.dart' show BookCover;

/// Gurallar under the shelf (owner 2026-12-24, replacing the Hasaplar tab).
enum LibraryTool {
  kaza('tool-kaza', 'Kaza hasaby', Icons.checklist_rtl),
  imsakiye('tool-imsakiye', monthlyTimesTitle, Icons.calendar_month_outlined),
  religious('tool-religious', 'Dini günler', Icons.event_available_outlined),

  /// A shortcut to the Tesbih tab (owner 2026-12-25), drawn with its own
  /// bead glyph.
  tesbih('tool-tesbih', 'Tesbih', null);

  const LibraryTool(this.key, this.label, this.icon);
  final String key, label;
  final IconData? icon;
}

class LibraryPage extends StatelessWidget {
  const LibraryPage({
    super.key,
    required this.dark,
    required this.openBook,
    this.books = libraryBooks,
    this.shelf = shelfBooks,
    this.openShelfBook,
    this.prayerTimes,
    this.openTool,
  });

  /// Opens a tool of the Gurallar section; no section without it.
  final void Function(BuildContext context, LibraryTool tool)? openTool;

  /// Collapsible prayer-times card shown above the Kurany Kerim card.
  final Widget? prayerTimes;
  final List<LibraryBook> books;

  /// "Namaz we oraza" books, shown under the Kurany Kerim card when
  /// [openShelfBook] is set.
  final List<ShelfBook> shelf;

  /// Receives this page's context so the reader can be pushed as a route.
  final void Function(BuildContext context, ShelfBook book)? openShelfBook;
  final bool dark;
  final ValueChanged<LibraryBook> openBook;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            const AppPageHeader(
              icon: Icons.auto_stories_outlined,
              title: 'Kitaphana',
              titleKey: Key('library-title'),
            ),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(Gap.l),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 760),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (prayerTimes != null) ...[
                          prayerTimes!,
                          const SizedBox(height: Gap.m),
                        ],
                        for (final book in books) _QuranCard(book, openBook),
                        if (openShelfBook != null && shelf.isNotEmpty) ...[
                          const SectionLabel(
                            shelfTitle,
                            key: Key('shelf-section'),
                          ),
                          AppCard(
                            child: Column(
                              children: [
                                for (final (i, book) in shelf.indexed) ...[
                                  if (i > 0) const Divider(indent: 72),
                                  ListTile(
                                    key: Key('shelf-book-${book.id}'),
                                    contentPadding: const EdgeInsets.symmetric(
                                      horizontal: Gap.l,
                                      vertical: Gap.xs,
                                    ),
                                    leading: _ShelfCover(id: book.id),
                                    title: Text(
                                      book.title,
                                      style: context.text.titleSmall,
                                    ),
                                    subtitle: Text(
                                      '${book.author} · ${book.year} · '
                                      '${book.printedPages} sahypa',
                                    ),
                                    trailing: const Icon(Icons.chevron_right),
                                    onTap: () => openShelfBook!(context, book),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ],
                        if (openTool != null) ...[
                          const SectionLabel(
                            'Gurallar',
                            key: Key('tools-section'),
                          ),
                          AppCard(
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                vertical: Gap.s,
                              ),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  for (final tool in LibraryTool.values)
                                    Expanded(
                                      child: _ToolTile(
                                        tool,
                                        () => openTool!(context, tool),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ToolTile extends StatelessWidget {
  const _ToolTile(this.tool, this.onTap);
  final LibraryTool tool;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => InkWell(
    key: Key(tool.key),
    borderRadius: BorderRadius.circular(Radii.control),
    onTap: onTap,
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: Gap.s, horizontal: 2),
      child: Column(
        children: [
          // Medium icons (owner 2026-12-25: the large ones were too big).
          IconTheme.merge(
            data: IconThemeData(
              size: IconSizes.medium,
              color: context.colors.primary,
            ),
            child: tool.icon == null
                ? const TesbihIcon()
                : Icon(tool.icon, key: Key('${tool.key}-icon')),
          ),
          const SizedBox(height: Gap.xs),
          // One word per line, shrunk rather than broken inside a word
          // ("Namaz / senenamasy" on a narrow phone with large text).
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              tool.label.replaceAll(' ', '\n'),
              textAlign: TextAlign.center,
              style: context.text.bodySmall?.copyWith(
                color: context.colors.onSurface,
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

class _QuranCard extends StatelessWidget {
  const _QuranCard(this.book, this.openBook);
  final LibraryBook book;
  final ValueChanged<LibraryBook> openBook;

  @override
  Widget build(BuildContext context) => AppCard(
    inkKey: Key('book-${book.id}'),
    onTap: () => openBook(book),
    child: Padding(
      padding: const EdgeInsets.all(Gap.l),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final cover = SizedBox(
            width: constraints.maxWidth < 300 ? 104 : 128,
            child: BookCover(book: book),
          );
          final details = Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(book.title, style: context.text.titleLarge),
              const SizedBox(height: Gap.xs),
              Text(
                book.subtitle,
                style: context.text.bodyMedium?.copyWith(
                  color: context.colors.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: Gap.m),
              FilledButton.icon(
                onPressed: () => openBook(book),
                icon: const Icon(Icons.arrow_forward, size: IconSizes.small),
                label: const Text('Okap başla'),
              ),
            ],
          );
          // Keep a compact side-by-side card on phones. Large accessibility
          // text falls back to a stacked card rather than being clipped.
          if (constraints.maxWidth < 220 ||
              MediaQuery.textScalerOf(context).scale(14) > 20) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(child: cover),
                const SizedBox(height: Gap.l),
                details,
              ],
            );
          }
          return Row(
            children: [
              cover,
              const SizedBox(width: Gap.l),
              Expanded(child: details),
            ],
          );
        },
      ),
    ),
  );
}

/// Owner-supplied cover thumbnail for a shelf book, bundled offline.
class _ShelfCover extends StatelessWidget {
  const _ShelfCover({required this.id});
  final String id;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    // The adjacent title labels the tile; the artwork is decorative.
    child: Container(
      width: 42,
      height: 56,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(3),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: .18),
            blurRadius: 6,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(3),
        child: Image.asset(
          'assets/images/$id-kitaby-cover.jpg',
          key: Key('shelf-cover-$id'),
          fit: BoxFit.cover,
          filterQuality: FilterQuality.medium,
        ),
      ),
    ),
  );
}
