import 'package:flutter/material.dart';

import '../../reader/settings/reader_preferences.dart';
import '../data/book_repository.dart';
import '../domain/book_document.dart';

const _minFont = 14.0, _maxFont = 30.0, _defaultFont = 18.0;

/// Page-by-page reader for one bundled book. Pages follow the printed
/// edition, so "Sahypa N" matches the paper book.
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
  late final String storeKey = 'kitap-${widget.book.id}';
  late final PreferenceWriter writer = PreferenceWriter(widget.store, storeKey);
  BookDocument? document;
  bool failed = false;
  PageController? controller;
  int index = 0;
  double fontSize = _defaultFont;

  /// Search term highlighted on pages after a search result was opened.
  String highlight = '';

  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    setState(() => failed = false);
    try {
      final doc = await widget.repository.load(widget.book);
      Map<String, dynamic>? saved;
      try {
        saved = await widget.store.read(storeKey);
      } catch (_) {
        // Lost reading position is recoverable; the text itself is not.
      }
      if (!mounted) return;
      final ok = saved?['version'] == 1;
      final savedPage = ok ? saved!['page'] : null;
      final savedFont = ok ? saved!['fontSize'] : null;
      setState(() {
        document = doc;
        index = (savedPage is int ? doc.indexOf(savedPage) : null) ?? 0;
        if (savedFont is num) {
          fontSize = savedFont.toDouble().clamp(_minFont, _maxFont);
        }
        controller = PageController(initialPage: index);
      });
    } catch (_) {
      if (mounted) setState(() => failed = true);
    }
  }

  void save() => writer.schedule({
    'version': 1,
    'page': document!.pages[index].number,
    'fontSize': fontSize,
  });

  void goToIndex(int target, {bool animate = true}) {
    final doc = document!;
    target = target.clamp(0, doc.pages.length - 1);
    if (!animate || MediaQuery.of(context).disableAnimations) {
      controller!.jumpToPage(target);
    } else {
      controller!.animateToPage(
        target,
        duration: const Duration(milliseconds: 260),
        curve: Curves.easeOutCubic,
      );
    }
  }

  void goToPage(int number) {
    final i = document!.indexOf(number);
    if (i != null) goToIndex(i, animate: false);
  }

  @override
  void dispose() {
    writer.dispose();
    controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final doc = document;
    if (doc == null) return _LoadingOrError(failed: failed, retry: load);
    final colors = Theme.of(context).colorScheme;
    final number = doc.pages[index].number;
    return Scaffold(
      key: const Key('book-reader'),
      appBar: AppBar(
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
              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600),
            ),
            Text(
              _sectionFor(doc, number)?.title ?? doc.author,
              key: const Key('book-section'),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 12, color: colors.onSurfaceVariant),
            ),
          ],
        ),
        actions: [
          IconButton(
            key: const Key('book-search'),
            tooltip: 'Gözle',
            icon: const Icon(Icons.search),
            onPressed: () => _openSearch(doc),
          ),
          IconButton(
            key: const Key('book-toc'),
            tooltip: 'Mazmuny',
            icon: const Icon(Icons.toc),
            onPressed: () => _showToc(doc),
          ),
          IconButton(
            key: const Key('book-text-size'),
            tooltip: 'Ýazuw ölçegi',
            icon: const Icon(Icons.text_fields),
            onPressed: _showFontSize,
          ),
        ],
      ),
      body: Column(
        children: [
          if (highlight.isNotEmpty)
            Material(
              color: colors.secondaryContainer,
              child: Padding(
                padding: const EdgeInsets.only(left: 16),
                child: Row(
                  children: [
                    Icon(
                      Icons.search,
                      size: 18,
                      color: colors.onSecondaryContainer,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        '«$highlight» bellendi',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 13,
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
            ),
          Expanded(
            child: PageView.builder(
              key: const Key('book-pages'),
              controller: controller,
              itemCount: doc.pages.length,
              onPageChanged: (i) {
                setState(() => index = i);
                save();
              },
              itemBuilder: (context, i) => BookPageView(
                key: Key('book-page-${doc.pages[i].number}'),
                document: doc,
                page: doc.pages[i],
                fontSize: fontSize,
                highlight: highlight,
              ),
            ),
          ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          child: Row(
            children: [
              IconButton(
                key: const Key('book-prev'),
                tooltip: 'Öňki sahypa',
                icon: const Icon(Icons.chevron_left),
                onPressed: index > 0 ? () => goToIndex(index - 1) : null,
              ),
              Expanded(
                child: TextButton(
                  key: const Key('book-page-label'),
                  onPressed: () => _askPage(doc),
                  child: Text(
                    'Sahypa $number / ${doc.pages.last.number}',
                    style: TextStyle(
                      fontSize: 13,
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                ),
              ),
              IconButton(
                key: const Key('book-next'),
                tooltip: 'Indiki sahypa',
                icon: const Icon(Icons.chevron_right),
                onPressed: index < doc.pages.length - 1
                    ? () => goToIndex(index + 1)
                    : null,
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// The last contents entry that starts on or before [pageNumber].
  BookTocEntry? _sectionFor(BookDocument doc, int pageNumber) {
    BookTocEntry? best;
    for (final entry in doc.toc) {
      if (entry.page <= pageNumber) best = entry;
    }
    return best;
  }

  Future<void> _askPage(BookDocument doc) async {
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

  Future<void> _openSearch(BookDocument doc) async {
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

  Future<void> _showToc(BookDocument doc) => showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (ctx) {
      final colors = Theme.of(ctx).colorScheme;
      final current = _sectionFor(doc, doc.pages[index].number);
      return DraggableScrollableSheet(
        expand: false,
        initialChildSize: .75,
        maxChildSize: .95,
        builder: (ctx, scroll) => ListView(
          key: const Key('book-toc-sheet'),
          controller: scroll,
          padding: const EdgeInsets.only(bottom: 24),
          children: [
            const Padding(
              padding: EdgeInsets.fromLTRB(24, 0, 24, 8),
              child: Text(
                'Mazmuny',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
              ),
            ),
            for (final (i, entry) in doc.toc.indexed)
              ListTile(
                key: Key('book-toc-$i'),
                dense: true,
                contentPadding: EdgeInsets.only(
                  left: 24.0 + 16 * entry.level,
                  right: 24,
                ),
                title: Text(
                  entry.title,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight:
                        entry.level == 0 && doc.toc.any((e) => e.level > 0)
                        ? FontWeight.w700
                        : FontWeight.w400,
                  ),
                ),
                trailing: Text(
                  '${entry.page}',
                  style: TextStyle(color: colors.onSurfaceVariant),
                ),
                selected: identical(entry, current),
                onTap: () {
                  Navigator.pop(ctx);
                  goToPage(entry.page);
                },
              ),
          ],
        ),
      );
    },
  );

  Future<void> _showFontSize() => showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setSheet) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Ýazuw ölçegi',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
              ),
              Slider(
                key: const Key('book-font-slider'),
                value: fontSize,
                min: _minFont,
                max: _maxFont,
                divisions: 8,
                label: fontSize.round().toString(),
                onChanged: (v) {
                  setSheet(() {});
                  setState(() => fontSize = v);
                  save();
                },
              ),
              Text(
                'Namaz okamak',
                style: TextStyle(fontFamily: 'NotoSerif', fontSize: fontSize),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

class _PageDialog extends StatefulWidget {
  const _PageDialog({required this.first, required this.last});
  final int first, last;

  @override
  State<_PageDialog> createState() => _PageDialogState();
}

class _PageDialogState extends State<_PageDialog> {
  final field = TextEditingController();

  @override
  void dispose() {
    field.dispose();
    super.dispose();
  }

  void submit() {
    final n = int.tryParse(field.text.trim());
    if (n != null) Navigator.pop(context, n);
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Sahypa geç'),
    content: TextField(
      key: const Key('book-page-field'),
      controller: field,
      autofocus: true,
      keyboardType: TextInputType.number,
      decoration: InputDecoration(hintText: '${widget.first} – ${widget.last}'),
      onSubmitted: (_) => submit(),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Ýatyr'),
      ),
      FilledButton(
        key: const Key('book-page-go'),
        onPressed: submit,
        child: const Text('Geç'),
      ),
    ],
  );
}

class _SearchSheet extends StatefulWidget {
  const _SearchSheet({required this.document, required this.initial});
  final BookDocument document;
  final String initial;

  @override
  State<_SearchSheet> createState() => _SearchSheetState();
}

class _SearchSheetState extends State<_SearchSheet> {
  late final field = TextEditingController(text: widget.initial);
  List<BookSearchHit> hits = const [];
  String query = '';

  @override
  void initState() {
    super.initState();
    run(widget.initial);
  }

  void run(String text) => setState(() {
    query = text.trim();
    hits = searchBook(widget.document, query);
  });

  @override
  void dispose() {
    field.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return SizedBox(
      height: MediaQuery.sizeOf(context).height * .85,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: TextField(
              key: const Key('book-search-field'),
              controller: field,
              autofocus: widget.initial.isEmpty,
              textInputAction: TextInputAction.search,
              decoration: const InputDecoration(
                prefixIcon: Icon(Icons.search),
                hintText: 'Kitapda gözle (meselem: teýemmüm)',
                border: OutlineInputBorder(),
              ),
              onChanged: run,
              onSubmitted: run,
            ),
          ),
          Expanded(
            child: query.length < 2
                ? _hint('Azyndan iki harp ýazyň.')
                : hits.isEmpty
                ? _hint('Hiç zat tapylmady.')
                : ListView.separated(
                    key: const Key('book-search-results'),
                    padding: EdgeInsets.only(
                      bottom: 16 + MediaQuery.viewInsetsOf(context).bottom,
                    ),
                    itemCount: hits.length + 1,
                    separatorBuilder: (_, _) => const Divider(height: 1),
                    itemBuilder: (context, i) {
                      if (i == 0) {
                        return Padding(
                          padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                          child: Text(
                            hits.length >= 200
                                ? '200-den köp netije; has anyk ýazyň.'
                                : '${hits.length} netije',
                            style: TextStyle(
                              fontSize: 12,
                              color: colors.onSurfaceVariant,
                            ),
                          ),
                        );
                      }
                      final hit = hits[i - 1];
                      return ListTile(
                        key: Key('book-search-hit-${i - 1}'),
                        leading: Text(
                          '${hit.page}',
                          style: TextStyle(
                            fontWeight: FontWeight.w600,
                            color: colors.primary,
                          ),
                        ),
                        minLeadingWidth: 32,
                        title: Text.rich(
                          TextSpan(
                            children: [
                              TextSpan(text: hit.before),
                              TextSpan(
                                text: hit.match,
                                style: TextStyle(
                                  fontWeight: FontWeight.w700,
                                  backgroundColor: colors.tertiaryContainer,
                                  color: colors.onTertiaryContainer,
                                ),
                              ),
                              TextSpan(text: hit.after),
                            ],
                          ),
                          maxLines: 3,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 14, height: 1.4),
                        ),
                        onTap: () => Navigator.pop(context, (hit.page, query)),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }

  Widget _hint(String text) => Padding(
    padding: const EdgeInsets.all(24),
    child: Text(
      text,
      textAlign: TextAlign.center,
      style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant),
    ),
  );
}

class _LoadingOrError extends StatelessWidget {
  const _LoadingOrError({required this.failed, required this.retry});
  final bool failed;
  final VoidCallback retry;

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    return Scaffold(
      key: Key(failed ? 'book-load-error' : 'book-loading'),
      appBar: AppBar(
        leading: IconButton(
          key: const Key('book-back'),
          tooltip: 'Kitaphana',
          icon: const Icon(Icons.arrow_back),
          onPressed: () => Navigator.of(context).maybePop(),
        ),
      ),
      body: Center(
        child: failed
            ? Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Padding(
                    padding: EdgeInsets.all(24),
                    child: Text(
                      'Kitap ýüklenmedi. Çaklama tekst görkezilmeýär.',
                      textAlign: TextAlign.center,
                    ),
                  ),
                  FilledButton(
                    key: const Key('book-retry'),
                    onPressed: retry,
                    child: const Text('Täzeden synanyş'),
                  ),
                ],
              )
            : SizedBox(
                width: 112,
                child: LinearProgressIndicator(
                  value: media.disableAnimations ? 0 : null,
                ),
              ),
      ),
    );
  }
}

/// One printed page: blocks in order, then its footnotes.
class BookPageView extends StatelessWidget {
  const BookPageView({
    super.key,
    required this.document,
    required this.page,
    required this.fontSize,
    this.highlight = '',
  });
  final BookDocument document;
  final BookPage page;
  final double fontSize;
  final String highlight;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final body = TextStyle(
      fontFamily: 'NotoSerif',
      fontSize: fontSize,
      height: 1.55,
      color: colors.onSurface,
    );
    final scale = fontSize / document.bodySize;
    return ListView(
      key: PageStorageKey('book-scroll-${page.number}'),
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
      children: [
        Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 680),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final block in page.blocks)
                  _block(context, block, body, scale),
                if (page.notes.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: SizedBox(
                      width: 96,
                      child: Divider(color: colors.outline, height: 16),
                    ),
                  ),
                  for (final note in page.notes)
                    _note(context, note, body, scale),
                ],
                const SizedBox(height: 16),
                Text(
                  '— ${page.number} —',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 12,
                    color: colors.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _block(
    BuildContext context,
    BookBlock block,
    TextStyle body,
    double scale,
  ) {
    final colors = Theme.of(context).colorScheme;
    return switch (block) {
      BookHeading(:final text, :final size) => Padding(
        padding: const EdgeInsets.fromLTRB(0, 14, 0, 8),
        child: Text.rich(
          _highlighted(text, const TextStyle(), context),
          textAlign: TextAlign.center,
          style: body.copyWith(
            fontSize: fontSize * (size > document.bodySize * 1.2 ? 1.2 : 1.08),
            fontWeight: FontWeight.w700,
            height: 1.35,
            color: colors.primary,
          ),
        ),
      ),
      BookImage() => _image(context, block, scale),
      BookParagraph() => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Text.rich(
          _paragraph(context, block, body),
          textAlign: switch (block.align) {
            BookAlign.center => TextAlign.center,
            BookAlign.verse => TextAlign.start,
            BookAlign.justify => TextAlign.justify,
          },
        ),
      ),
    };
  }

  Widget _image(BuildContext context, BookImage image, double scale) {
    final colors = Theme.of(context).colorScheme;
    final ink = image.kind == BookImageKind.ink;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final width = (image.width * scale).clamp(0.0, constraints.maxWidth);
          final picture = Image.asset(
            image.asset,
            width: width,
            height: width * image.height / image.width,
            fit: BoxFit.contain,
            color: ink ? colors.onSurface : null,
            colorBlendMode: ink ? BlendMode.srcIn : null,
            filterQuality: FilterQuality.medium,
            semanticLabel: image.alt.isEmpty
                ? (ink ? 'Arapça ýazgy' : 'Surat')
                : image.alt,
            errorBuilder: (_, _, _) => Text(
              'Surat ýüklenmedi.',
              textAlign: TextAlign.center,
              style: TextStyle(color: colors.error),
            ),
          );
          return Center(
            child: ink
                ? picture
                : ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: picture,
                  ),
          );
        },
      ),
    );
  }

  Widget _note(
    BuildContext context,
    BookNote note,
    TextStyle body,
    double scale,
  ) {
    final colors = Theme.of(context).colorScheme;
    final small = body.copyWith(
      fontSize: fontSize * .78,
      height: 1.45,
      color: colors.onSurfaceVariant,
    );
    return Padding(
      key: Key('book-note-${page.number}-${note.label}'),
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: fontSize * 1.6,
            child: Text(
              note.label,
              style: small.copyWith(
                fontWeight: FontWeight.w700,
                color: colors.primary,
              ),
            ),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final block in note.blocks)
                  switch (block) {
                    BookImage() => Align(
                      alignment: Alignment.centerLeft,
                      child: _image(context, block, scale * 1.15),
                    ),
                    BookParagraph() => Text.rich(
                      _paragraph(context, block, small),
                    ),
                    BookHeading(:final text) => Text(text, style: small),
                  },
              ],
            ),
          ),
        ],
      ),
    );
  }

  TextSpan _paragraph(
    BuildContext context,
    BookParagraph block,
    TextStyle base,
  ) {
    final colors = Theme.of(context).colorScheme;
    return TextSpan(
      style: base,
      children: [
        if (!block.continues && block.align == BookAlign.justify)
          WidgetSpan(child: SizedBox(width: (base.fontSize ?? 16) * 1.3)),
        for (final span in block.spans)
          if (span.sup)
            WidgetSpan(
              alignment: PlaceholderAlignment.top,
              child: Text(
                span.text,
                style: TextStyle(
                  fontFamily: 'NotoSerif',
                  fontSize: (base.fontSize ?? 16) * .62,
                  fontWeight: FontWeight.w700,
                  color: colors.primary,
                ),
              ),
            )
          else
            _highlighted(
              span.text,
              TextStyle(
                fontWeight: span.bold ? FontWeight.w700 : null,
                fontStyle: span.italic ? FontStyle.italic : null,
              ),
              context,
            ),
      ],
    );
  }

  /// [text] with every case-insensitive occurrence of [highlight] marked.
  TextSpan _highlighted(String text, TextStyle style, BuildContext context) {
    final needle = highlight.toLowerCase();
    if (needle.length < 2) return TextSpan(text: text, style: style);
    final hay = text.toLowerCase();
    final colors = Theme.of(context).colorScheme;
    final mark = style.copyWith(
      backgroundColor: colors.tertiaryContainer,
      color: colors.onTertiaryContainer,
    );
    final parts = <TextSpan>[];
    var from = 0;
    while (true) {
      final at = hay.indexOf(needle, from);
      if (at < 0) break;
      if (at > from) parts.add(TextSpan(text: text.substring(from, at)));
      parts.add(
        TextSpan(text: text.substring(at, at + needle.length), style: mark),
      );
      from = at + needle.length;
    }
    if (parts.isEmpty) return TextSpan(text: text, style: style);
    if (from < text.length) parts.add(TextSpan(text: text.substring(from)));
    return TextSpan(style: style, children: parts);
  }
}
