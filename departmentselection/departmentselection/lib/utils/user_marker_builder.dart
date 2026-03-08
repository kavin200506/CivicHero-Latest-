import 'dart:math';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

Future<BitmapDescriptor> buildUserLocationIcon({
  double bearing = 0.0,
  double pulseOpacity = 0.2,
}) async {
  const size = 80.0;
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder);

  // Outer pulsing ring (semi-transparent)
  final pulsePaint = Paint()
    ..color = const Color(0xFF1565C0).withOpacity(pulseOpacity);
  canvas.drawCircle(
    const Offset(size / 2, size / 2),
    size / 2 - 2,
    pulsePaint,
  );

  // Middle ring
  final midPaint = Paint()
    ..color = const Color(0xFF1565C0).withOpacity(0.35);
  canvas.drawCircle(
    const Offset(size / 2, size / 2),
    size / 2 - 14,
    midPaint,
  );

  // White circle base
  final whitePaint = Paint()..color = Colors.white;
  canvas.drawCircle(
    const Offset(size / 2, size / 2),
    size / 2 - 24,
    whitePaint,
  );

  // Blue filled inner circle
  final bluePaint = Paint()..color = const Color(0xFF1565C0);
  canvas.drawCircle(
    const Offset(size / 2, size / 2),
    size / 2 - 28,
    bluePaint,
  );

  // Direction arrow (triangle pointing up), rotate by bearing
  canvas.save();
  canvas.translate(size / 2, size / 2);
  canvas.rotate(bearing * pi / 180);
  canvas.translate(-size / 2, -size / 2);

  final arrowPaint = Paint()
    ..color = Colors.white
    ..style = PaintingStyle.fill;

  final arrowPath = Path();
  arrowPath.moveTo(size / 2, size / 2 - 18);
  arrowPath.lineTo(size / 2 - 7, size / 2 - 6);
  arrowPath.lineTo(size / 2 + 7, size / 2 - 6);
  arrowPath.close();
  canvas.drawPath(arrowPath, arrowPaint);
  canvas.restore();

  final img = await recorder
      .endRecording()
      .toImage(size.toInt(), size.toInt());
  final bytes = await img.toByteData(format: ui.ImageByteFormat.png);

  return BitmapDescriptor.fromBytes(bytes!.buffer.asUint8List());
}
