import 'dart:math';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'weather_service.dart';

class HotspotZone {
  final String id;
  final double centerLat;
  final double centerLon;
  final double radiusKm;
  final double riskScore;
  final RiskLevel riskLevel;
  final int historicalCount;
  final int recentCount;
  final double recurrenceRate;
  final String dominantIssueType;
  final double confidence;
  final String prediction;
  final List<LatLng> polygon;
  final DateTime predictedFor;
  final List<String> contributingFactors;

  const HotspotZone({
    required this.id,
    required this.centerLat,
    required this.centerLon,
    required this.radiusKm,
    required this.riskScore,
    required this.riskLevel,
    required this.historicalCount,
    required this.recentCount,
    required this.recurrenceRate,
    required this.dominantIssueType,
    required this.confidence,
    required this.prediction,
    required this.polygon,
    required this.predictedFor,
    required this.contributingFactors,
  });
}

enum RiskLevel { low, moderate, high, critical }

class _ComplaintPoint {
  final double lat;
  final double lon;
  final String issueType;
  final String urgency;
  final DateTime reportedDate;
  final double severityScore;

  _ComplaintPoint({
    required this.lat,
    required this.lon,
    required this.issueType,
    required this.urgency,
    required this.reportedDate,
    required this.severityScore,
  });
}

class HotspotPredictionService {
  static final _db = FirebaseFirestore.instance;
  static const double _clusterThreshold = 0.012;
  static const int _minClusterSize = 3;
  static const double _halfLifeDays = 30.0;

  static Future<List<HotspotZone>> generatePredictions({WeatherData? weather}) async {
    final points = await _fetchAllComplaintPoints();
    if (points.length < _minClusterSize) return [];
    final clusters = _clusterPoints(points);
    final zones = <HotspotZone>[];
    for (int i = 0; i < clusters.length; i++) {
      final zone = _scoreCluster(id: 'hotspot_$i', points: clusters[i], weather: weather);
      if (zone != null) zones.add(zone);
    }
    zones.sort((a, b) => b.riskScore.compareTo(a.riskScore));
    return zones;
  }

  static Future<List<_ComplaintPoint>> _fetchAllComplaintPoints() async {
    final points = <_ComplaintPoint>[];

    try {
      final realSnap = await _db
          .collection('issues')
          .orderBy('reported_date', descending: true)
          .limit(500)
          .get();
      for (final doc in realSnap.docs) {
        final d = doc.data();
        final lat = (d['latitude'] as num?)?.toDouble();
        final lon = (d['longitude'] as num?)?.toDouble();
        if (lat == null || lon == null) continue;
        final reportedDate = _parseReportedDate(d['reported_date']);
        if (reportedDate == null) continue;
        points.add(_ComplaintPoint(
          lat: lat,
          lon: lon,
          issueType: d['issue_type'] as String? ?? 'Pothole',
          urgency: d['urgency'] as String? ?? 'Medium',
          reportedDate: reportedDate,
          severityScore: (d['severity_score'] as num?)?.toDouble() ?? 0.5,
        ));
      }
    } catch (_) {}

    try {
      final histSnap = await _db
          .collection('historical_complaints')
          .orderBy('reported_date', descending: true)
          .limit(500)
          .get();
      for (final doc in histSnap.docs) {
        final d = doc.data();
        final lat = (d['latitude'] as num?)?.toDouble();
        final lon = (d['longitude'] as num?)?.toDouble();
        if (lat == null || lon == null) continue;
        final reportedDate = _parseReportedDate(d['reported_date']);
        if (reportedDate == null) continue;
        points.add(_ComplaintPoint(
          lat: lat,
          lon: lon,
          issueType: d['issue_type'] as String? ?? 'Pothole',
          urgency: d['urgency'] as String? ?? 'Medium',
          reportedDate: reportedDate,
          severityScore: (d['severity_score'] as num?)?.toDouble() ?? 0.5,
        ));
      }
    } catch (_) {}

    return points;
  }

  static DateTime? _parseReportedDate(dynamic value) {
    if (value == null) return null;
    if (value is Timestamp) return value.toDate();
    if (value is String) return DateTime.tryParse(value);
    return null;
  }

  static List<List<_ComplaintPoint>> _clusterPoints(List<_ComplaintPoint> points) {
    final visited = List.filled(points.length, false);
    final clusters = <List<_ComplaintPoint>>[];
    for (int i = 0; i < points.length; i++) {
      if (visited[i]) continue;
      final cluster = <_ComplaintPoint>[];
      final queue = <int>[i];
      while (queue.isNotEmpty) {
        final idx = queue.removeAt(0);
        if (visited[idx]) continue;
        visited[idx] = true;
        cluster.add(points[idx]);
        for (int j = 0; j < points.length; j++) {
          if (visited[j]) continue;
          final dist = _euclideanDist(
            points[idx].lat, points[idx].lon,
            points[j].lat, points[j].lon,
          );
          if (dist < _clusterThreshold) queue.add(j);
        }
      }
      if (cluster.length >= _minClusterSize) clusters.add(cluster);
    }
    return clusters;
  }

