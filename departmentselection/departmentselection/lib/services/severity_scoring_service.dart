import 'package:flutter/material.dart';

class SeverityResult {
  final double score;
  final String percentage;
  final String level;
  final String description;
  final String urgency;
  final Color color;
  final List<String> factors;

  SeverityResult({
    required this.score,
    required this.percentage,
    required this.level,
    required this.description,
    required this.urgency,
    required this.color,
    required this.factors,
  });
}

class SeverityScore {
  /// Calculate severity from AI confidence + issue type + optional description.
  static SeverityResult calculate({
    required String issueType,
    required double aiConfidence,
    String? description,
  }) {
    double score = aiConfidence;

    final typeWeights = <String, double>{
      'Pothole': 0.85,
      'Drainage Overflow': 0.80,
      'Water Leak': 0.75,
      'Road Crack': 0.70,
      'Garbage Pile': 0.60,
      'Streetlight Broken': 0.65,
    };
    final weight = typeWeights[issueType] ?? 0.70;
    score = (score * 0.6) + (weight * 0.4);

    if (description != null && description.isNotEmpty) {
      final lower = description.toLowerCase();
      const urgentWords = [
        'large', 'huge', 'deep', 'dangerous', 'critical', 'accident',
        'major', 'severe', 'serious', 'big', 'emergency',
      ];
      const moderateWords = [
        'medium', 'moderate', 'noticeable', 'growing', 'widening',
      ];
      if (urgentWords.any((w) => lower.contains(w))) {
        score = (score + 0.15).clamp(0.0, 1.0);
      } else if (moderateWords.any((w) => lower.contains(w))) {
        score = (score + 0.07).clamp(0.0, 1.0);
      }
    }

    final level = _scoreToLevel(score);
    final urgency = level;

    final factors = <String>[
      'AI confidence: ${(aiConfidence * 100).toStringAsFixed(0)}%',
      'Issue type risk: ${(weight * 100).toStringAsFixed(0)}%',
    ];
    if (description != null && description.isNotEmpty) {
      factors.add('Description analysis applied');
    }

    return SeverityResult(
      score: score,
      percentage: '${(score * 100).toStringAsFixed(0)}%',
      level: level,
      urgency: urgency,
      description: _levelDescription(level, issueType),
      color: _levelColor(level),
      factors: factors,
    );
  }

  static String _scoreToLevel(double score) {
    if (score >= 0.80) return 'Critical';
    if (score >= 0.60) return 'High';
    if (score >= 0.40) return 'Medium';
    return 'Low';
  }

  static String _levelDescription(String level, String issueType) {
    switch (level) {
      case 'Critical':
        return '$issueType poses immediate danger to public safety. Urgent repair required.';
      case 'High':
        return '$issueType is a significant hazard requiring prompt attention.';
      case 'Medium':
        return '$issueType needs scheduled repair within the week.';
      default:
        return '$issueType is a minor issue. Routine maintenance recommended.';
    }
  }

  static Color _levelColor(String level) {
    switch (level) {
      case 'Critical':
        return const Color(0xFF880E4F);
      case 'High':
        return const Color(0xFFF44336);
      case 'Medium':
        return const Color(0xFFFF9800);
      default:
        return const Color(0xFF4CAF50);
    }
  }
}
