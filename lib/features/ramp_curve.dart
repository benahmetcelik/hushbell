import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

import '../domain/alarm.dart';
import '../domain/ramp.dart';

/// Editable Dawn Ramp: drag the left handle up/down (start volume 10-40 %), the right handle sideways
/// (ramp length, snapping to 30/60/90/120 s).
class RampCurveEditor extends StatelessWidget {
  const RampCurveEditor({super.key, required this.startPct, required this.secs, required this.onChanged, this.allowLong = true});
  final int startPct, secs;
  final bool allowLong;
  final void Function(int startPct, int secs) onChanged;

  static const h = 140.0;

  void _drag(Offset p, double w) {
    final x1 = (secs - 30) / 90 * (w - 60) + 40;
    final left = (p.dx - 12).abs() <= (p.dx - x1).abs();
    if (left) {
      final pct = (10 + (1 - (p.dy / h).clamp(0.0, 1.0)) * 30).round().clamp(10, 40);
      onChanged(pct, secs);
    } else {
      final raw = 30 + ((p.dx - 40) / (w - 60)).clamp(0.0, 1.0) * 90;
      final lens = allowLong ? kRampLengths : kRampLengths.where((e) => e <= 90).toList();
      final best = lens.reduce((a, b) => (a - raw).abs() < (b - raw).abs() ? a : b);
      onChanged(startPct, best);
    }
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, c) {
      final w = c.maxWidth;
      return RawGestureDetector(
        key: const Key('ramp_curve'),
        gestures: {
          _EagerPan: GestureRecognizerFactoryWithHandlers<_EagerPan>(
            _EagerPan.new,
            (r) => r
              ..onDown = ((d) => _drag(d.localPosition, w))
              ..onUpdate = ((d) => _drag(d.localPosition, w)),
          ),
        },
        child: Semantics(
          label: 'Ramp $startPct% → 100% in $secs s',
          child: CustomPaint(
            size: Size(w, h),
            painter: _CurvePainter(startPct, secs, Theme.of(context).colorScheme),
          ),
        ),
      );
    });
  }
}

/// Wins the gesture arena on pointer down so dragging a handle never scrolls the editor list.
class _EagerPan extends PanGestureRecognizer {
  @override
  void addAllowedPointer(PointerDownEvent event) {
    super.addAllowedPointer(event);
    resolve(GestureDisposition.accepted);
  }
}

class _CurvePainter extends CustomPainter {
  _CurvePainter(this.startPct, this.secs, this.cs);
  final int startPct, secs;
  final ColorScheme cs;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final x1 = (secs - 30) / 90 * (w - 60) + 40;
    Offset pt(double sec) => Offset(sec / secs * (x1 - 12) + 12, h - 14 - rampVolume(sec, startPct, secs) * (h - 28));
    final path = Path()..moveTo(12, pt(0).dy);
    for (var i = 0; i <= 40; i++) {
      final p = pt(secs * i / 40);
      path.lineTo(p.dx, p.dy);
    }
    path.lineTo(w - 6, 14);
    final glow = Paint()
      ..color = Color.lerp(cs.primary, Colors.amber, startPct / 80)!.withValues(alpha: 0.35)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 14
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8);
    canvas.drawPath(path, glow);
    canvas.drawPath(path, Paint()..color = cs.primary..style = PaintingStyle.stroke..strokeWidth = 4);
    canvas.drawLine(Offset(12, h - 14), Offset(w - 6, h - 14), Paint()..color = cs.outlineVariant);
    for (final p in [pt(0), pt(secs.toDouble())]) {
      canvas.drawCircle(p, 13, Paint()..color = cs.primaryContainer);
      canvas.drawCircle(p, 13, Paint()..color = cs.primary..style = PaintingStyle.stroke..strokeWidth = 3);
    }
  }

  @override
  bool shouldRepaint(_CurvePainter o) => o.startPct != startPct || o.secs != secs || o.cs != cs;
}
