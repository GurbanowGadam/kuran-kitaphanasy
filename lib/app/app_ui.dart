import 'package:flutter/material.dart';

import 'app_theme.dart';

export 'app_theme.dart';

/// A count with no-break spaces between thousands ("1 253"), so a
/// number never wraps.
String groupedNumber(int n) {
  final digits = n.abs().toString();
  final out = StringBuffer(n < 0 ? '-' : '');
  for (var i = 0; i < digits.length; i++) {
    if (i > 0 && (digits.length - i) % 3 == 0) out.write('\u00a0');
    out.write(digits[i]);
  }
  return out.toString();
}

/// Shared header of the main pages (Kitaphana, Hasaplar, Tesbih, Sazlamalar):
/// same height, icon, type and full-width divider on every tab.
class AppPageHeader extends StatelessWidget {
  const AppPageHeader({
    super.key,
    this.icon,
    this.leading,
    required this.title,
    this.titleKey,
    this.trailing,
  }) : assert(icon != null || leading != null);

  final IconData? icon;

  /// A custom glyph in place of [icon] (e.g. the tesbih beads).
  final Widget? leading;
  final String title;
  final Key? titleKey;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      SizedBox(
        height: 60,
        child: Padding(
          padding: EdgeInsets.only(
            left: Gap.l,
            right: trailing == null ? Gap.l : Gap.s,
          ),
          child: Row(
            children: [
              IconTheme.merge(
                data: IconThemeData(
                  color: context.colors.primary,
                  size: IconSizes.medium,
                ),
                child: leading ?? Icon(icon),
              ),
              const SizedBox(width: Gap.m),
              Expanded(
                child: Text(
                  title,
                  key: titleKey,
                  style: context.text.titleLarge,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              ?trailing,
            ],
          ),
        ),
      ),
      const Divider(),
    ],
  );
}

/// The one content-card look: card color, hairline border, 16 px corners.
class AppCard extends StatelessWidget {
  const AppCard({super.key, required this.child, this.onTap, this.inkKey});

  final Widget child;
  final VoidCallback? onTap;

  /// Key of the tappable surface (kept for existing widget-test lookups).
  final Key? inkKey;

  @override
  Widget build(BuildContext context) => Material(
    color: context.palette.card,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(Radii.card),
      side: BorderSide(color: context.palette.cardBorder),
    ),
    clipBehavior: Clip.antiAlias,
    child: onTap == null && inkKey == null
        ? child
        : InkWell(key: inkKey, onTap: onTap, child: child),
  );
}

/// Small primary-colored label above a group of cards or rows.
class SectionLabel extends StatelessWidget {
  const SectionLabel(this.text, {super.key, this.first = false});

  final String text;

  /// The first section of a page sits closer to the header.
  final bool first;

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.fromLTRB(Gap.xs, first ? Gap.s : Gap.xl, Gap.xs, Gap.s),
    child: Text(
      text,
      style: context.text.labelLarge?.copyWith(color: context.colors.primary),
    ),
  );
}

/// Title row of a modal bottom sheet.
class SheetTitle extends StatelessWidget {
  const SheetTitle(this.text, {super.key, this.trailing});

  final String text;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(Gap.xl, 0, Gap.l, Gap.s),
    child: Row(
      children: [
        Expanded(child: Text(text, style: context.text.titleMedium)),
        ?trailing,
      ],
    ),
  );
}

/// The sheet grab handle, drawn inside a sheet whose own colour can change
/// while it is open (the theme's handle sits on the colour it opened with).
class SheetGrabber extends StatelessWidget {
  const SheetGrabber({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SizedBox(
      height: 24,
      child: Center(
        child: Container(
          width: 36,
          height: 4,
          decoration: BoxDecoration(
            color:
                theme.bottomSheetTheme.dragHandleColor ??
                theme.colorScheme.onSurfaceVariant.withValues(alpha: .4),
            borderRadius: BorderRadius.circular(2),
          ),
        ),
      ),
    );
  }
}
