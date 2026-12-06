import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data/tracker_book.dart';
import '../domain/tracker.dart';

/// Asks for a number and records it: added (made up / read) or, for a debt
/// row, new debt; otherwise subtracted.
Future<void> askTrackerAmount(
  BuildContext context,
  TrackerBook book,
  Tracker tracker,
  int item,
) async {
  final result = await showDialog<int>(
    context: context,
    builder: (_) => TrackerAmountDialog(tracker: tracker, item: item),
  );
  if (result == null) return;
  if (tracker.kind == TrackerKind.debt && result < 0) {
    book.adjustDebt(tracker.id, item, -result);
  } else {
    book.record(tracker.id, item, result);
  }
}

/// Owns its text controller so it outlives the dialog's exit animation.
class TrackerAmountDialog extends StatefulWidget {
  const TrackerAmountDialog({
    super.key,
    required this.tracker,
    required this.item,
  });
  final Tracker tracker;
  final int item;
  @override
  State<TrackerAmountDialog> createState() => _AmountDialogState();
}

class _AmountDialogState extends State<TrackerAmountDialog> {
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
          child: Text(
            t.isKaza
                ? 'Kaza goş'
                : debt
                ? 'Bergä goş'
                : 'Aýyr',
          ),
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
