import 'package:flutter/material.dart';

/// Two-finger pinch to make reading text larger or smaller.
///
/// The new size is applied once, when the fingers lift (re-laying out a
/// whole page on every frame would stutter); while pinching, a small label
/// shows the size that will be applied.
///
/// Pointers are read with a [Listener], which takes no part in the gesture
/// arena, so one-finger scrolling and page swipes keep working unchanged.
class PinchTextSize extends StatefulWidget {
  const PinchTextSize({
    super.key,
    required this.onScale,
    required this.child,
    this.preview,
  });

  /// Called once per pinch with the ratio of final to initial finger spread.
  final ValueChanged<double> onScale;

  /// Size label for a factor, shown as «Harplar: …» during the pinch.
  final String Function(double factor)? preview;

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

  double _span() {
    final p = _points.values.take(2).toList();
    return (p[0] - p[1]).distance;
  }

  void _down(PointerDownEvent e) {
    _points[e.pointer] = e.position;
    if (_points.length == 2) {
      final span = _span();
      if (span > 0) {
        _startSpan = span;
        _factor = 1;
      }
    }
  }

  void _move(PointerMoveEvent e) {
    if (!_points.containsKey(e.pointer)) return;
    _points[e.pointer] = e.position;
    final start = _startSpan;
    if (start == null || _points.length != 2) return;
    final next = _span() / start;
    if (widget.preview == null) {
      _factor = next;
    } else if (next != _factor) {
      setState(() => _factor = next);
    }
  }

  void _up(PointerEvent e) {
    if (_points.remove(e.pointer) == null) return;
    if (_startSpan == null) return;
    final factor = _factor;
    setState(() {
      _startSpan = null;
      _factor = 1;
    });
    if ((factor - 1).abs() >= PinchTextSize.threshold) widget.onScale(factor);
  }

  @override
  Widget build(BuildContext context) {
    final preview = widget.preview;
    final showing =
        preview != null &&
        _startSpan != null &&
        (_factor - 1).abs() >= PinchTextSize.threshold;
    final colors = Theme.of(context).colorScheme;
    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: _down,
      onPointerMove: _move,
      onPointerUp: _up,
      onPointerCancel: _up,
      child: Stack(
        fit: StackFit.passthrough,
        children: [
          widget.child,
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
                        'Harplar: ${preview(_factor)}',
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
