import 'dart:async';

import 'package:flutter/material.dart';

import '../../app/app_ui.dart';
import '../domain/prayer_location.dart';
import '../domain/prayer_place.dart';
import '../domain/prayer_timetable.dart';
import '../domain/world_cities.dart';
import '../location/device_location.dart';
import '../location/prayer_location_controller.dart';

/// The prayer card's one settings button (owner 2026-12-23): the place
/// ("Häzirki ýerim", calculation, country then province/city) and,
/// when given, the notifications.
Future<void> showPrayerSettingsSheet(
  BuildContext context, {
  required PrayerLocation location,
  required List<PrayerProvince> provinces,
  WidgetBuilder? alertsPanel,
}) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  showDragHandle: true,
  builder: (context) => FractionallySizedBox(
    heightFactor: .92,
    child: _SettingsSheet(
      location: location,
      provinces: provinces,
      alertsPanel: alertsPanel,
    ),
  ),
);

class _SettingsSheet extends StatefulWidget {
  const _SettingsSheet({
    required this.location,
    required this.provinces,
    required this.alertsPanel,
  });
  final PrayerLocation location;
  final List<PrayerProvince> provinces;
  final WidgetBuilder? alertsPanel;

  @override
  State<_SettingsSheet> createState() => _SettingsSheetState();
}

class _SettingsSheetState extends State<_SettingsSheet> {
  bool alerts = false;

  @override
  Widget build(BuildContext context) {
    final panel = widget.alertsPanel;
    return Column(
      key: const Key('prayer-province-sheet'),
      children: [
        SheetTitle(
          'Namaz wagtlary',
          trailing: IconButton(
            tooltip: 'Ýap',
            onPressed: () => Navigator.pop(context),
            icon: const Icon(Icons.close),
          ),
        ),
        if (panel != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(Gap.l, 0, Gap.l, Gap.s),
            child: SizedBox(
              width: double.infinity,
              child: SegmentedButton<bool>(
                key: const Key('prayer-settings-tabs'),
                showSelectedIcon: false,
                segments: const [
                  ButtonSegment(
                    value: false,
                    icon: Icon(
                      Icons.location_on_outlined,
                      key: Key('tab-place'),
                    ),
                    label: Text('Ýerleşýän ýeri'),
                  ),
                  ButtonSegment(
                    value: true,
                    icon: Icon(
                      Icons.notifications_outlined,
                      key: Key('tab-alerts'),
                    ),
                    label: Text('Bildirişler'),
                  ),
                ],
                selected: {alerts},
                onSelectionChanged: (v) => setState(() => alerts = v.first),
              ),
            ),
          ),
        Expanded(
          child: alerts && panel != null
              ? panel(context)
              : _PlacePanel(
                  location: widget.location,
                  provinces: widget.provinces,
                ),
        ),
      ],
    );
  }
}

class _PlacePanel extends StatefulWidget {
  const _PlacePanel({required this.location, required this.provinces});
  final PrayerLocation location;
  final List<PrayerProvince> provinces;

  @override
  State<_PlacePanel> createState() => _PlacePanelState();
}

class _PlacePanelState extends State<_PlacePanel> {
  final query = TextEditingController();
  final countryQuery = TextEditingController();
  late Future<WorldCities> cities = widget.location.cities();

  /// The country being browsed: the chosen place's, until another is picked.
  /// Picking a country changes nothing; only a province or city does.
  late String country = _countryOf(widget.location.settings);
  String? countryName;
  bool pickingCountry = false;

  static String _countryOf(PrayerLocationSettings s) =>
      s.kind == PlaceKind.province ? 'TM' : (s.city?.country ?? 'TM');

  @override
  void initState() {
    super.initState();
    // Whatever went wrong last time is not this visit's news.
    widget.location.failure = null;
    final s = widget.location.settings;
    if (s.kind != PlaceKind.province) countryName = s.city?.countryName;
  }

  @override
  void dispose() {
    query.dispose();
    countryQuery.dispose();
    super.dispose();
  }

  PrayerLocation get location => widget.location;

  Future<void> _chosen(Future<void> change) async {
    await change;
    if (mounted) Navigator.pop(context);
  }

  EdgeInsets _padding(BuildContext context) => EdgeInsets.fromLTRB(
    Gap.l,
    0,
    Gap.l,
    Gap.xl +
        MediaQuery.viewPaddingOf(context).bottom +
        MediaQuery.viewInsetsOf(context).bottom,
  );

  Widget _check(BuildContext context, bool on) => on
      ? Icon(Icons.check, color: context.colors.primary)
      : const SizedBox.shrink();

  Widget _search(
    TextEditingController c, {
    required Key key,
    required String hint,
  }) => TextField(
    key: key,
    controller: c,
    textInputAction: TextInputAction.search,
    decoration: InputDecoration(
      hintText: hint,
      prefixIcon: const Icon(Icons.search),
      suffixIcon: c.text.isEmpty
          ? null
          : IconButton(
              tooltip: 'Arassala',
              onPressed: () => setState(c.clear),
              icon: const Icon(Icons.close),
            ),
    ),
    onChanged: (_) => setState(() {}),
  );

