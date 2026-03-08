class CostBreakdownItem {
  final String label;
  final double amount;
  final String formatted;

  CostBreakdownItem({
    required this.label,
    required this.amount,
    required this.formatted,
  });
}

class RepairCostResult {
  final double estimatedCost;
  final String formattedCost;
  final String range;
  final String roadType;
  final String methodology;
  final List<CostBreakdownItem> breakdown;

  RepairCostResult({
    required this.estimatedCost,
    required this.formattedCost,
    required this.range,
    required this.roadType,
    required this.methodology,
    required this.breakdown,
  });
}

class RepairCostService {
  static const Map<String, List<double>> _baseCosts = {
    'Pothole': [3000, 8000, 25000],
    'Road Crack': [2000, 6000, 18000],
    'Drainage Overflow': [5000, 15000, 45000],
    'Water Leak': [8000, 20000, 60000],
    'Streetlight Broken': [2500, 6000, 12000],
    'Garbage Pile': [500, 1500, 4000],
  };

  static const Map<String, double> _roadMultipliers = {
    'highway': 2.8,
    'main': 1.8,
    'arterial': 1.6,
    'ring': 2.2,
    'bypass': 2.5,
    'local': 1.0,
    'street': 1.0,
    'lane': 0.8,
    'default': 1.2,
  };

  static const double _labourRatio = 0.35;
  static const double _materialRatio = 0.50;
  static const double _equipmentRatio = 0.15;

  static RepairCostResult calculate({
    required String issueType,
    required double severityScore,
    required String urgency,
    String? address,
  }) {
    final costs = _baseCosts[issueType] ?? _baseCosts['Pothole']!;
    final lowCost = costs[0];
    final midCost = costs[1];
    final highCost = costs[2];

    double baseCost;
    if (severityScore <= 0.5) {
      baseCost = lowCost + (midCost - lowCost) * (severityScore / 0.5);
    } else {
      baseCost = midCost + (highCost - midCost) * ((severityScore - 0.5) / 0.5);
    }

    final roadType = _detectRoadType(address);
    final multiplier = _roadMultipliers[roadType] ?? _roadMultipliers['default']!;
    baseCost *= multiplier;

    double urgencyFactor = 1.0;
    switch (urgency) {
      case 'Critical':
        urgencyFactor = 1.20;
        break;
      case 'High':
        urgencyFactor = 1.10;
        break;
      case 'Medium':
        urgencyFactor = 1.05;
        break;
      default:
        urgencyFactor = 1.0;
    }
    final finalCost = baseCost * urgencyFactor;

    final labour = finalCost * _labourRatio;
    final material = finalCost * _materialRatio;
    final equipment = finalCost * _equipmentRatio;

    final breakdown = <CostBreakdownItem>[
      CostBreakdownItem(
        label: 'Materials',
        amount: material,
        formatted: _formatINR(material),
      ),
      CostBreakdownItem(
        label: 'Labour',
        amount: labour,
        formatted: _formatINR(labour),
      ),
      CostBreakdownItem(
        label: 'Equipment',
        amount: equipment,
        formatted: _formatINR(equipment),
      ),
      if (urgency == 'Critical' || urgency == 'High')
        CostBreakdownItem(
          label: 'Emergency Surcharge',
          amount: finalCost - baseCost,
          formatted: _formatINR(finalCost - baseCost),
        ),
    ];

    final lowRange = finalCost * 0.80;
    final highRange = finalCost * 1.20;

    final roadLabel =
        roadType[0].toUpperCase() + roadType.substring(1);
    final methodology =
        '$issueType on $roadLabel road. '
        'Severity ${(severityScore * 100).toStringAsFixed(0)}%. '
        '${urgency != 'Low' ? '$urgency urgency surcharge applied.' : ''}';

    return RepairCostResult(
      estimatedCost: finalCost,
      formattedCost: _formatINR(finalCost),
      range: '${_formatINR(lowRange)} – ${_formatINR(highRange)}',
      roadType: roadLabel,
      methodology: methodology,
      breakdown: breakdown,
    );
  }

  static String _detectRoadType(String? address) {
    if (address == null) return 'default';
    final lower = address.toLowerCase();
    if (lower.contains('highway') || lower.contains('nh') || lower.contains('sh')) {
      return 'highway';
    }
    if (lower.contains('bypass')) return 'bypass';
    if (lower.contains('ring')) return 'ring';
    if (lower.contains('arterial')) return 'arterial';
    if (lower.contains('main')) return 'main';
    if (lower.contains('lane')) return 'lane';
    if (lower.contains('street')) return 'street';
    return 'default';
  }

  /// Public static for use in budget banners and cards.
  static String formatINR(double amount) {
    return _formatINR(amount);
  }

  static String _formatINR(double amount) {
    final rounded = amount.round();
    if (rounded >= 10000000) {
      return '₹${(rounded / 10000000).toStringAsFixed(1)} Cr';
    }
    if (rounded >= 100000) {
      return '₹${(rounded / 100000).toStringAsFixed(1)} L';
    }
    if (rounded >= 1000) {
      final s = rounded.toString();
      if (s.length > 3) {
        return '₹${s.substring(0, s.length - 3)},${s.substring(s.length - 3)}';
      }
    }
    return '₹$rounded';
  }
}
