import 'package:flutter/material.dart';

import '../../app/app_theme.dart';

import 'package:scrollable_positioned_list/scrollable_positioned_list.dart';

import '../../reader/presentation/pinch_text_size.dart';
import '../../reader/settings/reader_preferences.dart';
import '../data/book_repository.dart';
import '../domain/book_document.dart';
import 'book_page_view.dart';
import '../../reader/settings/reading_look.dart';
import 'book_reader_settings.dart';

export 'book_page_view.dart' show BookPageView;

part 'book_reader_sheets.dart';

/// Reader for one bundled book. Pages follow the printed edition, so the
/// number under each page matches the paper book.
class BookReaderPage extends StatefulWidget {
  const BookReaderPage({
    super.key,
    required this.book,
    required this.repository,
    required this.store,
  });
  final ShelfBook book;
  final ShelfRepository repository;
  final ReaderStore store;

  @override
  State<BookReaderPage> createState() => _BookReaderPageState();
}

class _BookReaderPageState extends State<BookReaderPage> {
  late final String positionKey = 'kitap-${widget.book.id}';
  late final positionWriter = PreferenceWriter(widget.store, positionKey);
  late final settingsWriter = PreferenceWriter(
    widget.store,
    BookReaderSettings.storeKey,
  );
  BookDocument? document;
  bool failed = false;
  BookReaderSettings settings = BookReaderSettings();

  /// Index into [BookDocument.pages] of the page being read.
  int index = 0;

  PageController? pageController;
  final itemScroll = ItemScrollController();
  final itemPositions = ItemPositionsListener.create();

  /// Search term highlighted on pages after a search result was opened.
  String highlight = '';

  @override
  void initState() {
    super.initState();
    itemPositions.itemPositions.addListener(_trackScroll);
    load();
  }

  Future<void> load() async {
    setState(() => failed = false);
    try {
      final doc = await widget.repository.load(widget.book);
      Map<String, dynamic>? position, saved;
      try {
        position = await widget.store.read(positionKey);
        saved = await widget.store.read(BookReaderSettings.storeKey);
      } catch (_) {
        // Lost reading position or settings are recoverable; text is not.
      }
      if (!mounted) return;
      final page = position?['version'] == 1 ? position!['page'] : null;
      setState(() {
        document = doc;
        settings = BookReaderSettings.fromJson(saved);
        index = (page is int ? doc.indexOf(page) : null) ?? 0;
        pageController?.dispose();
        pageController = PageController(initialPage: index);
      });
    } catch (_) {
      if (mounted) setState(() => failed = true);
    }
  }

  void savePosition() => positionWriter.schedule({
    'version': 1,
    'page': document!.pages[index].number,
  });

  void changeSettings(BookReaderSettings next) {
    final modeChanged = next.mode != settings.mode;
    setState(() {
      settings = next;
      if (modeChanged) {
        // Keep the page being read when switching between modes.
        pageController?.dispose();
        pageController = PageController(initialPage: index);
      }
    });
    settingsWriter.schedule(next.toJson());
  }

  /// Text size when the current two-finger pinch began.
  double pinchBase = bookDefaultFont;

  /// Text size during a pinch by [factor], in whole points.
  double pinchedSize(double factor) =>
      (pinchBase * factor).roundToDouble().clamp(bookMinFont, bookMaxFont);

  /// In top-to-bottom mode the current page is the one at the top.
  void _trackScroll() {
    final doc = document;
    if (doc == null || settings.mode != BookScrollMode.scroll) return;
    final visible = itemPositions.itemPositions.value
        .where((p) => p.itemTrailingEdge > 0.12)
        .toList();
    if (visible.isEmpty) return;
    final top = visible.reduce((a, b) => a.index < b.index ? a : b).index;
    if (top != index && top < doc.pages.length) {
      setState(() => index = top);
      savePosition();
    }
  }

  void goToPage(int number) {
    final i = document!.indexOf(number);
    if (i == null) return;
    if (settings.mode == BookScrollMode.scroll) {
      if (itemScroll.isAttached) itemScroll.jumpTo(index: i);
      setState(() => index = i);
      savePosition();
    } else {
      pageController!.jumpToPage(i);
    }
  }

  @override
  void dispose() {
    itemPositions.itemPositions.removeListener(_trackScroll);
    positionWriter.dispose();
    settingsWriter.dispose();
    pageController?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = readingTheme(Theme.of(context), settings.look);
    return Theme(
      data: theme,
      // Sheets opened from the reader must use the reader's colours.
      child: Builder(builder: _scaffold),
    );
  }

