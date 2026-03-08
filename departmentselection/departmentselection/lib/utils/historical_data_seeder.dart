import 'dart:math';
import 'package:cloud_firestore/cloud_firestore.dart';

class HistoricalDataSeeder {
  static final _db = FirebaseFirestore.instance;
  static final _random = Random();

  static const List<Map<String, dynamic>> _knownHotspots = [
    {'name': 'Avinashi Road', 'lat': 11.0219, 'lon': 76.9756, 'issueTypes': ['Pothole', 'Road Crack'], 'frequency': 12},
    {'name': 'Gandhipuram Junction', 'lat': 11.0168, 'lon': 76.9634, 'issueTypes': ['Drainage Overflow', 'Garbage Pile'], 'frequency': 8},
    {'name': 'RS Puram', 'lat': 11.0065, 'lon': 76.9523, 'issueTypes': ['Pothole', 'Water Leak'], 'frequency': 6},
    {'name': 'Saibaba Colony', 'lat': 11.0284, 'lon': 76.9442, 'issueTypes': ['Streetlight Broken', 'Pothole'], 'frequency': 5},
    {'name': 'Peelamedu', 'lat': 11.0288, 'lon': 77.0160, 'issueTypes': ['Road Crack', 'Drainage Overflow'], 'frequency': 7},
    {'name': 'Singanallur', 'lat': 10.9898, 'lon': 77.0156, 'issueTypes': ['Pothole', 'Garbage Pile'], 'frequency': 9},
    {'name': 'Hopes College', 'lat': 11.0107, 'lon': 76.9687, 'issueTypes': ['Water Leak', 'Pothole'], 'frequency': 4},
    {'name': 'Ukkadam', 'lat': 10.9924, 'lon': 76.9610, 'issueTypes': ['Drainage Overflow', 'Garbage Pile'], 'frequency': 10},
  ];

  static const _urgencies = ['Low', 'Low', 'Medium', 'Medium', 'Medium', 'High', 'High', 'Critical'];
  static const _statuses = ['Resolved', 'Resolved', 'Resolved', 'Reported', 'In Progress'];

  static Future<bool> isSeeded() async {
    final snap = await _db.collection('historical_complaints').limit(1).get();
    return snap.docs.isNotEmpty;
  }

  static Future<void> seedIfNeeded() async {
    if (await isSeeded()) return;

    WriteBatch batch = _db.batch();
    final now = DateTime.now();
    int docCount = 0;

    for (final hotspot in _knownHotspots) {
      final freq = hotspot['frequency'] as int;
      final issueTypes = hotspot['issueTypes'] as List<dynamic>;
      final name = hotspot['name'] as String;
      final nameId = name.replaceAll(' ', '_');

      for (int month = 0; month < 6; month++) {
        final count = (freq * (0.7 + _random.nextDouble() * 0.6)).round();
        for (int i = 0; i < count; i++) {
          final daysAgo = (month * 30) + _random.nextInt(30);
          final reportDate = now.subtract(Duration(days: daysAgo));
          final lat = (hotspot['lat'] as double) + (_random.nextDouble() - 0.5) * 0.008;
          final lon = (hotspot['lon'] as double) + (_random.nextDouble() - 0.5) * 0.008;
          final issueType = issueTypes[_random.nextInt(issueTypes.length)] as String;
          final urgency = _urgencies[_random.nextInt(_urgencies.length)];
          final status = _statuses[_random.nextInt(_statuses.length)];
          final docId = 'hist_${nameId}_${month}_$i';
          final ref = _db.collection('historical_complaints').doc(docId);
          batch.set(ref, {
            'area_name': name,
            'latitude': lat,
            'longitude': lon,
            'issue_type': issueType,
            'urgency': urgency,
            'status': status,
            'reported_date': Timestamp.fromDate(reportDate),
            'is_simulated': true,
            'severity_score': 0.3 + _random.nextDouble() * 0.6,
          });
          docCount++;
          if (docCount % 490 == 0) {
            await batch.commit();
            batch = _db.batch();
          }
        }
      }
    }
    if (docCount % 490 != 0) await batch.commit();
  }
}
