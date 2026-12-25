import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../app/app_ui.dart';
import '../data/round_vibration.dart';
import '../data/tesbih_store.dart';
import '../domain/tesbih.dart';

/// "Tesbih" tab: tap the large bead to count, in rounds of 33/99/100 or ∞.
class TesbihPage extends StatefulWidget {
  const TesbihPage({super.key, required this.book, this.now = DateTime.now});
  final TesbihBook book;
  final DateTime Function() now;

  @override
  State<TesbihPage> createState() => _TesbihPageState();
}

class _TesbihPageState extends State<TesbihPage> {
  TesbihState? state;

  /// Brief highlight of the ring after a finished round.
  bool roundFlash = false;

  @override
  void initState() {
    super.initState();
    widget.book.load().then((s) {
      if (mounted) setState(() => state = s);
    });
  }

  void _set(TesbihState next) {
    setState(() => state = next);
    widget.book.save(next);
  }

  void _tap() {
    final r = state!.tap(widget.now());
    if (state!.haptics) {
      r.roundDone ? roundDoneVibration() : HapticFeedback.lightImpact();
    }
    _set(r.state);
    if (r.roundDone) {
      setState(() => roundFlash = true);
      Future<void>.delayed(const Duration(milliseconds: 700), () {
        if (mounted) setState(() => roundFlash = false);
      });
    }
  }

