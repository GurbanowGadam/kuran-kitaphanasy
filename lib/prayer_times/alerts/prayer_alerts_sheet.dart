import 'package:flutter/material.dart';

import '../../app/app_ui.dart';
import '../domain/prayer_location.dart';
import '../domain/prayer_place.dart';
import '../domain/prayer_timetable.dart';
import 'prayer_alerts.dart';
import 'prayer_alerts_controller.dart';

/// Icons of the seven times, shared with the prayer card.
const prayerTimeIcons = {
  PrayerTime.imsak: Icons.nights_stay_outlined,
  PrayerTime.ertir: Icons.wb_twilight,
  PrayerTime.gunDogyar: Icons.wb_sunny_outlined,
  PrayerTime.oyle: Icons.light_mode_outlined,
  PrayerTime.ikindi: Icons.brightness_5_outlined,
  PrayerTime.agsam: Icons.brightness_4_outlined,
  PrayerTime.yassy: Icons.bedtime_outlined,
};

/// Lengths of the bundled short sounds (tools/sounds/…).
const _soundLength = {
  AlertSound.ses1: '0:04',
  AlertSound.ses2: '0:04',
  AlertSound.ses3: '0:05',
};

/// List padding that keeps the last lines above the phone's navigation bar
/// (gesture bar or buttons), which a bottom sheet otherwise extends under.
EdgeInsets _listPadding(BuildContext context) => EdgeInsets.fromLTRB(
  Gap.l,
  0,
  Gap.l,
  Gap.xl + MediaQuery.viewPaddingOf(context).bottom,
);

Future<void> showPrayerAlertsSheet(
  BuildContext context,
  PrayerAlerts alerts,
  AlertSoundPreview preview,
) async {
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (context) => FractionallySizedBox(
      heightFactor: .92,
      child: PrayerAlertsPanel(alerts: alerts, preview: preview),
    ),
  );
  await preview.stop();
}

/// The notification settings: a sheet of its own (Sazlamalar) or the
/// second tab of the prayer settings sheet ([title] false).
class PrayerAlertsPanel extends StatefulWidget {
  const PrayerAlertsPanel({
    super.key,
    required this.alerts,
    required this.preview,
    this.title = true,
  });
  final PrayerAlerts alerts;
  final AlertSoundPreview preview;
  final bool title;

  @override
  State<PrayerAlertsPanel> createState() => _AlertsSheetState();
}

class _AlertsSheetState extends State<PrayerAlertsPanel> {
  PrayerPlace? place;

  /// Key of the expanded row: a [PrayerTime.name] or 'juma'.
  String? open;

  @override
  void initState() {
    super.initState();
    _loadPlace();
    // The place may change meanwhile (rescheduling follows it).
    widget.alerts.addListener(_loadPlace);
  }

  @override
  void dispose() {
    widget.alerts.removeListener(_loadPlace);
    super.dispose();
  }

