import 'package:flutter/material.dart';

/// Two-finger pinch to make reading text larger or smaller, live.
///
/// Pointers are read with a [Listener], which takes no part in the gesture
/// arena, so one-finger scrolling and page swipes keep working unchanged.
/// While two fingers are down every scrollable inside is held still, so the
/// page does not drift with the fingers during the pinch.
class PinchTextSize extends StatefulWidget {
  const PinchTextSize({
    super.key,
    required this.onScale,
    required this.child,
    this.onStart,
    this.label,
  });

  /// A pinch began; the parent remembers the sizes [onScale] is relative to.
  final VoidCallback? onStart;

  /// Called as the fingers move with the ratio of the current finger spread
  /// to the spread when the pinch began (1 while within [threshold]).
  final ValueChanged<double> onScale;

  /// Current size, shown as «Harplar: …» during the pinch.
  final String Function()? label;

  final Widget child;

  /// Smaller changes are treated as an accidental wobble.
  static const threshold = .06;

  @override
  State<PinchTextSize> createState() => _PinchTextSizeState();
}

class _PinchTextSizeState extends State<PinchTextSize> {
  final _points = <int, Offset>{};
  double? _startSpan;
  double _factor = 1;

  bool get _pinching => _startSpan != null;

  double _span() {
    final p = _points.values.take(2).toList();
    return (p[0] - p[1]).distance;
  }

  void _down(PointerDownEvent e) {
    _points[e.pointer] = e.position;
    if (_points.length == 2 && !_pinching) {
      final span = _span();
      if (span > 0) {
        widget.onStart?.call();
        setState(() {
          _startSpan = span;
          _factor = 1;
        });
      }
    }
  }

  void _move(PointerMoveEvent e) {
    if (!_points.containsKey(e.pointer)) return;
    _points[e.pointer] = e.position;
    final start = _startSpan;
    if (start == null || _points.length != 2) return;
    var next = _span() / start;
    if ((next - 1).abs() < PinchTextSize.threshold) next = 1;
    if (next == _factor) return;
    setState(() => _factor = next);
    widget.onScale(next);
  }

  void _up(PointerEvent e) {
    if (_points.remove(e.pointer) == null) return;
    if (_pinching) {
      setState(() {
        _startSpan = null;
        _factor = 1;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final label = widget.label;
    final showing = label != null && _pinching && _factor != 1;
    final colors = Theme.of(context).colorScheme;
    final scroll = ScrollConfiguration.of(context);
    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: _down,
      onPointerMove: _move,
      onPointerUp: _up,
      onPointerCancel: _up,
      child: Stack(
        fit: StackFit.passthrough,
        children: [
          // Always present so the child keeps its state; only the physics
          // change while pinching.
          ScrollConfiguration(
            behavior: _pinching
                ? scroll.copyWith(physics: const NeverScrollableScrollPhysics())
                : scroll,
            child: widget.child,
          ),
          if (showing)
            Positioned(
              top: 16,
              left: 0,
              right: 0,
              child: IgnorePointer(
                child: Center(
                  child: Material(
                    key: const Key('pinch-text-size'),
                    color: colors.inverseSurface,
                    borderRadius: BorderRadius.circular(20),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 8,
                      ),
                      child: Text(
                        'Harplar: ${label()}',
                        style: TextStyle(
                          color: colors.onInverseSurface,
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