  Future<void> _reset() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Sanaw nola gaýtarylsynmy?'),
        content: const Text(
          'Häzirki san we aýlawlar pozular. Bu günki we jemi san galýar.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Ýatyr'),
          ),
          FilledButton(
            key: const Key('tesbih-reset-confirm'),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Nola gaýtar'),
          ),
        ],
      ),
    );
    if (ok == true && mounted) _set(state!.reset());
  }

  @override
  Widget build(BuildContext context) {
    final s = state;
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            const AppPageHeader(leading: TesbihIcon(), title: 'Tesbih'),
            Expanded(
              child: s == null
                  ? const SizedBox.shrink()
                  : Align(
                      alignment: Alignment.topCenter,
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 560),
                        child: _body(context, s),
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }

  // Owner's sample 2026-12-25: Maksat, the bead, Aýlaw, Yza al / Nola
  // gaýtar, Bu gün / Jemi and the vibration switch, top to bottom.
  Widget _body(BuildContext context, TesbihState s) {
    final now = widget.now();
    final c = s.current;
    return LayoutBuilder(
      builder: (context, box) {
        // The bead takes what is left after the fixed rows, within limits;
        // the page scrolls only when even the smallest bead does not fit.
        final size = math
            .min(
              math.min(box.maxWidth - 2 * Gap.xl, box.maxHeight - 430),
              280.0,
            )
            .clamp(170.0, 280.0);
        return SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(Gap.l, 0, Gap.l, Gap.l),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SectionLabel('Maksat', first: true),
              _TargetPicker(
                target: s.target,
                onChanged: (t) => _set(s.withTarget(t)),
              ),
              const SizedBox(height: Gap.xl),
              Center(
                child: _Bead(
                  size: size,
                  count: c.count,
                  target: s.target,
                  flash: roundFlash,
                  onTap: _tap,
                ),
              ),
              const SizedBox(height: Gap.m),
              Text(
                'Aýlaw ${c.rounds}',
                key: const Key('tesbih-rounds'),
                textAlign: TextAlign.center,
                style: context.text.titleSmall?.copyWith(
                  color: context.colors.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: Gap.l),
              Row(
                children: [
                  Expanded(
                    child: _CardButton(
                      key: const Key('tesbih-undo'),
                      icon: Icons.undo,
                      label: 'Yza al',
                      onPressed: c.count > 0 || c.rounds > 0
                          ? () => _set(s.undo(now))
                          : null,
                    ),
                  ),
                  const SizedBox(width: Gap.m),
                  Expanded(
                    child: _CardButton(
                      key: const Key('tesbih-reset'),
                      icon: Icons.restart_alt,
                      label: 'Nola gaýtar',
                      onPressed: _reset,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: Gap.m),
              Row(
                key: const Key('tesbih-stats'),
                children: [
                  Expanded(
                    child: _Stat(
                      label: 'Bu gün',
                      value: s.today(now),
                      valueKey: const Key('tesbih-today'),
                    ),
                  ),
                  const SizedBox(width: Gap.m),
                  Expanded(
                    child: _Stat(
                      label: 'Jemi',
                      value: s.total,
                      valueKey: const Key('tesbih-total'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: Gap.m),
              _HapticsRow(
                on: s.haptics,
                onChanged: (v) => _set(s.withHaptics(v)),
              ),
            ],
          ),
        );
      },
    );
  }
}

/// 33 · 99 · 100 · Çäksiz in one card; the chosen one is tinted.
class _TargetPicker extends StatelessWidget {
  const _TargetPicker({required this.target, required this.onChanged});
  final int target;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final accent = context.palette.accent;
    return AppCard(
      key: const Key('tesbih-target'),
      child: Padding(
        padding: const EdgeInsets.all(Gap.xs),
        child: Row(
          children: [
            for (final t in tesbihTargets)
              Expanded(
                child: Semantics(
                  button: true,
                  selected: t == target,
                  child: InkWell(
                    key: Key('tesbih-target-$t'),
                    borderRadius: BorderRadius.circular(Radii.control),
                    onTap: () => onChanged(t),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 150),
                      constraints: const BoxConstraints(minHeight: 44),
                      alignment: Alignment.center,
                      padding: const EdgeInsets.symmetric(horizontal: 2),
                      decoration: BoxDecoration(
                        color: t == target
                            ? accent.withValues(alpha: .15)
                            : null,
                        borderRadius: BorderRadius.circular(Radii.control),
                      ),
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          t == 0 ? 'Çäksiz' : '$t',
                          style: context.text.titleSmall?.copyWith(
                            color: t == target
                                ? accent
                                : context.colors.onSurfaceVariant,
                            fontWeight: t == target
                                ? FontWeight.w700
                                : FontWeight.w500,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// A card-like outlined button with an icon and a word.
class _CardButton extends StatelessWidget {
  const _CardButton({
    super.key,
    required this.icon,
    required this.label,
    required this.onPressed,
  });
  final IconData icon;
  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => OutlinedButton.icon(
    onPressed: onPressed,
    icon: Icon(icon, size: IconSizes.small),
    label: FittedBox(fit: BoxFit.scaleDown, child: Text(label)),
    style: OutlinedButton.styleFrom(
      minimumSize: const Size.fromHeight(52),
      backgroundColor: context.palette.card,
      foregroundColor: context.colors.onSurface,
      side: BorderSide(color: context.palette.cardBorder),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(Radii.card),
      ),
    ),
  );
}

class _Stat extends StatelessWidget {
  const _Stat({
    required this.label,
    required this.value,
    required this.valueKey,
  });
  final String label;
  final int value;
  final Key valueKey;

  @override
  Widget build(BuildContext context) => AppCard(
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: Gap.l, vertical: Gap.m),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: context.text.bodySmall?.copyWith(
              color: context.colors.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 2),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              groupedNumber(value),
              key: valueKey,
              style: context.text.titleLarge?.copyWith(
                color: context.colors.onSurface,
                fontWeight: FontWeight.w700,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

class _HapticsRow extends StatelessWidget {
  const _HapticsRow({required this.on, required this.onChanged});
  final bool on;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final accent = context.palette.accent;
    return AppCard(
      inkKey: const Key('tesbih-haptics-row'),
      onTap: () => onChanged(!on),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(Gap.m, Gap.s, Gap.s, Gap.s),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: accent.withValues(alpha: .12),
                borderRadius: BorderRadius.circular(Radii.control),
              ),
              child: Icon(
                on ? Icons.vibration : Icons.mobile_off_outlined,
                color: accent,
                size: IconSizes.medium,
              ),
            ),
            const SizedBox(width: Gap.m),
            Expanded(
              child: Text(
                on ? 'Wibrasiýa: açyk' : 'Wibrasiýa: ýapyk',
                style: context.text.bodyLarge?.copyWith(
                  color: context.colors.onSurface,
                ),
              ),
            ),
            Switch(
              key: const Key('tesbih-haptics'),
              value: on,
              onChanged: onChanged,
            ),
          ],
        ),
      ),
    );
  }
}

/// The large round bead: count in the middle, a ring of small beads around
/// it that fill as the round goes on.
class _Bead extends StatelessWidget {
  const _Bead({
    required this.size,
    required this.count,
    required this.target,
    required this.flash,
    required this.onTap,
  });
  final double size;
  final int count, target;
  final bool flash;
  final VoidCallback onTap;

  /// Beads drawn on the ring, whatever the target.
  static const beads = 33;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final palette = context.palette;
    final lit = flash
        ? beads
        : target == 0
        ? count % beads
        : (count * beads / target).floor().clamp(0, beads);
    final ring = size * .075;
    return Semantics(
      button: true,
      label: target == 0 ? 'Sana: $count' : 'Sana: $count / $target',
      excludeSemantics: true,
      child: SizedBox.square(
        dimension: size,
        child: CustomPaint(
          painter: _BeadRingPainter(
            lit: lit,
            count: beads,
            on: palette.accent,
            off: palette.cardBorder,
          ),
          child: Padding(
            padding: EdgeInsets.all(ring + Gap.s),
            child: Material(
              color: Color.alphaBlend(
                palette.accent.withValues(alpha: flash ? .22 : .12),
                palette.card,
              ),
              shape: const CircleBorder(),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                key: const Key('tesbih-tap'),
                onTap: onTap,
                child: Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      FittedBox(
                        child: Text(
                          '$count',
                          key: const Key('tesbih-count'),
                          style: context.text.titleLarge?.copyWith(
                            fontSize: size * .26,
                            height: 1.1,
                            fontWeight: FontWeight.w700,
                            color: colors.onSurface,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ),
                      Text(
                        target == 0 ? 'çäksiz' : '/ $target',
                        style: context.text.bodyMedium?.copyWith(
                          color: colors.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(height: Gap.s),
                      Text(
                        '+1',
                        style: context.text.titleSmall?.copyWith(
                          color: palette.accent,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _BeadRingPainter extends CustomPainter {
  _BeadRingPainter({
    required this.lit,
    required this.count,
    required this.on,
    required this.off,
  });
  final int lit, count;
  final Color on, off;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final bead = size.width * .03;
    final radius = size.width / 2 - bead - 1;
    final paint = Paint()..style = PaintingStyle.fill;
    // Clockwise from the top, like the old progress arc.
    for (var i = 0; i < count; i++) {
      final a = -math.pi / 2 + i * 2 * math.pi / count;
      paint.color = i < lit ? on : off;
      canvas.drawCircle(
        center + Offset(math.cos(a), math.sin(a)) * radius,
        bead,
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_BeadRingPainter old) =>
      old.lit != lit || old.count != count || old.on != on || old.off != off;
}

/// Prayer-bead glyph for the tab bar (no Material icon exists for it):
/// a loop of beads with a short tassel. Follows [IconTheme] color.
class TesbihIcon extends StatelessWidget {
  const TesbihIcon({super.key, this.size, this.filled = false});
  final double? size;
  final bool filled;

  @override
  Widget build(BuildContext context) {
    final theme = IconTheme.of(context);
    final s = size ?? theme.size ?? 24;
    return ExcludeSemantics(
      child: SizedBox.square(
        dimension: s,
        child: CustomPaint(
          painter: _BeadsPainter(
            color: theme.color ?? context.colors.onSurfaceVariant,
            filled: filled,
          ),
        ),
      ),
    );
  }
}

class _BeadsPainter extends CustomPainter {
  _BeadsPainter({required this.color, required this.filled});
  final Color color;
  final bool filled;

  @override
  void paint(Canvas canvas, Size size) {
    final u = size.width / 24;
    // A closed string of beads: every bead touches the ring, none missing,
    // so it reads as a loop and not as a hook or question mark.
    final center = Offset(12 * u, 8.6 * u);
    final radius = 6.4 * u;
    final bead = Paint()
      ..color = color
      ..style = filled ? PaintingStyle.fill : PaintingStyle.stroke
      ..strokeWidth = 1.2 * u;
    final string = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = .8 * u;
    canvas.drawCircle(center, radius, string);
    const count = 14;
    for (var i = 0; i < count; i++) {
      final a = math.pi / 2 + (i + .5) * 2 * math.pi / count;
      canvas.drawCircle(
        center + Offset(math.cos(a), math.sin(a)) * radius,
        1.25 * u,
        bead..style = filled ? PaintingStyle.fill : PaintingStyle.stroke,
      );
    }
    final solid = Paint()
      ..color = color
      ..style = PaintingStyle.fill;
    // Imame: the long head bead where the loop closes.
    final top = center.dy + radius;
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: Offset(12 * u, top + 1.6 * u),
          width: 2.6 * u,
          height: 3.6 * u,
        ),
        Radius.circular(1.3 * u),
      ),
      solid,
    );
    // Tassel: a short fan of threads.
    final thread = Paint()
      ..color = color
      ..strokeWidth = 1.1 * u
      ..strokeCap = StrokeCap.round;
    final knot = Offset(12 * u, top + 3.6 * u);
    for (final dx in [-2.2, 0.0, 2.2]) {
      canvas.drawLine(knot, Offset((12 + dx) * u, 22.6 * u), thread);
    }
  }

  @override
  bool shouldRepaint(_BeadsPainter old) =>
      old.color != color || old.filled != filled;
}
