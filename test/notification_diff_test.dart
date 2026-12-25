import 'package:flutter_test/flutter_test.dart';
import 'package:kuran_kitaphanasy/prayer_times/alerts/notification_diff.dart';
import 'package:kuran_kitaphanasy/prayer_times/alerts/prayer_alerts.dart';
import 'package:kuran_kitaphanasy/prayer_times/domain/prayer_timetable.dart';

PlannedAlert alert(int id, {int minute = 0, String title = 'Öýle 13:30'}) =>
    PlannedAlert(
      id: id,
      at: DateTime.utc(2026, 12, 25, 8, minute),
      time: PrayerTime.oyle,
      kind: AlertKind.values.first,
      sound: AlertSound.values.first,
      title: title,
      body: 'Namaz wagty',
    );

void main() {
  String sig(PlannedAlert a, {bool exact = true, String channel = 'c1'}) =>
      alertSignature(a, channelId: channel, exact: exact);

  test('nothing changed: nothing is cancelled or scheduled', () {
    final plan = {
      for (final a in [alert(1), alert(2)]) a.id: sig(a),
    };
    final diff = notificationDiff(pending: {...plan}, wanted: plan);
    expect(diff.cancel, isEmpty);
    expect(diff.schedule, isEmpty);
  });

  test('passed alerts drop, new ones at the window end are added', () {
    final pending = {1: sig(alert(1)), 2: sig(alert(2))};
    final wanted = {2: sig(alert(2)), 3: sig(alert(3))};
    final diff = notificationDiff(pending: pending, wanted: wanted);
    expect(diff.cancel, {1});
    expect(diff.schedule, {3});
  });

  test('a changed time, text, sound or alarm mode is scheduled again', () {
    final base = alert(1);
    final pending = {1: sig(base)};
    for (final changed in [
      sig(alert(1, minute: 5)),
      sig(alert(1, title: 'Öýle 13:31')),
      sig(base, channel: 'c2'),
      sig(base, exact: false),
    ]) {
      final diff = notificationDiff(pending: pending, wanted: {1: changed});
      expect(diff.schedule, {1});
      expect(diff.cancel, isEmpty);
    }
  });

  test('alarms from before payloads (null) are all scheduled again', () {
    final diff = notificationDiff(
      pending: {1: null, 2: null},
      wanted: {1: sig(alert(1)), 2: sig(alert(2))},
    );
    expect(diff.schedule, {1, 2});
  });

  test('pinned line signatures follow start, end and text', () {
    PinnedLine line({int h = 9, String body = 'Ikindi 16:25'}) => PinnedLine(
      id: 24,
      start: DateTime.utc(2026, 12, 25, h),
      until: DateTime.utc(2026, 12, 25, 11),
      title: 'Indiki wagt',
      body: body,
    );
    expect(
      pinnedSignature(line(), exact: true),
      pinnedSignature(line(), exact: true),
    );
    expect(
      pinnedSignature(line(h: 10), exact: true),
      isNot(pinnedSignature(line(), exact: true)),
    );
    expect(
      pinnedSignature(line(body: 'x'), exact: true),
      isNot(pinnedSignature(line(), exact: true)),
    );
  });
}
