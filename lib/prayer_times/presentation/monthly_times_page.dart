import 'package:flutter/material.dart';

import '../../app/app_ui.dart';
import '../domain/hijri_calendar.dart';
import '../domain/prayer_location.dart';
import '../domain/prayer_place.dart';
import '../domain/prayer_timetable.dart';
import '../location/prayer_location_controller.dart';

/// Title of the monthly timetable tool (Kitaphana → Gurallar).
const monthlyTimesTitle = 'Imsakiýe';

/// The months that can be shown: this year and the next (owner 2026-12-24:
/// in 2026, 2026 and 2027, never 2028).
({DateTime first, DateTime last}) monthlyTimesRange(DateTime today) =>
    (first: DateTime.utc(today.year), last: DateTime.utc(today.year + 1, 12));

/// The month's prayer times for the chosen place, a row a day. The same
/// [PrayerPlace.timesOn] as the card: Türkmenistan from its table (seven
/// columns), elsewhere calculated (six, Ertir = Agyz beklemek).
class MonthlyTimesPage extends StatefulWidget {
  const MonthlyTimesPage({
    super.key,
    required this.location,
    required this.load,
    required this.loadHijri,
    this.now = DateTime.now,
  });

  final PrayerLocation location;
  final Future<List<PrayerProvince>> Function() load;
  final Future<HijriCalendar> Function() loadHijri;
  final DateTime Function() now;

  @override
  State<MonthlyTimesPage> createState() => _MonthlyTimesPageState();
}

class _MonthlyTimesPageState extends State<MonthlyTimesPage> {
  late Future<(List<PrayerProvince>, HijriCalendar)> data = _load();

  /// First day of the month shown (UTC), set once the place is known.
  DateTime? month;

  Future<(List<PrayerProvince>, HijriCalendar)> _load() async {
    final results = await Future.wait<Object?>([
      widget.load(),
      widget.loadHijri(),
      widget.location.load(),
    ]);
    return (results[0] as List<PrayerProvince>, results[1] as HijriCalendar);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text(monthlyTimesTitle)),
    body: SafeArea(
      top: false,
      child: FutureBuilder(
        future: data,
        builder: (context, snap) {
          if (snap.hasError) return _error(context);
          final loaded = snap.data;
          if (loaded == null) return const SizedBox.shrink();
          return ListenableBuilder(
            listenable: widget.location,
            builder: (context, _) {
              final PrayerPlace place;
              try {
                place = resolvePrayerPlace(
                  widget.location.settings,
                  loaded.$1,
                  hijri: loaded.$2,
                );
              } catch (_) {
                return _error(context);
              }
              final now = widget.now();
              final today = place.wallNow(now);
              final range = monthlyTimesRange(today);
              final shown = month ?? DateTime.utc(today.year, today.month);
              return _Month(
                key: ValueKey('${place.name}-${shown.year}-${shown.month}'),
                place: place,
                month: shown,
                today: today,
                canBack: shown.isAfter(range.first),
                canForward: shown.isBefore(range.last),
                go: (step) => setState(
                  () => month = DateTime.utc(shown.year, shown.month + step),
                ),
              );
            },
          );
        },
      ),
    ),
  );

  Widget _error(BuildContext context) => Center(
    child: Padding(
      key: const Key('monthly-error'),
      padding: const EdgeInsets.all(Gap.xl),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text(
            'Namaz wagtlaryny açyp bolmady.',
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: Gap.m),
          FilledButton(
            onPressed: () => setState(() => data = _load()),
            child: const Text('Täzeden synanyş'),
          ),
        ],
      ),
    ),
  );
}

const _rowHeight = 52.0;
const _dayWidth = 44.0;

class _Month extends StatefulWidget {
  const _Month({
    super.key,
    required this.place,
    required this.month,
    required this.today,
    required this.canBack,
    required this.canForward,
    required this.go,
  });

  final PrayerPlace place;
  final DateTime month, today;
  final bool canBack, canForward;
  final ValueChanged<int> go;

  @override
  State<_Month> createState() => _MonthState();
}

class _MonthState extends State<_Month> {
  bool get thisMonth =>
      widget.today.year == widget.month.year &&
      widget.today.month == widget.month.month;

  /// This month opens at today (a couple of rows above it stay visible).
  late final scroll = ScrollController(
    initialScrollOffset: thisMonth
        ? ((widget.today.day - 3) * _rowHeight).clamp(0, double.infinity)
        : 0,
  );

