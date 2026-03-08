import 'package:cloud_firestore/cloud_firestore.dart';

class UserStats {
  final String userId;
  final String displayName;
  final int totalPoints;
  final int totalReports;
  final int verifiedReports;
  final int resolvedReports;
  final int verificationsDone;
  final int currentStreak;
  final int longestStreak;
  final DateTime? lastReportDate;
  final List<String> earnedBadges;
  final int rank;
  final DateTime? lastUpdated;

  const UserStats({
    required this.userId,
    required this.displayName,
    required this.totalPoints,
    required this.totalReports,
    required this.verifiedReports,
    required this.resolvedReports,
    required this.verificationsDone,
    required this.currentStreak,
    required this.longestStreak,
    this.lastReportDate,
    required this.earnedBadges,
    required this.rank,
    this.lastUpdated,
  });

  factory UserStats.fromMap(Map<String, dynamic> data, String uid) {
    return UserStats(
      userId: uid,
      displayName: data['display_name'] as String? ?? 'Anonymous',
      totalPoints: (data['total_points'] as num?)?.toInt() ?? 0,
      totalReports: (data['total_reports'] as num?)?.toInt() ?? 0,
      verifiedReports: (data['verified_reports'] as num?)?.toInt() ?? 0,
      resolvedReports: (data['resolved_reports'] as num?)?.toInt() ?? 0,
      verificationsDone: (data['verifications_done'] as num?)?.toInt() ?? 0,
      currentStreak: (data['current_streak'] as num?)?.toInt() ?? 0,
      longestStreak: (data['longest_streak'] as num?)?.toInt() ?? 0,
      lastReportDate: data['last_report_date'] != null
          ? (data['last_report_date'] as Timestamp).toDate()
          : null,
      earnedBadges: (data['earned_badges'] as List?)?.map((e) => e.toString()).toList() ?? [],
      rank: (data['rank'] as num?)?.toInt() ?? 999,
      lastUpdated: data['last_updated'] != null
          ? (data['last_updated'] as Timestamp).toDate()
          : null,
    );
  }

  Map<String, dynamic> toMap() => {
        'display_name': displayName,
        'total_points': totalPoints,
        'total_reports': totalReports,
        'verified_reports': verifiedReports,
        'resolved_reports': resolvedReports,
        'verifications_done': verificationsDone,
        'current_streak': currentStreak,
        'longest_streak': longestStreak,
        'last_report_date':
            lastReportDate != null ? Timestamp.fromDate(lastReportDate!) : null,
        'earned_badges': earnedBadges,
        'rank': rank,
        'last_updated': FieldValue.serverTimestamp(),
      };
}

class PointEvent {
  final String type;
  final int points;
  final String description;
  final DateTime earnedAt;
  final String? complainId;

  const PointEvent({
    required this.type,
    required this.points,
    required this.description,
    required this.earnedAt,
    this.complainId,
  });

  factory PointEvent.fromMap(Map<String, dynamic> data) {
    final earnedAt = data['earned_at'];
    return PointEvent(
      type: data['type'] as String? ?? '',
      points: (data['points'] as num?)?.toInt() ?? 0,
      description: data['description'] as String? ?? '',
      earnedAt: earnedAt != null && earnedAt is Timestamp
          ? earnedAt.toDate()
          : DateTime.now(),
      complainId: data['complain_id'] as String?,
    );
  }

  Map<String, dynamic> toMap() => {
        'type': type,
        'points': points,
        'description': description,
        'earned_at': Timestamp.fromDate(earnedAt),
        'complain_id': complainId,
      };
}
