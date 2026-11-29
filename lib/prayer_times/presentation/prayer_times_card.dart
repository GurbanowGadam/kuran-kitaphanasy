import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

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
  });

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
  static const _gold = Color(0xffe8c77a);
  static const _muted = Color(0xffa3abc8);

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

  void _save() {
    unawaited(
      widget.store
          .write(PrayerTimesCard.storeKey, {
            'version': 1,
            'province': provinceId,
            'expanded': expanded,
          })
          .catchError((Object _) {}),
    );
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
              const Padding(
                padding: EdgeInsets.fromLTRB(24, 0, 24, 8),
                child: Text(
                  'Welaýaty saýlaň',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
                ),
              ),
              for (final p in provinces!)
                ListTile(
                  key: Key('prayer-province-${p.id}'),
                  leading: const Icon(Icons.location_on_outlined),
                  title: Text('${p.name} welaýaty'),
                  trailing: p.id == province.id
                      ? const Icon(Icons.check)
                      : null,
                  onTap: () => Navigator.pop(context, p.id),
                ),
              const SizedBox(height: 8),
            ],
          ),
        ),
      ),
    );
    if (picked == null || !mounted) return;
    setState(() => provinceId = picked);
    _save();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const Key('prayer-card'),
      width: double.infinity,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xff2f3b63), Color(0xff1d2443)],
        ),
        border: Border.all(color: Colors.white.withValues(alpha: .06)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: .18),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Material(
        type: MaterialType.transparency,
        child: DefaultTextStyle.merge(
          style: const TextStyle(color: Colors.white),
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
      ),
    );
  }

  // The bundled table loads in milliseconds; a still placeholder of the
  // collapsed height avoids both a spinner flash and a layout jump.
  Widget _loading() => const SizedBox(key: Key('prayer-loading'), height: 80);

  Widget _failure() => Padding(
    key: const Key('prayer-load-error'),
    padding: const EdgeInsets.fromLTRB(20, 16, 12, 16),
    child: Row(
      children: [
        const Expanded(
          child: Text(
            'Namaz wagtlary açylmady.',
            style: TextStyle(fontSize: 14),
          ),
        ),
        TextButton(
          key: const Key('prayer-retry'),
          onPressed: _load,
          style: TextButton.styleFrom(foregroundColor: _gold),
          child: const Text('Täzeden synanyş'),
        ),
      ],
    ),
  );

  Widget _content() {
    final wall = turkmenistanNow(widget.now());
    final day = prayerDay(province, wall);
    final left = minutesUntil(wall, day.next.at);
    final header = InkWell(
      key: const Key('prayer-toggle'),
      borderRadius: BorderRadius.circular(24),
      onTap: () {
        setState(() => expanded = !expanded);
        _save();
      },
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 16, 14, 16),
        child: Row(
          children: [
            const Icon(Icons.mosque_outlined, color: _gold, size: 30),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(
                      'INDIKI WAGT',
                      style: TextStyle(
                        color: _gold,
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        letterSpacing: 2,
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
                            style: const TextStyle(
                              fontSize: 19,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          TextSpan(
                            text: '  ${clockText(day.next.at)}',
                            style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w600,
                              color: _muted,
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
            const SizedBox(width: 8),
            Flexible(
              child: Align(
                alignment: Alignment.centerRight,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: _Countdown(minutes: left),
                ),
              ),
            ),
            const SizedBox(width: 4),
            Icon(
              expanded ? Icons.keyboard_arrow_up : Icons.keyboard_arrow_down,
              color: _muted,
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
          padding: const EdgeInsets.symmetric(horizontal: 18),
          child: Divider(height: 1, color: Colors.white.withValues(alpha: .1)),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(18, 10, 14, 4),
          child: Row(
            children: [
              const Icon(Icons.location_on, color: _gold, size: 22),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  '${province.name} welaýaty',
                  key: const Key('prayer-province'),
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              IconButton.filled(
                key: const Key('prayer-pick-province'),
                tooltip: 'Welaýaty saýla',
                onPressed: _pickProvince,
                style: IconButton.styleFrom(
                  backgroundColor: _gold,
                  foregroundColor: const Color(0xff1d2443),
                ),
                icon: const Icon(Icons.tune),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 18),
          child: Wrap(
            alignment: WrapAlignment.center,
            spacing: 22,
            runSpacing: 4,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.calendar_today_outlined,
                    size: 15,
                    color: _muted,
                  ),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text(
                      dateText(wall),
                      key: const Key('prayer-date'),
                      style: const TextStyle(fontSize: 14, color: _muted),
                    ),
                  ),
                ],
              ),
              if (hijri!.dateOf(wall) case final h?)
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.nightlight_round, size: 15, color: _gold),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        '$h',
                        key: const Key('prayer-hijri'),
                        style: const TextStyle(
                          fontSize: 14,
                          color: _gold,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(10, 14, 10, 18),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final t in PrayerTime.values)
                Expanded(
                  child: _TimeCell(
                    time: t,
                    at: day.times[t.index],
                    current: t == day.current,
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _Countdown extends StatelessWidget {
  const _Countdown({required this.minutes});
  final int minutes;

  @override
  Widget build(BuildContext context) {
    final h = minutes ~/ 60, m = minutes % 60;
    const big = TextStyle(
      color: _PrayerTimesCardState._gold,
      fontSize: 24,
      fontWeight: FontWeight.w700,
    );
    const unit = TextStyle(
      color: _PrayerTimesCardState._gold,
      fontSize: 14,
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
              const TextSpan(text: ' sag ', style: unit),
            ],
            TextSpan(text: '$m', style: big),
            const TextSpan(text: ' min', style: unit),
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
    final color = current
        ? _PrayerTimesCardState._gold
        : _PrayerTimesCardState._muted;
    return Container(
      key: Key('prayer-time-${time.name}'),
      margin: const EdgeInsets.symmetric(horizontal: 1.5),
      padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 2),
      decoration: current
          ? BoxDecoration(
              color: Colors.white.withValues(alpha: .06),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: Colors.white.withValues(alpha: .22)),
            )
          : null,
      child: Semantics(
        container: true,
        selected: current,
        label: '${time.label} ${clockText(at)}',
        excludeSemantics: true,
        child: Column(
          children: [
            Icon(_icons[time], color: color, size: 22),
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
                  style: TextStyle(
                    fontSize: 11,
                    height: 1.15,
                    color: color,
                    fontWeight: current ? FontWeight.w600 : FontWeight.w400,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 4),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                clockText(at),
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: current
                      ? Colors.white
                      : Colors.white.withValues(alpha: .9),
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
