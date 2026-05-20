// ============================================================
// FILE: omr_marker_painter.dart
// PAINTER: Extremely Small AR Dots (No Overlapping)
// ============================================================

import 'package:flutter/material.dart';
import 'omr_question_result.dart';

class OMRMarkerPainter extends CustomPainter {
  final List<OMRQuestionResult> resultsData;
  final Size deviceDisplaySize;

  static const double _kBoxWidthFraction = 0.90;
  static const double _kA4AspectRatio    = 1.414;

  const OMRMarkerPainter({
    required this.resultsData,
    required this.deviceDisplaySize,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final double boxW = deviceDisplaySize.width * _kBoxWidthFraction;
    final double boxH = (boxW * _kA4AspectRatio).clamp(0.0, deviceDisplaySize.height.toDouble());
    final double boxLeft = (deviceDisplaySize.width - boxW) / 2;
    final double boxTop  = (deviceDisplaySize.height - boxH) / 2;

    final Paint correctPaint = Paint()
      ..color = Colors.greenAccent.shade400.withOpacity(0.9)
      ..style = PaintingStyle.fill;

    final Paint incorrectPaint = Paint()
      ..color = Colors.redAccent.shade400.withOpacity(0.9)
      ..style = PaintingStyle.fill;

    for (final result in resultsData) {
      if (result.selectedOption == 'NONE') continue;

      final double drawX = boxLeft + (result.relX * boxW);
      final double drawY = boxTop  + (result.relY * boxH);
      final Offset center = Offset(drawX, drawY);

      // 🚨 FIX: Extremely small radius (4.5) to prevent overlapping!
      canvas.drawCircle(
        center,
        4.5, 
        result.isCorrect ? correctPaint : incorrectPaint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant OMRMarkerPainter oldDelegate) {
    return oldDelegate.resultsData != resultsData;
  }
}