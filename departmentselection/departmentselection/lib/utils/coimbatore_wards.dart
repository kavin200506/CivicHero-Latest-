class CoimbatoreWard {
  final int wardNo;
  final String wardName;
  final String constituency;
  final String mlaName;
  final double centerLat;
  final double centerLon;

  const CoimbatoreWard({
    required this.wardNo,
    required this.wardName,
    required this.constituency,
    required this.mlaName,
    required this.centerLat,
    required this.centerLon,
  });
}

class CoimbatoreWards {
  static const List<CoimbatoreWard> wards = [
    CoimbatoreWard(wardNo: 1, wardName: 'Ukkadam', constituency: 'Coimbatore North', mlaName: 'S. Murugesan', centerLat: 10.9924, centerLon: 76.9610),
    CoimbatoreWard(wardNo: 2, wardName: 'Singanallur', constituency: 'Coimbatore North', mlaName: 'S. Murugesan', centerLat: 10.9898, centerLon: 77.0156),
    CoimbatoreWard(wardNo: 3, wardName: 'Ramanathapuram', constituency: 'Coimbatore North', mlaName: 'S. Murugesan', centerLat: 10.9979, centerLon: 76.9817),
    CoimbatoreWard(wardNo: 4, wardName: 'Kurichi', constituency: 'Coimbatore North', mlaName: 'S. Murugesan', centerLat: 10.9755, centerLon: 76.9594),
    CoimbatoreWard(wardNo: 5, wardName: 'RS Puram', constituency: 'Coimbatore South', mlaName: 'Amman Arjunan', centerLat: 11.0065, centerLon: 76.9523),
    CoimbatoreWard(wardNo: 6, wardName: 'Race Course', constituency: 'Coimbatore South', mlaName: 'Amman Arjunan', centerLat: 11.0115, centerLon: 76.9589),
    CoimbatoreWard(wardNo: 7, wardName: 'Peelamedu', constituency: 'Coimbatore South', mlaName: 'Amman Arjunan', centerLat: 11.0288, centerLon: 77.0160),
    CoimbatoreWard(wardNo: 8, wardName: 'Hopes College', constituency: 'Coimbatore South', mlaName: 'Amman Arjunan', centerLat: 11.0107, centerLon: 76.9687),
    CoimbatoreWard(wardNo: 9, wardName: 'Gandhipuram', constituency: 'Gandhipuram', mlaName: 'N. Karthik', centerLat: 11.0168, centerLon: 76.9634),
    CoimbatoreWard(wardNo: 10, wardName: 'Town Hall', constituency: 'Gandhipuram', mlaName: 'N. Karthik', centerLat: 11.0165, centerLon: 76.9557),
    CoimbatoreWard(wardNo: 11, wardName: 'Sugunapuram', constituency: 'Gandhipuram', mlaName: 'N. Karthik', centerLat: 11.0210, centerLon: 76.9598),
    CoimbatoreWard(wardNo: 12, wardName: 'Saravanampatti', constituency: 'Singanallur', mlaName: 'T. Selvam', centerLat: 11.0660, centerLon: 77.0260),
    CoimbatoreWard(wardNo: 13, wardName: 'Kalapatti', constituency: 'Singanallur', mlaName: 'T. Selvam', centerLat: 11.0520, centerLon: 77.0350),
    CoimbatoreWard(wardNo: 14, wardName: 'Vadavalli', constituency: 'Singanallur', mlaName: 'T. Selvam', centerLat: 11.0194, centerLon: 76.9112),
    CoimbatoreWard(wardNo: 15, wardName: 'Saibaba Colony', constituency: 'Kavundampalayam', mlaName: 'R. Rajendran', centerLat: 11.0284, centerLon: 76.9442),
    CoimbatoreWard(wardNo: 16, wardName: 'Kavundampalayam', constituency: 'Kavundampalayam', mlaName: 'R. Rajendran', centerLat: 11.0459, centerLon: 76.9423),
    CoimbatoreWard(wardNo: 17, wardName: 'Ondipudur', constituency: 'Kavundampalayam', mlaName: 'R. Rajendran', centerLat: 11.0059, centerLon: 77.0255),
    CoimbatoreWard(wardNo: 18, wardName: 'Podanur', constituency: 'Kinathukadavu', mlaName: 'M. Vijayakumar', centerLat: 10.9729, centerLon: 76.9794),
    CoimbatoreWard(wardNo: 19, wardName: 'Velandipalayam', constituency: 'Kinathukadavu', mlaName: 'M. Vijayakumar', centerLat: 11.0354, centerLon: 76.9843),
    CoimbatoreWard(wardNo: 20, wardName: 'Avinashi Road', constituency: 'Coimbatore North', mlaName: 'S. Murugesan', centerLat: 11.0219, centerLon: 76.9756),
  ];

  static CoimbatoreWard? findNearestWard(double lat, double lon) {
    if (wards.isEmpty) return null;
    CoimbatoreWard? nearest;
    double minDist = double.infinity;
    for (final ward in wards) {
      final dist = _distSq(lat, lon, ward.centerLat, ward.centerLon);
      if (dist < minDist) {
        minDist = dist;
        nearest = ward;
      }
    }
    return minDist < 0.0009 ? nearest : null;
  }

  static double _distSq(double lat1, double lon1, double lat2, double lon2) {
    final dLat = lat2 - lat1;
    final dLon = lon2 - lon1;
    return dLat * dLat + dLon * dLon;
  }

  static List<String> get constituencies =>
      wards.map((w) => w.constituency).toSet().toList()..sort();

  static List<CoimbatoreWard> wardsInConstituency(String constituency) =>
      wards.where((w) => w.constituency == constituency).toList();
}
