import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

/// Urgency color for markers and chips. Pass urgency in any casing (e.g. "Low", "low").
Color urgencyColor(String urgency) {
  switch (urgency.toLowerCase()) {
    case 'low':
      return const Color(0xFF43A047);
    case 'medium':
      return const Color(0xFFFB8C00);
    case 'high':
      return const Color(0xFFE53935);
    case 'critical':
      return const Color(0xFF880E4F);
    default:
      return const Color(0xFF1565C0);
  }
}

/// Builds colored urgency-based marker icons using Canvas.
Future<BitmapDescriptor> buildUrgencyMarkerIcon({
  required String urgency,
  required bool isOwn,
}) async {
  final color = urgencyColor(urgency);
  final size = isOwn ? 48.0 : 40.0;

  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder);

  // Outer shadow circle
  final shadowPaint = Paint()
    ..color = Colors.black26
    ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4);
  canvas.drawCircle(
    Offset(size / 2 + 2, size / 2 + 2),
    size / 2 - 2,
    shadowPaint,
  );

  // Filled circle (urgency color)
  final fillPaint = Paint()..color = color;
  canvas.drawCircle(
    Offset(size / 2, size / 2),
    size / 2 - 4,
    fillPaint,
  );

  // White border ring
  final borderPaint = Paint()
    ..color = Colors.white
    ..style = PaintingStyle.stroke
    ..strokeWidth = 3;
  canvas.drawCircle(
    Offset(size / 2, size / 2),
    size / 2 - 4,
    borderPaint,
  );

  // Own report: draw star badge (top-right)
  if (isOwn) {
    final starPaint = Paint()..color = Colors.amber.shade600;
    canvas.drawCircle(
      Offset(size - 8, 8),
      7,
      starPaint,
    );
    final tp = TextPainter(
      text: const TextSpan(
        text: '★',
        style: TextStyle(
          color: Colors.white,
          fontSize: 9,
          fontWeight: FontWeight.bold,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, Offset(size - 12, 3));
  }

  final img = await recorder
      .endRecording()
      .toImage(size.toInt(), size.toInt());
  final bytes = await img.toByteData(format: ui.ImageByteFormat.png);

  return BitmapDescriptor.fromBytes(bytes!.buffer.asUint8List());
}

/// Cluster icon with count bubble.
Future<BitmapDescriptor> buildClusterIcon(int count) async {
  const size = 56.0;
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder);

  final paint = Paint()..color = const Color(0xFF1565C0);
  canvas.drawCircle(
    const Offset(size / 2, size / 2),
    size / 2 - 2,
    paint,
  );

  final borderPaint = Paint()
    ..color = Colors.white
    ..style = PaintingStyle.stroke
    ..strokeWidth = 3;
  canvas.drawCircle(
    const Offset(size / 2, size / 2),
    size / 2 - 2,
    borderPaint,
  );

  final tp = TextPainter(
    text: TextSpan(
      text: count > 99 ? '99+' : '$count',
      style: const TextStyle(
        color: Colors.white,
        fontSize: 16,
        fontWeight: FontWeight.bold,
      ),
    ),
    textDirection: TextDirection.ltr,
  )..layout();
  tp.paint(
    canvas,
    Offset(
      size / 2 - tp.width / 2,
      size / 2 - tp.height / 2,
    ),
  );

  final img = await recorder
      .endRecording()
      .toImage(size.toInt(), size.toInt());
  final bytes = await img.toByteData(format: ui.ImageByteFormat.png);
  return BitmapDescriptor.fromBytes(bytes!.buffer.asUint8List());
}