  void _loadPlace() {
    widget.alerts.place().then((p) {
      if (mounted && p?.name != place?.name) setState(() => place = p);
    }, onError: (Object _) {});
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.alerts,
    builder: (context, _) {
      final a = widget.alerts;
      final s = a.settings;
      final place = this.place;
      final wall = place?.wallNow(a.now()) ?? turkmenistanNow(a.now());
      List<DateTime>? times;
      try {
        times = place?.timesOn(wall);
      } catch (_) {}
      final friday = times == null ? null : nextFriday(wall);
      return Column(
        key: const Key('prayer-alerts-sheet'),
        children: [
          if (widget.title)
            SheetTitle(
              'Wagt bildirişleri',
              trailing: IconButton(
                tooltip: 'Ýap',
                onPressed: () => Navigator.pop(context),
                icon: const Icon(Icons.close),
              ),
            ),
          Expanded(
            child: ListView(
              padding: _listPadding(context),
              children: [
                if (!a.allowed)
                  _Banner(
                    key: const Key('alerts-permission'),
                    icon: Icons.notifications_off_outlined,
                    text:
                        'Bildirişlere rugsat ýok, şonuň üçin hiç zat gelmez. '
                        'Rugsat beriň ýa-da telefonyň sazlamalaryndan açyň.',
                    action: 'Rugsat ber',
                    onPressed: a.requestNotifications,
                  )
                else if (!a.exact)
                  _Banner(
                    key: const Key('alerts-exact'),
                    icon: Icons.schedule,
                    text:
                        'Bildirişler birnäçe minut gijä galyp biler. Takyk '
                        'wagtynda gelmegi üçin «Alarmlar we ýatlatmalar» '
                        'rugsadyny beriň.',
                    action: 'Rugsat ber',
                    onPressed: a.requestExact,
                  ),
                if (a.scheduleFailed)
                  _Banner(
                    key: const Key('alerts-failed'),
                    icon: Icons.error_outline,
                    text: 'Bildirişleri goýup bolmady.',
                    action: 'Täzeden synanyş',
                    onPressed: a.reschedule,
                  ),
                const SectionLabel('Bildiriş paneli', first: true),
                AppCard(
                  child: SwitchListTile(
                    key: const Key('alerts-pinned'),
                    secondary: const Icon(Icons.push_pin_outlined),
                    title: const Text('Bildiriş panelinde hemişe görkez'),
                    subtitle: const Text(
                      'Indiki wagt we galan wagt; ses çykarmaýar',
                    ),
                    value: s.pinned,
                    onChanged: (v) => a.update(a.settings.copyWith(pinned: v)),
                  ),
                ),
                const SectionLabel('Namaz wagtlary'),
                AppCard(
                  child: Column(
                    children: [
                      for (final t
                          in place == null
                              ? PrayerTime.values
                              : shownTimes(place)) ...[
                        if (t.index > 0 &&
                            (place == null ||
                                place.separateImsak ||
                                t != PrayerTime.ertir))
                          const Divider(),
                        _row(
                          id: t.name,
                          label: place == null
                              ? t.label
                              : prayerLabel(t, place),
                          icon: prayerTimeIcons[t]!,
                          alert: s.of(t),
                          day: times?[t.index],
                          dayLabel: 'Bu gün',
                          set: (v) => a.update(a.settings.update(t, v)),
                          get: () => a.settings.of(t),
                        ),
                      ],
                    ],
                  ),
                ),
                // Fridays: these alerts replace Öýle's (same time).
                const SectionLabel(jumaLabel),
                AppCard(
                  child: _row(
                    id: 'juma',
                    label: jumaLabel,
                    icon: Icons.mosque_outlined,
                    alert: s.juma,
                    day: friday == null
                        ? null
                        : place?.timesOn(friday)[PrayerTime.oyle.index],
                    dayLabel: friday != null && friday.day == wall.day
                        ? 'Bu gün'
                        : 'Indiki Anna',
                    set: (v) => a.update(a.settings.copyWith(juma: v)),
                    get: () => a.settings.juma,
                  ),
                ),
                const SizedBox(height: Gap.l),
                Text(
                  [
                    if (place != null)
                      place.separateImsak
                          ? 'Wagtlar: ${place.name} (Türkmenistan wagty).'
                          : 'Wagtlar: ${place.name} (ýerli wagt).',
                    'Bildirişler $alertHorizonDays gün öňünden goýulýar we '
                        'programmany açanyňyzda täzelenýär.',
                  ].join(' '),
                  key: const Key('alerts-footer'),
                  style: context.text.bodySmall,
                ),
              ],
            ),
          ),
        ],
      );
    },
  );

  Widget _row({
    required String id,
    required String label,
    required IconData icon,
    required PrayerAlert alert,
    required DateTime? day,
    required String dayLabel,
    required ValueChanged<PrayerAlert> set,
    required PrayerAlert Function() get,
  }) => _AlertRow(
    id: id,
    label: label,
    icon: icon,
    alert: alert,
    day: day,
    dayLabel: dayLabel,
    open: open == id,
    onToggleOpen: () => setState(() => open = open == id ? null : id),
    onChanged: set,
    pickSound: (before) => _pickSound(label, before, get, set),
  );