  Widget _scaffold(BuildContext context) {
    final doc = document;
    if (doc == null) return _LoadingOrError(failed: failed, retry: load);
    final colors = Theme.of(context).colorScheme;
    final number = doc.pages[index].number;
    // Same fixed-bar colours as the Kurany Kerim reader.
    final chrome = readingChrome(Theme.of(context));
    return Scaffold(
      key: const Key('book-reader'),
      appBar: AppBar(
        key: const Key('book-app-bar'),
        backgroundColor: chrome.background,
        surfaceTintColor: Colors.transparent,
        elevation: 2,
        scrolledUnderElevation: 2,
        shadowColor: chrome.shadow,
        leading: IconButton(
          key: const Key('book-back'),
          tooltip: 'Kitaphana',
          icon: const Icon(Icons.arrow_back),
          onPressed: () => Navigator.of(context).maybePop(),
        ),
        titleSpacing: 0,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              doc.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: context.text.titleSmall,
            ),
            Text(
              sectionFor(doc, number)?.entry.title ?? doc.author,
              key: const Key('book-section'),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: context.text.bodySmall,
            ),
          ],
        ),
        actions: [
          IconButton(
            key: const Key('book-search'),
            tooltip: 'Gözle',
            icon: const Icon(Icons.search),
            onPressed: () => _openSearch(context, doc),
          ),
          IconButton(
            key: const Key('book-toc'),
            tooltip: 'Mazmuny',
            icon: const Icon(Icons.toc),
            onPressed: () => _showToc(context, doc),
          ),
          IconButton(
            key: const Key('book-settings'),
            tooltip: 'Sazlamalar',
            icon: const Icon(Icons.tune),
            onPressed: () => _showSettings(context),
          ),
        ],
      ),
      body: Column(
        children: [
          if (highlight.isNotEmpty) _highlightBar(colors),
          Expanded(
            child: PinchTextSize(
              onStart: () => pinchBase = settings.fontSize,
              onScale: (f) {
                final size = pinchedSize(f);
                if (size != settings.fontSize) {
                  changeSettings(settings.copyWith(fontSize: size));
                }
              },
              label: () => settings.fontSize.round().toString(),
              child: settings.mode == BookScrollMode.pages
                  ? PageView.builder(
                      key: const Key('book-pages'),
                      controller: pageController,
                      // Neighbouring pages are laid out while idle.
                      allowImplicitScrolling: true,
                      itemCount: doc.pages.length,
                      onPageChanged: (i) {
                        setState(() => index = i);
                        savePosition();
                      },
                      itemBuilder: (context, i) => _page(doc, i, false),
                    )
                  : ScrollablePositionedList.builder(
                      key: const Key('book-scroll'),
                      itemScrollController: itemScroll,
                      itemPositionsListener: itemPositions,
                      initialScrollIndex: index,
                      itemCount: doc.pages.length,
                      itemBuilder: (context, i) => _page(doc, i, true),
                    ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _page(BookDocument doc, int i, bool continuous) => SafeArea(
    top: false,
    bottom: !continuous || i == doc.pages.length - 1,
    child: BookPageView(
      key: Key('book-page-${doc.pages[i].number}'),
      document: doc,
      page: doc.pages[i],
      fontSize: settings.fontSize,
      highlight: highlight,
      continuous: continuous,
    ),
  );

  Widget _highlightBar(ColorScheme colors) => Material(
    color: colors.secondaryContainer,
    child: Padding(
      padding: const EdgeInsets.only(left: 16),
      child: Row(
        children: [
          Icon(
            Icons.search,
            size: IconSizes.small,
            color: colors.onSecondaryContainer,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              '«$highlight» bellendi',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: context.text.bodySmall?.copyWith(
                color: colors.onSecondaryContainer,
              ),
            ),
          ),
          IconButton(
            key: const Key('book-clear-highlight'),
            tooltip: 'Belligi aýyr',
            icon: const Icon(Icons.close, size: 20),
            onPressed: () => setState(() => highlight = ''),
          ),
        ],
      ),
    ),
  );

  Future<void> _askPage(BuildContext context, BookDocument doc) async {
    final n = await showDialog<int>(
      context: context,
      builder: (_) => _PageDialog(
        first: doc.pages.first.number,
        last: doc.pages.last.number,
      ),
    );
    if (n == null || !mounted) return;
    // Pages without text (blank or the printed contents) are skipped: go to
    // the nearest existing page.
    var best = doc.pages.first.number;
    for (final p in doc.pages) {
      if ((p.number - n).abs() < (best - n).abs()) best = p.number;
    }
    goToPage(best);
  }

  Future<void> _openSearch(BuildContext context, BookDocument doc) async {
    final result = await showModalBottomSheet<(int, String)>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      useSafeArea: true,
      builder: (ctx) => _SearchSheet(document: doc, initial: highlight),
    );
    if (result == null || !mounted) return;
    setState(() => highlight = result.$2);
    goToPage(result.$1);
  }

  Future<void> _showToc(BuildContext context, BookDocument doc) async {
    final result = await showModalBottomSheet<int>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      useSafeArea: true,
      builder: (ctx) => _TocSheet(
        document: doc,
        current: sectionFor(doc, doc.pages[index].number),
        askPage: () {
          Navigator.pop(ctx);
          _askPage(context, doc);
        },
      ),
    );
    if (result != null && mounted) goToPage(result);
  }

  Future<void> _showSettings(BuildContext context) {
    // The sheet recolours itself from the app theme as the look changes,
    // instead of keeping the colours it was opened with.
    final appTheme = Theme.of(this.context);
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => _SettingsSheet(
        appTheme: appTheme,
        initial: settings,
        onChanged: changeSettings,
      ),
    );
  }
}

/// The contents node shown for [pageNumber]: the first section that starts
/// on that page, otherwise the last one (in book order) that started before.
BookTocNode? sectionFor(BookDocument doc, int pageNumber) {
  final nodes = <BookTocNode>[];
  void flatten(List<BookTocNode> list) {
    for (final node in list) {
      nodes.add(node);
      flatten(node.children);
    }
  }

  flatten(buildTocTree(doc.toc));
  for (final node in nodes) {
    if (node.entry.page == pageNumber) return node;
  }
  BookTocNode? best;
  for (final node in nodes) {
    if (node.entry.page < pageNumber &&
        (best == null || node.entry.page >= best.entry.page)) {
      best = node;
    }
  }
  return best;
}
