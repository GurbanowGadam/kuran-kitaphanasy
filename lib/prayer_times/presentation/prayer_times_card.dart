import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../app/app_ui.dart';
import '../../reader/settings/reader_preferences.dart';
import '../domain/hijri_calendar.dart';
import '../domain/prayer_location.dart';
import '../domain/prayer_place.dart';
import '../domain/prayer_timetable.dart';
import '../location/prayer_location_controller.dart';
import 'prayer_settings_sheet.dart';

const prayerTimetableAsset = 'assets/namaz_wagtlary/wagtlar.json';
const hijriCalendarAsset = 'assets/namaz_wagtlary/hijri_umalqura.json';

/// Parsed once and shared by the card, the alerts, Namaz senenamasy and Dini
/// günler (each used to decode the file again). The raw text is not kept in
/// the asset cache; a failed read is retried on the next call.
Future<List<PrayerProvince>> loadBundledPrayerTimetable() =>
    _timetable ??= _once(
      () async => parsePrayerTimetable(
        jsonDecode(
          await rootBundle.loadString(prayerTimetableAsset, cache: false),
        ),
      ),
      () => _timetable = null,
    );

Future<HijriCalendar> loadBundledHijriCalendar() => _hijri ??= _once(
  () async => parseHijriCalendar(
    jsonDecode(await rootBundle.loadString(hijriCalendarAsset, cache: false)),
  ),
  () => _hijri = null,
);

Future<List<PrayerProvince>>? _timetable;
Future<HijriCalendar>? _hijri;

Future<T> _once<T>(Future<T> Function() load, void Function() forget) =>
    load().catchError((Object e) {
      forget();
      throw e;
    });

/// Collapsible "next prayer time" card shown at the top of Kitaphana.
class PrayerTimesCard extends StatefulWidget {
  const PrayerTimesCard({
    super.key,
    required this.store,
    this.location,
    this.load = loadBundledPrayerTimetable,
    this.loadHijri = loadBundledHijriCalendar,
    this.now = DateTime.now,
    this.alertsPanel,
  });

  /// The notification settings, shown as the second tab of the settings
  /// sheet; without it the sheet has only the place.
  final WidgetBuilder? alertsPanel;

  /// The chosen place; the card makes its own over [store] when null.
  final PrayerLocation? location;

  final ReaderStore store;
  final Future<List<PrayerProvince>> Function() load;
  final Future<HijriCalendar> Function() loadHijri;
  final DateTime Function() now;

  /// Same key as [PrayerLocation.storeKey].
  static const storeKey = PrayerLocation.storeKey;

  @override
  State<PrayerTimesCard> createState() => _PrayerTimesCardState();
}

