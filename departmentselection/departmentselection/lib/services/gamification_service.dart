import 'dart:math';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/user_stats.dart';
import 'notification_service.dart';

class GamificationService {
  static final _db = FirebaseFirestore.instance;

  static const int ptSubmit = 10;
  static const int ptVerified2 = 25;
  static const int ptResolved = 50;
  static const int ptVerifyOther = 5;
  static const int ptFirstOfDay = 15;
  static const int ptStreak3 = 30;
  static const int ptStreak7 = 75;
  static const int ptCritical = 20;

  static const Map<String, Map<String, dynamic>> _badgeConfig = {
    'first_step': {'emoji': '🌱', 'name': 'First Step', 'desc': 'Submitted your first report', 'condition': 'totalReports >= 1'},
    'active_citizen': {'emoji': '⚡', 'name': 'Active Citizen', 'desc': 'Submitted 5+ reports', 'condition': 'totalReports >= 5'},
    'city_hero': {'emoji': '🏆', 'name': 'City Hero', 'desc': 'Submitted 10+ reports', 'condition': 'totalReports >= 10'},
    'solver': {'emoji': '✅', 'name': 'Problem Solver', 'desc': '5+ reports resolved', 'condition': 'resolvedReports >= 5'},
    'streak_star': {'emoji': '🔥', 'name': 'Streak Star', 'desc': '7-day reporting streak', 'condition': 'longestStreak >= 7'},
    'top_reporter': {'emoji': '🥇', 'name': 'Top Reporter', 'desc': 'Ranked #1 on leaderboard', 'condition': 'rank == 1'},
  };

  static Future<List<PointEvent>> onReportSubmitted({
    required String userId,
    required String complainId,
    required String issueType,
    required String urgency,
  }) async {
    final events = <PointEvent>[];
    final now = DateTime.now();

    events.add(PointEvent(
      type: 'submit',
      points: ptSubmit,
      description: 'Submitted $issueType report',
      earnedAt: now,
      complainId: complainId,
    ));

    if (urgency == 'Critical') {
      events.add(PointEvent(
        type: 'critical_bonus',
        points: ptCritical,
        description: 'Critical issue bonus',
        earnedAt: now,
        complainId: complainId,
      ));
    }

    final stats = await _getUserStats(userId);
    if (stats != null) {
      final lastDate = stats.lastReportDate;
      final isFirstToday = lastDate == null || !_isSameDay(lastDate, now);
      if (isFirstToday) {
        events.add(PointEvent(
          type: 'first_of_day',
          points: ptFirstOfDay,
          description: 'First report today!',
          earnedAt: now,
          complainId: complainId,
        ));
      }
    }

    await _applyPointEvents(userId, events, complainId, now, isNewReport: true);
    return events;
  }

  static Future<List<PointEvent>> onReportResolved({
    required String reporterUserId,
    required String complainId,
    required String issueType,
  }) async {
    final events = <PointEvent>[];
    final now = DateTime.now();
    events.add(PointEvent(
      type: 'resolved',
      points: ptResolved,
      description: '$issueType report resolved! 🎉',
      earnedAt: now,
      complainId: complainId,
    ));

    await _applyPointEvents(
      reporterUserId,
      events,
      complainId,
      now,
      incrementResolved: true,
    );

    await NotificationService.createPointsNotification(
      userId: reporterUserId,
      points: ptResolved,
      reason: '$issueType resolved',
      complainId: complainId,
    );

    return events;
  }

  static Future<List<PointEvent>> onReportVerified({
    required String reporterUserId,
    required String complainId,
    required String issueType,
    required int verifiedCount,
  }) async {
    if (verifiedCount < 2) return [];

    final events = <PointEvent>[];
    final now = DateTime.now();
    events.add(PointEvent(
      type: 'verified_2',
      points: ptVerified2,
      description: '$issueType verified by $verifiedCount citizens',
      earnedAt: now,
      complainId: complainId,
    ));

    await _applyPointEvents(
      reporterUserId,
      events,
      complainId,
      now,
      incrementVerified: true,
    );

    await NotificationService.createPointsNotification(
      userId: reporterUserId,
      points: ptVerified2,
      reason: '$issueType verified by community',
      complainId: complainId,
    );

    return events;
  }

  static Future<void> onVerificationDone({
    required String verifierUserId,
    required String complainId,
  }) async {
    final now = DateTime.now();
    final event = PointEvent(
      type: 'verify_other',
      points: ptVerifyOther,
      description: 'Verified a repair',
      earnedAt: now,
      complainId: complainId,
    );

    await _applyPointEvents(
      verifierUserId,
      [event],
      complainId,
      now,
      incrementVerificationsDone: true,
    );
  }

