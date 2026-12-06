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
            AppPageHeader(
              leading: const TesbihIcon(),
              title: 'Tesbih',
              trailing: s == null
                  ? null
                  : Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          key: const Key('tesbih-haptics'),
                          tooltip: s.haptics
                              ? 'Wibrasiýa: açyk'
                              : 'Wibrasiýa: ýapyk',
                          isSelected: s.haptics,
                          onPressed: () => _set(s.withHaptics(!s.haptics)),
                          icon: const Icon(Icons.mobile_off_outlined),
                          selectedIcon: const Icon(Icons.vibration),
                        ),
                        IconButton(
                          key: const Key('tesbih-reset'),
                          tooltip: 'Nola gaýtar',
                          onPressed: _reset,
                          icon: const Icon(Icons.restart_alt),
                        ),
                      ],
                    ),
            ),
            Expanded(
              child: s == null
                  ? const SizedBox.shrink()
                  : Align(
                      alignment: Alignment.center,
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

  Widget _body(BuildContext context, TesbihState s) {
    final now = widget.now();
    final c = s.current;
    return LayoutBuilder(
      builder: (context, box) {
        // The bead takes what is left after the fixed rows, within limits.
        final size = math
            .min(
              math.min(box.maxWidth - 2 * Gap.xl, box.maxHeight - 200),
              300.0,
            )
            .clamp(160.0, 300.0);
        // Centred in the space between header and tab bar; scrolls only
        // when it does not fit (small phone, large text).
        return SingleChildScrollView(
          padding: const EdgeInsets.symmetric(vertical: Gap.l),
          child: ConstrainedBox(
            constraints: BoxConstraints(
              minHeight: math.max(0, box.maxHeight - 2 * Gap.l),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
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
                  'Aýlaw: ${c.rounds}',
                  key: const Key('tesbih-rounds'),
                  textAlign: TextAlign.center,
                  style: context.text.bodyMedium?.copyWith(
                    color: context.colors.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: Gap.l),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: Gap.l),
                  child: Row(
                    children: [
                      Expanded(
                        child: SegmentedButton<int>(
                          key: const Key('tesbih-target'),
                          showSelectedIcon: false,
                          segments: [
                            for (final t in tesbihTargets)
                              ButtonSegment(
                                value: t,
                                label: Text(t == 0 ? '∞' : '$t'),
                                tooltip: t == 0 ? 'Çäksiz' : '$t gezek',
                              ),
                          ],
                          selected: {s.target},
                          onSelectionChanged: (v) =>
                              _set(s.withTarget(v.first)),
                        ),
                      ),
                      const SizedBox(width: Gap.s),
                      IconButton.outlined(
                        key: const Key('tesbih-undo'),
                        tooltip: 'Yza al',
                        onPressed: c.count > 0 || c.rounds > 0
                            ? () => _set(s.undo(now))
                            : null,
                        icon: const Icon(Icons.undo),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: Gap.l),
                Text(
                  'Bu gün: ${s.today(now)} · Jemi: ${s.total}',
                  key: const Key('tesbih-stats'),
                  textAlign: TextAlign.center,
                  style: context.text.bodySmall,
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// The large round bead: count in the middle, progress ring around it.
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

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final palette = context.palette;
    return Semantics(
      button: true,
      label: target == 0 ? 'Sana: $count' : 'Sana: $count / $target',
      excludeSemantics: true,
      child: SizedBox.square(
        dimension: size,
        child: CustomPaint(
          painter: _RingPainter(
            progress: target == 0 ? 0 : count / target,
            track: palette.cardBorder,
            fill: flash ? palette.accent : colors.primary,
            full: flash,
          ),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Material(
              color: palette.card,
              shape: CircleBorder(side: BorderSide(color: palette.cardBorder)),
              clipBehavior: Clip.antiAlias,
              elevation: 2,
              shadowColor: Colors.black26,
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
                            fontSize: size * .3,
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

class _RingPainter extends CustomPainter {
  _RingPainter({
    required this.progress,
    required this.track,
    required this.fill,
    required this.full,
  });
  final double progress;
  final Color track, fill;
  final bool full;

  @override
  void paint(Canvas canvas, Size size) {
    const stroke = 6.0;
    final rect = (Offset.zero & size).deflate(stroke / 2);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(rect, 0, 2 * math.pi, false, paint..color = track);
    final sweep = (full ? 1.0 : progress.clamp(0.0, 1.0)) * 2 * math.pi;
    if (sweep > 0) {
      canvas.drawArc(rect, -math.pi / 2, sweep, false, paint..color = fill);
    }
  }

  @override
  bool shouldRepaint(_RingPainter old) =>
      old.progress != progress ||
      old.track != track ||
      old.fill != fill ||
      old.full != full;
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