  static HotspotZone? _scoreCluster({
    required String id,
    required List<_ComplaintPoint> points,
    WeatherData? weather,
  }) {
    if (points.isEmpty) return null;
    final now = DateTime.now();

    final centerLat = points.map((p) => p.lat).reduce((a, b) => a + b) / points.length;
    final centerLon = points.map((p) => p.lon).reduce((a, b) => a + b) / points.length;

    double totalWeight = 0.0;
    double recentWeight = 0.0;
    int recentCount = 0;
    for (final p in points) {
      final ageDays = now.difference(p.reportedDate).inDays.toDouble();
      final weight = exp(-log(2) * ageDays / _halfLifeDays);
      totalWeight += weight;
      if (ageDays <= 30) {
        recentWeight += weight;
        recentCount++;
      }
    }

    final oldestDate = points.map((p) => p.reportedDate).reduce((a, b) => a.isBefore(b) ? a : b);
    final monthsSpan = max(1.0, now.difference(oldestDate).inDays / 30.0);
    final recurrenceRate = totalWeight / monthsSpan;

    final typeCount = <String, int>{};
    for (final p in points) {
      typeCount[p.issueType] = (typeCount[p.issueType] ?? 0) + 1;
    }
    final dominantType = typeCount.entries.reduce((a, b) => a.value > b.value ? a : b).key;

    const persistenceWeights = <String, double>{
      'Pothole': 0.85,
      'Drainage Overflow': 0.80,
      'Road Crack': 0.75,
      'Water Leak': 0.70,
      'Garbage Pile': 0.65,
      'Streetlight Broken': 0.60,
    };
    final persistence = persistenceWeights[dominantType] ?? 0.65;

    final avgSeverity = points.map((p) => p.severityScore).reduce((a, b) => a + b) / points.length;

    final currentMonth = now.month;
    final sameMonthCount = points.where((p) => p.reportedDate.month == currentMonth).length;
    final seasonalBoost = (sameMonthCount / points.length) * 0.15;

    double weatherBoost = 0.0;
    if (weather != null && weather.isRaining) {
      final multiplier = WeatherService.getRiskMultiplier(weather, dominantType);
      weatherBoost = (multiplier - 1.0) * 0.2;
    }

    double riskScore = (recurrenceRate * 0.35) +
        (persistence * 0.20) +
        (avgSeverity * 0.20) +
        (recentWeight / max(1, points.length) * 0.15) +
        seasonalBoost +
        weatherBoost;
    riskScore = riskScore.clamp(0.0, 1.0);

    RiskLevel riskLevel;
    if (riskScore >= 0.72) {
      riskLevel = RiskLevel.critical;
    } else if (riskScore >= 0.52) {
      riskLevel = RiskLevel.high;
    } else if (riskScore >= 0.32) {
      riskLevel = RiskLevel.moderate;
    } else {
      riskLevel = RiskLevel.low;
    }

    final confidence = min(0.95, 0.40 + (points.length / 50.0 * 0.30) + (recentCount / 10.0 * 0.25));

    final radiusKm = (0.3 + (points.length / 30.0 * 0.4)).clamp(0.0, 1.1);
    final polygon = _generateCirclePolygon(centerLat: centerLat, centerLon: centerLon, radiusKm: radiusKm, points: 18);

    final factors = <String>[
      '${points.length} historical reports',
      '$recentCount reports in last 30 days',
      '${(persistence * 100).toInt()}% recurrence probability',
    ];
    if (seasonalBoost > 0.05) {
      factors.add('Seasonal pattern detected (month $currentMonth)');
    }
    if (weatherBoost > 0.02) {
      factors.add('Weather risk active (+${(weatherBoost * 100).toInt()}%)');
    }

    return HotspotZone(
      id: id,
      centerLat: centerLat,
      centerLon: centerLon,
      radiusKm: radiusKm,
      riskScore: riskScore,
      riskLevel: riskLevel,
      historicalCount: points.length,
      recentCount: recentCount,
      recurrenceRate: recurrenceRate,
      dominantIssueType: dominantType,
      confidence: confidence,
      prediction: '${(confidence * 100).toInt()}% probability of $dominantType in next 30 days',
      polygon: polygon,
      predictedFor: now.add(const Duration(days: 30)),
      contributingFactors: factors,
    );
  }

  static List<LatLng> _generateCirclePolygon({
    required double centerLat,
    required double centerLon,
    required double radiusKm,
    int points = 18,
  }) {
    const earthRadius = 6371.0;
    final latRad = centerLat * pi / 180;
    final polygon = <LatLng>[];
    for (int i = 0; i <= points; i++) {
      final angle = (2 * pi * i) / points;
      final dLat = (radiusKm / earthRadius) * cos(angle) * (180 / pi);
      final dLon = (radiusKm / earthRadius) * sin(angle) / cos(latRad) * (180 / pi);
      polygon.add(LatLng(centerLat + dLat, centerLon + dLon));
    }
    return polygon;
  }

  static double _euclideanDist(double lat1, double lon1, double lat2, double lon2) {
    final dLat = lat2 - lat1;
    final dLon = lon2 - lon1;
    return sqrt(dLat * dLat + dLon * dLon);
  }
}
