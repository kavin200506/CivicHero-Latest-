import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../widgets/bottom_navigation.dart';
import '../widgets/status_timeline.dart';
import '../utils/constants.dart';
import '../models/complaint.dart';
import '../services/weather_service.dart';
import 'verification_screen.dart';

class StatusTrackerScreen extends StatefulWidget {
  final String complainId;

  const StatusTrackerScreen({super.key, required this.complainId});

  @override
  State<StatusTrackerScreen> createState() => _StatusTrackerScreenState();
}

class _StatusTrackerScreenState extends State<StatusTrackerScreen> {
  WeatherData? _weatherData;

  @override
  void initState() {
    super.initState();
    _loadWeather();
  }

  Future<void> _loadWeather() async {
    final w = await WeatherService.fetchWeather();
    if (mounted) setState(() => _weatherData = w);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.lightGrey,
      appBar: AppBar(
        title: const Text('Complaint Status'),
        actions: [
          IconButton(
            icon: const Icon(Icons.share),
            onPressed: () {
              _showShareDialog(context);
            },
          ),
        ],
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
          int currentStep = _getStepFromStatus(complaint.status);
          final weatherData = _weatherData;

          return SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Animated icon and progress bar block
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(vertical: 28),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [
                        AppColors.primaryGreen.withOpacity(0.96),
                        AppColors.primaryGreen.withOpacity(0.7)
                      ],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Column(
                    children: [
                      AnimatedSwitcher(
                        duration: const Duration(milliseconds: 800),
                        child: Icon(
                          _getSuccessIcon(complaint.status),
                          key: ValueKey(complaint.status),
                          color: Colors.white,
                          size: 65,
                        ),
                      ),
                      const SizedBox(height: 10),
                      TweenAnimationBuilder<double>(
                        tween: Tween<double>(
                          begin: 0, end: (currentStep+1)*0.25),
                        duration: const Duration(milliseconds: 900),
                        builder: (context, value, _) => LinearProgressIndicator(
                          value: value,
                          backgroundColor: Colors.white.withOpacity(0.2),
                          valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                          minHeight: 7,
                        ),
                      ),
                      const SizedBox(height: 18),
                      Text(
                        complaint.status == "Resolved"
                          ? 'Complaint Resolved!'
                          : 'Complaint Submitted Successfully!',
                        style: const TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                        ),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        ComplaintStatusMessage[complaint.status] ??
                          'Your complaint is being processed.',
                        style: const TextStyle(
                          fontSize: 16,
                          color: Colors.white70,
                        ),
                        textAlign: TextAlign.center,
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 24),

                // Complaint Details
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(12),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.grey.withOpacity(0.1),
                        spreadRadius: 1,
                        blurRadius: 4,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Complaint Details',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: AppColors.darkGrey,
                        ),
                      ),
                      const SizedBox(height: 16),
                      _buildDetailRow('Complaint ID', complaint.complainId, Icons.confirmation_number),
                      _buildDetailRow('Issue Type', complaint.issueType, _getIssueIcon(complaint.issueType)),
                      _buildDetailRow('Department', complaint.department, Icons.business),
                      _buildDetailRow('Priority', complaint.urgency, Icons.priority_high),
                      if (complaint.severityScore != null) ...[
                        const SizedBox(height: 8),
                        _buildSeverityBadge(complaint),
                      ],
                      if (complaint.repairCostFormatted != null) ...[
                        const SizedBox(height: 8),
                        _buildRepairCostBadge(complaint),
                      ],
                      if (weatherData != null) _buildWeatherRiskSection(complaint, weatherData),
                      _buildDetailRow('Submitted', complaint.reportedDate.toString().substring(0, 16), Icons.schedule),
                      _buildDetailRow('Status', complaint.status, Icons.info_outline),
                    ],
                  ),
                ),

                const SizedBox(height: 24),

                // Status Timeline
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(12),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.grey.withOpacity(0.1),
                        spreadRadius: 1,
                        blurRadius: 4,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text(
                            'Progress Tracker',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                              color: AppColors.darkGrey,
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                            decoration: BoxDecoration(
                              color: _getStatusColor(complaint.status).withOpacity(0.1),
                              borderRadius: BorderRadius.circular(16),
                            ),
                            child: Text(
                              complaint.status,
                              style: TextStyle(
                                fontSize: 12,
                                color: _getStatusColor(complaint.status),
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 20),
                      StatusTimeline(
                        currentStep: currentStep,
                        verificationStepLabel: complaint.verificationStatus != null
                            ? _verificationStepLabel(complaint.verificationStatus!)
                            : null,
                        verificationStepCompleted:
                            complaint.verificationStatus == 'verified_fixed',
                        verificationStepActive:
                            complaint.verificationStatus == 'pending_verification',
                        verificationStepColor:
                            _verificationStepColor(complaint.verificationStatus),
                      ),
                      if (complaint.status == 'Resolved' ||
                          complaint.verificationStatus != null)
                        _buildVerificationSection(context, complaint),
                    ],
                  ),
                ),
                const SizedBox(height: 60),
              ],
            ),
          );
        },
      ),
      bottomNavigationBar: const CustomBottomNavigation(currentIndex: 0),
    );
  }

  Widget _buildSeverityBadge(Complaint complaint) {
    if (complaint.severityScore == null) return const SizedBox.shrink();
    final color = _colorFromLevel(complaint.severityLevel ?? 'Low');
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: color.withOpacity(0.3)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.analytics, size: 16, color: color),
          const SizedBox(width: 6),
          Text(
            'AI Severity: ${complaint.severityPercentage} (${complaint.severityLevel})',
            style: TextStyle(
              color: color,
              fontWeight: FontWeight.bold,
              fontSize: 13,
            ),
          ),
        ],
      ),
    );
  }

  Color _colorFromLevel(String level) {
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

  Widget _buildVerificationSection(BuildContext context, Complaint complaint) {
    final vs = complaint.verificationStatus;
    if (vs == null) return const SizedBox.shrink();

    final config = _verificationConfig(vs);

    return Container(
      margin: const EdgeInsets.symmetric(vertical: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: config['bgColor'] as Color,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: (config['color'] as Color).withOpacity(0.4),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                config['icon'] as IconData,
                color: config['color'] as Color,
                size: 20,
              ),
              const SizedBox(width: 8),
              Text(
                config['title'] as String,
                style: TextStyle(
                  color: config['color'] as Color,
                  fontWeight: FontWeight.bold,
                  fontSize: 15,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            config['subtitle'] as String,
            style: TextStyle(
              color: (config['color'] as Color).withOpacity(0.8),
              fontSize: 13,
            ),
          ),
          if (vs == 'pending_verification') ...[
            const SizedBox(height: 12),
            _buildVoteProgressRow(complaint),
          ],
          if (vs == 'pending_verification') ...[
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                icon: const Icon(Icons.verified_user, size: 16),
                label: const Text('Verify This Repair'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF2196F3),
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => VerificationScreen(
                      complainId: complaint.complainId,
                    ),
                  ),
                ),
              ),
            ),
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

  Map<String, dynamic> _verificationConfig(String vs) {
    switch (vs) {
      case 'pending_verification':
        return {
          'icon': Icons.pending_actions,
          'title': 'Awaiting Verification',
          'subtitle':
              'Needs 3 citizen confirmations to verify this repair.',
          'color': const Color(0xFFFF9800),
          'bgColor': const Color(0xFFFFF3E0),
        };
      case 'verified_fixed':
        return {
          'icon': Icons.verified,
          'title': 'Verified Fixed ✅',
          'subtitle': '3 citizens confirmed this repair was completed.',
          'color': const Color(0xFF4CAF50),
          'bgColor': const Color(0xFFE8F5E9),
        };
      case 'reopened':
        return {
          'icon': Icons.refresh,
          'title': 'Complaint Reopened 🔄',
          'subtitle': '3 citizens said the repair was NOT done. Reopened.',
          'color': const Color(0xFFF44336),
          'bgColor': const Color(0xFFFFEBEE),
        };
      case 'escalated_unverified':
        return {
          'icon': Icons.warning_amber,
          'title': 'Escalated ⚠️',
          'subtitle': 'No verification received in 72 hours. Auto-escalated.',
          'color': const Color(0xFF880E4F),
          'bgColor': const Color(0xFFFCE4EC),
        };
      default:
        return {
          'icon': Icons.help_outline,
          'title': 'Unknown Status',
          'subtitle': '',
          'color': Colors.grey,
          'bgColor': Colors.grey.shade100,
        };
    }
  }

  static String _verificationStepLabel(String? vs) {
    if (vs == null) return 'Verification';
    switch (vs) {
      case 'pending_verification':
        return 'Awaiting Verification';
      case 'verified_fixed':
        return 'Verified Fixed';
      case 'reopened':
        return 'Reopened';
      case 'escalated_unverified':
        return 'Escalated';
      default:
        return 'Verification';
    }
  }

  static Color? _verificationStepColor(String? vs) {
    if (vs == null) return null;
    switch (vs) {
      case 'pending_verification':
        return const Color(0xFFFF9800);
      case 'verified_fixed':
        return const Color(0xFF4CAF50);
      case 'reopened':
        return const Color(0xFFF44336);
      case 'escalated_unverified':
        return const Color(0xFF880E4F);
      default:
        return null;
    }
  }

  Widget _buildWeatherRiskSection(Complaint complaint, WeatherData weatherData) {
    if (!weatherData.isRaining) return const SizedBox.shrink();
    final multiplier =
        WeatherService.getRiskMultiplier(weatherData, complaint.issueType);
    if (multiplier <= 1.0) return const SizedBox.shrink();
    return Container(
      margin: const EdgeInsets.only(top: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFE3F2FD),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: const Color(0xFF1565C0).withOpacity(0.3),
        ),
      ),
      child: Row(
        children: [
          Text(
            weatherData.isFloodRisk ? '🌊' : '🌧️',
            style: const TextStyle(fontSize: 22),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  WeatherService.getPriorityLabel(weatherData, complaint.issueType),
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 13,
                    color: Color(0xFF1565C0),
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  'Current rain: ${weatherData.description}. '
                  'Severity boosted by ${((multiplier - 1) * 100).toStringAsFixed(0)}%.',
                  style: TextStyle(
                    fontSize: 12,
                    color: Colors.grey.shade600,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRepairCostBadge(Complaint complaint) {
    if (complaint.repairCostFormatted == null) return const SizedBox.shrink();
    return Container(
      margin: const EdgeInsets.only(top: 8),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: const Color(0xFFE8F5E9),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: const Color(0xFF4CAF50).withOpacity(0.3),
        ),
      ),
      child: Row(
        children: [
          const Icon(Icons.calculate, size: 18, color: Color(0xFF2E7D32)),
          const SizedBox(width: 10),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Estimated Repair Cost',
                style: TextStyle(
                  fontSize: 11,
                  color: Color(0xFF388E3C),
                  fontWeight: FontWeight.w500,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                complaint.repairCostFormatted!,
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF2E7D32),
                ),
              ),
              if (complaint.repairCostRange != null)
                Text(
                  'Range: ${complaint.repairCostRange}',
                  style: TextStyle(fontSize: 11, color: Colors.grey.shade600),
                ),
            ],
          ),
          const Spacer(),
          if (complaint.repairRoadType != null)
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                const Text('Road Type', style: TextStyle(fontSize: 10, color: Colors.grey)),
                const SizedBox(height: 2),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: const Color(0xFF388E3C),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    complaint.repairRoadType!,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }

  Widget _buildDetailRow(String label, String value, IconData icon) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Icon(icon, size: 16, color: AppColors.darkGrey),
          const SizedBox(width: 12),
          Text(
            '$label:',
            style: const TextStyle(
              fontSize: 14,
              color: AppColors.darkGrey,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: AppColors.darkGrey,
              ),
            ),
          ),
        ],
      ),
    );
  }

  static int _getStepFromStatus(String status) {
    switch (status) {
      case "Reported":
        return 0;
      case "Assigned":
        return 1;
      case "In Progress":
        return 2;
      case "Resolved":
        return 3;
      default:
        return 0;
    }
  }

  static IconData _getSuccessIcon(String status) {
    switch (status) {
      case "Resolved":
        return Icons.verified;
      case "In Progress":
        return Icons.autorenew;
      default:
        return Icons.check_circle_outline;
    }
  }

  static Color _getStatusColor(String status) {
    switch (status) {
      case "Resolved":
        return AppColors.primaryGreen;
      case "In Progress":
        return AppColors.primaryOrange;
      case "Assigned":
        return AppColors.primaryBlue;
      default:
        return AppColors.darkGrey;
    }
  }

  static IconData _getIssueIcon(String issueType) {
    switch (issueType) {
      case 'Pothole':
        return Icons.construction;
      case 'Streetlight Broken':
        return Icons.lightbulb_outline;
      case 'Drainage Overflow':
        return Icons.water_drop_outlined;
      case 'Garbage Pile':
        return Icons.delete_outline;
      default:
        return Icons.report_problem_outlined;
    }
  }

  static const Map<String, String> ComplaintStatusMessage = {
    "Reported": "Your complaint has been registered and assigned to the relevant department.",
    "Assigned": "A municipal officer has been assigned to your complaint.",
    "In Progress": "Work has started on your reported issue.",
    "Resolved": "Congratulations! Your complaint has been resolved.",
  };

  static void _showShareDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: const Text('Share Complaint'),
          content: const Text('Share your complaint status with others?'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () {
                Navigator.pop(context);
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('Complaint shared successfully!'),
                    backgroundColor: AppColors.primaryBlue,
                  ),
                );
              },
              child: const Text('Share'),
            ),
          ],
        );
      },
    );
  }
}
