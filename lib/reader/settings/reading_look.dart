import 'package:flutter/material.dart';

import '../../app/app_theme.dart';

/// Reading colours shared by every reader (Kurany Kerim and shelf books), so
/// both settings sheets offer the same names, order and colours.
enum ReadingLook {
  /// No choice made yet (or an older "Programma" save): follows the app-wide
  /// "Garaňky görnüş" switch. No longer offered as a chip; the picker shows
  /// it as the matching Ýagty/Garaňky (see [resolve]).
  app,
  light,
  sepia,
  dark;

  /// Türkmen label. "Ýagty/Garaňky" is the light/dark pair also used by the
  /// app-wide switch; "Krem" names the paper colour.
  String get label => switch (this) {
    ReadingLook.app => 'Programma',
    ReadingLook.light => 'Ýagty',
    ReadingLook.sepia => 'Krem',
    ReadingLook.dark => 'Garaňky',
  };

  /// Looks offered in every reader's settings, in order.
  static const choices = [light, sepia, dark];

  /// The concrete look matching the app-wide light/dark theme.
  static ReadingLook forApp(Brightness app) =>
      app == Brightness.dark ? dark : light;

  /// [look], with [app] replaced by the look matching the app theme.
  static ReadingLook resolve(ReadingLook look, Brightness app) =>
      look == ReadingLook.app ? forApp(app) : look;

  static ReadingLook? parse(Object? name) {
    for (final look in values) {
      if (look.name == name) return look;
    }
    return null;
  }
}

const _seed = Color(0xff18685f);

/// Page and text colours of each fixed look. Light and dark match the app.
({Color surface, Color? onSurface, Brightness brightness})? _palette(
  ReadingLook look,
) => switch (look) {
  ReadingLook.app => null,
  ReadingLook.light => (
    surface: const Color(0xfffaf7ef),
    onSurface: null,
    brightness: Brightness.light,
  ),
  ReadingLook.sepia => (
    surface: const Color(0xfff3e7cf),
    onSurface: const Color(0xff3b2e1f),
    brightness: Brightness.light,
  ),
  ReadingLook.dark => (
    surface: const Color(0xff142320),
    onSurface: null,
    brightness: Brightness.dark,
  ),
};

/// Theme for [look]; [ReadingLook.app] keeps [inherited].
ThemeData readingTheme(ThemeData inherited, ReadingLook look) {
  final palette = _palette(look);
  if (palette == null) return inherited;
  var scheme = ColorScheme.fromSeed(
    seedColor: _seed,
    brightness: palette.brightness,
    surface: palette.surface,
    onSurface: palette.onSurface,
  );
  if (look == ReadingLook.sepia) {
    // Menus, sheets and bars use the container tones, not `surface`; the
    // seed alone would make them greenish white on cream pages.
    scheme = scheme.copyWith(
      surfaceContainerLowest: const Color(0xfffaf3e4),
      surfaceContainerLow: const Color(0xfff6ecd8),
      surfaceContainer: const Color(0xffefe2c6),
      surfaceContainerHigh: const Color(0xffe9dabb),
      surfaceContainerHighest: const Color(0xffe2d1af),
      surfaceBright: const Color(0xfffaf3e4),
      surfaceDim: const Color(0xffe2d3b3),
      onSurfaceVariant: const Color(0xff5e4e3a),
      outline: const Color(0xff8f7c62),
      outlineVariant: const Color(0xffd6c6a6),
    );
  }
  final base = scheme.brightness == Brightness.dark
      ? AppPalette.dark
      : AppPalette.light;
  return themeFromScheme(
    scheme,
    look == ReadingLook.sepia
        ? base.copyWith(
            card: const Color(0xfff6ecd8),
            cardBorder: const Color(0xffd6c6a6),
          )
        : base,
  );
}

/// Title of one settings group, identical in every reader's sheet.
class ReadingSettingTitle extends StatelessWidget {
  const ReadingSettingTitle(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 16, bottom: 8),
    child: Text(
      text,
      style: Theme.of(context).textTheme.labelLarge
          ?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant),
    ),
  );
}

