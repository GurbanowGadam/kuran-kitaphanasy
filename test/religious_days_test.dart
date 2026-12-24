import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kuran_kitaphanasy/prayer_times/domain/hijri_calendar.dart';
import 'package:kuran_kitaphanasy/prayer_times/domain/religious_days.dart';

void main() {
  final calendar = parseHijriCalendar(
    jsonDecode(
      File('assets/namaz_wagtlary/hijri_umalqura.json').readAsStringSync(),
    ),
  );
  String d(DateTime t) =>
      '${t.year}-${t.month.toString().padLeft(2, '0')}-${t.day.toString().padLeft(2, '0')}';

  test('2026 matches the Umm al-Qura calendar day by day', () {
    final days = religiousDays(2026, calendar);
    // The owner's sample (an app on Umm al-Qura) for 2026, plus the three
    // days it lists in other months: 1 Muharram 1448 = 16 June 2026.
    expect(
      [
        for (final r in days)
          '${r.name} ${d(r.start)}${r.days > 1 ? '..${d(r.end)}' : ''}',
      ],
      [
        'Magraj gijesi 2026-01-15',
        'Beragat gijesi 2026-02-02',
        'Oraza aýynyň başy 2026-02-18',
        'Gadyr gijesi 2026-03-15',
        'Oraza baýramynyň arafa güni 2026-03-19',
        'Oraza baýramy 2026-03-20..2026-03-22',
        'Arafa güni 2026-05-26',
        'Gurban baýramy 2026-05-27..2026-05-30',
        'Hijri täze ýyl 2026-06-16',
        'Aşyr güni 2026-06-25',
        'Mawlid gijesi 2026-08-24',
        'Regaýyb gijesi 2026-12-10',
      ],
    );
    final miraj = days.first;
    expect(miraj.night, isTrue);
    expect(miraj.hijriStart.toString(), '26 · Rejep · 1447');
    expect(days[5].hijriEnd.toString(), '3 · Baýram · 1447');
    expect(days.last.start.weekday, DateTime.thursday);
  });

  test('2027: every day is found once, in order', () {
    final days = religiousDays(2027, calendar);
    expect(days.map((r) => r.name).toSet(), hasLength(12));
    for (var i = 1; i < days.length; i++) {
      expect(days[i].start.isBefore(days[i - 1].start), isFalse);
    }
    final regaib = days.firstWhere((r) => r.name == 'Regaýyb gijesi');
    // The Friday after it is in Rejep and the first one there.
    final friday = regaib.start.add(const Duration(days: 1));
    expect(friday.weekday, DateTime.friday);
    expect(calendar.dateOf(friday)!.month, 7);
    expect(calendar.dateOf(friday)!.day, lessThanOrEqualTo(7));
  });

  test('a year outside the Hijri table is an error, not a guess', () {
    expect(() => religiousDays(2090, calendar), throwsStateError);
  });
}
