import 'package:flutter/material.dart';

import '../../app/app_ui.dart';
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
  AlertSound.ses1: '0:02',
  AlertSound.ses2: '0:03',
  AlertSound.ses3: '0:02',
  AlertSound.ses4: '0:02',
  AlertSound.ses5: '0:04',
};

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
      child: _AlertsSheet(alerts: alerts, preview: preview),
    ),
  );
  await preview.stop();
}

class _AlertsSheet extends StatefulWidget {
  const _AlertsSheet({required this.alerts, required this.preview});
  final PrayerAlerts alerts;
  final AlertSoundPreview preview;

  @override
  State<_AlertsSheet> createState() => _AlertsSheetState();
}

class _AlertsSheetState extends State<_AlertsSheet> {
  PrayerProvince? province;
  PrayerTime? open;

  @override
  void initState() {
    super.initState();
    widget.alerts.province().then((p) {
      if (mounted) setState(() => province = p);
    }, onError: (Object _) {});
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.alerts,
    builder: (context, _) {
      final a = widget.alerts;
      final s = a.settings;
      final wall = turkmenistanNow(a.now());
      final times = province?.timesOn(wall);
      return Column(
        key: const Key('prayer-alerts-sheet'),
        children: [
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
              padding: const EdgeInsets.fromLTRB(Gap.l, 0, Gap.l, Gap.xl),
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
                const SectionLabel('Namaz wagtlary', first: true),
                AppCard(
                  child: Column(
                    children: [
                      for (final t in PrayerTime.values) ...[
                        if (t.index > 0) const Divider(),
                        _AlertRow(
                          time: t,
                          alert: s.of(t),
                          today: times?[t.index],
                          open: open == t,
                          onToggleOpen: () =>
                              setState(() => open = open == t ? null : t),
                          onChanged: (v) => a.update(s.update(t, v)),
                          pickSound: (before) => _pickSound(t, before),
                        ),
                      ],
                    ],
                  ),
                ),
                const SectionLabel('Anna namazy'),
                AppCard(
                  child: Column(
                    children: [
                      SwitchListTile(
                        key: const Key('friday-skip'),
                        secondary: const Icon(Icons.do_not_disturb_on_outlined),
                        title: const Text('Anna namazynda ses bolmasyn'),
                        subtitle: const Text(
                          'Anna güni öýle wagtynyň bildirişleri gelmeýär',
                        ),
                        value: s.fridaySkipNoon,
                        onChanged: (v) =>
                            a.update(s.copyWith(fridaySkipNoon: v)),
                      ),
                      const Divider(indent: 56),
                      SwitchListTile(
                        key: const Key('friday-reminder'),
                        secondary: const Icon(Icons.mosque_outlined),
                        title: const Text('Anna namazyna ýatlatma'),
                        subtitle: Text('Öýleden ${s.fridayMinutes} minut öň'),
                        value: s.fridayReminder,
                        onChanged: (v) =>
                            a.update(s.copyWith(fridayReminder: v)),
                      ),
                      if (s.fridayReminder)
                        _MinutesRow(
                          keyPrefix: 'friday-minutes',
                          minutes: s.fridayMinutes,
                          onChanged: (m) =>
                              a.update(s.copyWith(fridayMinutes: m)),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: Gap.l),
                Text(
                  [
                    if (province != null)
                      'Wagtlar: ${province!.name} (Türkmenistan wagty).',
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

  Future<void> _pickSound(PrayerTime t, bool before) async {
    final a = widget.alerts;
    void apply(AlertSound picked) {
      final s = a.settings;
      final row = s.of(t);
      a.update(
        s.update(
          t,
          before
              ? row.copyWith(beforeSound: picked, enabled: true)
              : row.copyWith(atSound: picked, enabled: true),
        ),
      );
    }

    final row = a.settings.of(t);
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (context) => FractionallySizedBox(
        heightFactor: .85,
        child: _SoundPicker(
          title: '${t.label} – ${before ? 'Wagtyndan öň' : 'Wagt girende'}',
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
    required this.time,
    required this.alert,
    required this.today,
    required this.open,
    required this.onToggleOpen,
    required this.onChanged,
    required this.pickSound,
  });
  final PrayerTime time;
  final PrayerAlert alert;
  final DateTime? today;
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
      key: Key('alert-row-${time.name}'),
      children: [
        ListTile(
          onTap: onToggleOpen,
          leading: Icon(
            prayerTimeIcons[time],
            color: on ? colors.primary : colors.onSurfaceVariant,
          ),
          title: Text(time.label, style: context.text.titleSmall),
          subtitle: Text(alertSummary(alert)),
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              IconButton(
                key: Key('alert-expand-${time.name}'),
                tooltip: open ? 'Ýygna' : 'Sazlamalar',
                onPressed: onToggleOpen,
                icon: Icon(
                  open ? Icons.keyboard_arrow_up : Icons.keyboard_arrow_down,
                ),
              ),
              Switch(
                key: Key('alert-switch-${time.name}'),
                value: on,
                onChanged: (v) => onChanged(alert.copyWith(enabled: v)),
              ),
            ],
          ),
        ),
        if (open) ...[
          const Divider(indent: Gap.l, endIndent: Gap.l),
          if (today case final t?)
            Padding(
              padding: const EdgeInsets.fromLTRB(Gap.l, Gap.s, Gap.l, 0),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  [
                    'Bu gün ${clockText(t)}',
                    if (before)
                      'öňünden ${clockText(t.subtract(Duration(minutes: alert.beforeMinutes)))}',
                  ].join(' · '),
                  key: Key('alert-today-${time.name}'),
                  style: context.text.bodySmall,
                ),
              ),
            ),
          ListTile(
            key: Key('alert-at-${time.name}'),
            leading: const Icon(Icons.notifications_active_outlined),
            title: const Text('Wagt girende'),
            trailing: _SoundValue(alert.atSound),
            onTap: () => pickSound(false),
          ),
          ListTile(
            key: Key('alert-before-${time.name}'),
            leading: const Icon(Icons.schedule),
            title: const Text('Wagtyndan öň'),
            trailing: _SoundValue(alert.beforeSound),
            onTap: () => pickSound(true),
          ),
          if (before)
            _MinutesRow(
              keyPrefix: 'alert-minutes-${time.name}',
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
            padding: const EdgeInsets.fromLTRB(Gap.l, 0, Gap.l, Gap.xl),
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
