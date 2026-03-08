import 'dart:async';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../models/complaint.dart';
import '../models/user_stats.dart';
import '../services/accountability_service.dart';
import '../services/gamification_service.dart';
import '../utils/constants.dart';
import '../widgets/points_popup.dart';

class VerificationScreen extends StatefulWidget {
  final String complainId;

  const VerificationScreen({super.key, required this.complainId});

  @override
  State<VerificationScreen> createState() => _VerificationScreenState();
}

class _VerificationScreenState extends State<VerificationScreen> {
  bool _hasVoted = false;
  bool _isSubmitting = false;

  Future<void> _submitVote({required bool isFixed}) async {
    setState(() => _isSubmitting = true);

    final result = await AccountabilityService.submitVerification(
      complainId: widget.complainId,
      isFixed: isFixed,
    );

    if (!mounted) return;
    setState(() {
      _isSubmitting = false;
      _hasVoted = true;
    });

    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid != null && mounted) {
      showPointsPopup(context, [
        PointEvent(
          type: 'verify_other',
          points: GamificationService.ptVerifyOther,
          description: 'Verified a repair',
          earnedAt: DateTime.now(),
          complainId: widget.complainId,
        ),
      ]);
    }

    String message;
    Color color;
    switch (result) {
      case VerificationResult.verifiedFixed:
        message = '✅ Verified! 3 citizens confirmed this repair is done.';
        color = Colors.green;
        break;
      case VerificationResult.reopened:
        message = '🔄 Complaint reopened — 3 citizens said it is not fixed.';
        color = Colors.red;
        break;
      case VerificationResult.alreadyVoted:
        message = 'You have already voted on this.';
        color = Colors.orange;
        break;
      case VerificationResult.voteFixed:
        message = 'Vote recorded ✅ (${isFixed ? "Fixed" : "Not fixed"}). Waiting for more verifications.';
        color = Colors.blue;
        break;
      default:
        message = 'Vote recorded. Thank you!';
        color = Colors.blue;
    }

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: color,
        duration: const Duration(seconds: 4),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.lightGrey,
      appBar: AppBar(
        title: const Text('Verify Repair'),
        backgroundColor: AppColors.primaryBlue,
        foregroundColor: Colors.white,
      ),
      body: StreamBuilder<DocumentSnapshot>(
        stream: FirebaseFirestore.instance
            .collection('issues')
            .doc(widget.complainId)
            .snapshots(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          final data = snapshot.data?.data();
          if (data == null) {
            return const Center(child: Text('Complaint not found.'));
          }
          final map = Map<String, dynamic>.from(data as Map);
          map['complain_id'] = snapshot.data!.id;
          final complaint = Complaint.fromMap(map);

          final uid = FirebaseAuth.instance.currentUser?.uid;
          final userHasVoted = uid != null &&
              (complaint.verifiedByUserIds?.contains(uid) ?? false);
          if (userHasVoted && !_hasVoted) {
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (mounted) setState(() => _hasVoted = true);
            });
          }

