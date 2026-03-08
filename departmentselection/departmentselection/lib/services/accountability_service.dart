import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:geolocator/geolocator.dart';
import '../models/complaint.dart';
import 'notification_service.dart';
import 'gamification_service.dart';

class AccountabilityService {
  static final FirebaseFirestore _db = FirebaseFirestore.instance;

  static Future<void> onComplaintResolved(Complaint complaint) async {
    final docRef = _db.collection('issues').doc(complaint.complainId);
    final doc = await docRef.get();
    if (!doc.exists) return;
    final data = doc.data()!;
    final existing = data['verification_status'] as String?;
    if (existing != null && existing.isNotEmpty) return;

    final now = DateTime.now();
    final deadline = now.add(const Duration(hours: 72));

    await docRef.update({
      'verification_status': 'pending_verification',
      'verified_count': 0,
      'not_fixed_count': 0,
      'verified_by_user_ids': [],
      'resolved_at': Timestamp.fromDate(now),
      'verification_deadline': Timestamp.fromDate(deadline),
    });

    await NotificationService.createVerificationRequestNotification(
      userId: complaint.userId,
      complainId: complaint.complainId,
      issueType: complaint.issueType,
      address: complaint.address,
    );

    await _notifyNearbyCitizens(complaint);
  }

  static Future<void> _notifyNearbyCitizens(Complaint complaint) async {
    final nearbySnap = await _db
        .collection('issues')
        .where('status', isNotEqualTo: 'Resolved')
        .limit(50)
        .get();

    final notifiedUsers = <String>{complaint.userId};

    for (final doc in nearbySnap.docs) {
      final data = doc.data();
      final map = Map<String, dynamic>.from(data);
      map['complain_id'] = doc.id;
      final c = Complaint.fromMap(map);
      final distKm = Geolocator.distanceBetween(
            complaint.latitude,
            complaint.longitude,
            c.latitude,
            c.longitude,
          ) /
          1000.0;
      if (distKm <= 1.0 && !notifiedUsers.contains(c.userId)) {
        notifiedUsers.add(c.userId);
        await NotificationService.createVerificationRequestNotification(
          userId: c.userId,
          complainId: complaint.complainId,
          issueType: complaint.issueType,
          address: complaint.address,
        );
      }
    }
  }

  static Future<VerificationResult> submitVerification({
    required String complainId,
    required bool isFixed,
  }) async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return VerificationResult.notLoggedIn;

    final docRef = _db.collection('issues').doc(complainId);
    final doc = await docRef.get();
    if (!doc.exists) return VerificationResult.notFound;

    final data = doc.data()!;
    final votedUsers = (data['verified_by_user_ids'] as List?)
            ?.map((e) => e.toString())
            .toList() ??
        [];

    if (votedUsers.contains(uid)) return VerificationResult.alreadyVoted;

    votedUsers.add(uid);

    final verifiedCount = (data['verified_count'] as int? ?? 0) + (isFixed ? 1 : 0);
    final notFixedCount = (data['not_fixed_count'] as int? ?? 0) + (isFixed ? 0 : 1);

    String verificationStatus = 'pending_verification';
    String? newStatus;

    if (verifiedCount >= 3) {
      verificationStatus = 'verified_fixed';
      newStatus = 'Resolved';
    } else if (notFixedCount >= 3) {
      verificationStatus = 'reopened';
      newStatus = 'Reported';
    }

    final updateData = <String, dynamic>{
      'verified_count': verifiedCount,
      'not_fixed_count': notFixedCount,
      'verified_by_user_ids': votedUsers,
      'verification_status': verificationStatus,
    };
    if (newStatus != null) updateData['status'] = newStatus;

    await docRef.update(updateData);

    // Gamification: points for verifier
    await GamificationService.onVerificationDone(
      verifierUserId: uid,
      complainId: complainId,
    );
    // Points for reporter when verified by 2+ (award only when exactly 2 to avoid double-award)
    if (verifiedCount == 2) {
      final reporterUid = data['user_id'] as String?;
      if (reporterUid != null) {
        await GamificationService.onReportVerified(
          reporterUserId: reporterUid,
          complainId: complainId,
          issueType: data['issue_type'] as String? ?? 'Pothole',
          verifiedCount: verifiedCount,
        );
      }
    }

    if (verificationStatus == 'reopened') {
      final map = Map<String, dynamic>.from(data);
      map['complain_id'] = complainId;
      final complaint = Complaint.fromMap(map);
      await NotificationService.createReopenedNotification(
        userId: complaint.userId,
        complainId: complainId,
        issueType: complaint.issueType,
      );
    }

    if (verificationStatus == 'verified_fixed') {
      return VerificationResult.verifiedFixed;
    }
    if (verificationStatus == 'reopened') {
      return VerificationResult.reopened;
    }
    return isFixed ? VerificationResult.voteFixed : VerificationResult.voteNotFixed;
  }

  static Future<void> checkAndEscalateOverdue() async {
    final now = Timestamp.fromDate(DateTime.now());

    final overdueSnap = await _db
        .collection('issues')
        .where('verification_status', isEqualTo: 'pending_verification')
        .where('verification_deadline', isLessThan: now)
        .limit(20)
        .get();

    for (final doc in overdueSnap.docs) {
      await doc.reference.update({
        'verification_status': 'escalated_unverified',
        'status': 'Reported',
      });

      final data = doc.data();
      final map = Map<String, dynamic>.from(data);
      map['complain_id'] = doc.id;
      final complaint = Complaint.fromMap(map);
      await NotificationService.createEscalationNotification(
        userId: complaint.userId,
        complainId: complaint.complainId,
        issueType: complaint.issueType,
      );
    }
  }
}

enum VerificationResult {
  voteFixed,
  voteNotFixed,
  verifiedFixed,
  reopened,
  alreadyVoted,
  notLoggedIn,
  notFound,
}
