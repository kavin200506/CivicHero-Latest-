import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:flutter_polyline_points/flutter_polyline_points.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

class DirectionsResult {
  final List<LatLng> polylinePoints;
  final String distance;
  final String duration;

  DirectionsResult({
    required this.polylinePoints,
    required this.distance,
    required this.duration,
  });
}

Future<DirectionsResult?> getDirections({
  required LatLng origin,
  required LatLng destination,
  required String apiKey,
}) async {
  final url = Uri.parse(
    'https://maps.googleapis.com/maps/api/directions/json'
    '?origin=${origin.latitude},${origin.longitude}'
    '&destination=${destination.latitude},${destination.longitude}'
    '&mode=driving'
    '&key=$apiKey',
  );

  try {
    final response = await http.get(url);
    final data = json.decode(response.body) as Map<String, dynamic>;

    if (data['status'] != 'OK') return null;

    final routes = data['routes'] as List<dynamic>;
    if (routes.isEmpty) return null;
    final route = routes[0] as Map<String, dynamic>;
    final legs = route['legs'] as List<dynamic>;
    if (legs.isEmpty) return null;
    final leg = legs[0] as Map<String, dynamic>;

    final overviewPolyline = route['overview_polyline'] as Map<String, dynamic>?;
    if (overviewPolyline == null) return null;
    final encoded = overviewPolyline['points'] as String?;
    if (encoded == null || encoded.isEmpty) return null;

    final polylineDecoder = PolylinePoints();
    final decoded = polylineDecoder.decodePolyline(encoded);

    final points = decoded
        .map((p) => LatLng(p.latitude, p.longitude))
        .toList();

    final distance = (leg['distance'] as Map<String, dynamic>?)?['text'] as String? ?? '';
    final duration = (leg['duration'] as Map<String, dynamic>?)?['text'] as String? ?? '';

    return DirectionsResult(
      polylinePoints: points,
      distance: distance,
      duration: duration,
    );
  } catch (_) {
    return null;
  }
}
