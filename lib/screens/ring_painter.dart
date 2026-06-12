import 'dart:math';
import 'package:flutter/material.dart';

class RingPainter extends CustomPainter {
  final double progress;
  final Color  color, trackColor;

  RingPainter({
    required this.progress,
    required this.color,
    required this.trackColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    const stroke = 8.0;
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (min(size.width, size.height) - stroke) / 2;

    canvas.drawCircle(center, radius,
      Paint()
        ..color       = trackColor
        ..strokeWidth = stroke
        ..style       = PaintingStyle.stroke
        ..strokeCap   = StrokeCap.round);

    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      -pi / 2,
      2 * pi * progress.clamp(0.0, 1.0),
      false,
      Paint()
        ..color       = color
        ..strokeWidth = stroke
        ..style       = PaintingStyle.stroke
        ..strokeCap   = StrokeCap.round);
  }

  @override
  bool shouldRepaint(RingPainter old) => old.progress != progress;
}