import 'dart:async';

import 'package:flutter/material.dart';

import '../../app/app_ui.dart';

import 'package:flutter/services.dart';

import '../data/tracker_book.dart';
import '../domain/tracker.dart';
import 'tracker_editor.dart';

const _weekdays = ['Du', 'Si', 'Ça', 'Pe', 'An', 'Şe', 'Ýe'];

String _percent(double f) => '${(f * 100).floor()}%';

class TrackersPage extends StatefulWidget {
  const TrackersPage({super.key, required this.book});
  final TrackerBook book;

  @override
  State<TrackersPage> createState() => _TrackersPageState();
}

class _TrackersPageState extends State<TrackersPage> {
  TrackerBook get book => widget.book;

  @override
  void initState() {
    super.initState();
    if (book.state != TrackerBookState.ready) unawaited(book.load());
  }

  Future<void> create() async {
    final choice = await showModalBottomSheet<Object>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (ctx) => SafeArea(
        child: SingleChildScrollView(
          key: const Key('template-sheet'),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SheetTitle('Täze hasap'),
              for (final t in trackerTemplates)
                ListTile(
                  key: Key('template-${t.key}'),
                  leading: Icon(_icon(t.kind)),
                  title: Text(t.title),
                  subtitle: Text(t.description),
                  onTap: () => Navigator.pop(ctx, t),
                ),
              const Divider(),
              ListTile(
                key: const Key('template-custom'),
                leading: const Icon(Icons.tune),
                title: const Text('Öz hasabyň'),
                subtitle: const Text(
                  'Adyny, görnüşini we maksadyny özüňiz saýlaň.',
                ),
                onTap: () => Navigator.pop(ctx, 'custom'),
              ),
              const SizedBox(height: 8),
            ],
          ),
        ),
      ),
    );
    if (!mounted || choice == null) return;
    final created = await Navigator.of(context).push<Tracker>(
      MaterialPageRoute(
        builder: (_) => TrackerEditor(
          id: book.newId(),
          createdAt: book.clock().millisecondsSinceEpoch,
          template: choice is TrackerTemplate ? choice : null,
        ),
      ),
    );
    if (created != null) book.add(created);
  }

  Future<void> edit(Tracker t) async {
    final edited = await Navigator.of(
      context,
    ).push<Tracker>(MaterialPageRoute(builder: (_) => TrackerEditor.edit(t)));
    // Activity recorded meanwhile is kept; the editor only replaces settings.
    final current = book.byId(t.id);
    if (edited != null && current != null) {
      book.update(edited.copyWith(days: current.days));
    }
  }

  Future<void> delete(Tracker t) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('«${t.name}» pozulsynmy?'),
        content: const Text('Pozulan hasaby yzyna getirip bolmaýar.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Ýatyr'),
          ),
          FilledButton(
            key: const Key('tracker-delete-confirm'),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Poz'),
          ),
        ],
      ),
    );
    if (ok == true) book.remove(t.id);
  }

  Future<void> amount(Tracker t, int item) async {
    final result = await showDialog<int>(
      context: context,
      builder: (_) => _AmountDialog(tracker: t, item: item),
    );
    if (result != null) book.record(t.id, item, result);
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: book,
    builder: (context, _) {
      final colors = Theme.of(context).colorScheme;
      final ready = book.state == TrackerBookState.ready;
      return Scaffold(
        body: SafeArea(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AppPageHeader(
                icon: Icons.checklist_outlined,
                title: 'Hasaplar',
                trailing: ready
                    ? IconButton.filledTonal(
                        key: const Key('tracker-add'),
                        tooltip: 'Täze hasap',
                        onPressed: create,
                        icon: const Icon(Icons.add),
                      )
                    : null,
              ),
              if (book.saveFailed)
                Container(
                  key: const Key('trackers-save-failed'),
                  color: colors.errorContainer,
                  padding: const EdgeInsets.all(Gap.m),
                  child: Text(
                    'Soňky üýtgeşmeler ýatda saklanmady. Enjamda boş ýeri barlaň.',
                    style: TextStyle(color: colors.onErrorContainer),
                  ),
                ),
              Expanded(
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 760),
                    child: body(context),
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    },
  );

  Widget body(BuildContext context) {
    switch (book.state) {
      case TrackerBookState.loading:
        return const Center(child: CircularProgressIndicator());
      case TrackerBookState.failed:
        return Center(
          key: const Key('trackers-load-error'),
          child: Padding(
            padding: const EdgeInsets.all(Gap.xl),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  'Hasaplary okap bolmady. Ýatda saklanan maglumatlar üýtgedilmedi.',
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: Gap.m),
                FilledButton(
                  key: const Key('trackers-retry'),
                  onPressed: book.load,
                  child: const Text('Täzeden synanyş'),
                ),
              ],
            ),
          ),
        );
      case TrackerBookState.ready:
        break;
    }
    if (book.trackers.isEmpty) {
      return SingleChildScrollView(
        key: const Key('trackers-empty'),
        child: Padding(
          padding: const EdgeInsets.all(Gap.xl),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.checklist_rtl_outlined,
                size: 48,
                color: context.colors.primary,
              ),
              const SizedBox(height: Gap.m),
              Text('Entek hasap ýok.', style: context.text.titleMedium),
              const SizedBox(height: Gap.xs),
              Text(
                'Kaza namazlaryny, okan kitabyňyzy, hatymy ýa-da tesbihi '
                'yzarlamak üçin täze hasap açyň.',
                textAlign: TextAlign.center,
                style: context.text.bodyMedium?.copyWith(
                  color: context.colors.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: Gap.l),
              FilledButton.icon(
                key: const Key('trackers-empty-add'),
                onPressed: create,
                icon: const Icon(Icons.add),
                label: const Text('Täze hasap'),
              ),
            ],
          ),
        ),
      );
    }
    final now = book.clock();
    return ListView(
      padding: const EdgeInsets.all(Gap.l),
      children: [
        for (final (i, t) in book.trackers.indexed)
          Padding(
            padding: const EdgeInsets.only(bottom: Gap.m),
            child: _TrackerCard(
              key: Key('tracker-${t.id}'),
              tracker: t,
              now: now,
              first: i == 0,
              last: i == book.trackers.length - 1,
              onRecord: (item, n) => book.record(t.id, item, n),
              onAmount: (item) => amount(t, item),
              onToggleDay: (day) => book.update(t.toggleDay(day)),
              onMenu: (action) {
                switch (action) {
                  case 'edit':
                    edit(t);
                  case 'reset':
                    book.update(t.resetCount());
                  case 'up':
                    book.move(i, i - 1);
                  case 'down':
                    book.move(i, i + 1);
                  case 'delete':
                    delete(t);
                }
              },
            ),
          ),
      ],
    );
  }
}

