import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../app/app_ui.dart';
import '../data/tracker_book.dart';
import '../domain/tracker.dart';

/// Title of the kaza tool (Kitaphana → Gurallar).
const kazaPageTitle = 'Kaza hasaby';

const _months = [
  'ýanwar',
  'fewral',
  'mart',
  'aprel',
  'maý',
  'iýun',
  'iýul',
  'awgust',
  'sentýabr',
  'oktýabr',
  'noýabr',
  'dekabr',
];
const _weekdays = [
  'duşenbe',
  'sişenbe',
  'çarşenbe',
  'penşenbe',
  'anna',
  'şenbe',
  'ýekşenbe',
];

String _clock(DateTime t) =>
    '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

/// "3 000": Türkmen thousands with a no-break space.
String kazaCount(int n) => groupedNumber(n);

/// "Bu gün", "Düýn", "3 dekabr, çarşenbe" or, another year, "3 dekabr 2025".
String kazaDayTitle(DateTime day, DateTime now) {
  final today = DateTime(now.year, now.month, now.day);
  final d = DateTime(day.year, day.month, day.day);
  if (d == today) return 'Bu gün';
  if (d == DateTime(today.year, today.month, today.day - 1)) return 'Düýn';
  if (d.year != today.year) {
    return '${d.day} ${_months[d.month - 1]} ${d.year}';
  }
  return '${d.day} ${_months[d.month - 1]}, ${_weekdays[d.weekday - 1]}';
}

/// One history line in Türkmen, e.g. "3 kaza edildi".
String kazaEventText(TrackerEvent e) => switch (e.kind) {
  TrackerEventKind.done => '${kazaCount(e.amount)} kaza edildi',
  TrackerEventKind.undo => '${kazaCount(e.amount)} yza alyndy',
  TrackerEventKind.debt =>
    e.amount > 0
        ? '${kazaCount(e.amount)} kaza goşuldy'
        : '${kazaCount(-e.amount)} kaza aýryldy',
};

const _prayerIcons = [
  Icons.wb_twilight, // Ertir
  Icons.light_mode_outlined, // Öýle
  Icons.brightness_5_outlined, // Ikindi
  Icons.brightness_4_outlined, // Agşam
  Icons.bedtime_outlined, // Ýassy
  Icons.auto_awesome_outlined, // Witr
];

/// Kaza hasaby (owner 2026-12-24): one row per prayer and per kind the user
/// added; the up arrow adds a missed one, the down arrow marks one made up,
/// tapping the row types the number. Below, the written history.
class KazaPage extends StatefulWidget {
  const KazaPage({super.key, required this.book});
  final TrackerBook book;

  @override
  State<KazaPage> createState() => _KazaPageState();
}

class _KazaPageState extends State<KazaPage> {
  TrackerBook get book => widget.book;