  Widget _citiesState(AsyncSnapshot<WorldCities> snap) => snap.hasError
      ? Row(
          key: const Key('prayer-cities-error'),
          children: [
            const Expanded(child: Text('Şäherleriň sanawy açylmady.')),
            TextButton(
              onPressed: () =>
                  setState(() => cities = widget.location.cities()),
              child: const Text('Täzeden synanyş'),
            ),
          ],
        )
      // Still text, no spinner: the list opens in a moment and the provinces
      // above it work meanwhile.
      : const Padding(
          key: Key('prayer-cities-loading'),
          padding: EdgeInsets.all(Gap.l),
          child: Text('Şäherler ýüklenýär…'),
        );

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: location,
    builder: (context, _) => FutureBuilder<WorldCities>(
      future: cities,
      builder: (context, snap) =>
          pickingCountry ? _countries(context, snap) : _place(context, snap),
    ),
  );

  Widget _place(BuildContext context, AsyncSnapshot<WorldCities> snap) {
    final s = location.settings;
    final place = resolvePrayerPlaceOrNull(s, widget.provinces);
    final calculated = place is CalculatedPlace;
    final tm = country == 'TM';
    final all = snap.data;
    final List<WorldCity> found = all == null
        ? const []
        : query.text.trim().isEmpty
        ? all.inCountry(country)
        : all.search(query.text, country: country, limit: 200);
    final provinceNames = {for (final p in widget.provinces) p.id: p.name};
    return CustomScrollView(
      key: const Key('prayer-place-list'),
      slivers: [
        SliverPadding(
          padding: _padding(context).copyWith(bottom: 0),
          sliver: SliverList.list(
            children: [
              AppCard(
                child: ListTile(
                  key: const Key('prayer-place-gps'),
                  leading: location.locating
                      ? const SizedBox.square(
                          dimension: IconSizes.medium,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.my_location),
                  title: const Text('Häzirki ýerim'),
                  subtitle: Text(
                    s.kind == PlaceKind.gps && s.city != null
                        ? s.city!.label
                        : 'Telefonyň ýerleşişi boýunça (takmynan)',
                  ),
                  trailing: s.kind == PlaceKind.gps
                      ? _check(context, true)
                      : null,
                  onTap: location.locating
                      ? null
                      : () async {
                          if (await location.useDeviceLocation() && mounted) {
                            Navigator.pop(this.context);
                          }
                        },
                ),
              ),
              if (location.failure case final f?)
                Padding(
                  padding: const EdgeInsets.only(top: Gap.s),
                  child: Row(
                    key: const Key('prayer-location-error'),
                    children: [
                      Icon(Icons.error_outline, color: context.colors.error),
                      const SizedBox(width: Gap.s),
                      Expanded(child: Text(locationFailureText(f))),
                      if (f == LocationFailure.denied)
                        TextButton(
                          key: const Key('prayer-location-settings'),
                          onPressed: location.device.openSettings,
                          child: const Text('Sazlamalar'),
                        ),
                    ],
                  ),
                ),
              if (calculated) ...[
                const SectionLabel('Hasaplama'),
                AppCard(
                  child: Column(
                    children: [
                      ListTile(
                        key: const Key('prayer-method'),
                        leading: const Icon(Icons.calculate_outlined),
                        title: const Text('Hasaplama usuly'),
                        subtitle: Text(
                          s.method == null
                              ? 'Ýurda görä: ${place.method.label}'
                              : place.method.label,
                        ),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () => _pickMethod(place),
                      ),
                      const Divider(),
                      ListTile(
                        key: const Key('prayer-asr'),
                        leading: const Icon(Icons.brightness_5_outlined),
                        title: const Text('Ikindi wagty'),
                        subtitle: Text(
                          s.asr == AsrRule.auto
                              ? 'Usula görä: ${place.asr.effective(place.method).label}'
                              : '${s.asr.label} · ${s.asr.detail}',
                        ),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: _pickAsr,
                      ),
                    ],
                  ),
                ),
              ],
              const SectionLabel('Ýurt'),
              AppCard(
                child: ListTile(
                  key: const Key('prayer-country'),
                  leading: const Icon(Icons.public),
                  title: Text(tm ? 'Türkmenistan' : (countryName ?? country)),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => setState(() {
                    countryQuery.clear();
                    pickingCountry = true;
                  }),
                ),
              ),
              if (tm) ...[
                const SectionLabel('Welaýatlar'),
                AppCard(
                  child: Column(
                    children: [
                      for (final p in widget.provinces)
                        ListTile(
                          key: Key('prayer-province-${p.id}'),
                          leading: const Icon(Icons.location_on_outlined),
                          title: Text(p.name),
                          trailing:
                              s.kind == PlaceKind.province && p.id == s.province
                              ? _check(context, true)
                              : null,
                          onTap: () => _chosen(location.chooseProvince(p.id)),
                        ),
                    ],
                  ),
                ),
              ],
              const SectionLabel('Şäherler'),
              _search(
                query,
                key: const Key('prayer-city-search'),
                hint: 'Şäheriň adyny ýazyň',
              ),
              const SizedBox(height: Gap.s),
              if (all == null) _citiesState(snap),
              if (all != null && found.isEmpty)
                const Padding(
                  key: Key('prayer-cities-empty'),
                  padding: EdgeInsets.all(Gap.l),
                  child: Text('Şeýle şäher tapylmady.'),
                ),
            ],
          ),
        ),
        SliverPadding(
          padding: _padding(context).copyWith(top: 0),
          sliver: SliverList.builder(
            itemCount: found.length,
            itemBuilder: (context, i) {
              final c = found[i];
              final detail = tm ? (provinceNames[c.province] ?? '') : c.region;
              return ListTile(
                key: Key('prayer-city-${c.id}'),
                leading: const Icon(Icons.location_city_outlined),
                title: Text(c.name),
                subtitle: detail.isEmpty ? null : Text(detail),
                trailing: s.kind != PlaceKind.province && s.city?.id == c.id
                    ? _check(context, true)
                    : null,
                onTap: () => _chosen(location.chooseCity(c)),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _countries(BuildContext context, AsyncSnapshot<WorldCities> snap) {
    final all = snap.data;
    final found = all?.searchCountries(countryQuery.text) ?? const [];
    return CustomScrollView(
      key: const Key('prayer-country-list'),
      slivers: [
        SliverPadding(
          padding: _padding(context).copyWith(bottom: 0),
          sliver: SliverList.list(
            children: [
              Row(
                children: [
                  IconButton(
                    key: const Key('prayer-country-back'),
                    tooltip: 'Yza',
                    onPressed: () => setState(() => pickingCountry = false),
                    icon: const Icon(Icons.arrow_back),
                  ),
                  const SizedBox(width: Gap.s),
                  Text('Ýurdy saýlaň', style: context.text.titleMedium),
                ],
              ),
              const SizedBox(height: Gap.s),
              _search(
                countryQuery,
                key: const Key('prayer-country-search'),
                hint: 'Ýurduň adyny ýazyň',
              ),
              const SizedBox(height: Gap.s),
              if (all == null) _citiesState(snap),
            ],
          ),
        ),
        SliverPadding(
          padding: _padding(context).copyWith(top: 0),
          sliver: SliverList.builder(
            itemCount: found.length,
            itemBuilder: (context, i) {
              final c = found[i];
              return ListTile(
                key: Key('prayer-country-${c.code}'),
                title: Text(c.name),
                trailing: c.code == country ? _check(context, true) : null,
                onTap: () => setState(() {
                  country = c.code;
                  countryName = c.name;
                  query.clear();
                  pickingCountry = false;
                }),
              );
            },
          ),
        ),
      ],
    );
  }

  Future<void> _pickMethod(CalculatedPlace place) async {
    final s = location.settings;
    final auto = methodForCountry(s.city?.country ?? '');
    final picked = await showModalBottomSheet<PrayerMethod? Function()>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (context) => FractionallySizedBox(
        heightFactor: .85,
        child: Column(
          key: const Key('prayer-method-sheet'),
          children: [
            const SheetTitle('Hasaplama usuly'),
            Expanded(
              child: ListView(
                children: [
                  _choice(
                    context,
                    key: 'prayer-method-auto',
                    title: 'Ýurda görä',
                    subtitle: auto.label,
                    selected: s.method == null,
                    value: () => null,
                  ),
                  const Divider(),
                  for (final m in PrayerMethod.values)
                    _choice(
                      context,
                      key: 'prayer-method-${m.name}',
                      title: m.label,
                      subtitle: m.detail,
                      selected: s.method == m,
                      value: () => m,
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
    if (picked != null) unawaited(location.setMethod(picked()));
  }

  Future<void> _pickAsr() async {
    final s = location.settings;
    final picked = await showModalBottomSheet<AsrRule>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: Column(
          key: const Key('prayer-asr-sheet'),
          mainAxisSize: MainAxisSize.min,
          children: [
            const SheetTitle('Ikindi wagty'),
            for (final r in AsrRule.values)
              _choice(
                context,
                key: 'prayer-asr-${r.name}',
                title: r.label,
                subtitle: r.detail,
                selected: s.asr == r,
                value: r,
              ),
            const SizedBox(height: Gap.s),
          ],
        ),
      ),
    );
    if (picked != null) unawaited(location.setAsr(picked));
  }

  Widget _choice<T>(
    BuildContext context, {
    required String key,
    required String title,
    required String subtitle,
    required bool selected,
    required T value,
  }) => ListTile(
    key: Key(key),
    title: Text(title),
    subtitle: Text(subtitle),
    trailing: selected
        ? Icon(Icons.check, color: context.colors.primary)
        : null,
    onTap: () => Navigator.pop(context, value),
  );
}

/// The place for display in settings; null when it cannot be made.
PrayerPlace? resolvePrayerPlaceOrNull(
  PrayerLocationSettings s,
  List<PrayerProvince> provinces,
) {
  try {
    return resolvePrayerPlace(s, provinces);
  } catch (_) {
    return null;
  }
}
