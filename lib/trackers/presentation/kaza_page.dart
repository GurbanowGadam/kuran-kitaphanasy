import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../app/app_ui.dart';
import '../data/tracker_book.dart';
import '../domain/tracker.dart';
import 'amount_dialog.dart';
import 'tracker_editor.dart';

/// Days shown in the kaza chart and history.
const kazaHistoryDays = 30;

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

String _percent(double f) => '${(f * 100).floor()}%';
String _clock(DateTime t) =>
    '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

/// "Bu gün", "Düýn" or "3 dekabr, çarşenbe".
String kazaDayTitle(DateTime day, DateTime now) {
  final today = DateTime(now.year, now.month, now.day);
  final d = DateTime(day.year, day.month, day.day);
  if (d == today) return 'Bu gün';
  if (d == DateTime(today.year, today.month, today.day - 1)) return 'Düýn';
  return '${d.day} ${_months[d.month - 1]}, ${_weekdays[d.weekday - 1]}';
}

/// One history line in Türkmen, e.g. "+3 kaza edildi".
String kazaEventText(TrackerEvent e) => switch (e.kind) {
  TrackerEventKind.done => '+${e.amount} kaza edildi',
  TrackerEventKind.undo => '${e.amount} yza alyndy',
  TrackerEventKind.debt =>
    e.amount > 0
        ? 'Bergä ${e.amount} goşuldy'
        : 'Bergiden ${-e.amount} aýryldy',
};

/// Short pinned card at the top of Hasaplar; opens [KazaPage].
class KazaSummaryCard extends StatelessWidget {
  const KazaSummaryCard({
    super.key,
    required this.kaza,
    required this.now,
    required this.onOpen,
  });

  final Tracker kaza;
  final DateTime now;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final empty = kaza.totalTarget == 0;
    final f = kaza.fraction ?? 0;
    return AppCard(
      inkKey: const Key('kaza-open'),
      onTap: onOpen,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(Gap.l, Gap.m, Gap.s, Gap.m),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                        Icons.mosque_outlined,
                        size: IconSizes.small,
                        color: colors.primary,
                      ),
                      const SizedBox(width: Gap.s),
                      Expanded(
                        child: Text(
                          kazaTrackerName,
                          style: context.text.titleSmall,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: Gap.xs),
                  if (empty)
                    Text(
                      'Galan namazlaryňyzy giriziň',
                      key: const Key('tracker-value-kaza'),
                      style: context.text.bodyMedium?.copyWith(
                        color: colors.onSurfaceVariant,
                      ),
                    )
                  else ...[
                    Text(
                      'Galan: ${kaza.total} namaz',
                      key: const Key('tracker-value-kaza'),
                      style: context.text.titleMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: Gap.xs),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(2),
                      child: LinearProgressIndicator(value: f, minHeight: 4),
                    ),
                    const SizedBox(height: Gap.xs),
                    Text(
                      'Bu gün: ${kaza.today(now)} · Tamamlanan: ${_percent(f)}',
                      key: const Key('kaza-card-note'),
                      style: context.text.bodySmall,
                    ),
                  ],
                ],
              ),
            ),
            Icon(Icons.chevron_right, color: colors.onSurfaceVariant),
          ],
        ),
      ),
    );
  }
}

/// Kaza detail: remaining per prayer, the last 30 days as a chart, and every
/// change written out.
class KazaPage extends StatefulWidget {
  const KazaPage({super.key, required this.book});
  final TrackerBook book;

  @override
  State<KazaPage> createState() => _KazaPageState();
}

class _KazaPageState extends State<KazaPage> {
  TrackerBook get book => widget.book;

  /// Day index (0 = oldest) picked on the chart, or null for today.
  int? picked;

