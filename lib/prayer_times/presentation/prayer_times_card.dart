import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../app/app_ui.dart';
import '../../reader/settings/reader_preferences.dart';
import '../domain/hijri_calendar.dart';
import '../domain/prayer_timetable.dart';

const prayerTimetableAsset = 'assets/namaz_wagtlary/wagtlar.json';
const hijriCalendarAsset = 'assets/namaz_wagtlary/hijri_umalqura.json';

Future<List<PrayerProvince>> loadBundledPrayerTimetable() async =>
    parsePrayerTimetable(
      jsonDecode(await rootBundle.loadString(prayerTimetableAsset)),
    );

Future<HijriCalendar> loadBundledHijriCalendar() async => parseHijriCalendar(
  jsonDecode(await rootBundle.loadString(hijriCalendarAsset)),
);

/// Collapsible "next prayer time" card shown at the top of Kitaphana.
class PrayerTimesCard extends StatefulWidget {
  const PrayerTimesCard({
    super.key,
    required this.store,
    this.load = loadBundledPrayerTimetable,
    this.loadHijri = loadBundledHijriCalendar,
    this.now = DateTime.now,
    this.openAlerts,
    this.onProvinceChanged,
  });

  /// Opens the notification settings (bell button); hidden when null.
  final void Function(BuildContext context)? openAlerts;

  /// Notifications follow the chosen province.
  final VoidCallback? onProvinceChanged;

  /// Keeps `{version, province, expanded}` under [storeKey].
  final ReaderStore store;
  final Future<List<PrayerProvince>> Function() load;
  final Future<HijriCalendar> Function() loadHijri;
  final DateTime Function() now;

  static const storeKey = '_namaz_wagtlary';

  @override
  State<PrayerTimesCard> createState() => _PrayerTimesCardState();
}

class _PrayerTimesCardState extends State<PrayerTimesCard> {
  List<PrayerProvince>? provinces;
  HijriCalendar? hijri;
  bool failed = false, expanded = false;
  String provinceId = 'ag';
  Timer? ticker;

  @override
  void initState() {
    super.initState();
    unawaited(_restore());
    unawaited(_load());
    // Minute resolution is enough; a short period keeps the countdown honest
    // after the app returns from the background.
    ticker = Timer.periodic(const Duration(seconds: 20), (_) {
      if (mounted && provinces != null) setState(() {});
    });
  }

  @override
  void dispose() {
    ticker?.cancel();
    super.dispose();
  }

  Future<void> _restore() async {
    try {
      final saved = await widget.store.read(PrayerTimesCard.storeKey);
      if (!mounted || saved?['version'] != 1) return;
      setState(() {
        if (saved!['province'] is String) {
          provinceId = saved['province'] as String;
        }
        if (saved['expanded'] is bool) expanded = saved['expanded'] as bool;
      });
    } catch (_) {
      // A preference read failure only means the defaults are shown.
    }
  }

  Future<void> _save() => widget.store
      .write(PrayerTimesCard.storeKey, {
        'version': 1,
        'province': provinceId,
        'expanded': expanded,
      })
      .catchError((Object _) {});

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

  PrayerProvince get province => provinces!.firstWhere(
    (p) => p.id == provinceId,
    orElse: () => provinces!.first,
  );

