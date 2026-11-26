part of 'book_reader_page.dart';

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
                      bottom:
                          16 +
                          MediaQuery.viewInsetsOf(context).bottom +
                          MediaQuery.paddingOf(context).bottom,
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

/// Collapsible contents tree: parts, chapters, sections and subsections as
/// the book itself nests them. Tapping a title opens its page; the arrow
/// opens or closes its children.
class _TocSheet extends StatefulWidget {
  const _TocSheet({
    required this.document,
    required this.current,
    required this.askPage,
  });
  final BookDocument document;
  final BookTocNode? current;
  final VoidCallback askPage;

  @override
  State<_TocSheet> createState() => _TocSheetState();
}

class _TocSheetState extends State<_TocSheet> {
  late final roots = buildTocTree(widget.document.toc);

  /// Indexes of open nodes. Initially the path to the current section.
  late final open = <int>{..._pathTo(widget.current)};

  Iterable<int> _pathTo(BookTocNode? target) sync* {
    if (target == null) return;
    List<int>? walk(List<BookTocNode> nodes, List<int> path) {
      for (final node in nodes) {
        if (identical(node, target) || node.index == target.index) {
          return path;
        }
        final found = walk(node.children, [...path, node.index]);
        if (found != null) return found;
      }
      return null;
    }

    yield* walk(roots, const []) ?? const [];
  }

  List<BookTocNode> get visible {
    final out = <BookTocNode>[];
    void add(List<BookTocNode> nodes) {
      for (final node in nodes) {
        out.add(node);
        if (open.contains(node.index)) add(node.children);
      }
    }

    add(roots);
    return out;
  }