  Future<void> _pickSound(
    String label,
    bool before,
    PrayerAlert Function() get,
    ValueChanged<PrayerAlert> set,
  ) async {
    void apply(AlertSound picked) {
      final row = get();
      set(
        before
            ? row.copyWith(beforeSound: picked, enabled: true)
            : row.copyWith(atSound: picked, enabled: true),
      );
    }

    final row = get();
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (context) => FractionallySizedBox(
        heightFactor: .85,
        child: _SoundPicker(
          title: '$label – ${before ? 'Wagtyndan öň' : 'Wagt girende'}',
          selected: before ? row.beforeSound : row.atSound,
          preview: widget.preview,
          onSelected: apply,
        ),
      ),
    );
    await widget.preview.stop();
  }
}

class _AlertRow extends StatelessWidget {
  const _AlertRow({
    required this.id,
    required this.label,
    required this.icon,
    required this.alert,
    required this.day,
    required this.dayLabel,
    required this.open,
    required this.onToggleOpen,
    required this.onChanged,
    required this.pickSound,
  });

  /// Key suffix: a [PrayerTime.name] or 'juma'.
  final String id;
  final String label;
  final IconData icon;
  final PrayerAlert alert;

  /// The time shown in the open row ("Bu gün 13:30 · öňünden 13:00").
  final DateTime? day;
  final String dayLabel;
  final bool open;
  final VoidCallback onToggleOpen;
  final ValueChanged<PrayerAlert> onChanged;
  final void Function(bool before) pickSound;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final on = alert.enabled;
    final before = alert.beforeSound != AlertSound.off;
    return Column(
      key: Key('alert-row-$id'),
      children: [
        ListTile(
          onTap: onToggleOpen,
          leading: Icon(
            icon,
            color: on ? colors.primary : colors.onSurfaceVariant,
          ),
          title: Text(label, style: context.text.titleSmall),
          subtitle: Text(alertSummary(alert)),
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              IconButton(
                key: Key('alert-expand-$id'),
                tooltip: open ? 'Ýygna' : 'Sazlamalar',
                onPressed: onToggleOpen,
                icon: Icon(
                  open ? Icons.keyboard_arrow_up : Icons.keyboard_arrow_down,
                ),
              ),
              Switch(
                key: Key('alert-switch-$id'),
                value: on,
                onChanged: (v) => onChanged(alert.copyWith(enabled: v)),
              ),
            ],
          ),
        ),
        if (open) ...[
          const Divider(indent: Gap.l, endIndent: Gap.l),
          if (day case final t?)
            Padding(
              padding: const EdgeInsets.fromLTRB(Gap.l, Gap.s, Gap.l, 0),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  [
                    '$dayLabel ${clockText(t)}',
                    if (before)
                      'öňünden ${clockText(t.subtract(Duration(minutes: alert.beforeMinutes)))}',
                  ].join(' · '),
                  key: Key('alert-today-$id'),
                  style: context.text.bodySmall,
                ),
              ),
            ),
          ListTile(
            key: Key('alert-at-$id'),
            leading: const Icon(Icons.notifications_active_outlined),
            title: const Text('Wagt girende'),
            trailing: _SoundValue(alert.atSound),
            onTap: () => pickSound(false),
          ),
          ListTile(
            key: Key('alert-before-$id'),
            leading: const Icon(Icons.schedule),
            title: const Text('Wagtyndan öň'),
            trailing: _SoundValue(alert.beforeSound),
            onTap: () => pickSound(true),
          ),
          if (before)
            _MinutesRow(
              keyPrefix: 'alert-minutes-$id',
              minutes: alert.beforeMinutes,
              onChanged: (m) => onChanged(alert.copyWith(beforeMinutes: m)),
            ),
          const SizedBox(height: Gap.s),
        ],
      ],
    );
  }
}

class _SoundValue extends StatelessWidget {
  const _SoundValue(this.sound);
  final AlertSound sound;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Text(
        sound.label,
        style: context.text.bodyMedium?.copyWith(
          color: context.colors.onSurfaceVariant,
        ),
      ),
      const Icon(Icons.chevron_right),
    ],
  );
}

