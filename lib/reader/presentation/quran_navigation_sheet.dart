import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../app/app_theme.dart';
import '../data/reader_data.dart';
import '../domain/quran_juz.dart';
import 'surah_picker_list.dart';

/// The reader's "where to go" sheet: surahs, juz and a page number.
class QuranNavigationSheet extends StatefulWidget {
  const QuranNavigationSheet({
    super.key,
    required this.data,
    required this.selectedSurah,
    required this.currentPage,
    required this.onSurah,
    required this.onPage,
  });

  final ReaderData data;
  final int selectedSurah;

  /// Reader page index on screen.
  final int currentPage;
  final ValueChanged<int> onSurah;

  /// Called with a reader page index.
  final ValueChanged<int> onPage;

  @override
  State<QuranNavigationSheet> createState() => _QuranNavigationSheetState();
}

class _QuranNavigationSheetState extends State<QuranNavigationSheet> {
  int tab = 0;
  late final List<int>? juz = juzStartPages(widget.data.pages);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(Gap.m, 0, Gap.m, Gap.s),
          child: SizedBox(
            width: double.infinity,
            child: SegmentedButton<int>(
              key: const Key('navigation-tabs'),
              showSelectedIcon: false,
              segments: const [
                ButtonSegment(
                  value: 0,
                  icon: Icon(
                    Icons.format_list_numbered,
                    key: Key('tab-surahs'),
                  ),
                  label: Text('Süreler'),
                ),
                ButtonSegment(
                  value: 1,
                  icon: Icon(Icons.layers_outlined, key: Key('tab-juz')),
                  label: Text('Paralar'),
                ),
                ButtonSegment(
                  value: 2,
                  icon: Icon(Icons.menu_book_outlined, key: Key('tab-page')),
                  label: Text('Sahypa'),
                ),
              ],
              selected: {tab},
              onSelectionChanged: (s) {
                FocusScope.of(context).unfocus();
                setState(() => tab = s.first);
              },
              style: SegmentedButton.styleFrom(
                visualDensity: VisualDensity.compact,
                textStyle: theme.textTheme.labelMedium,
              ),
            ),
          ),
        ),
        Expanded(
          child: switch (tab) {
            0 => SurahPickerList(
              data: widget.data,
              selectedSurah: widget.selectedSurah,
              onSelected: widget.onSurah,
            ),
            1 => _JuzList(
              data: widget.data,
              starts: juz,
              currentPage: widget.currentPage,
              onPage: widget.onPage,
            ),
            _ => _PageJump(
              data: widget.data,
              juz: juz,
              currentPage: widget.currentPage,
              onPage: widget.onPage,
            ),
          },
        ),
      ],
    );
  }
}

String _page(int index) => (index + 1).toString().padLeft(3, '0');

class _JuzList extends StatefulWidget {
  const _JuzList({
    required this.data,
    required this.starts,
    required this.currentPage,
    required this.onPage,
  });
  final ReaderData data;
  final List<int>? starts;
  final int currentPage;
  final ValueChanged<int> onPage;

  @override
  State<_JuzList> createState() => _JuzListState();
}

class _JuzListState extends State<_JuzList> {
  static const rowHeight = 64.0;
  late final ScrollController scroll;

  @override
  void initState() {
    super.initState();
    final starts = widget.starts;
    final current = starts == null
        ? 0
        : juzOfPage(starts, widget.currentPage) - 1;
    // The current juz is in view when the tab opens.
    scroll = ScrollController(
      initialScrollOffset: (current - 2).clamp(0, juzCount) * rowHeight,
    );
  }

  @override
  void dispose() {
    scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final starts = widget.starts;
    if (starts == null) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(Gap.xl),
          child: Text(
            'Paralaryň sahypa maglumatlary elýeterli däl.',
            key: Key('juz-unavailable'),
            textAlign: TextAlign.center,
          ),
        ),
      );
    }
    final data = widget.data;
    final colors = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final current = juzOfPage(starts, widget.currentPage);
    return ListView.builder(
      key: const Key('juz-list'),
      controller: scroll,
      padding: const EdgeInsets.fromLTRB(Gap.s, Gap.xs, Gap.s, Gap.l),
      itemCount: starts.length,
      itemExtent: rowHeight,
      itemBuilder: (context, i) {
        final n = i + 1;
        final first = starts[i];
        final last = n < starts.length ? starts[n] - 1 : data.pages.length - 1;
        final verse = data.pages[first].verses.first;
        final selected = n == current;
        return ListTile(
          key: Key('juz-$n'),
          dense: true,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(Radii.control),
          ),
          selected: selected,
          selectedColor: colors.onSurface,
          selectedTileColor: colors.secondaryContainer.withValues(alpha: .45),
          leading: CircleAvatar(
            radius: 16,
            backgroundColor: colors.primaryContainer,
            foregroundColor: colors.onPrimaryContainer,
            child: Text('$n', style: text.labelMedium),
          ),
          title: Text('${turkmenOrdinal(n)} para', style: text.labelLarge),
          subtitle: Text(
            '${data.names[verse.surah]} ${verse.surah}:${verse.ayah}',
            style: text.bodySmall,
          ),
          trailing: Container(
            key: Key('juz-pages-$n'),
            padding: const EdgeInsets.symmetric(
              horizontal: Gap.s,
              vertical: Gap.xs,
            ),
            decoration: BoxDecoration(
              color: colors.surfaceContainerHighest,
              borderRadius: BorderRadius.circular(Radii.sheet),
            ),
            child: Text(
              'sah. ${_page(first)}–${_page(last)}',
              style: text.labelSmall?.copyWith(color: colors.onSurfaceVariant),
            ),
          ),
          onTap: () => widget.onPage(first),
        );
      },
    );
  }
}