  @override
  void initState() {
    super.initState();
    if (book.state != TrackerBookState.ready) book.load();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: book,
    builder: (context, _) {
      final kaza = book.state == TrackerBookState.ready ? book.kaza : null;
      return Scaffold(
        appBar: AppBar(
          title: const Text(kazaPageTitle),
          actions: [
            if (kaza != null && kaza.items.length < trackerMaxItems)
              IconButton(
                key: const Key('kaza-add'),
                tooltip: 'Täze kaza görnüşi',
                onPressed: () => _add(kaza),
                icon: const Icon(Icons.add),
              ),
          ],
        ),
        body: SafeArea(
          top: false,
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 760),
              child: switch (book.state) {
                TrackerBookState.loading => const SizedBox.shrink(),
                TrackerBookState.failed => _failed(context),
                TrackerBookState.ready =>
                  kaza == null ? const SizedBox.shrink() : _rows(context, kaza),
              },
            ),
          ),
        ),
      );
    },
  );

  Widget _failed(BuildContext context) => Padding(
    key: const Key('kaza-load-error'),
    padding: const EdgeInsets.all(Gap.xl),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Text(
          'Kaza hasaby okalmady. Ýazgyňyz üýtgedilmedi.',
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: Gap.m),
        FilledButton(
          key: const Key('kaza-retry'),
          onPressed: book.load,
          child: const Text('Täzeden synanyş'),
        ),
      ],
    ),
  );

  Widget _rows(BuildContext context, Tracker kaza) {
    final last = kaza.log.isEmpty ? null : kaza.log.last;
    final now = book.clock();
    return ListView(
      key: const Key('kaza-page'),
      padding: EdgeInsets.fromLTRB(
        Gap.l,
        Gap.s,
        Gap.l,
        Gap.xl + MediaQuery.viewPaddingOf(context).bottom,
      ),
      children: [
        if (book.saveFailed)
          Container(
            key: const Key('trackers-save-failed'),
            margin: const EdgeInsets.only(bottom: Gap.m),
            padding: const EdgeInsets.all(Gap.m),
            decoration: BoxDecoration(
              color: context.colors.errorContainer,
              borderRadius: BorderRadius.circular(Radii.control),
            ),
            child: Text(
              'Soňky üýtgeşmeler ýatda saklanmady. Enjamda boş ýeri barlaň.',
              style: TextStyle(color: context.colors.onErrorContainer),
            ),
          ),
        Text(
          'Kaza edeniňizde aşak oka, galdyranyňyzda ýokary oka basyň. '
          'Sany özüňiz ýazmak üçin setire basyň.',
          key: const Key('kaza-help'),
          style: context.text.bodySmall?.copyWith(
            color: context.colors.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: Gap.m),
        for (var i = 0; i < kaza.items.length; i++) ...[
          if (i > 0) const SizedBox(height: Gap.xs),
          _KazaRow(
            kaza: kaza,
            item: i,
            onUp: () => book.adjustDebt(i, 1),
            onDown: () => book.record(i, 1),
            onTap: () => _edit(kaza, i),
          ),
        ],
        const SizedBox(height: Gap.l),
        const Divider(),
        const SizedBox(height: Gap.s),
        AppCard(
          inkKey: const Key('kaza-history'),
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => KazaHistoryPage(book: book),
            ),
          ),
          child: ListTile(
            leading: const Icon(Icons.history, size: IconSizes.small),
            title: Text('Kaza taryhy', style: context.text.bodyLarge),
            // The last entry never takes the whole row on a narrow phone.
            trailing: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 170),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (last != null && last.item < kaza.items.length)
                    Flexible(
                      child: Text(
                        '${kaza.items[last.item].label}, '
                        '${dayKey(last.time) == dayKey(now) ? _clock(last.time) : kazaDayTitle(last.time, now)}',
                        key: const Key('kaza-history-last'),
                        overflow: TextOverflow.ellipsis,
                        style: context.text.bodySmall,
                      ),
                    ),
                  const Icon(Icons.chevron_right),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  Future<void> _edit(Tracker kaza, int item) async {
    final result = await showDialog<_RowEdit>(
      context: context,
      builder: (_) => _RowDialog(kaza: kaza, item: item),
    );
    if (result == null) return;
    if (result.delete) {
      book.removeRow(item);
      return;
    }
    if (result.label != null) book.renameRow(item, result.label!);
    book.setRemaining(item, result.count);
  }

  Future<void> _add(Tracker kaza) => showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => _AddSheet(
      kaza: kaza,
      onAdd: (label, count) => book.addRow(label, count),
    ),
  );
}

// One step smaller than before (owner 2026-12-25: "biraz küçült").
const _arrow = BoxConstraints.tightFor(width: 40, height: 40);
final _arrowStyle = IconButton.styleFrom(
  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
);

class _KazaRow extends StatelessWidget {
  const _KazaRow({
    required this.kaza,
    required this.item,
    required this.onUp,
    required this.onDown,
    required this.onTap,
  });

  final Tracker kaza;
  final int item;
  final VoidCallback onUp, onDown, onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final row = kaza.items[item];
    final witr = item == kazaPrayers.length - 1;
    return AppCard(
      inkKey: Key('kaza-row-$item'),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(Gap.l, Gap.xs, Gap.xs, Gap.xs),
        child: Row(
          children: [
            Icon(
              item < _prayerIcons.length
                  ? _prayerIcons[item]
                  : Icons.event_note_outlined,
              color: colors.onSurfaceVariant,
              size: IconSizes.small,
            ),
            const SizedBox(width: Gap.m),
            Expanded(
              child: Text.rich(
                TextSpan(
                  text: row.label,
                  children: [
                    if (witr)
                      TextSpan(
                        text: ' (Hanafylar)',
                        style: context.text.bodySmall?.copyWith(
                          color: colors.onSurfaceVariant,
                        ),
                      ),
                  ],
                ),
                style: context.text.titleSmall,
              ),
            ),
            Container(
              decoration: BoxDecoration(
                color: colors.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(Radii.control),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    key: Key('kaza-up-$item'),
                    tooltip: '${row.label}: kaza goş',
                    constraints: _arrow,
                    padding: EdgeInsets.zero,
                    onPressed: onUp,
                    iconSize: 20,
                    style: _arrowStyle,
                    icon: const Icon(Icons.arrow_upward),
                  ),
                  // Large counts and large text shrink to fit, never push
                  // the row wider than a narrow phone.
                  SizedBox(
                    width: 64,
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        kazaCount(row.value),
                        key: Key('kaza-value-$item'),
                        textAlign: TextAlign.center,
                        style: context.text.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ),
                  ),
                  IconButton(
                    key: Key('kaza-down-$item'),
                    tooltip: '${row.label}: kaza edildi',
                    constraints: _arrow,
                    padding: EdgeInsets.zero,
                    color: colors.primary,
                    onPressed: row.value > 0 ? onDown : null,
                    iconSize: 20,
                    style: _arrowStyle,
                    icon: const Icon(Icons.arrow_downward),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _RowEdit {
  const _RowEdit({this.count = 0, this.label, this.delete = false});
  final int count;
  final String? label;
  final bool delete;
}

/// Types a row's remaining count; the user's own rows can also be renamed
/// or deleted.
class _RowDialog extends StatefulWidget {
  const _RowDialog({required this.kaza, required this.item});
  final Tracker kaza;
  final int item;

  @override
  State<_RowDialog> createState() => _RowDialogState();
}

class _RowDialogState extends State<_RowDialog> {
  late final row = widget.kaza.items[widget.item];
  late final count = TextEditingController(text: '${row.value}');
  late final name = TextEditingController(text: row.label);
  bool get custom => widget.kaza.isCustomRow(widget.item);

  @override
  void dispose() {
    count.dispose();
    name.dispose();
    super.dispose();
  }

  String? get nameProblem => custom
      ? widget.kaza.rowLabelProblem(name.text, except: widget.item)
      : null;

  void save() {
    final n = int.tryParse(count.text.trim());
    if (n == null || n > trackerMaxValue || nameProblem != null) return;
    Navigator.pop(
      context,
      _RowEdit(count: n, label: custom ? name.text.trim() : null),
    );
  }

  Future<void> delete() async {
    final sure = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('«${row.label}» pozulsynmy?'),
        content: const Text('Bu kazanyň sany we taryhy pozular.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Ýok'),
          ),
          FilledButton(
            key: const Key('kaza-row-delete-confirm'),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Poz'),
          ),
        ],
      ),
    );
    if (sure == true && mounted) {
      Navigator.pop(context, const _RowEdit(delete: true));
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(row.label),
    content: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (custom) ...[
          TextField(
            key: const Key('kaza-name-field'),
            controller: name,
            maxLength: trackerMaxNameLength,
            decoration: InputDecoration(
              labelText: 'Ady',
              errorText: name.text.trim().isEmpty ? null : nameProblem,
            ),
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: Gap.s),
        ],
        TextField(
          key: const Key('kaza-count-field'),
          controller: count,
          autofocus: !custom,
          keyboardType: TextInputType.number,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          decoration: const InputDecoration(labelText: 'Galan sany'),
          onSubmitted: (_) => save(),
        ),
      ],
    ),
    actions: [
      if (custom)
        TextButton(
          key: const Key('kaza-row-delete'),
          onPressed: delete,
          child: Text('Poz', style: TextStyle(color: context.colors.error)),
        ),
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Ýatyr'),
      ),
      FilledButton(
        key: const Key('kaza-count-save'),
        onPressed: save,
        child: const Text('Sakla'),
      ),
    ],
  );
}

