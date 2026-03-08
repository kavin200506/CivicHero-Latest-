import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/complaint.dart';
import '../models/ward_stats.dart';
import '../utils/coimbatore_wards.dart';

class AccountabilityAnalyticsService {
  static final _db = FirebaseFirestore.instance;

  static Future<Map<String, dynamic>> generateReport() async {
    final snap = await _db
        .collection('issues')
        .orderBy('reported_date', descending: true)
        .limit(1000)
        .get();

    final complaints = <Complaint>[];
    for (final d in snap.docs) {
      final map = Map<String, dynamic>.from(d.data());
      map['complain_id'] = d.id;
      if (map['reported_date'] is Timestamp) {
        map['reported_date'] =
            (map['reported_date'] as Timestamp).toDate().toIso8601String();
      }
      complaints.add(Complaint.fromMap(map));
    }

    final Map<int, List<Complaint>> wardComplaints = {};
    for (final c in complaints) {
      if (c.latitude == 0 && c.longitude == 0) continue;
      final ward =
          CoimbatoreWards.findNearestWard(c.latitude, c.longitude);
      if (ward != null) {
        wardComplaints.putIfAbsent(ward.wardNo, () => []).add(c);
      }
    }

    final wardStatsList = <WardStats>[];
    for (final ward in CoimbatoreWards.wards) {
      final wComplaints = wardComplaints[ward.wardNo] ?? [];
      wardStatsList.add(_computeWardStats(ward, wComplaints));
    }

    final Map<String, List<WardStats>> constMap = {};
    for (final ws in wardStatsList) {
      constMap.putIfAbsent(ws.constituency, () => []).add(ws);
    }

    final constStatsList = <ConstituencyStats>[];
    for (final entry in constMap.entries) {
      constStatsList.add(_computeConstituencyStats(entry.key, entry.value));
    }

    constStatsList.sort(
        (a, b) => b.unresolvedCount.compareTo(a.unresolvedCount));
    final ranked = constStatsList.asMap().entries.map((e) {
      final v = e.value;
      return ConstituencyStats(
        constituency: v.constituency,
        mlaName: v.mlaName,
        wards: v.wards,
        totalComplaints: v.totalComplaints,
        unresolvedCount: v.unresolvedCount,
        resolvedCount: v.resolvedCount,
        avgResolutionHours: v.avgResolutionHours,
        totalBudgetRequired: v.totalBudgetRequired,
        criticalCount: v.criticalCount,
        avgSeverityScore: v.avgSeverityScore,
        grade: v.grade,
        rank: e.key + 1,
      );
    }).toList();

    return {
      'ward_stats': wardStatsList,
      'constituency_stats': ranked,
      'total_complaints': complaints.length,
      'total_unresolved':
          complaints.where((c) => c.status != 'Resolved').length,
      'total_resolved': complaints.where((c) => c.status == 'Resolved').length,
      'generated_at': DateTime.now(),
    };
  }

  static WardStats _computeWardStats(
      CoimbatoreWard ward, List<Complaint> complaints) {
    final now = DateTime.now();
    final unresolved =
        complaints.where((c) => c.status != 'Resolved').toList();
    final resolved = complaints.where((c) => c.status == 'Resolved').toList();
    final critical =
        complaints.where((c) => c.urgency == 'Critical').toList();

    final overdue = unresolved.where((c) {
      final age = now.difference(c.reportedDate).inDays;
      return age > 7;
    }).length;

    double avgResolutionHrs = 0;
    if (resolved.isNotEmpty) {
      final totalHrs = resolved.fold<double>(0.0, (prev, c) {
        if (c.resolvedAt != null) {
          return prev +
              c.resolvedAt!.difference(c.reportedDate).inHours.toDouble();
        }
        return prev;
      });
      avgResolutionHrs = totalHrs / resolved.length;
    }

    final totalBudget = complaints
        .where((c) =>
            c.estimatedRepairCost != null && c.status != 'Resolved')
        .fold(0.0, (s, c) => s + c.estimatedRepairCost!);

    final Map<String, int> typeBreakdown = {};
    for (final c in complaints) {
      typeBreakdown[c.issueType] = (typeBreakdown[c.issueType] ?? 0) + 1;
    }

    double avgSeverity = 0;
    final withSeverity =
        complaints.where((c) => c.severityScore != null).toList();
    if (withSeverity.isNotEmpty) {
      avgSeverity = withSeverity.fold(
              0.0, (s, c) => s + (c.severityScore ?? 0)) /
          withSeverity.length;
    }

    final grade = _calcGrade(
      unresolvedCount: unresolved.length,
      totalComplaints: complaints.length,
      avgResolutionHours: avgResolutionHrs,
      overdueCount: overdue,
    );

    return WardStats(
      wardNo: ward.wardNo,
      wardName: ward.wardName,
      constituency: ward.constituency,
      mlaName: ward.mlaName,
      totalComplaints: complaints.length,
      unresolvedCount: unresolved.length,
      resolvedCount: resolved.length,
      criticalCount: critical.length,
      avgResolutionHours: avgResolutionHrs,
      totalBudgetRequired: totalBudget > 0 ? totalBudget : null,
      issueTypeBreakdown: typeBreakdown,
      avgSeverityScore: avgSeverity,
      overdueCount: overdue,
      grade: grade,
    );
  }