  static Future<void> _applyPointEvents(
    String userId,
    List<PointEvent> events,
    String complainId,
    DateTime now, {
    bool incrementResolved = false,
    bool incrementVerified = false,
    bool incrementVerificationsDone = false,
    bool isNewReport = false,
  }) async {
    if (events.isEmpty) return;

    final statsRef = _db.collection('user_stats').doc(userId);
    final snap = await statsRef.get();
    final current = snap.exists ? UserStats.fromMap(snap.data()!, userId) : null;

    int newStreak = current?.currentStreak ?? 0;
    int longestStreak = current?.longestStreak ?? 0;
    final lastDate = current?.lastReportDate;

    if (isNewReport || events.any((e) => e.type == 'submit')) {
      if (lastDate != null && _isYesterday(lastDate, now)) {
        newStreak++;
      } else if (lastDate == null || !_isSameDay(lastDate, now)) {
        newStreak = 1;
      }
      longestStreak = max(longestStreak, newStreak);

      if (newStreak == 3) {
        events.add(PointEvent(
          type: 'streak_3',
          points: ptStreak3,
          description: '🔥 3-day streak!',
          earnedAt: now,
        ));
      } else if (newStreak == 7) {
        events.add(PointEvent(
          type: 'streak_7',
          points: ptStreak7,
          description: '🔥 7-day streak!',
          earnedAt: now,
        ));
      }
    }

    final totalPts = events.fold<int>(0, (s, e) => s + e.points);

    final Map<String, dynamic> updateData = {
      'total_points': FieldValue.increment(totalPts),
      'last_updated': FieldValue.serverTimestamp(),
    };

    if (events.any((e) => e.type == 'submit')) {
      updateData['total_reports'] = FieldValue.increment(1);
      updateData['last_report_date'] = Timestamp.fromDate(now);
      updateData['current_streak'] = newStreak;
      updateData['longest_streak'] = longestStreak;
    }
    if (incrementResolved) updateData['resolved_reports'] = FieldValue.increment(1);
    if (incrementVerified) updateData['verified_reports'] = FieldValue.increment(1);
    if (incrementVerificationsDone) updateData['verifications_done'] = FieldValue.increment(1);

    try {
      final profileSnap = await _db.collection('users').doc(userId).get();
      if (profileSnap.exists) {
        final name = profileSnap.data()?['fullName'] as String? ?? 'Citizen';
        updateData['display_name'] = name;
      }
    } catch (_) {}

    await statsRef.set(updateData, SetOptions(merge: true));

    final batch = _db.batch();
    for (final event in events) {
      final ref = statsRef.collection('point_events').doc();
      batch.set(ref, event.toMap());
    }
    await batch.commit();

    await _checkAndAwardBadges(userId);
  }

  static Future<void> _checkAndAwardBadges(String userId) async {
    final snap = await _db.collection('user_stats').doc(userId).get();
    if (!snap.exists) return;

    final stats = UserStats.fromMap(snap.data()!, userId);
    final earned = List<String>.from(stats.earnedBadges);
    final newBadges = <String>[];

    if (!earned.contains('first_step') && stats.totalReports >= 1) newBadges.add('first_step');
    if (!earned.contains('active_citizen') && stats.totalReports >= 5) newBadges.add('active_citizen');
    if (!earned.contains('city_hero') && stats.totalReports >= 10) newBadges.add('city_hero');
    if (!earned.contains('solver') && stats.resolvedReports >= 5) newBadges.add('solver');
    if (!earned.contains('streak_star') && stats.longestStreak >= 7) newBadges.add('streak_star');

    if (!earned.contains('top_reporter')) {
      final leaderSnap = await _db
          .collection('user_stats')
          .orderBy('total_points', descending: true)
          .limit(1)
          .get();
      if (leaderSnap.docs.isNotEmpty && leaderSnap.docs.first.id == userId) {
        newBadges.add('top_reporter');
      }
    }

    if (newBadges.isEmpty) return;

    earned.addAll(newBadges);
    await _db.collection('user_stats').doc(userId).update({'earned_badges': earned});

    for (final badge in newBadges) {
      final config = _badgeConfig[badge]!;
      await NotificationService.createBadgeNotification(
        userId: userId,
        badgeName: '${config['emoji']} ${config['name']}',
        badgeDesc: config['desc'] as String,
      );
    }
  }

  static Future<UserStats?> _getUserStats(String userId) async {
    final snap = await _db.collection('user_stats').doc(userId).get();
    if (!snap.exists) return null;
    return UserStats.fromMap(snap.data()!, userId);
  }

  static Stream<UserStats?> getUserStatsStream(String userId) {
    return _db
        .collection('user_stats')
        .doc(userId)
        .snapshots()
        .map((snap) => snap.exists ? UserStats.fromMap(snap.data()!, userId) : null);
  }

  static Stream<List<UserStats>> getLeaderboardStream({int limit = 20}) {
    return _db
        .collection('user_stats')
        .orderBy('total_points', descending: true)
        .limit(limit)
        .snapshots()
        .map((snap) {
          return snap.docs.asMap().entries.map((e) {
            final stats = UserStats.fromMap(e.value.data(), e.value.id);
            return UserStats(
              userId: stats.userId,
              displayName: stats.displayName,
              totalPoints: stats.totalPoints,
              totalReports: stats.totalReports,
              verifiedReports: stats.verifiedReports,
              resolvedReports: stats.resolvedReports,
              verificationsDone: stats.verificationsDone,
              currentStreak: stats.currentStreak,
              longestStreak: stats.longestStreak,
              lastReportDate: stats.lastReportDate,
              earnedBadges: stats.earnedBadges,
              rank: e.key + 1,
              lastUpdated: stats.lastUpdated,
            );
          }).toList();
        });
  }

  static Stream<List<PointEvent>> getPointHistoryStream(String userId) {
    return _db
        .collection('user_stats')
        .doc(userId)
        .collection('point_events')
        .orderBy('earned_at', descending: true)
        .limit(30)
        .snapshots()
        .map((snap) => snap.docs.map((d) => PointEvent.fromMap(d.data())).toList());
  }

  static bool _isSameDay(DateTime a, DateTime b) {
    return a.year == b.year && a.month == b.month && a.day == b.day;
  }

  static bool _isYesterday(DateTime date, DateTime now) {
    final yesterday = now.subtract(const Duration(days: 1));
    return _isSameDay(date, yesterday);
  }

  static Map<String, dynamic> getBadgeConfig(String badgeId) =>
      _badgeConfig[badgeId] ?? {'emoji': '?', 'name': badgeId, 'desc': ''};
}