  Future<void> _pickProvince() async {
    final picked = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (context) => SafeArea(
        child: SingleChildScrollView(
          child: Column(
            key: const Key('prayer-province-sheet'),
            mainAxisSize: MainAxisSize.min,
            children: [
              const SheetTitle('Welaýaty saýlaň'),
              for (final p in provinces!)
                ListTile(
                  key: Key('prayer-province-${p.id}'),
                  leading: const Icon(Icons.location_on_outlined),
                  title: Text(p.name),
                  trailing: p.id == province.id
                      ? Icon(Icons.check, color: context.colors.primary)
                      : null,
                  onTap: () => Navigator.pop(context, p.id),
                ),
              const SizedBox(height: Gap.s),
            ],
          ),
        ),
      ),
    );
    if (picked == null || !mounted) return;
    setState(() => provinceId = picked);
    // The alerts read the province from the store: save first.
    await _save();
    widget.onProvinceChanged?.call();
  }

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
        child: failed
            ? _failure()
            : provinces == null
            ? _loading()
            : _content(),
      ),
    ),
  );

  // The bundled table loads in milliseconds; a still placeholder of the
  // collapsed height avoids both a spinner flash and a layout jump.
  Widget _loading() => const SizedBox(key: Key('prayer-loading'), height: 64);

  Widget _failure() => Padding(
    key: const Key('prayer-load-error'),
    padding: const EdgeInsets.fromLTRB(Gap.l, Gap.l, Gap.m, Gap.l),
    child: Row(
      children: [
        Expanded(
          child: Text(
            'Namaz wagtlary açylmady.',
            style: context.text.bodyMedium?.copyWith(
              color: context.colors.onSurface,
            ),
          ),
        ),
        TextButton(
          key: const Key('prayer-retry'),
          onPressed: _load,
          style: TextButton.styleFrom(foregroundColor: context.palette.accent),
          child: const Text('Täzeden synanyş'),
        ),
      ],
    ),
  );

  Widget _content() {
    final palette = context.palette;
    final text = context.text;
    final wall = turkmenistanNow(widget.now());
    final day = prayerDay(province, wall);
    final left = minutesUntil(wall, day.next.at);
    final header = InkWell(
      key: const Key('prayer-toggle'),
      borderRadius: BorderRadius.circular(Radii.card),
      onTap: () {
        setState(() => expanded = !expanded);
        unawaited(_save());
      },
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
                            text: day.next.time.label,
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
                Icons.location_on,
                color: palette.accent,
                size: IconSizes.medium,
              ),
              const SizedBox(width: Gap.s),
              Expanded(
                child: Text(
                  province.name,
                  key: const Key('prayer-province'),
                  style: text.titleSmall?.copyWith(
                    color: context.colors.onSurface,
                  ),
                ),
              ),
              if (widget.openAlerts case final open?)
                IconButton(
                  key: const Key('prayer-alerts'),
                  tooltip: 'Wagt bildirişleri',
                  onPressed: () => open(context),
                  icon: Icon(
                    Icons.notifications_outlined,
                    color: palette.accent,
                    size: IconSizes.medium,
                  ),
                ),
              IconButton.filled(
                key: const Key('prayer-pick-province'),
                tooltip: 'Welaýaty saýla',
                onPressed: _pickProvince,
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
          padding: const EdgeInsets.fromLTRB(Gap.s, Gap.m, Gap.s, Gap.l),
          // Thin separators keep neighbouring times visibly apart.
          child: IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final t in PrayerTime.values) ...[
                  if (t.index > 0)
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
                      at: day.times[t.index],
                      current: t == day.current,
                    ),
                  ),
                ],
              ],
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
    required this.at,
    required this.current,
  });
  final PrayerTime time;
  final DateTime at;
  final bool current;

  static const _icons = {
    PrayerTime.imsak: Icons.nights_stay_outlined,
    PrayerTime.ertir: Icons.wb_twilight,
    PrayerTime.gunDogyar: Icons.wb_sunny_outlined,
    PrayerTime.oyle: Icons.light_mode_outlined,
    PrayerTime.ikindi: Icons.brightness_5_outlined,
    PrayerTime.agsam: Icons.brightness_4_outlined,
    PrayerTime.yassy: Icons.bedtime_outlined,
  };

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final color = current ? palette.accent : context.colors.onSurfaceVariant;
    return Container(
      key: Key('prayer-time-${time.name}'),
      margin: const EdgeInsets.symmetric(horizontal: 2),
      padding: const EdgeInsets.symmetric(vertical: Gap.s, horizontal: Gap.xs),
      decoration: current
          ? BoxDecoration(
              color: context.colors.onSurface.withValues(alpha: .08),
              borderRadius: BorderRadius.circular(Radii.control),
              border: Border.all(color: palette.accent.withValues(alpha: .55)),
            )
          : null,
      child: Semantics(
        container: true,
        selected: current,
        label: '${time.label} ${clockText(at)}',
        excludeSemantics: true,
        child: Column(
          children: [
            Icon(_icons[time], color: color, size: IconSizes.medium),
            const SizedBox(height: 6),
            SizedBox(
              height: 30,
              // Break only between words ("Gün / dogýar"), never inside one;
              // shrink when a word is still wider than the cell.
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  time.label.replaceAll(' ', '\n'),
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  style: context.text.labelSmall?.copyWith(
                    color: color,
                    height: 1.15,
                    letterSpacing: 0,
                    fontWeight: current ? FontWeight.w700 : FontWeight.w500,
                  ),
                ),
              ),
            ),
            const SizedBox(height: Gap.xs),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                clockText(at),
                style: context.text.bodyMedium?.copyWith(
                  color: context.colors.onSurface,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
