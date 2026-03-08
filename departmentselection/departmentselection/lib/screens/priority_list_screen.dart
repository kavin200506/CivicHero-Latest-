import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/complaint.dart';
import '../services/repair_cost_service.dart';
import '../services/weather_service.dart';
import '../services/hotspot_prediction_service.dart';
import '../utils/constants.dart';
import '../utils/historical_data_seeder.dart';
import '../widgets/weather_badge.dart';
import 'status_tracker_screen.dart';
import 'map_screen.dart';

class PriorityListScreen extends StatefulWidget {
  const PriorityListScreen({super.key});

  @override
  State<PriorityListScreen> createState() => _PriorityListScreenState();
}

class _PriorityListScreenState extends State<PriorityListScreen> {
  WeatherData? _weatherData;
  List<HotspotZone> _hotspotZones = [];

  @override
  void initState() {
    super.initState();
    _loadWeather();
    _loadHotspots();
  }

  Future<void> _loadHotspots() async {
    await HistoricalDataSeeder.seedIfNeeded();
    final zones = await HotspotPredictionService.generatePredictions(weather: _weatherData);
    if (mounted) setState(() => _hotspotZones = zones);
  }

  Future<void> _loadWeather() async {
    final w = await WeatherService.fetchWeather();
    if (mounted) setState(() => _weatherData = w);
  }