          return SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildComplaintInfoCard(complaint),
                const SizedBox(height: 16),
                _buildVerificationBanner(complaint),
                const SizedBox(height: 16),
                if (complaint.verificationStatus == 'pending_verification' &&
                    complaint.verificationDeadline != null)
                  _buildCountdown(complaint.verificationDeadline!),
                const SizedBox(height: 16),
                if (complaint.verificationStatus == 'pending_verification')
                  _buildVotingSection(complaint, uid, userHasVoted || _hasVoted),
                const SizedBox(height: 16),
                _buildCommunityLog(complaint),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildComplaintInfoCard(Complaint complaint) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: Colors.grey.withOpacity(0.15),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            complaint.issueType,
            style: const TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: AppColors.darkGrey,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            complaint.address.isNotEmpty ? complaint.address : 'Coimbatore',
            style: TextStyle(fontSize: 14, color: Colors.grey.shade600),
          ),
          if (complaint.resolvedAt != null) ...[
            const SizedBox(height: 6),
            Text(
              'Resolved: ${_formatDate(complaint.resolvedAt!)}',
              style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
            ),
          ],
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              color: AppColors.primaryBlue.withOpacity(0.1),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              complaint.urgency,
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: AppColors.primaryBlue,
              ),
            ),
          ),
          if (complaint.imageUrl.isNotEmpty) ...[
            const SizedBox(height: 12),
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: Image.network(
                complaint.imageUrl,
                height: 120,
                width: double.infinity,
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => const SizedBox.shrink(),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildVerificationBanner(Complaint complaint) {
    final vs = complaint.verificationStatus ?? '';
    Color bgColor;
    Color borderColor;
    String title;
    String subtitle;

    switch (vs) {
      case 'pending_verification':
        bgColor = const Color(0xFFFFF3E0);
        borderColor = const Color(0xFFFF9800);
        title = '⏳ Awaiting Verification';
        subtitle =
            'Needs 3 confirmations. ${complaint.verifiedCount ?? 0}/3 confirmed fixed. ${complaint.notFixedCount ?? 0}/3 marked not fixed.';
        break;
      case 'verified_fixed':
        bgColor = const Color(0xFFE8F5E9);
        borderColor = const Color(0xFF4CAF50);
        title = '✅ Verified Fixed';
        subtitle = '3 citizens confirmed this was repaired.';
        break;
      case 'reopened':
        bgColor = const Color(0xFFFFEBEE);
        borderColor = const Color(0xFFF44336);
        title = '🔄 Reopened';
        subtitle = '3 citizens said it wasn\'t fixed. Complaint has been reopened.';
        break;
      case 'escalated_unverified':
        bgColor = const Color(0xFFFCE4EC);
        borderColor = const Color(0xFF880E4F);
        title = '⚠️ Escalated - No Verification';
        subtitle = 'No citizen verified within 72 hours. Escalated for authority action.';
        break;
      default:
        bgColor = Colors.grey.shade100;
        borderColor = Colors.grey;
        title = 'Verification';
        subtitle = '';
    }

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: borderColor.withOpacity(0.4)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.bold,
              color: borderColor,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            subtitle,
            style: TextStyle(fontSize: 13, color: Colors.grey.shade700),
          ),
          if (vs == 'pending_verification') ...[
            const SizedBox(height: 12),
            _buildVoteProgressRow(complaint),
          ],
        ],
      ),
    );
  }

  Widget _buildVoteProgressRow(Complaint complaint) {
    final verified = complaint.verifiedCount ?? 0;
    final notFixed = complaint.notFixedCount ?? 0;

    return Row(
      children: [
        ...List.generate(3, (i) {
          Color circleColor;
          IconData circleIcon;
          if (i < verified) {
            circleColor = Colors.green;
            circleIcon = Icons.check;
          } else if (i < verified + notFixed) {
            circleColor = Colors.red;
            circleIcon = Icons.close;
          } else {
            circleColor = Colors.grey;
            circleIcon = Icons.question_mark;
          }
          return Container(
            margin: const EdgeInsets.only(right: 8),
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              color: circleColor,
              shape: BoxShape.circle,
            ),
            child: Icon(circleIcon, color: Colors.white, size: 16),
          );
        }),
        const SizedBox(width: 8),
        Text(
          '$verified/3 verified fixed',
          style: const TextStyle(fontSize: 12, color: Colors.grey),
        ),
      ],
    );
  }

  Widget _buildCountdown(DateTime deadline) {
    return _CountdownTimerWidget(deadline: deadline);
  }

  Widget _buildVotingSection(Complaint complaint, String? uid, bool hasVoted) {
    if (hasVoted) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 24),
          child: Text(
            '✓ You have already submitted your verification.',
            style: TextStyle(
              fontSize: 14,
              color: Colors.grey.shade600,
              fontStyle: FontStyle.italic,
            ),
            textAlign: TextAlign.center,
          ),
        ),
      );
    }

    return Row(
      children: [
        Expanded(
          child: ElevatedButton.icon(
            onPressed: _isSubmitting
                ? null
                : () => _submitVote(isFixed: true),
            icon: const Icon(Icons.check_circle, size: 22),
            label: const Text('YES, It\'s Fixed'),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.green,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 14),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: ElevatedButton.icon(
            onPressed: _isSubmitting
                ? null
                : () => _submitVote(isFixed: false),
            icon: const Icon(Icons.cancel, size: 22),
            label: const Text('No, Still Broken'),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 14),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildCommunityLog(Complaint complaint) {
    final total = (complaint.verifiedCount ?? 0) + (complaint.notFixedCount ?? 0);
    if (total == 0) return const SizedBox.shrink();

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey.shade300),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Verified by $total citizens',
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: AppColors.darkGrey,
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              ...List.generate(
                total > 5 ? 5 : total,
                (i) => Container(
                  margin: const EdgeInsets.only(right: 6),
                  width: 28,
                  height: 28,
                  decoration: BoxDecoration(
                    color: i < (complaint.verifiedCount ?? 0)
                        ? Colors.green.shade100
                        : Colors.red.shade100,
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.grey.shade300),
                  ),
                  child: Icon(
                    i < (complaint.verifiedCount ?? 0)
                        ? Icons.check
                        : Icons.close,
                    size: 14,
                    color: i < (complaint.verifiedCount ?? 0)
                        ? Colors.green
                        : Colors.red,
                  ),
                ),
              ),
              if (total > 5)
                Padding(
                  padding: const EdgeInsets.only(left: 4),
                  child: Text(
                    '+${total - 5} more',
                    style: TextStyle(
                      fontSize: 12,
                      color: Colors.grey.shade600,
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  String _formatDate(DateTime d) {
    return '${d.day}/${d.month}/${d.year}';
  }
}

class _CountdownTimerWidget extends StatefulWidget {
  final DateTime deadline;

  const _CountdownTimerWidget({required this.deadline});

  @override
  State<_CountdownTimerWidget> createState() => _CountdownTimerWidgetState();
}

class _CountdownTimerWidgetState extends State<_CountdownTimerWidget> {
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final remaining = widget.deadline.difference(DateTime.now());
    if (remaining.isNegative) {
      return Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: Colors.orange.shade100,
          borderRadius: BorderRadius.circular(8),
        ),
        child: const Text(
          'Overdue — escalating...',
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w600,
            color: Colors.orange,
          ),
        ),
      );
    }
    final hrs = remaining.inHours;
    final mins = remaining.inMinutes % 60;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.blue.shade50,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        children: [
          const Icon(Icons.timer, color: Color(0xFF2196F3)),
          const SizedBox(width: 8),
          Text(
            '⏱ Auto-escalates in: $hrs hrs $mins mins',
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: Color(0xFF1565C0),
            ),
          ),
        ],
      ),
    );
  }
}