/// Türkmen ordinal as written with digits: 1-nji, 6-njy, 10-njy, 20-nji.
/// The suffix follows the vowel of the last spoken word of the number.
String turkmenOrdinal(int n) {
  const backUnits = {6, 9}; // alty, dokuz
  const backTens = {1, 3, 4, 6, 9}; // on, otuz, kyrk, altmyş, togsan
  final back = n % 10 != 0
      ? backUnits.contains(n % 10)
      : n % 100 != 0 && backTens.contains(n % 100 ~/ 10);
  return '$n-${back ? 'njy' : 'nji'}';
}

class _PageJump extends StatefulWidget {
  const _PageJump({
    required this.data,
    required this.juz,
    required this.currentPage,
    required this.onPage,
  });
  final ReaderData data;
  final List<int>? juz;
  final int currentPage;
  final ValueChanged<int> onPage;

  @override
  State<_PageJump> createState() => _PageJumpState();
}

class _PageJumpState extends State<_PageJump> {
  late final field = TextEditingController(text: '${widget.currentPage + 1}');
  late int target = widget.currentPage;
  bool invalid = false;

  int get total => widget.data.pages.length;

  @override
  void dispose() {
    field.dispose();
    super.dispose();
  }

  void typed(String value) {
    final n = int.tryParse(value.trim());
    setState(() {
      invalid = n == null || n < 1 || n > total;
      if (!invalid) target = n! - 1;
    });
  }

  void submit() {
    final n = int.tryParse(field.text.trim());
    if (n == null || n < 1 || n > total) {
      setState(() => invalid = true);
      return;
    }
    widget.onPage(n - 1);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final page = widget.data.pages[target];
    final verse = page.verses.first;
    final juz = widget.juz;
    return ListView(
      padding: const EdgeInsets.fromLTRB(Gap.l, Gap.s, Gap.l, Gap.l),
      children: [
        Text(
          'Häzirki sahypa: ${widget.currentPage + 1} / $total',
          key: const Key('page-jump-current'),
          style: theme.textTheme.bodySmall?.copyWith(
            color: colors.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: Gap.m),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: TextField(
                key: const Key('page-jump-field'),
                controller: field,
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                textInputAction: TextInputAction.go,
                onChanged: typed,
                onSubmitted: (_) => submit(),
                decoration: InputDecoration(
                  labelText: 'Sahypa belgisi',
                  hintText: '1–$total',
                  isDense: true,
                  errorText: invalid ? '1-den $total-e çenli san ýazyň.' : null,
                ),
              ),
            ),
            const SizedBox(width: Gap.m),
            FilledButton(
              key: const Key('page-jump-go'),
              onPressed: submit,
              child: const Text('Git'),
            ),
          ],
        ),
        const SizedBox(height: Gap.l),
        Slider(
          key: const Key('page-jump-slider'),
          value: target.toDouble(),
          max: (total - 1).toDouble(),
          divisions: total > 1 ? total - 1 : null,
          label: '${target + 1}',
          onChanged: (v) => setState(() {
            target = v.round();
            invalid = false;
            field.text = '${target + 1}';
          }),
        ),
        const SizedBox(height: Gap.s),
        Container(
          key: const Key('page-jump-preview'),
          padding: const EdgeInsets.all(Gap.m),
          decoration: BoxDecoration(
            color: colors.surfaceContainerHighest.withValues(alpha: .5),
            borderRadius: BorderRadius.circular(Radii.card),
          ),
          child: Text(
            [
              'Sahypa ${target + 1}',
              '${verse.surah}. ${widget.data.names[verse.surah]} süresi, '
                  '${turkmenOrdinal(verse.ayah)} aýatdan',
              if (juz != null) '${turkmenOrdinal(juzOfPage(juz, target))} para',
            ].join('\n'),
            style: theme.textTheme.bodyMedium,
          ),
        ),
      ],
    );
  }
}
