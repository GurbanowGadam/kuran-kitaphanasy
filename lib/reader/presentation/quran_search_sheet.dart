import 'package:flutter/material.dart';

import '../../app/app_theme.dart';
import '../data/reader_data.dart';
import '../domain/quran_search.dart';

/// What the reader opens after a search.
sealed class QuranSearchPick {
  const QuranSearchPick(this.text, this.options);

  /// The search as left in the sheet; the reader keeps it for next time.
  final String text;
  final QuranSearchOptions options;
}

class PickHit extends QuranSearchPick {
  const PickHit(super.text, super.options, this.hit);
  final QuranSearchHit hit;
}

class PickVerse extends QuranSearchPick {
  const PickVerse(super.text, super.options, this.verse);
  final VerseRef verse;
}

class PickSurah extends QuranSearchPick {
  const PickSurah(super.text, super.options, this.surah);
  final int surah;
}

/// Search in the Türkmen meal and its notes: words, "phrases", verse
/// references (2:255) and surah names, with match, scope and surah filters.
class QuranSearchSheet extends StatefulWidget {
  const QuranSearchSheet({
    super.key,
    required this.data,
    this.initialText = '',
    this.initialOptions = const QuranSearchOptions(),
    this.onChanged,
  });

  final ReaderData data;
  final String initialText;
  final QuranSearchOptions initialOptions;

  /// Every change of text or filters, so closing the sheet keeps them.
  final void Function(String text, QuranSearchOptions options)? onChanged;

  @override
  State<QuranSearchSheet> createState() => _QuranSearchSheetState();
}

class _QuranSearchSheetState extends State<QuranSearchSheet> {
  late final field = TextEditingController(text: widget.initialText);

  /// Null until the index is built (real data: in the background).
  late QuranSearchIndex? index = QuranSearchIndex.ready(widget.data);
  late QuranSearchOptions options = widget.initialOptions;
  QuranSearchResult result = QuranSearchResult.empty;
  final scroll = ScrollController();

  @override
  void initState() {
    super.initState();
    _run();
    if (index == null) {
      QuranSearchIndex.load(widget.data).then((built) {
        if (!mounted) return;
        setState(() {
          index = built;
          _run();
        });
      });
    }
  }

  @override
  void dispose() {
    field.dispose();
    scroll.dispose();
    super.dispose();
  }

  void _run() {
    final index = this.index;
    if (index == null) {
      // Still building: the typed text is searched as soon as it is ready.
      widget.onChanged?.call(field.text, options);
      return;
    }
    var next = index.search(field.text, options: options);
    // A surah filter where nothing occurs any more is dropped.
    if (options.surah != null &&
        next.hits.isEmpty &&
        !next.query.isEmpty &&
        (next.perSurah[options.surah] ?? 0) == 0 &&
        next.perSurah.isNotEmpty) {
      options = options.copyWith(surah: () => null);
      next = index.search(field.text, options: options);
    }
    result = next;
    widget.onChanged?.call(field.text, options);
    if (scroll.hasClients) scroll.jumpTo(0);
  }

  void _set(QuranSearchOptions next) => setState(() {
    options = next;
    _run();
  });

  String _surahName(int s) => '$s. ${widget.data.names[s] ?? ''}';

