import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Empty-state drawing: a moon on the left sinks, a sun on the right rises over a soft horizon.
class MoonToSunPainter extends CustomPainter {
  MoonToSunPainter(this.scheme);
  final ColorScheme scheme;

  @override
  void paint(Canvas c, Size s) {
    final horizon = s.height * 0.78;
    // sky glow
    c.drawRRect(
      RRect.fromRectAndRadius(Rect.fromLTWH(0, 0, s.width, horizon), const Radius.circular(24)),
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
          colors: [scheme.primary.withValues(alpha: 0.30), scheme.tertiary.withValues(alpha: 0.28)],
        ).createShader(Rect.fromLTWH(0, 0, s.width, horizon)),
    );
    // moon (crescent): disc minus an offset disc
    final moon = Offset(s.width * 0.24, s.height * 0.34);
    c.saveLayer(Offset.zero & s, Paint());
    c.drawCircle(moon, 20, Paint()..color = scheme.onSurface.withValues(alpha: 0.75));
    c.drawCircle(moon.translate(9, -5), 17, Paint()..blendMode = BlendMode.clear);
    c.restore();
    for (final p in [const Offset(0.12, 0.2), const Offset(0.38, 0.14), const Offset(0.33, 0.5)]) {
      c.drawCircle(Offset(s.width * p.dx, s.height * p.dy), 2, Paint()..color = scheme.onSurface.withValues(alpha: 0.5));
    }
    // sun rising on the right, clipped by the horizon
    final sun = Offset(s.width * 0.74, horizon);
    c.save();
    c.clipRect(Rect.fromLTWH(0, 0, s.width, horizon));
    for (var i = 0; i < 7; i++) {
      final a = math.pi + i * math.pi / 6;
      c.drawLine(sun + Offset(math.cos(a), math.sin(a)) * 34, sun + Offset(math.cos(a), math.sin(a)) * 48,
          Paint()..color = Colors.amber.shade600..strokeWidth = 4..strokeCap = StrokeCap.round);
    }
    c.drawCircle(sun, 28, Paint()..color = Colors.amber.shade400);
    c.restore();
    c.drawLine(Offset(8, horizon), Offset(s.width - 8, horizon), Paint()..color = scheme.outline..strokeWidth = 3..strokeCap = StrokeCap.round);
  }

  @override
  bool shouldRepaint(MoonToSunPainter old) => old.scheme != scheme;
}