  static ConstituencyStats _computeConstituencyStats(
      String constituency, List<WardStats> wards) {
    final mlaName = wards.isNotEmpty ? wards.first.mlaName : 'Unknown';
    final total = wards.fold(0, (s, w) => s + w.totalComplaints);
    final unresolved = wards.fold(0, (s, w) => s + w.unresolvedCount);
    final resolved = wards.fold(0, (s, w) => s + w.resolvedCount);
    final critical = wards.fold(0, (s, w) => s + w.criticalCount);

    double totalResHrs = wards.fold(
        0.0, (s, w) => s + (w.avgResolutionHours * w.resolvedCount));
    final totalResolved = wards.fold(0, (s, w) => s + w.resolvedCount);
    final avgResHrs =
        totalResolved > 0 ? totalResHrs / totalResolved : 0.0;

    double? totalBudget;
    final budgetWards =
        wards.where((w) => w.totalBudgetRequired != null).toList();
    if (budgetWards.isNotEmpty) {
      totalBudget = budgetWards.fold<double>(
          0.0, (double s, w) => s + (w.totalBudgetRequired ?? 0.0));
    }

    double avgSev = 0;
    final sevWards = wards.where((w) => w.avgSeverityScore > 0).toList();
    if (sevWards.isNotEmpty) {
      avgSev = sevWards.fold(0.0, (s, w) => s + w.avgSeverityScore) /
          sevWards.length;
    }

    final grade = _calcGrade(
      unresolvedCount: unresolved,
      totalComplaints: total,
      avgResolutionHours: avgResHrs,
      overdueCount: wards.fold(0, (s, w) => s + w.overdueCount),
    );

    return ConstituencyStats(
      constituency: constituency,
      mlaName: mlaName,
      wards: wards,
      totalComplaints: total,
      unresolvedCount: unresolved,
      resolvedCount: resolved,
      avgResolutionHours: avgResHrs,
      totalBudgetRequired: totalBudget,
      criticalCount: critical,
      avgSeverityScore: avgSev,
      grade: grade,
      rank: 0,
    );
  }

  static PerformanceGrade _calcGrade({
    required int unresolvedCount,
    required int totalComplaints,
    required double avgResolutionHours,
    required int overdueCount,
  }) {
    if (totalComplaints == 0) return PerformanceGrade.A;
    double score = 100.0;
    final unresolvedRatio = unresolvedCount / totalComplaints;
    score -= unresolvedRatio * 40;
    if (avgResolutionHours > 0) {
      if (avgResolutionHours > 168) {
        score -= 30;
      } else if (avgResolutionHours > 72) {
        score -= 20;
      } else if (avgResolutionHours > 48) {
        score -= 10;
      }
    }
    score -= (overdueCount * 3).clamp(0, 20).toDouble();
    if (score >= 80) return PerformanceGrade.A;
    if (score >= 65) return PerformanceGrade.B;
    if (score >= 50) return PerformanceGrade.C;
    if (score >= 35) return PerformanceGrade.D;
    return PerformanceGrade.F;
  }

  static String formatHours(double hours) {
    if (hours == 0) return 'N/A';
    if (hours < 24) return '${hours.toStringAsFixed(0)} hrs';
    final days = (hours / 24).toStringAsFixed(1);
    return '$days days';
  }
}