  void _pick(QuranSearchPick pick) => Navigator.pop(context, pick);

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final keyboard = MediaQuery.viewInsetsOf(context).bottom;
    return SizedBox(
      key: const Key('quran-search-sheet'),
      height: MediaQuery.sizeOf(context).height * .9,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(Gap.l, 0, Gap.l, Gap.s),
            child: TextField(
              key: const Key('quran-search-field'),
              controller: field,
              autofocus: widget.initialText.isEmpty,
              textInputAction: TextInputAction.search,
              decoration: InputDecoration(
                prefixIcon: const Icon(Icons.search),
                hintText: 'Terjimede gözle (meselem: sabyr)',
                border: const OutlineInputBorder(),
                isDense: true,
                suffixIcon: field.text.isEmpty
                    ? null
                    : IconButton(
                        key: const Key('quran-search-clear'),
                        tooltip: 'Arassala',
                        icon: const Icon(Icons.close),
                        onPressed: () => setState(() {
                          field.clear();
                          _run();
                        }),
                      ),
              ),
              onChanged: (_) => setState(_run),
              onSubmitted: (_) => setState(_run),
            ),
          ),
          _filters(context),
          // The first opening builds the index in the background.
          if (index == null)
            const LinearProgressIndicator(
              key: Key('quran-search-preparing'),
              minHeight: 1,
            )
          else
            const Divider(height: 1),
          Expanded(child: _results(context, colors, keyboard)),
        ],
      ),
    );
  }

  Widget _filters(BuildContext context) {
    final surah = options.surah;
    // Wraps onto more lines on a narrow phone; nothing hides off-screen.
    return Padding(
      key: const Key('quran-search-filters'),
      padding: const EdgeInsets.fromLTRB(Gap.l, 0, Gap.l, Gap.s),
      child: Wrap(
        spacing: Gap.xs,
        runSpacing: Gap.xs,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          for (final s in SearchScope.values)
            ChoiceChip(
              key: Key('quran-search-scope-${s.name}'),
              label: Text(s.label),
              selected: options.scope == s,
              onSelected: (_) => _set(options.copyWith(scope: s)),
            ),
          PopupMenuButton<SearchMatch>(
            key: const Key('quran-search-match'),
            tooltip: 'Söz nähili gabat gelsin',
            initialValue: options.match,
            onSelected: (m) => _set(options.copyWith(match: m)),
            itemBuilder: (_) => [
              for (final m in SearchMatch.values)
                PopupMenuItem(
                  key: Key('quran-search-match-${m.name}'),
                  value: m,
                  child: Text(m.label),
                ),
            ],
            child: _MenuChip(label: options.match.label),
          ),
          PopupMenuButton<int>(
            key: const Key('quran-search-surah'),
            tooltip: 'Süre',
            onSelected: (s) =>
                _set(options.copyWith(surah: () => s == 0 ? null : s)),
            itemBuilder: (_) => [
              PopupMenuItem(
                key: const Key('quran-search-surah-all'),
                value: 0,
                child: const Text('Ähli süreler'),
              ),
              for (final e in result.perSurah.entries)
                PopupMenuItem(
                  key: Key('quran-search-surah-${e.key}'),
                  value: e.key,
                  child: Text('${_surahName(e.key)} (${e.value})'),
                ),
            ],
            child: _MenuChip(
              label: surah == null ? 'Ähli süreler' : _surahName(surah),
              active: surah != null,
            ),
          ),
          FilterChip(
            key: const Key('quran-search-exact'),
            label: const Text('Takyk harplar'),
            tooltip:
                'Ä, Ç, Ň, Ö, Ş, Ü, Ý, Ž harplaryny A, C, N… bilen '
                'bir hasaplama',
            selected: options.exactLetters,
            onSelected: (v) => _set(options.copyWith(exactLetters: v)),
          ),
        ],
      ),
    );
  }

  Widget _results(BuildContext context, ColorScheme colors, double keyboard) {
    final r = result;
    final shortcuts = <Widget>[
      if (r.verse case final v?)
        ListTile(
          key: const Key('quran-search-verse'),
          leading: const Icon(Icons.menu_book_outlined),
          title: Text('${_surahName(v.surah)} süresi, ${v.ayah}-nji aýat'),
          subtitle: const Text('Aýata geç'),
          onTap: () => _pick(PickVerse(field.text, options, v)),
        ),
      for (final s in r.surahs)
        ListTile(
          key: Key('quran-search-open-surah-$s'),
          leading: const Icon(Icons.list_alt_outlined),
          title: Text('${_surahName(s)} süresi'),
          subtitle: const Text('Süräniň başyna geç'),
          onTap: () => _pick(PickSurah(field.text, options, s)),
        ),
    ];
    final bottom = Gap.l + keyboard + MediaQuery.paddingOf(context).bottom;
    if (r.query.isEmpty && shortcuts.isEmpty) {
      return ListView(
        padding: EdgeInsets.fromLTRB(Gap.xl, Gap.l, Gap.xl, bottom),
        children: [_help(context)],
      );
    }
    final message =
        r.problem ?? (r.hits.isEmpty && !r.query.isEmpty ? _emptyText() : null);
    return ListView.builder(
      key: const Key('quran-search-results'),
      controller: scroll,
      padding: EdgeInsets.only(bottom: bottom),
      itemCount: shortcuts.length + 1 + r.hits.length,
      itemBuilder: (context, i) {
        if (i < shortcuts.length) return shortcuts[i];
        if (i == shortcuts.length) {
          return Padding(
            padding: const EdgeInsets.fromLTRB(Gap.l, Gap.m, Gap.l, Gap.s),
            child: Text(
              message ?? _summary(r),
              key: const Key('quran-search-summary'),
              style: message == null
                  ? context.text.bodySmall
                  : context.text.bodyMedium?.copyWith(
                      color: colors.onSurfaceVariant,
                    ),
            ),
          );
        }
        final n = i - shortcuts.length - 1;
        return _hitTile(context, colors, r.hits[n], n);
      },
    );
  }

  String _summary(QuranSearchResult r) {
    final where = options.surah == null
        ? ''
        : '${widget.data.names[options.surah] ?? ''} süresinde: ';
    final parts = [
      '$where${r.hits.length} ýerde, jemi ${r.matches} gezek',
      if (options.scope == SearchScope.all)
        'terjime ${r.mealCount}, düşündiriş ${r.noteCount}',
      if (options.surah == null) '${r.perSurah.length} sürede',
    ];
    return parts.join(' · ');
  }

  String _emptyText() {
    final wider = <String>[
      if (options.match != SearchMatch.anywhere)
        '«${SearchMatch.anywhere.label}»',
      if (options.exactLetters) '«Takyk harplar»y aýryň',
      if (options.scope != SearchScope.all) '«${SearchScope.all.label}»',
    ];
    return wider.isEmpty
        ? 'Hiç zat tapylmady.'
        : 'Hiç zat tapylmady. Has giň gözlemek üçin: ${wider.join(', ')}.';
  }

  Widget _hitTile(
    BuildContext context,
    ColorScheme colors,
    QuranSearchHit hit,
    int n,
  ) {
    final name = widget.data.names[hit.surah] ?? '';
    final note = hit.kind == SearchHitKind.note;
    final spans = searchSpans(hit.text, hit.ranges, around: 180);
    final count = hit.ranges.length;
    return InkWell(
      key: Key('quran-search-hit-$n'),
      onTap: () => _pick(PickHit(field.text, options, hit)),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(Gap.l, Gap.m, Gap.l, Gap.m),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                // Title and tag take the room; the count stays at the edge.
                Expanded(
                  child: Row(
                    children: [
                      Flexible(
                        child: Text(
                          '$name ${hit.surah}:${hit.block.range}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: context.text.titleSmall?.copyWith(
                            color: colors.primary,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      if (note) ...[
                        const SizedBox(width: Gap.s),
                        _Tag(label: 'Düşündiriş', colors: colors),
                      ],
                    ],
                  ),
                ),
                if (count > 1) ...[
                  const SizedBox(width: Gap.s),
                  Text(
                    '$count gezek',
                    key: Key('quran-search-count-$n'),
                    style: context.text.bodySmall,
                  ),
                ],
              ],
            ),
            const SizedBox(height: Gap.xs),
            Text.rich(
              TextSpan(
                children: [
                  for (final s in spans)
                    TextSpan(
                      text: s.text,
                      style: s.match
                          ? TextStyle(
                              fontWeight: FontWeight.w700,
                              backgroundColor: colors.tertiaryContainer,
                              color: colors.onTertiaryContainer,
                            )
                          : null,
                    ),
                ],
              ),
              style: context.text.bodyMedium?.copyWith(height: 1.45),
            ),
          ],
        ),
      ),
    );
  }

  Widget _help(BuildContext context) {
    final muted = context.text.bodyMedium?.copyWith(
      color: context.colors.onSurfaceVariant,
      height: 1.5,
    );
    return Column(
      key: const Key('quran-search-help'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Türkmençe terjimede we düşündirişlerde gözläň.', style: muted),
        const SizedBox(height: Gap.m),
        for (final tip in const [
          '• Birnäçe söz ýazsaňyz, hemmesi şol bir aýatda bolmaly: '
              'namaz zekat',
          '• Takyk söz düzümi üçin dyrnaga alyň: "sabyr edijiler"',
          '• Aýata gönüden-göni geçmek üçin: 2:255',
          '• Süräniň adyny ýazyň: Bakara',
          '• Ä, Ň, Ý… harplary bolmasa-da tapýar: sure → süre',
        ])
          Padding(
            padding: const EdgeInsets.only(bottom: Gap.s),
            child: Text(tip, style: muted),
          ),
      ],
    );
  }
}

class _MenuChip extends StatelessWidget {
  const _MenuChip({required this.label, this.active = false});
  final String label;
  final bool active;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Container(
      padding: const EdgeInsets.only(left: Gap.m, right: Gap.s),
      height: 32,
      decoration: BoxDecoration(
        color: active ? colors.secondaryContainer : null,
        border: Border.all(color: colors.outlineVariant),
        borderRadius: BorderRadius.circular(Radii.control),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(label, style: context.text.labelLarge),
          const Icon(Icons.arrow_drop_down, size: IconSizes.small),
        ],
      ),
    );
  }
}

class _Tag extends StatelessWidget {
  const _Tag({required this.label, required this.colors});
  final String label;
  final ColorScheme colors;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: Gap.s, vertical: 1),
    decoration: BoxDecoration(
      color: colors.secondaryContainer,
      borderRadius: BorderRadius.circular(Radii.control),
    ),
    child: Text(
      label,
      style: context.text.labelSmall?.copyWith(
        color: colors.onSecondaryContainer,
      ),
    ),
  );
}