IconData _icon(TrackerKind kind) => switch (kind) {
  TrackerKind.counter => Icons.touch_app_outlined,
  TrackerKind.progress => Icons.menu_book_outlined,
  TrackerKind.debt => Icons.mosque_outlined,
  TrackerKind.habit => Icons.event_available_outlined,
};

class _TrackerCard extends StatelessWidget {
  const _TrackerCard({
    super.key,
    required this.tracker,
    required this.now,
    required this.first,
    required this.last,
    required this.onRecord,
    required this.onAmount,
    required this.onToggleDay,
    required this.onMenu,
  });

  final Tracker tracker;
  final DateTime now;
  final bool first, last;
  final void Function(int item, int amount) onRecord;
  final void Function(int item) onAmount;
  final void Function(DateTime day) onToggleDay;
  final void Function(String action) onMenu;

  String get id => tracker.id;
  String get unit => tracker.unit.isEmpty ? '' : ' ${tracker.unit}';

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final today = tracker.today(now);
    return AppCard(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(Gap.l, Gap.xs, Gap.xs, Gap.m),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  _icon(tracker.kind),
                  size: IconSizes.small,
                  color: colors.primary,
                ),
                const SizedBox(width: Gap.s),
                Expanded(
                  child: Text(
                    tracker.name,
                    style: context.text.titleSmall,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                PopupMenuButton<String>(
                  iconSize: IconSizes.medium,
                  padding: EdgeInsets.zero,
                  style: const ButtonStyle(
                    visualDensity: VisualDensity.compact,
                  ),
                  key: Key('tracker-menu-$id'),
                  tooltip: 'Hasap sazlamalary',
                  onSelected: onMenu,
                  itemBuilder: (_) => [
                    const PopupMenuItem(
                      key: Key('tracker-edit'),
                      value: 'edit',
                      child: Text('Üýtget'),
                    ),
                    if (tracker.kind == TrackerKind.counter)
                      const PopupMenuItem(
                        key: Key('tracker-reset'),
                        value: 'reset',
                        child: Text('Nola gaýtar'),
                      ),
                    if (!first)
                      const PopupMenuItem(
                        value: 'up',
                        child: Text('Ýokary süýşür'),
                      ),
                    if (!last)
                      const PopupMenuItem(
                        value: 'down',
                        child: Text('Aşak süýşür'),
                      ),
                    const PopupMenuItem(
                      key: Key('tracker-delete'),
                      value: 'delete',
                      child: Text('Poz'),
                    ),
                  ],
                ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.only(right: Gap.m),
              child: switch (tracker.kind) {
                TrackerKind.counter => counter(context, today),
                TrackerKind.progress => progress(context, today),
                TrackerKind.debt => debt(context, today),
                TrackerKind.habit => habit(context),
              },
            ),
          ],
        ),
      ),
    );
  }

  /// Secondary line under a card's main value.
  Widget note(BuildContext context, String text) =>
      Text(text, style: context.text.bodySmall);

  static Widget _bar(double value) => ClipRRect(
    borderRadius: BorderRadius.circular(2),
    child: LinearProgressIndicator(value: value, minHeight: 4),
  );

  static const _compact = ButtonStyle(
    visualDensity: VisualDensity.compact,
    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
  );

  Widget counter(BuildContext context, int today) {
    final item = tracker.items.first;
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text.rich(
                key: Key('tracker-value-$id'),
                TextSpan(
                  text: '${item.value}',
                  style: context.text.titleLarge?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                  children: [
                    if (item.target != null)
                      TextSpan(
                        text: ' / ${item.target}',
                        style: context.text.bodyMedium,
                      ),
                  ],
                ),
              ),
              if (tracker.fraction case final f?) ...[
                const SizedBox(height: 4),
                _bar(f),
              ],
              const SizedBox(height: 4),
              note(context, 'Bu gün: $today$unit'),
            ],
          ),
        ),
        const SizedBox(width: 4),
        IconButton(
          key: Key('tracker-dec-$id'),
          tooltip: 'Yza al',
          style: _compact,
          onPressed: item.value > 0 ? () => onRecord(0, -1) : null,
          icon: const Icon(Icons.undo, size: IconSizes.medium),
        ),
        const SizedBox(width: 4),
        SizedBox(
          width: 52,
          height: 52,
          child: FilledButton(
            key: Key('tracker-inc-$id'),
            style: FilledButton.styleFrom(
              shape: const CircleBorder(),
              padding: EdgeInsets.zero,
            ),
            onPressed: () {
              HapticFeedback.selectionClick();
              onRecord(0, tracker.step);
            },
            child: Text(
              '+${tracker.step}',
              style: context.text.titleSmall?.copyWith(
                color: context.colors.onPrimary,
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget progress(BuildContext context, int today) {
    final item = tracker.items.first;
    final f = tracker.fraction ?? 0;
    final done = item.value >= (item.target ?? 0);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 2),
        _bar(f),
        const SizedBox(height: 6),
        // Buttons sit beside the value, or drop below it with large text.
        SizedBox(
          width: double.infinity,
          child: Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            runSpacing: 4,
            children: [
              Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${item.value} / ${item.target}$unit · ${_percent(f)}',
                    key: Key('tracker-value-$id'),
                    style: context.text.titleSmall,
                  ),
                  note(
                    context,
                    done
                        ? 'Tamamlandy · Bu gün: $today$unit'
                        : 'Bu gün: $today$unit',
                  ),
                ],
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    key: Key('tracker-amount-$id-0'),
                    tooltip: 'Başga san',
                    style: _compact,
                    onPressed: () => onAmount(0),
                    icon: const Icon(
                      Icons.edit_outlined,
                      size: IconSizes.medium,
                    ),
                  ),
                  const SizedBox(width: 4),
                  FilledButton.tonal(
                    key: Key('tracker-inc-$id'),
                    style: FilledButton.styleFrom(
                      visualDensity: VisualDensity.compact,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                    ),
                    onPressed: done ? null : () => onRecord(0, tracker.step),
                    child: Text('+${tracker.step}'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget debt(BuildContext context, int today) {
    final colors = Theme.of(context).colorScheme;
    final f = tracker.fraction ?? 0;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Galan: ${tracker.total}$unit',
          key: Key('tracker-value-$id'),
          style: context.text.titleSmall,
        ),
        note(context, 'Bu gün: $today · Tamamlanan: ${_percent(f)}'),
        const SizedBox(height: 6),
        _bar(f),
        const SizedBox(height: 4),
        for (final (i, item) in tracker.items.indexed)
          ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 40),
            child: Row(
              children: [
                Expanded(
                  child: Text(item.label, style: context.text.bodyMedium),
                ),
                TextButton(
                  key: Key('tracker-amount-$id-$i'),
                  style: TextButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    minimumSize: const Size(48, 32),
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                  ),
                  onPressed: () => onAmount(i),
                  child: Text(
                    '${item.value}',
                    key: Key('tracker-item-$id-$i'),
                    style: context.text.labelLarge?.copyWith(
                      color: item.value == 0 ? colors.primary : null,
                    ),
                  ),
                ),
                IconButton(
                  key: Key('tracker-undo-$id-$i'),
                  tooltip: '${item.label}: yza al',
                  style: _compact,
                  onPressed: item.value < (item.target ?? 0)
                      ? () => onRecord(i, -1)
                      : null,
                  icon: const Icon(Icons.undo, size: IconSizes.medium),
                ),
                const SizedBox(width: 2),
                IconButton.filledTonal(
                  key: Key('tracker-done-$id-$i'),
                  tooltip: '${item.label}: kaza edildi',
                  style: _compact,
                  onPressed: item.value > 0 ? () => onRecord(i, 1) : null,
                  icon: const Icon(Icons.check, size: IconSizes.medium),
                ),
              ],
            ),
          ),
      ],
    );
  }

  Widget habit(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final start = DateTime(now.year, now.month, now.day);
    final week = [
      for (var i = 6; i >= 0; i--)
        DateTime(start.year, start.month, start.day - i),
    ];
    final doneToday = tracker.today(now) > 0;
    final streak = tracker.streak(now);
    final todayStyle = FilledButton.styleFrom(
      visualDensity: VisualDensity.compact,
      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      padding: const EdgeInsets.symmetric(horizontal: 12),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: double.infinity,
          child: Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            runSpacing: 6,
            children: [
              Text(
                'Yzygiderlilik: $streak gün',
                key: Key('tracker-value-$id'),
                style: context.text.titleSmall,
              ),
              doneToday
                  ? FilledButton.tonalIcon(
                      key: Key('tracker-today-$id'),
                      style: todayStyle,
                      onPressed: () => onToggleDay(now),
                      icon: const Icon(Icons.check, size: IconSizes.small),
                      label: const Text('Bu gün edildi'),
                    )
                  : FilledButton.icon(
                      key: Key('tracker-today-$id'),
                      style: todayStyle,
                      onPressed: () => onToggleDay(now),
                      icon: const Icon(
                        Icons.radio_button_unchecked,
                        size: IconSizes.small,
                      ),
                      label: const Text('Bu gün belle'),
                    ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            for (final day in week)
              Builder(
                builder: (context) {
                  final done = tracker.today(day) > 0;
                  // Seven fixed days share the width; large text scales the
                  // whole day down instead of overflowing narrow phones.
                  return Expanded(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Column(
                        children: [
                          Text(
                            _weekdays[day.weekday - 1],
                            style: context.text.labelSmall?.copyWith(
                              color: colors.onSurfaceVariant,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Semantics(
                            button: true,
                            selected: done,
                            label: '${day.day}.${day.month}',
                            child: InkResponse(
                              key: Key('tracker-day-$id-${dayKey(day)}'),
                              onTap: () => onToggleDay(day),
                              radius: 20,
                              child: CircleAvatar(
                                radius: 13,
                                backgroundColor: done
                                    ? colors.primary
                                    : colors.surfaceContainerHighest,
                                child: Text(
                                  '${day.day}',
                                  style: context.text.labelSmall?.copyWith(
                                    color: done
                                        ? colors.onPrimary
                                        : colors.onSurfaceVariant,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
          ],
        ),
      ],
    );
  }
}

/// Owns its text controller so it outlives the dialog's exit animation.
class _AmountDialog extends StatefulWidget {
  const _AmountDialog({required this.tracker, required this.item});
  final Tracker tracker;
  final int item;
  @override
  State<_AmountDialog> createState() => _AmountDialogState();
}

class _AmountDialogState extends State<_AmountDialog> {
  final controller = TextEditingController();

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  void submit(int sign) {
    final n = int.tryParse(controller.text.trim());
    if (n == null || n <= 0 || n > trackerMaxValue) return;
    Navigator.pop(context, sign * n);
  }

  @override
  Widget build(BuildContext context) {
    final t = widget.tracker;
    final debt = t.kind == TrackerKind.debt;
    final label = t.items[widget.item].label;
    return AlertDialog(
      title: Text(label.isEmpty ? t.name : label),
      content: TextField(
        key: const Key('amount-field'),
        controller: controller,
        autofocus: true,
        keyboardType: TextInputType.number,
        inputFormatters: [FilteringTextInputFormatter.digitsOnly],
        decoration: InputDecoration(
          labelText: t.unit.isEmpty ? 'San' : 'San (${t.unit})',
        ),
        onSubmitted: (_) => submit(1),
      ),
      actions: [
        TextButton(
          key: const Key('amount-subtract'),
          onPressed: () => submit(-1),
          child: Text(debt ? 'Bergä goş' : 'Aýyr'),
        ),
        FilledButton(
          key: const Key('amount-add'),
          onPressed: () => submit(1),
          child: Text(debt ? 'Kaza edildi' : 'Goş'),
        ),
      ],
    );
  }
}