  List<Complaint> _sortByWeatherAdjusted(List<Complaint> complaints) {
    return [...complaints]..sort((a, b) {
        double aScore = a.severityScore ?? 0.5;
        double bScore = b.severityScore ?? 0.5;
        if (_weatherData != null) {
          aScore *= WeatherService.getRiskMultiplier(_weatherData!, a.issueType);
          bScore *= WeatherService.getRiskMultiplier(_weatherData!, b.issueType);
        }
        return bScore.compareTo(aScore);
      });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.lightGrey,
      appBar: AppBar(
        title: const Text('Priority Repair List 🚨'),
        elevation: 0,
        backgroundColor: AppColors.primaryBlue,
        foregroundColor: Colors.white,
        bottom: const PreferredSize(
          preferredSize: Size.fromHeight(36),
          child: Padding(
            padding: EdgeInsets.fromLTRB(16, 0, 16, 12),
            child: Align(
              alignment: Alignment.centerLeft,
              child: Text(
                'Sorted by AI severity score',
                style: TextStyle(
                  color: Colors.white70,
                  fontSize: 12,
                ),
              ),
            ),
          ),
        ),
      ),
      body: StreamBuilder<QuerySnapshot>(
        stream: FirebaseFirestore.instance
            .collection('issues')
            .where('status', isNotEqualTo: 'Resolved')
            .snapshots(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return Center(child: Text('Error: ${snapshot.error}'));
          }
          final docs = snapshot.data?.docs ?? [];
          final list = docs.map((d) {
            final map = Map<String, dynamic>.from(d.data() as Map);
            map['complain_id'] = map['complain_id'] ?? d.id;
            return Complaint.fromMap(map);
          }).toList();
          final sorted = _sortByWeatherAdjusted(list);
          final displayList = sorted.take(50).toList();

          if (displayList.isEmpty) {
            return const Center(
              child: Text('No active issues. All resolved!'),
            );
          }

          return CustomScrollView(
            slivers: [
              if (_weatherData != null && _weatherData!.isRaining)
                SliverToBoxAdapter(
                  child: Container(
                    margin: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                    child: WeatherInfoCard(weather: _weatherData!),
                  ),
                ),
              SliverToBoxAdapter(
                child: _buildBudgetBanner(displayList),
              ),
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                sliver: SliverList(
                  delegate: SliverChildBuilderDelegate(
                    (context, index) {
                      return _buildComplaintCard(context, displayList[index], index + 1);
                    },
                    childCount: displayList.length,
                  ),
                ),
              ),
              SliverToBoxAdapter(
                child: _buildHotspotSection(),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildComplaintCard(BuildContext context, Complaint complaint, int rank) {
    final color = _colorFromLevel(complaint.severityLevel ?? 'Low');
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: color.withOpacity(0.3)),
      ),
      child: InkWell(
        onTap: () {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => StatusTrackerScreen(complainId: complaint.complainId),
            ),
          );
        },
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 4,
                height: 72,
                decoration: BoxDecoration(
                  color: color,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(width: 12),
              Text(
                '#$rank',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  color: color,
                  fontSize: 14,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      complaint.issueType,
                      style: const TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize: 14,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      complaint.address.isNotEmpty ? complaint.address : 'Coimbatore',
                      style: TextStyle(
                        color: Colors.grey.shade600,
                        fontSize: 12,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        if (complaint.severityPercentage != null)
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: color.withOpacity(0.15),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              complaint.severityPercentage!,
                              style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: color),
                            ),
                          ),
                        if (complaint.severityPercentage != null) const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: Colors.blue.shade50,
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            complaint.urgency,
                            style: TextStyle(fontSize: 11, color: Colors.blue.shade800),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: _statusColor(complaint.status).withOpacity(0.15),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            complaint.status,
                            style: TextStyle(
                              fontSize: 11,
                              color: _statusColor(complaint.status),
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                      ],
                    ),
                    if (complaint.repairCostFormatted != null) ...[
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          const Icon(Icons.currency_rupee, size: 13, color: Color(0xFF2E7D32)),
                          Text(
                            complaint.repairCostFormatted!,
                            style: const TextStyle(
                              color: Color(0xFF2E7D32),
                              fontWeight: FontWeight.bold,
                              fontSize: 13,
                            ),
                          ),
                          const SizedBox(width: 6),
                          Text(
                            'est. repair',
                            style: TextStyle(color: Colors.grey.shade500, fontSize: 10),
                          ),
                        ],
                      ),
                    ],
                    if (_weatherData != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: WeatherRiskBadge(
                          weather: _weatherData!,
                          issueType: complaint.issueType,
                        ),
                      ),
                    const SizedBox(height: 2),
                    Text(
                      _formatDate(complaint.reportedDate),
                      style: TextStyle(color: Colors.grey.shade500, fontSize: 10),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildBudgetBanner(List<Complaint> complaints) {
    final total = complaints
        .where((c) => c.estimatedRepairCost != null)
        .fold(0.0, (sum, c) => sum + c.estimatedRepairCost!);
    final formatted = RepairCostService.formatINR(total);
    return Container(
      margin: const EdgeInsets.all(16),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF1B5E20), Color(0xFF388E3C)],
        ),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          const Icon(Icons.account_balance_wallet, color: Colors.white, size: 28),
          const SizedBox(width: 12),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Total Budget Required',
                style: TextStyle(color: Colors.white70, fontSize: 12),
              ),
              Text(
                formatted,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 26,
                  fontWeight: FontWeight.bold,
                ),
              ),
              Text(
                'For ${complaints.length} active issues',
                style: const TextStyle(color: Colors.white60, fontSize: 11),
              ),
            ],
          ),
          const Spacer(),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                _topCostIssueType(complaints),
                style: const TextStyle(color: Colors.white70, fontSize: 10),
              ),
              const Text(
                'Highest cost type',
                style: TextStyle(color: Colors.white54, fontSize: 9),
              ),
            ],
          ),
        ],
      ),
    );
  }

  String _topCostIssueType(List<Complaint> complaints) {
    final Map<String, double> costByType = {};
    for (final c in complaints) {
      if (c.estimatedRepairCost != null) {
        costByType[c.issueType] = (costByType[c.issueType] ?? 0) + c.estimatedRepairCost!;
      }
    }
    if (costByType.isEmpty) return '';
    final top = costByType.entries.reduce((a, b) => a.value > b.value ? a : b);
    return top.key;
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

  Color _statusColor(String status) {
    switch (status) {
      case 'Resolved':
        return Colors.green;
      case 'In Progress':
        return Colors.orange;
      case 'Reported':
        return Colors.blue;
      default:
        return Colors.grey;
    }
  }

  String _formatDate(DateTime d) {
    return '${d.day}/${d.month}/${d.year}';
  }

  Widget _buildHotspotSection() {
    if (_hotspotZones.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 20, 16, 10),
          child: Row(
            children: [
              const Text('🔮', style: TextStyle(fontSize: 18)),
              const SizedBox(width: 8),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Predicted Hotspots',
                      style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                    ),
                    Text(
                      'AI-predicted risk zones for next 30 days',
                      style: TextStyle(color: Colors.grey, fontSize: 12),
                    ),
                  ],
                ),
              ),
              Text(
                '${_hotspotZones.length} zones',
                style: const TextStyle(color: Colors.grey, fontSize: 12),
              ),
            ],
          ),
        ),
        SizedBox(
          height: 160,
          child: ListView.builder(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            itemCount: _hotspotZones.length,
            itemBuilder: (ctx, i) {
              final zone = _hotspotZones[i];
              final color = _hotspotColor(zone.riskLevel);
              return GestureDetector(
                onTap: () => _showHotspotOnMap(zone),
                child: Container(
                  width: 160,
                  margin: const EdgeInsets.only(right: 12),
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: color.withOpacity(0.4), width: 2),
                    boxShadow: [BoxShadow(color: color.withOpacity(0.1), blurRadius: 8)],
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Text('🔮', style: TextStyle(fontSize: 18)),
                          const Spacer(),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: color,
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              _riskLabel(zone.riskLevel),
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 9,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(
                        zone.dominantIssueType,
                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        zone.prediction,
                        style: TextStyle(color: Colors.grey.shade600, fontSize: 10),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const Spacer(),
                      Row(
                        children: [
                          Icon(Icons.history, size: 11, color: Colors.grey.shade500),
                          const SizedBox(width: 3),
                          Text(
                            '${zone.historicalCount} reports',
                            style: TextStyle(color: Colors.grey.shade500, fontSize: 10),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  void _showHotspotOnMap(HotspotZone zone) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => MapScreen(
          initialHotspotLat: zone.centerLat,
          initialHotspotLon: zone.centerLon,
          initialShowHotspots: true,
        ),
      ),
    );
  }

  String _riskLabel(RiskLevel level) {
    switch (level) {
      case RiskLevel.critical:
        return 'Critical';
      case RiskLevel.high:
        return 'High';
      case RiskLevel.moderate:
        return 'Moderate';
      default:
        return 'Low';
    }
  }

  Color _hotspotColor(RiskLevel level) {
    switch (level) {
      case RiskLevel.critical:
        return const Color(0xFF880E4F);
      case RiskLevel.high:
        return const Color(0xFFE53935);
      case RiskLevel.moderate:
        return const Color(0xFFFF9800);
      default:
        return const Color(0xFF4CAF50);
    }
  }
}