class _PrayerTimesCardState extends State<PrayerTimesCard>
    with WidgetsBindingObserver {
  List<PrayerProvince>? provinces;
  HijriCalendar? hijri;
  bool failed = false;
  Timer? ticker;
  late final PrayerLocation location =
      widget.location ?? PrayerLocation(store: widget.store);

  @override
  void initState() {
    super.initState();
    unawaited(location.load());
    unawaited(_load());
    WidgetsBinding.instance.addObserver(this);
    _tick();
  }

  /// One wake-up per minute, just after the minute turns (the countdown has
  /// minute resolution), and none while the app is in the background.
  void _tick() {
    ticker?.cancel();
    final now = widget.now();
    ticker = Timer(
      Duration(
        milliseconds: 60000 - (now.second * 1000 + now.millisecond) + 50,
      ),
      () {
        if (!mounted) return;
        if (provinces != null) setState(() {});
        _tick();
      },
    );
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      // Current at once on return, then on the minute again.
      if (provinces != null) setState(() {});
      _tick();
    } else if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden) {
      ticker?.cancel();
      ticker = null;
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    ticker?.cancel();
    if (widget.location == null) location.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      failed = false;
      provinces = null;
    });
    try {
      // Both bundled tables are required: a broken one is an error, not a
      // card silently missing its Hijri date.
      final (loaded, calendar) = await (widget.load(), widget.loadHijri()).wait;
      if (mounted) {
        setState(() {
          hijri = calendar;
          provinces = loaded;
        });
      }
    } catch (_) {
      if (mounted) setState(() => failed = true);
    }
  }

  void _openSettings() => showPrayerSettingsSheet(
    context,
    location: location,
    provinces: provinces!,
    alertsPanel: widget.alertsPanel,
  );

  @override
  Widget build(BuildContext context) => SizedBox(
    key: const Key('prayer-card'),
    width: double.infinity,
    // An ordinary card, like every other one; only highlights are gold.
    child: AppCard(
      child: AnimatedSize(
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOutCubic,
        alignment: Alignment.topCenter,
        child: ListenableBuilder(
          listenable: location,
          builder: (context, _) => failed
              ? _failure()
              : provinces == null || !location.loaded
              ? _loading()
              : _content(),
        ),
      ),
    ),
  );

  // The bundled table loads in milliseconds; a still placeholder of the
  // collapsed height avoids both a spinner flash and a layout jump.
  Widget _loading() => const SizedBox(key: Key('prayer-loading'), height: 64);

  Widget _failure() => _message(
    key: const Key('prayer-load-error'),
    text: 'Namaz wagtlary açylmady.',
    button: TextButton(
      key: const Key('prayer-retry'),
      onPressed: _load,
      style: TextButton.styleFrom(foregroundColor: context.palette.accent),
      child: const Text('Täzeden synanyş'),
    ),
  );

  Widget _message({
    required Key key,
    required String text,
    required Widget button,
  }) => Padding(
    key: key,
    padding: const EdgeInsets.fromLTRB(Gap.l, Gap.l, Gap.m, Gap.l),
    child: Row(
      children: [
        Expanded(
          child: Text(
            text,
            style: context.text.bodyMedium?.copyWith(
              color: context.colors.onSurface,
            ),
          ),
        ),
        button,
      ],
    ),
  );

  Widget _content() {
    final PrayerPlace place;
    final DateTime wall;
    final PrayerDay day;
    try {
      place = resolvePrayerPlace(location.settings, provinces!, hijri: hijri);
      wall = place.wallNow(widget.now());
      day = prayerDayAt(place, wall);
    } catch (_) {
      // A calculation that cannot be made (e.g. a polar day) is said so;
      // no guessed times.
      return _message(
        key: const Key('prayer-place-error'),
        text: 'Bu ýeriň namaz wagtlaryny hasaplap bolmady.',
        button: TextButton(
          key: const Key('prayer-change-place'),
          onPressed: _openSettings,
          style: TextButton.styleFrom(foregroundColor: context.palette.accent),
          child: const Text('Ýeri üýtget'),
        ),
      );
    }
    final palette = context.palette;
    final text = context.text;
    final expanded = location.settings.expanded;
    final left = minutesUntil(wall, day.next.at);
    final header = InkWell(
      key: const Key('prayer-toggle'),
      borderRadius: BorderRadius.circular(Radii.card),
      onTap: () => unawaited(location.setExpanded(!expanded)),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(Gap.l, Gap.m, Gap.m, Gap.m),
        child: Row(
          children: [
            Icon(
              Icons.mosque_outlined,
              color: palette.accent,
              size: IconSizes.medium,
            ),
            const SizedBox(width: Gap.m),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(
                      'INDIKI WAGT',
                      style: text.labelSmall?.copyWith(
                        color: palette.accent,
                        letterSpacing: 1.6,
                      ),
                    ),
                  ),
                  const SizedBox(height: 2),
                  // Narrow phones shrink the line rather than hide the time.
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text.rich(
                      key: const Key('prayer-next'),
                      TextSpan(
                        children: [
                          TextSpan(
                            text: prayerLabel(day.next.time, place),
                            style: text.titleSmall?.copyWith(
                              color: context.colors.onSurface,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          TextSpan(
                            text: '  ${clockText(day.next.at)}',
                            style: text.titleSmall?.copyWith(
                              color: context.colors.onSurfaceVariant,
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                        ],
                      ),
                      maxLines: 1,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: Gap.s),
            Flexible(
              child: Align(
                alignment: Alignment.centerRight,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: _Countdown(minutes: left),
                ),
              ),
            ),
            const SizedBox(width: Gap.xs),
            Icon(
              expanded ? Icons.keyboard_arrow_up : Icons.keyboard_arrow_down,
            ),
          ],
        ),
      ),
    );
    if (!expanded) {
      return Semantics(
        button: true,
        expanded: false,
        label: 'Namaz wagtlary',
        child: header,
      );
    }
    final hijriDate = hijri!.dateOf(wall);
    final shown = shownTimes(place);
    // "Indiki" marks the next time only when it is today's (after Ýassy the
    // next is tomorrow's, not the one in this row); a merged Agyz beklemek
    // is the Ertir cell.
    final nextTime = !place.separateImsak && day.next.time == PrayerTime.imsak
        ? PrayerTime.ertir
        : day.next.time;
    final nextShown = day.next.at == day.times[nextTime.index]
        ? nextTime
        : null;
    return Column(
      key: const Key('prayer-details'),
      mainAxisSize: MainAxisSize.min,
      children: [
        Semantics(
          button: true,
          expanded: true,
          label: 'Namaz wagtlary',
          child: header,
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: Gap.l),
          child: Divider(
            color: context.colors.onSurface.withValues(alpha: .12),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(Gap.l, Gap.s, Gap.m, Gap.xs),
          child: Row(
            children: [
              Icon(
                location.settings.kind == PlaceKind.gps
                    ? Icons.my_location
                    : Icons.location_on,
                color: palette.accent,
                size: IconSizes.medium,
              ),
              const SizedBox(width: Gap.s),
              Expanded(
                child: Text(
                  place.name,
                  key: const Key('prayer-province'),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: text.titleSmall?.copyWith(
                    color: context.colors.onSurface,
                  ),
                ),
              ),
              // One button for the place and the notifications (owner
              // 2026-12-23); the key is the old province button's.
              IconButton.filled(
                key: const Key('prayer-pick-province'),
                tooltip: 'Sazlamalar',
                onPressed: _openSettings,
                style: IconButton.styleFrom(
                  backgroundColor: palette.accent,
                  foregroundColor: palette.card,
                ),
                icon: const Icon(Icons.tune, size: IconSizes.medium),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: Gap.l),
          child: Wrap(
            alignment: WrapAlignment.center,
            spacing: Gap.xl,
            runSpacing: Gap.xs,
            children: [
              _DateChip(
                icon: Icons.calendar_today_outlined,
                text: dateText(wall),
                textKey: const Key('prayer-date'),
                color: context.colors.onSurfaceVariant,
              ),
              if (hijriDate != null)
                _DateChip(
                  icon: Icons.nightlight_round,
                  text: '$hijriDate',
                  textKey: const Key('prayer-hijri'),
                  color: palette.accent,
                  bold: true,
                ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(Gap.s, Gap.m, Gap.s, Gap.m),
          // Thin separators keep neighbouring times visibly apart.
          child: IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final t in shown) ...[
                  if (t != shown.first)
                    KeyedSubtree(
                      key: ValueKey('divider-${t.name}'),
                      child: VerticalDivider(
                        key: const Key('prayer-time-divider'),
                        width: 1,
                        thickness: 1,
                        indent: Gap.m,
                        endIndent: Gap.m,
                        color: context.palette.cardBorder,
                      ),
                    ),
                  Expanded(
                    child: _TimeCell(
                      time: t,
                      label: prayerLabel(t, place),
                      short: prayerShortLabel(t, place),
                      at: day.times[t.index],
                      current: t == day.current,
                      next: t == nextShown,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(Gap.l, 0, Gap.l, Gap.l),
          // Left-aligned (owner 2026-12-25).
          child: Align(
            alignment: AlignmentDirectional.centerStart,
            child: Text(
              prayerLegend(place),
              key: const Key('prayer-legend'),
              textAlign: TextAlign.start,
              style: text.bodySmall?.copyWith(
                color: context.colors.onSurfaceVariant,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _DateChip extends StatelessWidget {
  const _DateChip({
    required this.icon,
    required this.text,
    required this.textKey,
    required this.color,
    this.bold = false,
  });
  final IconData icon;
  final String text;
  final Key textKey;
  final Color color;
  final bool bold;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Icon(icon, size: 15, color: color),
      const SizedBox(width: 6),
      Flexible(
        child: Text(
          text,
          key: textKey,
          style: context.text.bodyMedium?.copyWith(
            color: color,
            fontWeight: bold ? FontWeight.w600 : null,
          ),
        ),
      ),
    ],
  );
}

class _Countdown extends StatelessWidget {
  const _Countdown({required this.minutes});
  final int minutes;

  @override
  Widget build(BuildContext context) {
    final h = minutes ~/ 60, m = minutes % 60;
    final accent = context.palette.accent;
    final big = context.text.titleLarge?.copyWith(
      color: accent,
      fontSize: 20,
      fontFeatures: const [FontFeature.tabularFigures()],
    );
    final unit = context.text.bodySmall?.copyWith(
      color: accent,
      fontWeight: FontWeight.w500,
    );
    return Semantics(
      label: '${countdownText(minutes)} galdy',
      excludeSemantics: true,
      child: Text.rich(
        key: const Key('prayer-countdown'),
        TextSpan(
          children: [
            if (h > 0) ...[
              TextSpan(text: '$h', style: big),
              TextSpan(text: ' sag ', style: unit),
            ],
            TextSpan(text: '$m', style: big),
            TextSpan(text: ' min', style: unit),
          ],
        ),
      ),
    );
  }
}

class _TimeCell extends StatelessWidget {
  const _TimeCell({
    required this.time,
    required this.label,
    required this.short,
    required this.at,
    required this.current,
    required this.next,
  });
  final PrayerTime time;

  /// Full name, for screen readers; [short] is what the cell shows.
  final String label, short;
  final DateTime at;
  final bool current, next;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final colors = context.colors;
    // Owner's sample 2026-12-25: label over the time, the current time in a
    // light box with "Häzir", the next one in a green box with "Indiki".
    final labelColor = next
        ? palette.accent
        : current
        ? colors.onSurface
        : colors.onSurfaceVariant;
    final marker = current ? 'Häzir' : (next ? 'Indiki' : null);
    return Container(
      key: Key('prayer-time-${time.name}'),
      margin: const EdgeInsets.symmetric(horizontal: 2),
      padding: const EdgeInsets.symmetric(vertical: Gap.s, horizontal: 2),
      decoration: current || next
          ? BoxDecoration(
              color: next
                  ? palette.accent.withValues(alpha: .12)
                  : colors.onSurface.withValues(alpha: .06),
              borderRadius: BorderRadius.circular(Radii.control),
              border: next
                  ? Border.all(color: palette.accent.withValues(alpha: .45))
                  : null,
            )
          : null,
      child: Semantics(
        container: true,
        selected: current,
        label: '$label ${clockText(at)}',
        excludeSemantics: true,
        child: Column(
          children: [
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                short,
                maxLines: 1,
                style: context.text.labelSmall?.copyWith(
                  color: labelColor,
                  letterSpacing: 0,
                  fontWeight: current || next
                      ? FontWeight.w700
                      : FontWeight.w500,
                ),
              ),
            ),
            const SizedBox(height: Gap.xs),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                clockText(at),
                style: context.text.bodyMedium?.copyWith(
                  color: next ? palette.accent : colors.onSurface,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ),
            if (marker != null) ...[
              const SizedBox(height: 2),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  marker,
                  key: Key(
                    current ? 'prayer-now-marker' : 'prayer-next-marker',
                  ),
                  style: context.text.labelSmall?.copyWith(
                    color: next ? palette.accent : colors.onSurfaceVariant,
                    letterSpacing: 0,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