/// "Näçe minut öň": − 30 min +
class _MinutesRow extends StatelessWidget {
  const _MinutesRow({
    required this.keyPrefix,
    required this.minutes,
    required this.onChanged,
  });
  final String keyPrefix;
  final int minutes;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(72, 0, Gap.l, Gap.s),
    child: Row(
      children: [
        Expanded(child: Text('Näçe minut öň', style: context.text.bodyLarge)),
        DecoratedBox(
          decoration: BoxDecoration(
            border: Border.all(color: context.palette.cardBorder),
            borderRadius: BorderRadius.circular(Radii.control),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              IconButton(
                key: Key('$keyPrefix-minus'),
                tooltip: '5 minut az',
                onPressed: minutes > minAlertMinutes
                    ? () => onChanged(stepMinutes(minutes, -1))
                    : null,
                icon: const Icon(Icons.remove),
              ),
              SizedBox(
                width: 64,
                child: Text(
                  '$minutes min',
                  key: Key(keyPrefix),
                  textAlign: TextAlign.center,
                  style: context.text.labelLarge,
                ),
              ),
              IconButton(
                key: Key('$keyPrefix-plus'),
                tooltip: '5 minut köp',
                onPressed: minutes < maxAlertMinutes
                    ? () => onChanged(stepMinutes(minutes, 1))
                    : null,
                icon: const Icon(Icons.add),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

class _Banner extends StatelessWidget {
  const _Banner({
    super.key,
    required this.icon,
    required this.text,
    required this.action,
    required this.onPressed,
  });
  final IconData icon;
  final String text, action;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: Gap.m),
    child: Material(
      color: context.colors.secondaryContainer,
      borderRadius: BorderRadius.circular(Radii.card),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(Gap.l, Gap.m, Gap.s, Gap.s),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(icon, color: context.colors.onSecondaryContainer),
                const SizedBox(width: Gap.m),
                Expanded(
                  child: Text(
                    text,
                    style: context.text.bodyMedium?.copyWith(
                      color: context.colors.onSecondaryContainer,
                    ),
                  ),
                ),
              ],
            ),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(onPressed: onPressed, child: Text(action)),
            ),
          ],
        ),
      ),
    ),
  );
}

class _SoundPicker extends StatefulWidget {
  const _SoundPicker({
    required this.title,
    required this.selected,
    required this.preview,
    required this.onSelected,
  });
  final String title;
  final AlertSound selected;
  final AlertSoundPreview preview;

  /// Applied at once; the sheet stays open so sounds can be compared.
  final ValueChanged<AlertSound> onSelected;

  @override
  State<_SoundPicker> createState() => _SoundPickerState();
}

class _SoundPickerState extends State<_SoundPicker> {
  late AlertSound selectedSound = widget.selected;

  @override
  Widget build(BuildContext context) {
    Widget option(AlertSound s) {
      final selected = s == selectedSound;
      return ListTile(
        key: Key('sound-${s.name}'),
        selected: selected,
        onTap: () {
          setState(() => selectedSound = s);
          widget.onSelected(s);
          if (s.file != null) {
            widget.preview.play(s);
          } else {
            widget.preview.stop();
          }
        },
        leading: Icon(
          selected ? Icons.check_circle : Icons.radio_button_unchecked,
          color: selected ? context.colors.primary : null,
        ),
        title: Text(s.label),
        subtitle: Text(s.description ?? _soundLength[s] ?? ''),
        trailing: s.file == null
            ? null
            : IconButton.filledTonal(
                key: Key('sound-play-${s.name}'),
                tooltip: 'Diňle',
                onPressed: () => widget.preview.play(s),
                icon: const Icon(Icons.play_arrow),
              ),
      );
    }

    Widget group(List<AlertSound> sounds) => AppCard(
      child: Column(
        children: [
          for (final (i, s) in sounds.indexed) ...[
            if (i > 0) const Divider(indent: 56),
            option(s),
          ],
        ],
      ),
    );

    return Column(
      key: const Key('sound-picker'),
      children: [
        SheetTitle(
          widget.title,
          trailing: IconButton(
            tooltip: 'Ýap',
            onPressed: () => Navigator.pop(context),
            icon: const Icon(Icons.close),
          ),
        ),
        Expanded(
          child: ListView(
            padding: _listPadding(context),
            children: [
              const SectionLabel('Esasy', first: true),
              group(const [
                AlertSound.off,
                AlertSound.silent,
                AlertSound.system,
              ]),
              const SectionLabel('Gysga sesler'),
              group(AlertSound.short),
            ],
          ),
        ),
      ],
    );
  }
}
