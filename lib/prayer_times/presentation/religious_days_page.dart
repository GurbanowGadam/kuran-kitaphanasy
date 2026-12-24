import 'package:flutter/material.dart';

import '../../app/app_ui.dart';
import '../domain/hijri_calendar.dart';
import '../domain/prayer_timetable.dart';
import '../domain/religious_days.dart';

/// Title of the religious days tool (Kitaphana → Gurallar).
const religiousDaysTitle = 'Dini günler';

/// "15 ýanwar, penşenbe"; "20–22 mart, anna–ýekşenbe";
/// "30 maý – 2 iýun, şenbe–duşenbe".
String religiousDateText(ReligiousDay r) {
  String day(DateTime d) => '${d.day} ${monthNames[d.month - 1]}';
  String weekday(DateTime d) => weekdayNames[d.weekday - 1];
  if (r.days == 1) return '${day(r.start)}, ${weekday(r.start)}';
  final dates = r.start.month == r.end.month
      ? '${r.start.day}–${day(r.end)}'
      : '${day(r.start)} – ${day(r.end)}';
  return '$dates, ${weekday(r.start)}–${weekday(r.end)}';
}

/// "26 · Rejep · 1447"; "1–3 · Baýram · 1447".
String religiousHijriText(ReligiousDay r) {
  final a = r.hijriStart, b = r.hijriEnd;
  if (r.days == 1) return '$a';
  if (a.month == b.month && a.year == b.year) {
    return '${a.day}–${b.day} · ${hijriMonths[a.month - 1]} · ${a.year}';
  }
  return '$a – $b';
}

/// The year's religious days and blessed nights as a timeline (owner
/// 2026-12-24); this year and the next.
class ReligiousDaysPage extends StatefulWidget {
  const ReligiousDaysPage({
    super.key,
    required this.loadHijri,
    this.now = DateTime.now,
  });

  final Future<HijriCalendar> Function() loadHijri;
  final DateTime Function() now;

  @override
  State<ReligiousDaysPage> createState() => _ReligiousDaysPageState();
}

class _ReligiousDaysPageState extends State<ReligiousDaysPage> {
  late Future<HijriCalendar> calendar = widget.loadHijri();
  late final int thisYear = widget.now().year;
  late int year = thisYear;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text(religiousDaysTitle)),
    body: SafeArea(
      top: false,
      child: FutureBuilder<HijriCalendar>(
        future: calendar,
        builder: (context, snap) {
          final cal = snap.data;
          if (snap.hasError) return _error(context);
          if (cal == null) return const SizedBox.shrink();
          final List<ReligiousDay> days;
          final HijriDate? first, last;
          try {
            days = religiousDays(year, cal);
            first = cal.dateOf(DateTime.utc(year));
            last = cal.dateOf(DateTime.utc(year, 12, 31));
          } catch (_) {
            return _error(context);
          }
          return _year(context, days, first!.year, last!.year);
        },
      ),
    ),
  );

  Widget _error(BuildContext context) => Center(
    child: Padding(
      key: const Key('religious-error'),
      padding: const EdgeInsets.all(Gap.xl),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text(
            'Hijri senenamany açyp bolmady.',
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: Gap.m),
          FilledButton(
            onPressed: () => setState(() => calendar = widget.loadHijri()),
            child: const Text('Täzeden synanyş'),
          ),
        ],
      ),
    ),
  );

  Widget _year(
    BuildContext context,
    List<ReligiousDay> days,
    int hijriFirst,
    int hijriLast,
  ) {
    final colors = context.colors;
    final now = widget.now();
    final today = DateTime.utc(now.year, now.month, now.day);
    final next = days.indexWhere((r) => !r.end.isBefore(today));
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(Gap.s, Gap.s, Gap.s, Gap.s),
          child: Row(
            children: [
              IconButton(
                key: const Key('religious-prev'),
                tooltip: 'Öňki ýyl',
                onPressed: year > thisYear
                    ? () => setState(() => year--)
                    : null,
                icon: const Icon(Icons.chevron_left),
              ),
              Expanded(
                child: Column(
                  children: [
                    Text(
                      '$year',
                      key: const Key('religious-year'),
                      style: context.text.titleLarge,
                    ),
                    Text(
                      hijriFirst == hijriLast
                          ? 'Hijri $hijriFirst'
                          : 'Hijri $hijriFirst – $hijriLast',
                      style: context.text.bodyMedium?.copyWith(
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                key: const Key('religious-next-year'),
                tooltip: 'Indiki ýyl',
                onPressed: year < thisYear + 1
                    ? () => setState(() => year++)
                    : null,
                icon: const Icon(Icons.chevron_right),
              ),
            ],
          ),
        ),
        const Divider(height: 1),
        Expanded(
          child: ListView.builder(
            key: const Key('religious-list'),
            padding: const EdgeInsets.fromLTRB(Gap.l, Gap.m, Gap.l, Gap.m),
            itemCount: days.length,
            itemBuilder: (context, i) {
              final r = days[i];
              final past = r.end.isBefore(today);
              final upcoming = i == next;
              final dim = colors.onSurfaceVariant.withValues(alpha: .6);
              return IntrinsicHeight(
                key: Key(upcoming ? 'religious-next' : 'religious-day-$i'),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SizedBox(
                      width: 28,
                      child: Stack(
                        alignment: Alignment.topCenter,
                        children: [
                          Positioned.fill(
                            top: i == 0 ? Gap.l : 0,
                            bottom: i == days.length - 1 ? null : 0,
                            child: Center(
                              child: Container(
                                width: 2,
                                color: colors.outlineVariant,
                              ),
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.only(top: Gap.s + 2),
                            child: Container(
                              width: upcoming ? 14 : 10,
                              height: upcoming ? 14 : 10,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: upcoming
                                    ? colors.primary
                                    : past
                                    ? colors.outline
                                    : colors.primary.withValues(alpha: .5),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: Gap.m),
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.only(bottom: Gap.l),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                if (r.night) ...[
                                  Icon(
                                    Icons.nightlight_round,
                                    size: IconSizes.small,
                                    color: past ? dim : colors.primary,
                                  ),
                                  const SizedBox(width: Gap.xs),
                                ],
                                Flexible(
                                  child: Text(
                                    r.name,
                                    style: context.text.titleMedium?.copyWith(
                                      color: past ? dim : null,
                                      fontWeight: upcoming
                                          ? FontWeight.w700
                                          : null,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: Gap.xs),
                            Text(
                              religiousDateText(r),
                              style: context.text.bodyMedium?.copyWith(
                                color: past ? dim : colors.onSurface,
                              ),
                            ),
                            Text(
                              religiousHijriText(r),
                              style: context.text.bodyMedium?.copyWith(
                                color: past ? dim : colors.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
        const Divider(height: 1),
        Padding(
          padding: EdgeInsets.fromLTRB(
            Gap.l,
            Gap.m,
            Gap.l,
            Gap.m + MediaQuery.viewPaddingOf(context).bottom,
          ),
          child: Text(
            'Hijri senenama: Ummul-Kura (Mekge). Gijeler görkezilen günüň '
            'agşamy başlaýar.',
            key: const Key('religious-note'),
            style: context.text.bodySmall?.copyWith(
              color: colors.onSurfaceVariant,
            ),
          ),
        ),
      ],
    );
  }
}