  bool get anyNested => roots.any((n) => n.children.isNotEmpty);

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final rows = visible;
    final currentIndex = widget.current?.index;
    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: .8,
      maxChildSize: 1,
      builder: (ctx, scroll) => Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 0, 12, 4),
            child: Row(
              children: [
                const Expanded(
                  child: Text(
                    'Mazmuny',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
                  ),
                ),
                if (anyNested)
                  IconButton(
                    key: const Key('book-toc-collapse'),
                    tooltip: 'Hemmesini ýap',
                    icon: const Icon(Icons.unfold_less),
                    onPressed: () => setState(open.clear),
                  ),
                TextButton.icon(
                  key: const Key('book-go-to-page'),
                  onPressed: widget.askPage,
                  icon: const Icon(Icons.numbers, size: 18),
                  label: const Text('Sahypa geç'),
                ),
              ],
            ),
          ),
          const Divider(height: 1),
          Expanded(
            child: ListView.builder(
              key: const Key('book-toc-sheet'),
              controller: scroll,
              // Edge-to-edge Android draws under the navigation bar: keep the
              // last entries above it.
              padding: EdgeInsets.only(
                bottom: 24 + MediaQuery.paddingOf(context).bottom,
              ),
              itemCount: rows.length,
              itemBuilder: (context, i) {
                final node = rows[i];
                final entry = node.entry;
                final hasChildren = node.children.isNotEmpty;
                final isOpen = open.contains(node.index);
                final selected = node.index == currentIndex;
                return Material(
                  color: selected
                      ? colors.secondaryContainer.withValues(alpha: .7)
                      : Colors.transparent,
                  child: InkWell(
                    key: Key('book-toc-${node.index}'),
                    onTap: () => Navigator.pop(context, entry.page),
                    child: Padding(
                      padding: EdgeInsets.only(
                        left: 8.0 + (anyNested ? 18.0 * entry.level : 16),
                        right: 20,
                      ),
                      child: Row(
                        children: [
                          if (anyNested)
                            SizedBox(
                              width: 40,
                              child: hasChildren
                                  ? IconButton(
                                      key: Key('book-toc-toggle-${node.index}'),
                                      tooltip: isOpen ? 'Ýap' : 'Aç',
                                      icon: AnimatedRotation(
                                        turns: isOpen ? .25 : 0,
                                        duration: const Duration(
                                          milliseconds: 150,
                                        ),
                                        child: const Icon(Icons.chevron_right),
                                      ),
                                      onPressed: () => setState(
                                        () => isOpen
                                            ? open.remove(node.index)
                                            : open.add(node.index),
                                      ),
                                    )
                                  : null,
                            ),
                          Expanded(
                            child: Padding(
                              padding: const EdgeInsets.symmetric(vertical: 11),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    entry.title,
                                    style: TextStyle(
                                      fontSize: entry.level == 0 && anyNested
                                          ? 16
                                          : 15,
                                      height: 1.3,
                                      fontWeight: !anyNested
                                          ? FontWeight.w500
                                          : switch (entry.level) {
                                              0 => FontWeight.w800,
                                              1 => FontWeight.w600,
                                              _ => FontWeight.w400,
                                            },
                                      color: selected
                                          ? colors.onSecondaryContainer
                                          : null,
                                    ),
                                  ),
                                  if (entry.subtitle case final subtitle?)
                                    Text(
                                      subtitle,
                                      style: TextStyle(
                                        fontSize: 14,
                                        color: colors.onSurfaceVariant,
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Text(
                            '${entry.page}',
                            style: TextStyle(color: colors.onSurfaceVariant),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

/// Reading settings for all shelf books. Same groups, names and controls as
/// the Kurany Kerim sheet (shared widgets in `reading_look.dart`).
class _SettingsSheet extends StatefulWidget {
  const _SettingsSheet({
    required this.appTheme,
    required this.initial,
    required this.onChanged,
  });
  final ThemeData appTheme;
  final BookReaderSettings initial;
  final ValueChanged<BookReaderSettings> onChanged;

  @override
  State<_SettingsSheet> createState() => _SettingsSheetState();
}

class _SettingsSheetState extends State<_SettingsSheet> {
  late BookReaderSettings value = widget.initial;

  void update(BookReaderSettings next) {
    setState(() => value = next);
    widget.onChanged(next);
  }

  @override
  Widget build(BuildContext context) {
    final theme = readingTheme(widget.appTheme, value.look);
    return Theme(
      data: theme,
      child: Material(
        key: const Key('book-settings-surface'),
        color: theme.colorScheme.surface,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
        clipBehavior: Clip.antiAlias,
        child: SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                title: const Text('Sazlamalar'),
                subtitle: const Text('Namaz we oraza kitaplary üçin'),
                trailing: IconButton(
                  key: const Key('book-settings-close'),
                  tooltip: 'Ýap',
                  icon: const Icon(Icons.close),
                  onPressed: () => Navigator.pop(context),
                ),
              ),
              Flexible(
                child: SingleChildScrollView(
                  key: const Key('book-settings-sheet'),
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      ReadingLookPicker(
                        value: value.look,
                        appDark: widget.appTheme.brightness == Brightness.dark,
                        keyOf: (l) => 'book-look-${l.name}',
                        onChanged: (l) => update(value.copyWith(look: l)),
                      ),
                      const ReadingSettingTitle('Ýazuw ölçegi'),
                      Row(
                        children: [
                          const Icon(Icons.text_decrease, size: 20),
                          Expanded(
                            child: Slider(
                              key: const Key('book-font-slider'),
                              value: value.fontSize,
                              min: bookMinFont,
                              max: bookMaxFont,
                              divisions: 8,
                              label: value.fontSize.round().toString(),
                              onChanged: (v) =>
                                  update(value.copyWith(fontSize: v)),
                            ),
                          ),
                          const Icon(Icons.text_increase, size: 20),
                        ],
                      ),
                      Text(
                        'Namaz okamak',
                        style: TextStyle(
                          fontFamily: 'NotoSerif',
                          fontSize: value.fontSize,
                        ),
                      ),
                      const SizedBox(height: 8),
                      PageTurnPicker(
                        vertical: value.mode == BookScrollMode.scroll,
                        horizontalKey: 'book-mode-pages',
                        verticalKey: 'book-mode-scroll',
                        onChanged: (v) => update(
                          value.copyWith(
                            mode: v
                                ? BookScrollMode.scroll
                                : BookScrollMode.pages,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