  @override
  void dispose() {
    scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final place = widget.place;
    final colors = context.colors;
    final columns = shownTimes(place);
    final days = DateTime.utc(
      widget.month.year,
      widget.month.month + 1,
    ).difference(widget.month).inDays;
    final method = place is CalculatedPlace
        ? '${place.method.label} · ${place.asr.label}'
        : null;
    String header(PrayerTime t) => switch (t) {
      PrayerTime.imsak => 'Agyz\nbeklemek',
      PrayerTime.ertir when !place.separateImsak => 'Ertir /\nAgyz b.',
      PrayerTime.gunDogyar => 'Gün',
      _ => t.label,
    };
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(Gap.s, Gap.s, Gap.s, 0),
          child: Row(
            children: [
              IconButton(
                key: const Key('month-prev'),
                tooltip: 'Öňki aý',
                onPressed: widget.canBack ? () => widget.go(-1) : null,
                icon: const Icon(Icons.chevron_left),
              ),
              Expanded(
                child: Column(
                  children: [
                    Text(
                      '${_capital(monthNames[widget.month.month - 1])} '
                      '${widget.month.year}',
                      key: const Key('month-title'),
                      style: context.text.titleLarge,
                    ),
                    const SizedBox(height: Gap.xs),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.location_on,
                          size: IconSizes.small,
                          color: colors.primary,
                        ),
                        const SizedBox(width: Gap.xs),
                        Flexible(
                          child: Text(
                            place.name,
                            key: const Key('month-place'),
                            overflow: TextOverflow.ellipsis,
                            style: context.text.bodyMedium,
                          ),
                        ),
                      ],
                    ),
                    if (method != null)
                      Text(
                        method,
                        key: const Key('month-method'),
                        textAlign: TextAlign.center,
                        style: context.text.bodySmall?.copyWith(
                          color: colors.onSurfaceVariant,
                        ),
                      ),
                  ],
                ),
              ),
              IconButton(
                key: const Key('month-next'),
                tooltip: 'Indiki aý',
                onPressed: widget.canForward ? () => widget.go(1) : null,
                icon: const Icon(Icons.chevron_right),
              ),
            ],
          ),
        ),
        const SizedBox(height: Gap.s),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: Gap.m),
          child: Row(
            children: [
              const SizedBox(width: _dayWidth),
              for (final t in columns)
                Expanded(
                  child: SizedBox(
                    height: 34,
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        header(t),
                        key: Key('month-head-${t.name}'),
                        textAlign: TextAlign.center,
                        style: context.text.labelMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
        const Divider(height: Gap.m),
        Expanded(
          child: ListView.builder(
            key: const Key('month-days'),
            controller: scroll,
            itemExtent: _rowHeight,
            padding: EdgeInsets.fromLTRB(
              Gap.m,
              0,
              Gap.m,
              Gap.l + MediaQuery.viewPaddingOf(context).bottom,
            ),
            itemCount: days,
            itemBuilder: (context, i) {
              final day = DateTime.utc(
                widget.month.year,
                widget.month.month,
                i + 1,
              );
              List<DateTime>? times;
              try {
                times = place.timesOn(day);
              } catch (_) {
                times = null; // e.g. a polar day: shown as dashes
              }
              final isToday = thisMonth && widget.today.day == i + 1;
              final friday = day.weekday == DateTime.friday;
              final style = context.text.bodyMedium?.copyWith(
                fontFeatures: const [FontFeature.tabularFigures()],
                fontWeight: isToday ? FontWeight.w700 : null,
              );
              return Container(
                key: Key('month-day-${i + 1}'),
                decoration: BoxDecoration(
                  color: isToday ? colors.primaryContainer : null,
                  borderRadius: BorderRadius.circular(Radii.control),
                  border: isToday
                      ? null
                      : Border(
                          bottom: BorderSide(color: colors.outlineVariant),
                        ),
                ),
                child: Row(
                  children: [
                    SizedBox(
                      width: _dayWidth,
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            (i + 1).toString().padLeft(2, '0'),
                            style: context.text.titleSmall?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          Text(
                            weekdayShort[day.weekday - 1],
                            style: context.text.labelSmall?.copyWith(
                              color: friday
                                  ? colors.primary
                                  : colors.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                    for (final t in columns)
                      Expanded(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            times == null ? '—' : clockText(times[t.index]),
                            style: style,
                          ),
                        ),
                      ),
                  ],
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

String _capital(String s) =>
    s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);