/// "+": a kind of kaza of the user's own, e.g. fasting.
class _AddSheet extends StatefulWidget {
  const _AddSheet({required this.kaza, required this.onAdd});
  final Tracker kaza;
  final void Function(String label, int count) onAdd;

  @override
  State<_AddSheet> createState() => _AddSheetState();
}

class _AddSheetState extends State<_AddSheet> {
  final name = TextEditingController();
  final count = TextEditingController();

  @override
  void dispose() {
    name.dispose();
    count.dispose();
    super.dispose();
  }

  String? get problem => widget.kaza.rowLabelProblem(name.text);

  void add() {
    if (problem != null) return;
    final n = count.text.trim().isEmpty ? 0 : int.tryParse(count.text.trim());
    if (n == null || n > trackerMaxValue) return;
    widget.onAdd(name.text.trim(), n);
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.fromLTRB(
      Gap.l,
      0,
      Gap.l,
      Gap.l +
          MediaQuery.viewInsetsOf(context).bottom +
          MediaQuery.viewPaddingOf(context).bottom,
    ),
    child: Column(
      key: const Key('kaza-add-sheet'),
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SheetTitle(
          'Täze kaza görnüşi',
          trailing: IconButton(
            tooltip: 'Ýap',
            onPressed: () => Navigator.pop(context),
            icon: const Icon(Icons.close),
          ),
        ),
        Text(
          'Oraza, tilawat sejdesi ýaly yzarlamak isleýän beýleki kaza '
          'görnüşleriňizi goşup bilersiňiz.',
          style: context.text.bodyMedium?.copyWith(
            color: context.colors.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: Gap.m),
        TextField(
          key: const Key('kaza-new-name'),
          controller: name,
          autofocus: true,
          maxLength: trackerMaxNameLength,
          textCapitalization: TextCapitalization.sentences,
          decoration: InputDecoration(
            labelText: 'Kazanyň ady',
            hintText: 'meselem, Oraza kazasy',
            errorText: name.text.trim().isEmpty ? null : problem,
          ),
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: Gap.s),
        TextField(
          key: const Key('kaza-new-count'),
          controller: count,
          keyboardType: TextInputType.number,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          decoration: const InputDecoration(labelText: 'Kazanyň sany'),
          onSubmitted: (_) => add(),
        ),
        const SizedBox(height: Gap.l),
        FilledButton(
          key: const Key('kaza-new-save'),
          onPressed: problem == null ? add : null,
          child: const Text('Goş'),
        ),
      ],
    ),
  );
}