/// "Görnüş": one chip per look, each with a swatch of its page colour.
class ReadingLookPicker extends StatelessWidget {
  const ReadingLookPicker({
    super.key,
    required this.value,
    required this.onChanged,
    required this.keyOf,
    required this.appBrightness,
  });
  final ReadingLook value;
  final ValueChanged<ReadingLook> onChanged;

  /// Widget key for each chip (readers keep their own key names).
  final String Function(ReadingLook) keyOf;

  /// App-wide brightness, to show [ReadingLook.app] as Ýagty or Garaňky.
  final Brightness appBrightness;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const ReadingSettingTitle('Görnüş'),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final look in ReadingLook.choices)
              ChoiceChip(
                key: Key(keyOf(look)),
                avatar: _Swatch(look: look, border: colors.outline),
                showCheckmark: false,
                label: Text(look.label),
                selected: ReadingLook.resolve(value, appBrightness) == look,
                onSelected: (_) => onChanged(look),
              ),
          ],
        ),
      ],
    );
  }
}

class _Swatch extends StatelessWidget {
  const _Swatch({required this.look, required this.border});
  final ReadingLook look;
  final Color border;

  @override
  Widget build(BuildContext context) {
    final palette = _palette(look)!;
    final ink =
        palette.onSurface ??
        (palette.brightness == Brightness.dark
            ? const Color(0xffe6efe9)
            : const Color(0xff1b2a26));
    return ExcludeSemantics(
      child: Container(
        width: 20,
        height: 20,
        decoration: BoxDecoration(
          color: palette.surface,
          shape: BoxShape.circle,
          border: Border.all(color: border),
        ),
        alignment: Alignment.center,
        child: Text(
          'A',
          style: TextStyle(
            fontSize: 11,
            height: 1,
            fontWeight: FontWeight.w700,
            color: ink,
          ),
        ),
      ),
    );
  }
}

/// "Sahypalaryň geçişi": swipe pages sideways, or read as one long list.
class PageTurnPicker extends StatelessWidget {
  const PageTurnPicker({
    super.key,
    required this.vertical,
    required this.onChanged,
    required this.horizontalKey,
    required this.verticalKey,
  });
  final bool vertical;
  final ValueChanged<bool> onChanged;
  final String horizontalKey, verticalKey;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      const ReadingSettingTitle('Sahypalaryň geçişi'),
      SegmentedButton<bool>(
        showSelectedIcon: false,
        segments: [
          ButtonSegment(
            value: false,
            icon: const Icon(Icons.swap_horiz),
            label: Text('Saga-çepe', key: Key(horizontalKey)),
          ),
          ButtonSegment(
            value: true,
            icon: const Icon(Icons.swap_vert),
            label: Text('Aşak-ýokary', key: Key(verticalKey)),
          ),
        ],
        selected: {vertical},
        onSelectionChanged: (s) => onChanged(s.single),
      ),
    ],
  );
}

/// Colours of the fixed reader bars (app bar, audio bar): a shade apart from
/// the page so the bars read as fixed. Shared by every reader.
({Color background, Color separator, Color shadow}) readingChrome(
  ThemeData theme,
) {
  if (theme.brightness == Brightness.dark) {
    return (
      background: const Color(0xFF293632),
      separator: const Color(0xFF52635B),
      shadow: Colors.black.withValues(alpha: 0.20),
    );
  }
  if (theme.colorScheme.surface == _palette(ReadingLook.sepia)!.surface) {
    return (
      background: const Color(0xFFE6D6B6),
      separator: const Color(0xFFC9B48E),
      shadow: Colors.black.withValues(alpha: 0.08),
    );
  }
  return (
    background: const Color(0xFFEDE5D7),
    separator: const Color(0xFFD0C3AD),
    shadow: Colors.black.withValues(alpha: 0.08),
  );
}
