/// Which scheduled notifications to change so the pending set matches a new
/// plan. Scheduling one notification makes the plugin re-read and re-write
/// every stored notification (O(n²) for ~100 alarms on the Android main
/// thread), so after the first full pass only the differences are applied.
library;

import 'prayer_alerts.dart';

class NotificationDiff {
  const NotificationDiff({required this.cancel, required this.schedule});

  /// Pending ids the plan no longer has.
  final Set<int> cancel;

  /// Planned ids that are missing or pending with another signature.
  final Set<int> schedule;
}

/// [pending]: id → payload of what is scheduled now; [wanted]: id →
/// signature of what should be.
NotificationDiff notificationDiff({
  required Map<int, String?> pending,
  required Map<int, String> wanted,
}) => NotificationDiff(
  cancel: {
    for (final id in pending.keys)
      if (!wanted.containsKey(id)) id,
  },
  schedule: {
    for (final e in wanted.entries)
      if (pending[e.key] != e.value) e.key,
  },
);

/// Everything that makes a scheduled alert what it is; stored as its
/// payload. A different time, text, sound channel or alarm mode differs.
String alertSignature(
  PlannedAlert a, {
  required String channelId,
  required bool exact,
}) =>
    'v1|a|${a.at.toUtc().toIso8601String()}|$channelId|${exact ? 'e' : 'i'}'
    '|${a.title}|${a.body}';

/// The same for a scheduled pinned "next time" line.
String pinnedSignature(PinnedLine line, {required bool exact}) =>
    'v1|p|${line.start?.toUtc().toIso8601String()}'
    '|${line.until.toUtc().toIso8601String()}|${exact ? 'e' : 'i'}'
    '|${line.title}|${line.body}';