  Future<void> edit(Tracker kaza) async {
    final edited = await Navigator.of(context).push<Tracker>(
      MaterialPageRoute(builder: (_) => TrackerEditor.edit(kaza)),
    );
    if (edited == null) return;
    book.setRemaining(kazaTrackerId, [for (final i in edited.items) i.value]);
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: book,
    builder: (context, _) {
      final kaza = book.kaza;
      return Scaffold(
        appBar: AppBar(
          title: const Text(kazaTrackerName),
          actions: [
            if (kaza != null)
              IconButton(
                key: const Key('kaza-edit'),
                tooltip: 'Galan sanlary üýtget',
                onPressed: () => edit(kaza),
                icon: const Icon(Icons.edit_outlined),
              ),
          ],
        ),
        body: SafeArea(
          top: false,
          child: kaza == null
              ? const SizedBox.shrink()
              : Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 760),
                    child: content(context, kaza),
                  ),
                ),
        ),
      );
    },
  );

  Widget content(BuildContext context, Tracker kaza) {
    final now = book.clock();
    final history = _history(kaza, now);
    final head = <Widget>[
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
      summary(context, kaza, now),
      const SectionLabel('Wagtlar boýunça'),
      prayers(context, kaza),
      const SectionLabel('Soňky $kazaHistoryDays gün'),
      chart(context, kaza, now),
      const SectionLabel('Taryh'),
      if (history.isEmpty)
        Padding(
          key: const Key('kaza-history-empty'),
          padding: const EdgeInsets.all(Gap.l),
          child: Text(
            'Soňky $kazaHistoryDays günde ýazgy ýok. Namaz kaza edeniňizde '
            'ýa-da bergi goşanyňyzda şu ýerde görüner.',
            textAlign: TextAlign.center,
            style: context.text.bodyMedium?.copyWith(
              color: context.colors.onSurfaceVariant,
            ),
          ),
        ),
    ];
    return ListView.builder(
      key: const Key('kaza-page'),
      padding: const EdgeInsets.all(Gap.l),
      itemCount: head.length + history.length,
      itemBuilder: (context, i) => i < head.length
          ? head[i]
          : historyRow(context, kaza, history[i - head.length], now),
    );
  }

  Widget summary(BuildContext context, Tracker kaza, DateTime now) {
    final colors = context.colors;
    if (kaza.totalTarget == 0) {
      return AppCard(
        child: Padding(
          padding: const EdgeInsets.all(Gap.l),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Galan kaza namazlaryňyzy giriziň',
                style: context.text.titleSmall,
              ),
              const SizedBox(height: Gap.xs),
              Text(
                'Ýyl we gün boýunça hemmesine birden ýa-da her wagt üçin '
                'aýratyn ýazyp bilersiňiz. Soňra okan namazyňyzy belläň.',
                style: context.text.bodyMedium?.copyWith(
                  color: colors.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: Gap.m),
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: FilledButton.icon(
                  key: const Key('kaza-setup'),
                  onPressed: () => edit(kaza),
                  icon: const Icon(Icons.edit_outlined),
                  label: const Text('Sanlary giriz'),
                ),
              ),
            ],
          ),
        ),
      );
    }
    final f = kaza.fraction ?? 0;
    final done = kaza.totalTarget - kaza.total;
    return AppCard(
      child: Padding(
        padding: const EdgeInsets.all(Gap.l),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Galan',
              style: context.text.labelLarge?.copyWith(
                color: colors.onSurfaceVariant,
              ),
            ),
            Text.rich(
              key: const Key('kaza-total'),
              TextSpan(
                text: '${kaza.total}',
                style: context.text.titleLarge?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
                children: [
                  TextSpan(text: ' namaz', style: context.text.bodyMedium),
                ],
              ),
            ),
            const SizedBox(height: Gap.s),
            ClipRRect(
              borderRadius: BorderRadius.circular(3),
              child: LinearProgressIndicator(value: f, minHeight: 6),
            ),
            const SizedBox(height: Gap.s),
            Wrap(
              spacing: Gap.l,
              runSpacing: Gap.xs,
              children: [
                Text(
                  'Kaza edilen: $done (${_percent(f)})',
                  key: const Key('kaza-done-total'),
                  style: context.text.bodySmall,
                ),
                Text(
                  'Bu gün: ${kaza.today(now)}',
                  key: const Key('kaza-today'),
                  style: context.text.bodySmall,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  static const _compact = ButtonStyle(
    visualDensity: VisualDensity.compact,
    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
  );

  Widget prayers(BuildContext context, Tracker kaza) {
    final colors = context.colors;
    return AppCard(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(Gap.l, Gap.xs, Gap.s, Gap.xs),
        child: Column(
          children: [
            for (final (i, item) in kaza.items.indexed)
              ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 48),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(item.label, style: context.text.bodyLarge),
                    ),
                    Tooltip(
                      message: '${item.label}: san giriz',
                      child: TextButton(
                        key: Key('kaza-amount-$i'),
                        style: TextButton.styleFrom(
                          visualDensity: VisualDensity.compact,
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          minimumSize: const Size(56, 36),
                          padding: const EdgeInsets.symmetric(
                            horizontal: Gap.s,
                          ),
                        ),
                        onPressed: () =>
                            askTrackerAmount(context, book, kaza, i),
                        child: Text(
                          '${item.value}',
                          key: Key('kaza-item-$i'),
                          style: context.text.titleSmall?.copyWith(
                            color: item.value == 0 ? colors.primary : null,
                          ),
                        ),
                      ),
                    ),
                    IconButton(
                      key: Key('kaza-undo-$i'),
                      tooltip: '${item.label}: yza al',
                      style: _compact,
                      onPressed: item.value < (item.target ?? 0)
                          ? () => book.record(kazaTrackerId, i, -1)
                          : null,
                      icon: const Icon(Icons.undo, size: IconSizes.medium),
                    ),
                    const SizedBox(width: 2),
                    IconButton.filledTonal(
                      key: Key('kaza-done-$i'),
                      tooltip: '${item.label}: kaza edildi',
                      style: _compact,
                      onPressed: item.value > 0
                          ? () => book.record(kazaTrackerId, i, 1)
                          : null,
                      icon: const Icon(Icons.check, size: IconSizes.medium),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget chart(BuildContext context, Tracker kaza, DateTime now) {
    final colors = context.colors;
    final today = DateTime(now.year, now.month, now.day);
    final days = [
      for (var i = kazaHistoryDays - 1; i >= 0; i--)
        DateTime(today.year, today.month, today.day - i),
    ];
    final values = [for (final d in days) kaza.today(d)];
    final sum = values.fold(0, (a, b) => a + b);
    final average = sum / kazaHistoryDays;
    final sel = picked ?? kazaHistoryDays - 1;
    final peak = values.fold(0, math.max);
    String? estimate;
    if (average > 0 && kaza.total > 0) {
      final left = (kaza.total / average).ceil();
      estimate =
          'Şu depgin bilen galanlary takmynan $left günde '
          'tamamlarsyňyz.';
    }
    return AppCard(
      child: Padding(
        padding: const EdgeInsets.all(Gap.l),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Wrap(
              spacing: Gap.l,
              runSpacing: Gap.xs,
              children: [
                Text(
                  'Jemi: $sum namaz',
                  key: const Key('kaza-30-total'),
                  style: context.text.titleSmall,
                ),
                Text(
                  'Günde ortaça: ${average.toStringAsFixed(1)}',
                  style: context.text.titleSmall?.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
                ),
              ],
            ),
            const SizedBox(height: Gap.m),
            Text(
              '${kazaDayTitle(days[sel], now)}: ${values[sel]} namaz',
              key: const Key('kaza-chart-picked'),
              style: context.text.bodySmall?.copyWith(color: colors.primary),
            ),
            const SizedBox(height: Gap.xs),
            Semantics(
              label:
                  'Soňky $kazaHistoryDays günde $sum namaz kaza edildi. '
                  'Iň köp: $peak.',
              child: LayoutBuilder(
                builder: (context, box) => GestureDetector(
                  key: const Key('kaza-chart'),
                  behavior: HitTestBehavior.opaque,
                  onTapDown: (d) => setState(
                    () => picked =
                        (d.localPosition.dx / box.maxWidth * kazaHistoryDays)
                            .floor()
                            .clamp(0, kazaHistoryDays - 1),
                  ),
                  onHorizontalDragUpdate: (d) => setState(
                    () => picked =
                        (d.localPosition.dx / box.maxWidth * kazaHistoryDays)
                            .floor()
                            .clamp(0, kazaHistoryDays - 1),
                  ),
                  child: SizedBox(
                    height: 110,
                    width: double.infinity,
                    child: CustomPaint(
                      painter: _BarsPainter(
                        values: values,
                        selected: sel,
                        bar: colors.primary,
                        faded: colors.primary.withValues(alpha: .45),
                        grid: context.palette.cardBorder,
                      ),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: Gap.xs),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Flexible(
                  child: Text(
                    '${days.first.day} ${_months[days.first.month - 1]}',
                    style: context.text.labelSmall?.copyWith(
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                ),
                const SizedBox(width: Gap.s),
                Flexible(
                  child: Text(
                    'Bu gün',
                    textAlign: TextAlign.end,
                    style: context.text.labelSmall?.copyWith(
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                ),
              ],
            ),
            if (estimate != null) ...[
              const SizedBox(height: Gap.m),
              Text(
                estimate,
                key: const Key('kaza-estimate'),
                style: context.text.bodySmall,
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget historyRow(
    BuildContext context,
    Tracker kaza,
    _HistoryRow row,
    DateTime now,
  ) {
    final colors = context.colors;
    final e = row.event;
    if (e == null) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(Gap.xs, Gap.l, Gap.xs, Gap.xs),
        child: Row(
          children: [
            Expanded(
              child: Text(
                kazaDayTitle(row.day, now),
                style: context.text.labelLarge?.copyWith(color: colors.primary),
              ),
            ),
            if (kaza.today(row.day) > 0) ...[
              const SizedBox(width: Gap.s),
              Flexible(
                child: Text(
                  'Jemi: ${kaza.today(row.day)}',
                  textAlign: TextAlign.end,
                  style: context.text.labelSmall?.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
                ),
              ),
            ],
          ],
        ),
      );
    }
    final (icon, color) = switch (e.kind) {
      TrackerEventKind.done => (Icons.check_circle_outline, colors.primary),
      TrackerEventKind.undo => (Icons.undo, colors.onSurfaceVariant),
      TrackerEventKind.debt =>
        e.amount > 0
            ? (Icons.add_circle_outline, context.palette.accent)
            : (Icons.remove_circle_outline, colors.onSurfaceVariant),
    };
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: Gap.xs, vertical: 6),
      child: Row(
        children: [
          Icon(icon, size: IconSizes.small, color: color),
          const SizedBox(width: Gap.m),
          Expanded(
            child: Text.rich(
              TextSpan(
                children: [
                  TextSpan(
                    text: '${kaza.items[e.item].label}  ',
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  TextSpan(text: kazaEventText(e)),
                ],
              ),
              style: context.text.bodyMedium,
            ),
          ),
          const SizedBox(width: Gap.s),
          Text(
            _clock(e.time),
            style: context.text.labelSmall?.copyWith(
              color: colors.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}

/// A day header (event == null) or one event, newest first.
class _HistoryRow {
  const _HistoryRow(this.day, [this.event]);
  final DateTime day;
  final TrackerEvent? event;
}

List<_HistoryRow> _history(Tracker kaza, DateTime now) {
  final today = DateTime(now.year, now.month, now.day);
  final oldest = DateTime(
    today.year,
    today.month,
    today.day - kazaHistoryDays + 1,
  );
  final rows = <_HistoryRow>[];
  String? current;
  for (final e in kaza.log.reversed) {
    final t = e.time;
    if (t.isBefore(oldest)) break;
    final key = dayKey(t);
    if (key != current) {
      current = key;
      rows.add(_HistoryRow(DateTime(t.year, t.month, t.day)));
    }
    rows.add(_HistoryRow(t, e));
  }
  return rows;
}

class _BarsPainter extends CustomPainter {
  _BarsPainter({
    required this.values,
    required this.selected,
    required this.bar,
    required this.faded,
    required this.grid,
  });

  final List<int> values;
  final int selected;
  final Color bar, faded, grid;

  @override
  void paint(Canvas canvas, Size size) {
    final line = Paint()
      ..color = grid
      ..strokeWidth = 1;
    canvas.drawLine(
      Offset(0, size.height - .5),
      Offset(size.width, size.height - .5),
      line,
    );
    final peak = values.fold(0, math.max);
    if (peak == 0) return;
    final slot = size.width / values.length;
    final width = math.max(2.0, slot * .64);
    final fill = Paint();
    for (var i = 0; i < values.length; i++) {
      final v = values[i];
      if (v == 0) continue;
      final h = math.max(3.0, (size.height - 2) * v / peak);
      final left = i * slot + (slot - width) / 2;
      canvas.drawRRect(
        RRect.fromRectAndCorners(
          Rect.fromLTWH(left, size.height - 1 - h, width, h),
          topLeft: const Radius.circular(2),
          topRight: const Radius.circular(2),
        ),
        fill..color = i == selected ? bar : faded,
      );
    }
  }

  @override
  bool shouldRepaint(_BarsPainter old) =>
      old.selected != selected ||
      old.bar != bar ||
      old.faded != faded ||
      old.grid != grid ||
      !_same(old.values, values);

  static bool _same(List<int> a, List<int> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }
}
