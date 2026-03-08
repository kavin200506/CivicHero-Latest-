import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../widgets/bottom_navigation.dart';
import '../widgets/global_voice_button.dart';
import '../utils/constants.dart';
import '../models/complaint.dart';
import '../models/notification_model.dart';
import '../models/voice_command_event.dart';
import '../services/report_service.dart';
import '../services/notification_service.dart';
import '../services/repair_cost_service.dart';
import '../services/accountability_service.dart';
import '../services/weather_service.dart';
import '../services/gamification_service.dart';
import '../models/user_stats.dart';
import '../utils/historical_data_seeder.dart';
import 'capture_screen.dart';
import 'map_screen.dart';
import 'priority_list_screen.dart';
import 'status_tracker_screen.dart';
import 'login_screen.dart';
import 'history_screen.dart';
import 'profile_screen.dart';
import 'chatbot_screen.dart';
import 'notifications_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  /// Keep track of last known status for each complaint so we can
  /// detect status changes coming from the admin dashboard.
  final Map<String, String> _lastStatuses = {};
  WeatherData? _weatherData;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      AccountabilityService.checkAndEscalateOverdue();
    });
    HistoricalDataSeeder.seedIfNeeded();
    _loadWeather();
    // Listen to global voice commands
    VoiceCommandEvent.listen(_handleGlobalVoiceCommand);
  }

  Future<void> _loadWeather() async {
    final w = await WeatherService.fetchWeather();
    if (mounted) setState(() => _weatherData = w);
  }

  @override
  void dispose() {
    VoiceCommandEvent.removeListener(_handleGlobalVoiceCommand);
    super.dispose();
  }

  /// Handle global voice commands
  void _handleGlobalVoiceCommand(VoiceCommand command) {
    if (!mounted) return;
    
    switch (command.action) {
      case VoiceAction.navigateCamera:
        Navigator.push(
          context,
          MaterialPageRoute(builder: (context) => const CaptureScreen()),
        );
        break;
      case VoiceAction.navigateReports:
        Navigator.push(
          context,
          MaterialPageRoute(builder: (context) => const HistoryScreen()),
        );
        break;
      case VoiceAction.navigateProfile:
        Navigator.push(
          context,
          MaterialPageRoute(builder: (context) => const ProfileScreen()),
        );
        break;
      case VoiceAction.refresh:
        setState(() {}); // Trigger rebuild
        break;
      default:
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    // Get the current user
    User? user = FirebaseAuth.instance.currentUser;

    return Scaffold(
      backgroundColor: AppColors.lightGrey,
      appBar: AppBar(
        title: const Row(
          children: [
            Icon(
              Icons.location_city,
              color: Colors.white,
            ),
            SizedBox(width: 8),
            Text(
              'CivicHero',
              style: TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 20,
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.chat_bubble_outline),
            tooltip: 'Help & FAQ',
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (context) => const ChatbotScreen()),
              );
            },
          ),
          IconButton(
            icon: const Icon(Icons.logout),
            tooltip: "Sign Out",
            onPressed: () async {
              await FirebaseAuth.instance.signOut();
              Navigator.pushAndRemoveUntil(
                context,
                MaterialPageRoute(builder: (context) => const LoginScreen()),
                (route) => false,
              );
            },
          ),
          IconButton(
            icon: user == null
                ? const Icon(Icons.notifications_outlined)
                : StreamBuilder<List<NotificationModel>>(
                    stream: NotificationService.getUserNotificationsStream(user.uid),
                    builder: (context, snapshot) {
                      final list = snapshot.data ?? [];
                      final unreadCount = list.where((n) => !n.isRead).length;
                      return Stack(
                        clipBehavior: Clip.none,
                        children: [
                          const Icon(Icons.notifications_outlined),
                          if (unreadCount > 0)
                            Positioned(
                              top: -2,
                              right: -2,
                              child: Container(
                                padding: const EdgeInsets.all(4),
                                constraints: const BoxConstraints(
                                  minWidth: 16,
                                  minHeight: 16,
                                ),
                                decoration: const BoxDecoration(
                                  color: Colors.red,
                                  shape: BoxShape.circle,
                                ),
                                child: Text(
                                  unreadCount > 99 ? '99+' : '$unreadCount',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 10,
                                    fontWeight: FontWeight.bold,
                                  ),
                                  textAlign: TextAlign.center,
                                ),
                              ),
                            ),
                        ],
                      );
                    },
                  ),
            tooltip: 'Notifications',
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => const NotificationsScreen(),
                ),
              );
            },
          ),
        ],
      ),
      body: user == null
          ? const Center(child: Text('You must be logged in to use the dashboard.'))
          : StreamBuilder<List<Complaint>>(
              stream: ReportService.getUserComplaintsStream(user.uid),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }
                if (snapshot.hasError) {
                  return Center(
                    child: Text(
                      'Something went wrong: ${snapshot.error}',
                      style: const TextStyle(color: Colors.red),
                    ),
                  );
                }
                final complaints = snapshot.data ?? [];

                // Detect status changes (Assigned / In Progress / Resolved)
                _detectStatusChangesAndNotify(complaints);

                // Compute quick stats
                final activeCount =
                    complaints.where((c) => c.status != 'Resolved').length;
                final resolvedThisWeek = complaints
                    .where((c) =>
                        c.status == 'Resolved' &&
                        c.reportedDate.isAfter(
                          DateTime.now().subtract(const Duration(days: 7)),
                        ))
                    .length;

                // Show up to 3 most recent complaints as activity
                final recentComplaints = complaints.take(3).toList();

                return SingleChildScrollView(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Welcome Section with user email
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(20),
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: [
                              AppColors.primaryBlue,
                              AppColors.primaryBlue.withOpacity(0.8)
                            ],
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                          ),
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // Show user's email
                            if (user.email != null) ...[
                              Row(
                                children: [
                                  const Icon(Icons.account_circle,
                                      color: Colors.white),
                                  const SizedBox(width: 8),
                                  Text(
                                    user.email!,
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 12),
                            ],
                            const Text(
                              'Welcome to CivicHero!',
                              style: TextStyle(
                                fontSize: 24,
                                fontWeight: FontWeight.bold,
                                color: Colors.white,
                              ),
                            ),
                            const SizedBox(height: 8),
                            const Text(
                              'Report civic issues in your area and help make your city better.',
                              style: TextStyle(
                                fontSize: 16,
                                color: Colors.white70,
                              ),
                            ),
                            const SizedBox(height: 20),
                            SizedBox(
                              width: double.infinity,
                              child: ElevatedButton.icon(
                                onPressed: () {
                                  Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                      builder: (context) => const CaptureScreen(),
                                    ),
                                  );
                                },
                                icon: const Icon(Icons.camera_alt,
                                    color: AppColors.primaryBlue),
                                label: const Text(
                                  'Report New Issue',
                                  style: TextStyle(
                                    color: AppColors.primaryBlue,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: Colors.white,
                                  padding:
                                      const EdgeInsets.symmetric(vertical: 12),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 24),

                      if (_weatherData != null) _buildHomeWeatherStrip(),

                      // Quick Stats
                      Row(
                        children: [
                          Expanded(
                            child: _buildStatCard(
                              'Active\nComplaints',
                              activeCount.toString(),
                              AppColors.primaryOrange,
                              Icons.pending_outlined,
                            ),
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            child: _buildStatCard(
                              'Resolved\nThis Week',
                              resolvedThisWeek.toString(),
                              AppColors.primaryGreen,
                              Icons.check_circle_outline,
                            ),
                          ),
                        ],
                      ),
                      _buildBudgetCard(complaints),
                      _buildAccountabilityCard(complaints),
                      // Leaderboard teaser (always visible so users can find it)
                      StreamBuilder<List<UserStats>>(
                        stream: GamificationService.getLeaderboardStream(limit: 3),
                        builder: (ctx, snap) {
                          final top3 = snap.data ?? [];
                          return _buildLeaderboardTeaser(context, top3);
                        },
                      ),
                      const SizedBox(height: 24),
                      _buildMLACard(),
                      const SizedBox(height: 24),

                      // Recent Activity
                      const Text(
                        'Recent Activity',
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                          color: AppColors.darkGrey,
                        ),
                      ),
                      const SizedBox(height: 16),
                      recentComplaints.isEmpty
                          ? Center(
                              child: Column(
                                children: [
                                  Icon(
                                    Icons.inbox_rounded,
                                    size: 80,
                                    color: Colors.grey[400],
                                  ),
                                  const SizedBox(height: 12),
                                  const Text(
                                    'No recent complaints filed',
                                    style: TextStyle(
                                      color: Colors.grey,
                                      fontSize: 16,
                                    ),
                                  ),
                                ],
                              ),
                            )
                          : Column(
                              children: recentComplaints
                                  .map((complaint) => Padding(
                                        padding:
                                            const EdgeInsets.only(bottom: 12),
                                        child: _buildActivityCard(
                                          complaint.issueType,
                                          complaint.department,
                                          complaint.status,
                                          _getStatusColor(complaint.status),
                                          _getIssueIcon(complaint.issueType),
                                          () {
                                            Navigator.push(
                                              context,
                                              MaterialPageRoute(
                                                builder: (context) =>
                                                    StatusTrackerScreen(
                                                        complainId:
                                                            complaint.complainId),
                                              ),
                                            );
                                          },
                                        ),
                                      ))
                                  .toList(),
                            ),
                      const SizedBox(height: 100), // Space for bottom navigation
                    ],
                  ),
                );
              },
            ),
      bottomNavigationBar: const CustomBottomNavigation(currentIndex: 0),
      floatingActionButton: const GlobalVoiceButton(),
    );
  }

  /// Check for status changes coming from Firestore and show
  /// a friendly in-app notification to the user.
  void _detectStatusChangesAndNotify(List<Complaint> complaints) {
    for (final complaint in complaints) {
      final id = complaint.complainId;
      final newStatus = complaint.status;
      final previousStatus = _lastStatuses[id];

      if (previousStatus == null) {
        _lastStatuses[id] = newStatus;
        if (newStatus == 'Resolved' &&
            (complaint.verificationStatus == null ||
                complaint.verificationStatus!.isEmpty)) {
          AccountabilityService.onComplaintResolved(complaint).catchError((e) {
            print('❌ Error starting accountability flow: $e');
          });
          GamificationService.onReportResolved(
            reporterUserId: complaint.userId,
            complainId: complaint.complainId,
            issueType: complaint.issueType,
          ).catchError((e) {
            print('❌ Error awarding resolution points: $e');
            return <PointEvent>[];
          });
        }
        continue;
      }

      if (previousStatus == newStatus) continue;

      _lastStatuses[id] = newStatus;

      if (newStatus == 'Assigned' ||
          newStatus == 'In Progress' ||
          newStatus == 'Resolved') {
        final message = _buildStatusMessage(complaint);

        if (newStatus == 'Resolved') {
          AccountabilityService.onComplaintResolved(complaint).catchError((e) {
            print('❌ Error starting accountability flow: $e');
          });
          GamificationService.onReportResolved(
            reporterUserId: complaint.userId,
            complainId: complaint.complainId,
            issueType: complaint.issueType,
          ).catchError((e) {
            print('❌ Error awarding resolution points: $e');
            return <PointEvent>[];
          });
        }

        // Create notification in Firestore
        final user = FirebaseAuth.instance.currentUser;
        if (user != null) {
          NotificationService.createStatusChangeNotification(
            userId: user.uid,
            complainId: complaint.complainId,
            issueType: complaint.issueType,
            oldStatus: previousStatus,
            newStatus: newStatus,
          ).catchError((e) {
            print('❌ Error creating notification: $e');
          });
        }

        // Ensure we show SnackBar after current frame
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted) return;
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(message),
              behavior: SnackBarBehavior.floating,
              duration: const Duration(seconds: 4),
            ),
          );
        });
      }
    }
  }

  String _buildStatusMessage(Complaint complaint) {
    switch (complaint.status) {
      case 'Assigned':
        return 'Your complaint "${complaint.issueType}" has been assigned to the department.';
      case 'In Progress':
        return 'Good news! Your complaint "${complaint.issueType}" is now In Progress.';
      case 'Resolved':
        return '🎉 Your complaint "${complaint.issueType}" has been marked as Resolved.';
      default:
        return 'Status of your complaint "${complaint.issueType}" was updated to ${complaint.status}.';
    }
  }

  Widget _buildHomeWeatherStrip() {
    if (_weatherData == null) return const SizedBox.shrink();
    final w = _weatherData!;
    final color = w.isFloodRisk
        ? const Color(0xFF880E4F)
        : w.isHeavyRain
            ? const Color(0xFFE53935)
            : w.isRaining
                ? const Color(0xFF1565C0)
                : const Color(0xFF4CAF50);
    return GestureDetector(
      onTap: () => Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => const MapScreen()),
      ),
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: color.withOpacity(0.1),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: color.withOpacity(0.3)),
        ),
        child: Row(
          children: [
            Text(
              w.isFloodRisk
                  ? '🌊'
                  : w.isHeavyRain
                      ? '🌧️'
                      : w.isRaining
                          ? '🌦️'
                          : '☀️',
              style: const TextStyle(fontSize: 22),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    w.isRaining
                        ? 'Rain Alert — Road hazards worsening'
                        : 'Clear weather — Normal road conditions',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 13,
                      color: color,
                    ),
                  ),
                  Text(
                    '${w.tempCelsius.toStringAsFixed(0)}°C • ${w.description} • Coimbatore',
                    style: TextStyle(
                      color: Colors.grey.shade600,
                      fontSize: 11,
                    ),
                  ),
                ],
              ),
            ),
            Icon(
              Icons.arrow_forward_ios,
              size: 12,
              color: Colors.grey.shade400,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBudgetCard(List<Complaint> complaints) {
    final total = complaints
        .where((c) =>
            c.estimatedRepairCost != null && c.status != 'Resolved')
        .fold(0.0, (s, c) => s + c.estimatedRepairCost!);

    if (total == 0) return const SizedBox.shrink();

    return InkWell(
      onTap: () {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => const PriorityListScreen(),
          ),
        );
      },
      borderRadius: BorderRadius.circular(12),
        child: Container(
          margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: const Color(0xFFE8F5E9),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: const Color(0xFF4CAF50).withOpacity(0.3),
            ),
          ),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: const BoxDecoration(
                  color: Color(0xFF4CAF50),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.account_balance_wallet,
                  color: Colors.white,
                  size: 20,
                ),
              ),
              const SizedBox(width: 12),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Estimated Repair Budget',
                    style: TextStyle(color: Colors.grey, fontSize: 11),
                  ),
                  Text(
                    RepairCostService.formatINR(total),
                    style: const TextStyle(
                      color: Color(0xFF2E7D32),
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const Text(
                    'For your active complaints',
                    style: TextStyle(color: Colors.grey, fontSize: 10),
                  ),
                ],
              ),
              const Spacer(),
              const Icon(Icons.arrow_forward_ios, size: 14, color: Colors.grey),
            ],
          ),
        ),
    );
  }

  Widget _buildLeaderboardTeaser(BuildContext context, List<UserStats> top3) {
    return GestureDetector(
      onTap: () => Navigator.pushNamed(context, '/leaderboard'),
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            colors: [Color(0xFF1565C0), Color(0xFF0097A7)],
          ),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Row(
          children: [
            const Text('🏆', style: TextStyle(fontSize: 28)),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'City Leaderboard',
                    style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 15,
                    ),
                  ),
                  Text(
                    top3.isEmpty
                        ? 'Earn points by reporting & verifying — tap to see rankings'
                        : top3.map((u) => u.displayName.split(' ').first).where((s) => s.isNotEmpty).join(' • ').isEmpty
                            ? 'Top reporters'
                            : top3.map((u) => u.displayName.split(' ').first).join(' • '),
                    style: const TextStyle(
                      color: Colors.white70,
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),
            const Icon(
              Icons.arrow_forward_ios,
              color: Colors.white54,
              size: 14,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMLACard() {
    return GestureDetector(
      onTap: () => Navigator.pushNamed(context, '/mla'),
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            colors: [Color(0xFF1A237E), Color(0xFF283593)],
          ),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Row(
          children: [
            const Text('🏛️', style: TextStyle(fontSize: 30)),
            const SizedBox(width: 14),
            const Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'MLA Accountability Report',
                    style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 15,
                    ),
                  ),
                  Text(
                    'Ward & constituency-wise unresolved hazards',
                    style: TextStyle(
                      color: Colors.white70,
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),
            const Icon(
              Icons.arrow_forward_ios,
              color: Colors.white54,
              size: 14,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAccountabilityCard(List<Complaint> complaints) {
    final pending = complaints
        .where((c) => c.verificationStatus == 'pending_verification')
        .length;
    final verified = complaints
        .where((c) => c.verificationStatus == 'verified_fixed')
        .length;
    final reopened = complaints
        .where((c) => c.verificationStatus == 'reopened')
        .length;

    if (pending + verified + reopened == 0) {
      return const SizedBox.shrink();
    }

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF3E0),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: const Color(0xFFFF9800).withOpacity(0.4),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.verified_user, color: Color(0xFFFF9800), size: 18),
              SizedBox(width: 8),
              Text(
                'Contractor Accountability',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 14,
                  color: Color(0xFFE65100),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              _accountabilityStatItem('$pending', 'Pending\nVerification', Colors.orange),
              _accountabilityStatItem('$verified', 'Verified\nFixed', Colors.green),
              _accountabilityStatItem('$reopened', 'Reopened', Colors.red),
            ],
          ),
        ],
      ),
    );
  }

  Widget _accountabilityStatItem(String value, String label, Color color) {
    return Column(
      children: [
        Text(
          value,
          style: TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.bold,
            color: color,
          ),
        ),
        Text(
          label,
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 10, color: Colors.grey),
        ),
      ],
    );
  }

  Widget _buildStatCard(
      String title, String value, Color color, IconData icon) {
    return Container(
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
        children: [
          Icon(icon, color: color, size: 32),
          const SizedBox(height: 8),
          Text(
            value,
            style: TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.bold,
              color: color,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            title,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 12,
              color: AppColors.darkGrey,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildActivityCard(
    String title,
    String department,
    String status,
    Color statusColor,
    IconData icon,
    VoidCallback onTap,
  ) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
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
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: statusColor.withOpacity(0.1),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Icon(icon, color: statusColor),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    department,
                    style: const TextStyle(
                      fontSize: 14,
                      color: AppColors.darkGrey,
                    ),
                  ),
                ],
              ),
            ),
            Container(
              padding:
                  const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: statusColor.withOpacity(0.1),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Text(
                status,
                style: TextStyle(
                  fontSize: 12,
                  color: statusColor,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Color _getStatusColor(String status) {
    switch (status) {
      case 'Resolved':
        return AppColors.primaryGreen;
      case 'In Progress':
        return AppColors.primaryOrange;
      case 'Assigned':
        return AppColors.primaryBlue;
      default:
        return AppColors.darkGrey;
    }
  }

  IconData _getIssueIcon(String issueType) {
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
}
