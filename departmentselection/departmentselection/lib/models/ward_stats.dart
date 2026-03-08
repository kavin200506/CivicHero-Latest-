import 'package:flutter/material.dart';

class WardStats {
  final int wardNo;
  final String wardName;
  final String constituency;
  final String mlaName;
  final int totalComplaints;
  final int unresolvedCount;
  final int resolvedCount;
  final int criticalCount;
  final double avgResolutionHours;
  final double? totalBudgetRequired;
  final Map<String, int> issueTypeBreakdown;
  final double avgSeverityScore;
  final int overdueCount;
  final PerformanceGrade grade;

  const WardStats({
    required this.wardNo,
    required this.wardName,
    required this.constituency,
    required this.mlaName,
    required this.totalComplaints,
    required this.unresolvedCount,
    required this.resolvedCount,
    required this.criticalCount,
    required this.avgResolutionHours,
    this.totalBudgetRequired,
    required this.issueTypeBreakdown,
    required this.avgSeverityScore,
    required this.overdueCount,
    required this.grade,
  });

  double get resolutionRate =>
      totalComplaints == 0 ? 0 : resolvedCount / totalComplaints;
}

class ConstituencyStats {
  final String constituency;
  final String mlaName;
  final List<WardStats> wards;
  final int totalComplaints;
  final int unresolvedCount;
  final int resolvedCount;
  final double avgResolutionHours;
  final double? totalBudgetRequired;
  final int criticalCount;
  final double avgSeverityScore;
  final PerformanceGrade grade;
  final int rank;

  const ConstituencyStats({
    required this.constituency,
    required this.mlaName,
    required this.wards,
    required this.totalComplaints,
    required this.unresolvedCount,
    required this.resolvedCount,
    required this.avgResolutionHours,
    this.totalBudgetRequired,
    required this.criticalCount,
    required this.avgSeverityScore,
    required this.grade,
    required this.rank,
  });

  double get resolutionRate =>
      totalComplaints == 0 ? 0 : resolvedCount / totalComplaints;
}

enum PerformanceGrade { A, B, C, D, F }

extension GradeExt on PerformanceGrade {
  String get label {
    switch (this) {
      case PerformanceGrade.A:
        return 'A';
      case PerformanceGrade.B:
        return 'B';
      case PerformanceGrade.C:
        return 'C';
      case PerformanceGrade.D:
        return 'D';
      case PerformanceGrade.F:
        return 'F';
    }
  }

  Color get color {
    switch (this) {
      case PerformanceGrade.A:
        return const Color(0xFF4CAF50);
      case PerformanceGrade.B:
        return const Color(0xFF8BC34A);
      case PerformanceGrade.C:
        return const Color(0xFFFF9800);
      case PerformanceGrade.D:
        return const Color(0xFFFF5722);
      case PerformanceGrade.F:
        return const Color(0xFFF44336);
    }
  }

  String get emoji {
    switch (this) {
      case PerformanceGrade.A:
        return '🟢';
      case PerformanceGrade.B:
        return '🟡';
      case PerformanceGrade.C:
        return '🟠';
      case PerformanceGrade.D:
        return '🔴';
      case PerformanceGrade.F:
        return '🔴';
    }
  }
}
