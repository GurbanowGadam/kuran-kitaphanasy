import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../app/app_ui.dart';
import '../data/tesbih_store.dart';
import '../domain/tesbih.dart';

/// "Tesbih" tab: choose a dhikr, tap the large bead to count.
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
      r.roundDone ? HapticFeedback.heavyImpact() : HapticFeedback.lightImpact();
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
        title: Text('«${state!.phrase.name}» nola gaýtarylsynmy?'),
        content: const Text(
          'Häzirki san we tegelekler pozular. Bu günki we jemi san galýar.',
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

  Widget _body(BuildContext context, TesbihState s) {
    final now = widget.now();
    final c = s.current;
    return LayoutBuilder(
      builder: (context, box) {
        // The bead takes what is left after the fixed rows, within limits.
        final size = math
            .min(box.maxWidth - 2 * Gap.xl, 280.0)
            .clamp(160.0, 280.0);
        return SingleChildScrollView(
          padding: const EdgeInsets.symmetric(vertical: Gap.l),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(
                height: 40,
                // Seven chips: build them all (no lazy list) so every
                // dhikr exists for accessibility and tests.
                child: SingleChildScrollView(
                  key: const Key('tesbih-dhikrs'),
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: Gap.l),
                  child: Row(
                    children: [
                      for (final (i, d) in dhikrs.indexed) ...[
                        if (i > 0) const SizedBox(width: Gap.s),
                        ChoiceChip(
                          key: Key('tesbih-dhikr-${d.id}'),
                          label: Text(d.name),
                          selected: d.id == s.dhikr,
                          showCheckmark: false,
                          onSelected: (_) => _set(s.select(d.id)),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              const SizedBox(height: Gap.m),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: Gap.l),
                child: AppCard(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: Gap.l,
                      vertical: Gap.m,
                    ),
                    child: Column(
                      children: [
                        if (s.phrase.arabic case final arabic?)
                          Text(
                            arabic,
                            key: const Key('tesbih-arabic'),
                            textAlign: TextAlign.center,
                            textDirection: TextDirection.rtl,
                            style: TextStyle(
                              fontFamily: 'DiyanetAmasya',
                              fontSize: 30,
                              height: 1.6,
                              color: context.colors.onSurface,
                            ),
                          ),
                        Text(
                          s.phrase.name,
                          key: const Key('tesbih-name'),
                          textAlign: TextAlign.center,
                          style: context.text.titleSmall?.copyWith(
                            color: context.colors.primary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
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
                'Tegelek: ${c.rounds}',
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
                        onSelectionChanged: (v) => _set(s.withTarget(v.first)),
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
    final center = Offset(12 * u, 9.5 * u);
    final radius = 6.5 * u;
    final bead = Paint()
      ..color = color
      ..style = filled ? PaintingStyle.fill : PaintingStyle.stroke
      ..strokeWidth = 1.4 * u;
    // Eleven beads around, leaving a gap at the bottom for the tassel.
    for (var i = 0; i < 11; i++) {
      final a = math.pi / 2 + (i + 1) * 2 * math.pi / 13;
      canvas.drawCircle(
        center + Offset(math.cos(a), math.sin(a)) * radius,
        1.45 * u,
        bead,
      );
    }
    final line = Paint()
      ..color = color
      ..strokeWidth = 1.6 * u
      ..strokeCap = StrokeCap.round;
    final top = center + Offset(0, radius);
    canvas.drawLine(top, Offset(12 * u, 19 * u), line);
    canvas.drawCircle(
      Offset(12 * u, 21 * u),
      1.9 * u,
      bead..style = PaintingStyle.fill,
    );
  }

  @override
  bool shouldRepaint(_BeadsPainter old) =>
      old.color != color || old.filled != filled;
}
