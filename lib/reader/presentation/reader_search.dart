part of 'reader.dart';

/// Search state kept while the reader is open: the last search reopens as
/// it was left, and its words stay marked on the pages until cleared.
class _ReaderSearchState {
  String text = '';
  QuranSearchOptions options = const QuranSearchOptions();

  /// The words marked on the pages (empty: nothing marked).
  QuranQuery marked = QuranQuery.empty;
  QuranSearchOptions markedOptions = const QuranSearchOptions();
}

extension _ReaderSearch on _ReaderState {
  Future<void> openSearch(ReaderData data) async {
    final theme = readerTheme;
    final pick = await showModalBottomSheet<QuranSearchPick>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      useSafeArea: true,
      backgroundColor: theme.colorScheme.surface,
      builder: (ctx) => Theme(
        data: theme,
        child: QuranSearchSheet(
          data: data,
          initialText: search.text,
          initialOptions: search.options,
          onChanged: (text, options) {
            search.text = text;
            search.options = options;
          },
        ),
      ),
    );
    if (pick == null || !mounted) return;
    switch (pick) {
      case PickHit(:final hit):
        changeState(() {
          search.marked = parseQuery(
            pick.text,
            exact: pick.options.exactLetters,
          );
          search.markedOptions = pick.options;
          // The meal must be on screen to show the result.
          if (mode == 'arabic' || mode == 'mushaf') mode = 'both';
        });
        persist();
        await revealVerse(data, hit.firstVerse);
        if (!mounted) return;
        if (hit.kind == SearchHitKind.note) {
          detail(
            'Düşündiriş',
            data.footnotes[hit.noteId]!,
            footnote: true,
            marks: hit.ranges,
          );
        }
      case PickVerse(:final verse):
        await revealVerse(data, verse);
      case PickSurah(:final surah):
        openSurah(data, surah);
    }
  }

  /// Opens the page holding [verse] and scrolls its meal group into view.
  Future<void> revealVerse(ReaderData data, VerseRef verse) async {
    final index = data.pages.indexWhere(
      (p) =>
          p.verses.any((v) => v.surah == verse.surah && v.ayah == verse.ayah),
    );
    if (index < 0) return;
    final page = data.pages[index];
    // Bookmark targets are anchored to the first verse of the group on the
    // page; in Arabic mode the verse itself is the anchor.
    final block = data
        .blocksFor(page)
        .firstWhere(
          (b) => b.contains(verse),
          orElse: () => data.blocksFor(page).first,
        );
    final anchor = mode == 'arabic'
        ? verse
        : page.verses.firstWhere(
            block.contains,
            orElse: () => page.verses.first,
          );
    await jumpToBookmark(
      _Bookmark('', page.id, anchor.surah, anchor.ayah, mode),
      data,
    );
  }

  void clearSearchMarks() => changeState(() {
    search.marked = QuranQuery.empty;
  });

  /// The meal text with the searched words marked.
  List<InlineSpan> markedMeal(String text) {
    final ranges = markRanges(text, search.marked, search.markedOptions);
    if (ranges.isEmpty) return [TextSpan(text: text)];
    final colors = readerTheme.colorScheme;
    return [
      for (final s in searchSpans(text, ranges))
        TextSpan(
          text: s.text,
          style: s.match
              ? TextStyle(
                  backgroundColor: colors.tertiaryContainer,
                  color: colors.onTertiaryContainer,
                )
              : null,
        ),
    ];
  }

  /// Bar above the reader's buttons while words are marked.
  Widget searchBar(ReaderData data) {
    final colors = readerTheme.colorScheme;
    return Material(
      key: const Key('reader-search-bar'),
      color: colors.secondaryContainer,
      child: Padding(
        padding: const EdgeInsets.only(left: Gap.l),
        child: Row(
          children: [
            Icon(
              Icons.search,
              size: IconSizes.small,
              color: colors.onSecondaryContainer,
            ),
            const SizedBox(width: Gap.s),
            Expanded(
              child: InkWell(
                key: const Key('reader-search-again'),
                onTap: () => openSearch(data),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: Gap.m),
                  child: Text(
                    '«${search.marked.raw}» bellendi · netijeler',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: readerTheme.textTheme.bodySmall?.copyWith(
                      color: colors.onSecondaryContainer,
                    ),
                  ),
                ),
              ),
            ),
            IconButton(
              key: const Key('reader-search-clear'),
              tooltip: 'Belligi aýyr',
              icon: const Icon(Icons.close, size: 20),
              color: colors.onSecondaryContainer,
              onPressed: clearSearchMarks,
            ),
          ],
        ),
      ),
    );
  }
}