/// Every change, newest first, under day titles. Text only (owner: no chart).
class KazaHistoryPage extends StatelessWidget {
  const KazaHistoryPage({super.key, required this.book});
  final TrackerBook book;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Kaza taryhy')),
    body: SafeArea(
      top: false,
      child: ListenableBuilder(
        listenable: book,
        builder: (context, _) {
          final kaza = book.kaza;
          final now = book.clock();
          final events = kaza == null
              ? const <TrackerEvent>[]
              : [
                  for (final e in kaza.log.reversed)
                    if (e.item < kaza.items.length) e,
                ];
          if (kaza == null || events.isEmpty) {
            return Center(
              child: Padding(
                key: const Key('kaza-history-empty'),
                padding: const EdgeInsets.all(Gap.xl),
                child: Text(
                  'Heniz ýazgy ýok. Kaza goşanyňyzda ýa-da kaza edeniňizde '
                  'şu ýerde görüner.',
                  textAlign: TextAlign.center,
                  style: context.text.bodyMedium?.copyWith(
                    color: context.colors.onSurfaceVariant,
                  ),
                ),
              ),
            );
          }
          final rows = <Widget>[];
          String? day;
          for (final (n, e) in events.indexed) {
            final key = dayKey(e.time);
            if (key != day) {
              day = key;
              rows.add(
                SectionLabel(kazaDayTitle(e.time, now), first: rows.isEmpty),
              );
            }
            rows.add(
              ListTile(
                key: Key('kaza-history-row-$n'),
                dense: true,
                leading: Text(
                  _clock(e.time),
                  style: context.text.bodyMedium?.copyWith(
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
                title: Text(kaza.items[e.item].label),
                trailing: Text(
                  kazaEventText(e),
                  style: context.text.bodyMedium?.copyWith(
                    color: e.kind == TrackerEventKind.done
                        ? context.colors.primary
                        : context.colors.onSurfaceVariant,
                  ),
                ),
              ),
            );
          }
          return Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 760),
              child: ListView(
                key: const Key('kaza-history-list'),
                padding: const EdgeInsets.all(Gap.l),
                children: rows,
              ),
            ),
          );
        },
      ),
    ),
  );
}
