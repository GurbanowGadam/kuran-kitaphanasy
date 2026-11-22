import 'package:flutter/material.dart';

import '../../reader/settings/reader_preferences.dart';
import '../data/risale_repository.dart';
import '../domain/risale_book.dart';

const _minFont = 14.0, _maxFont = 30.0, _defaultFont = 19.0;

/// Page-by-page reader for one bundled Risale-i Nur book. Pages follow the
/// source edition, so "Sahypa N" matches the printed numbering.
class RisaleReaderPage extends StatefulWidget {
  const RisaleReaderPage({
    super.key,
    required this.book,
    required this.repository,
    required this.store,
  });
  final RisaleBookInfo book;
  final RisaleRepository repository;
  final ReaderStore store;

  @override
  State<RisaleReaderPage> createState() => _RisaleReaderPageState();
}

class _RisaleReaderPageState extends State<RisaleReaderPage> {
  late final PreferenceWriter writer = PreferenceWriter(
    widget.store,
    'risale-${widget.book.id}',
  );
  RisaleDocument? document;
  bool failed = false;
  PageController? controller;
  int page = 0;
  double fontSize = _defaultFont;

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
        saved = await widget.store.read('risale-${widget.book.id}');
      } catch (_) {
        // Lost reading position is recoverable; the text itself is not.
      }
      if (!mounted) return;
      final savedPage = saved?['version'] == 1 ? saved!['page'] : null;
      final savedFont = saved?['version'] == 1 ? saved!['fontSize'] : null;
      setState(() {
        document = doc;
        page =
            savedPage is int && savedPage >= 1 && savedPage <= doc.pages.length
            ? savedPage - 1
            : 0;
        if (savedFont is num) {
          fontSize = savedFont.toDouble().clamp(_minFont, _maxFont);
        }
        controller = PageController(initialPage: page);
      });
    } catch (_) {
      if (mounted) setState(() => failed = true);
    }
  }

  void save() =>
      writer.schedule({'version': 1, 'page': page + 1, 'fontSize': fontSize});

  void goTo(int index) {
    final doc = document!;
    final target = index.clamp(0, doc.pages.length - 1);
    final media = MediaQuery.of(context);
    if (media.disableAnimations) {
      controller!.jumpToPage(target);
    } else {
      controller!.animateToPage(
        target,
        duration: const Duration(milliseconds: 260),
        curve: Curves.easeOutCubic,
      );
    }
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
    return Scaffold(
      key: const Key('risale-reader'),
      appBar: AppBar(
        leading: IconButton(
          key: const Key('risale-back'),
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
              _sectionFor(doc, page + 1) ?? doc.author,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 12, color: colors.onSurfaceVariant),
            ),
          ],
        ),
        actions: [
          IconButton(
            key: const Key('risale-toc'),
            tooltip: 'Mazmuny',
            icon: const Icon(Icons.toc),
            onPressed: () => _showToc(doc),
          ),
          IconButton(
            key: const Key('risale-text-size'),
            tooltip: 'Ýazuw ölçegi',
            icon: const Icon(Icons.text_fields),
            onPressed: _showFontSize,
          ),
        ],
      ),
      body: PageView.builder(
        key: const Key('risale-pages'),
        controller: controller,
        itemCount: doc.pages.length,
        onPageChanged: (i) {
          setState(() => page = i);
          save();
        },
        itemBuilder: (context, i) => _RisalePageView(
          key: Key('risale-page-${i + 1}'),
          document: doc,
          page: doc.pages[i],
          fontSize: fontSize,
        ),
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          child: Row(
            children: [
              IconButton(
                key: const Key('risale-prev'),
                tooltip: 'Öňki sahypa',
                icon: const Icon(Icons.chevron_left),
                onPressed: page > 0 ? () => goTo(page - 1) : null,
              ),
              Expanded(
                child: Text(
                  'Sahypa ${page + 1} / ${doc.pages.length}',
                  key: const Key('risale-page-label'),
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 13,
                    color: colors.onSurfaceVariant,
                  ),
                ),
              ),
              IconButton(
                key: const Key('risale-next'),
                tooltip: 'Indiki sahypa',
                icon: const Icon(Icons.chevron_right),
                onPressed: page < doc.pages.length - 1
                    ? () => goTo(page + 1)
                    : null,
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// The deepest contents entry that starts on or before [pageNumber].
  String? _sectionFor(RisaleDocument doc, int pageNumber) {
    RisaleTocEntry? best;
    for (final entry in doc.toc) {
      if (entry.level > 0 && entry.page <= pageNumber) best = entry;
    }
    return best?.title;
  }

  Future<void> _showToc(RisaleDocument doc) => showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (ctx) {
      final colors = Theme.of(ctx).colorScheme;
      return DraggableScrollableSheet(
        expand: false,
        initialChildSize: .7,
        maxChildSize: .95,
        builder: (ctx, scroll) => ListView(
          key: const Key('risale-toc-sheet'),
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
                key: Key('risale-toc-$i'),
                contentPadding: EdgeInsets.only(
                  left: 24.0 + 16 * entry.level,
                  right: 24,
                ),
                title: Text(
                  entry.title,
                  style: TextStyle(
                    fontSize: entry.level == 0 ? 15 : 14,
                    fontWeight: entry.level <= 1
                        ? FontWeight.w600
                        : FontWeight.w400,
                  ),
                ),
                trailing: Text(
                  '${entry.page}',
                  style: TextStyle(color: colors.onSurfaceVariant),
                ),
                selected:
                    _sectionFor(doc, page + 1) == entry.title &&
                    entry.page <= page + 1,
                onTap: () {
                  Navigator.pop(ctx);
                  controller!.jumpToPage(entry.page - 1);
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
                key: const Key('risale-font-slider'),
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
                'Ýaradylyşyň birinji ýoly',
                style: TextStyle(fontFamily: 'NotoSerif', fontSize: fontSize),
              ),
            ],
          ),
        ),
      ),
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
      key: Key(failed ? 'risale-load-error' : 'risale-loading'),
      appBar: AppBar(
        leading: IconButton(
          key: const Key('risale-back'),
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
                    key: const Key('risale-retry'),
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

class _RisalePageView extends StatelessWidget {
  const _RisalePageView({
    super.key,
    required this.document,
    required this.page,
    required this.fontSize,
  });
  final RisaleDocument document;
  final RisalePage page;
  final double fontSize;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final body = TextStyle(
      fontFamily: 'NotoSerif',
      fontSize: fontSize,
      height: 1.6,
      color: colors.onSurface,
    );
    return ListView(
      key: PageStorageKey('risale-scroll-${page.number}'),
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
      children: [
        Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 680),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final block in page.blocks)
                  switch (block) {
                    RisaleHeading(:final text) => Padding(
                      padding: const EdgeInsets.fromLTRB(0, 14, 0, 10),
                      child: Text(
                        text,
                        textAlign: TextAlign.center,
                        style: body.copyWith(
                          fontSize: fontSize * 1.12,
                          fontWeight: FontWeight.w700,
                          height: 1.35,
                          color: colors.primary,
                        ),
                      ),
                    ),
                    RisaleArabic(:final text) => Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: Text(
                        text,
                        textAlign: TextAlign.center,
                        textDirection: TextDirection.rtl,
                        style: TextStyle(
                          fontFamily: 'DiyanetAmasya',
                          fontSize: fontSize * 1.4,
                          height: 1.9,
                          color: colors.onSurface,
                        ),
                      ),
                    ),
                    RisaleParagraph() => Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Text.rich(
                        _paragraph(context, block, body),
                        textAlign: TextAlign.justify,
                      ),
                    ),
                  },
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

  TextSpan _paragraph(
    BuildContext context,
    RisaleParagraph block,
    TextStyle body,
  ) => TextSpan(
    style: body,
    children: [
      if (!block.continues) WidgetSpan(child: SizedBox(width: fontSize * 1.4)),
      for (final span in block.spans)
        if (span.note case final id?)
          WidgetSpan(
            alignment: PlaceholderAlignment.middle,
            child: _NoteButton(
              key: Key('risale-note-$id'),
              onTap: () => showRisaleNote(context, document.notes[id]!),
            ),
          )
        else
          _span(span),
    ],
  );

  TextSpan _span(RisaleSpan span) => TextSpan(
    text: span.text,
    style: TextStyle(
      fontWeight: span.bold ? FontWeight.w700 : null,
      fontFamily: span.arabic ? 'DiyanetAmasya' : null,
    ),
  );
}

class _NoteButton extends StatelessWidget {
  const _NoteButton({super.key, required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Semantics(
      button: true,
      label: 'Bellik',
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: Container(
          margin: const EdgeInsets.symmetric(horizontal: 3),
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
          decoration: BoxDecoration(
            color: colors.primaryContainer,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Text(
            'Bellik',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: colors.onPrimaryContainer,
            ),
          ),
        ),
      ),
    );
  }
}

Future<void> showRisaleNote(BuildContext context, RisaleNote note) =>
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(ctx).height * .7,
        ),
        child: SingleChildScrollView(
          key: const Key('risale-note-sheet'),
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 32),
          child: SafeArea(
            child: Text.rich(
              TextSpan(
                style: const TextStyle(
                  fontFamily: 'NotoSerif',
                  fontSize: 16,
                  height: 1.55,
                ),
                children: [
                  for (final span in note.spans)
                    TextSpan(
                      text: span.text,
                      style: TextStyle(
                        fontWeight: span.bold ? FontWeight.w700 : null,
                        fontFamily: span.arabic ? 'DiyanetAmasya' : null,
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
