import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../models/ward_stats.dart';
import '../services/accountability_analytics_service.dart';

class MLADashboardScreen extends StatefulWidget {
  const MLADashboardScreen({super.key});

  @override
  State<MLADashboardScreen> createState() => _MLADashboardScreenState();
}

class _MLADashboardScreenState extends State<MLADashboardScreen>
    with SingleTickerProviderStateMixin {
  bool _isLoading = true;
  Map<String, dynamic>? _report;
  late TabController _tabController;
  String _sortBy = 'unresolved';

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _loadReport();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _loadReport() async {
    setState(() => _isLoading = true);
    final report = await AccountabilityAnalyticsService.generateReport();
    if (mounted) {
      setState(() {
        _report = report;
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F5F5),
      body: CustomScrollView(
        slivers: [
          SliverAppBar(
            expandedHeight: 200,
            pinned: true,
            flexibleSpace: FlexibleSpaceBar(
              background: Container(
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    colors: [Color(0xFF1A237E), Color(0xFF283593)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                ),
                child: SafeArea(
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Row(
                          children: [
                            Text('🏛️', style: TextStyle(fontSize: 28)),
                            SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'MLA Accountability',
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontWeight: FontWeight.bold,
                                      fontSize: 20,
                                    ),
                                  ),
                                  Text(
                                    'Coimbatore — Public Road Maintenance Report',
                                    style: TextStyle(
                                      color: Colors.white70,
                                      fontSize: 12,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),
                        if (_report != null) _buildSummaryPills(),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            bottom: TabBar(
              controller: _tabController,
              indicatorColor: Colors.amber,
              labelColor: Colors.white,
              unselectedLabelColor: Colors.white60,
              tabs: const [
                Tab(text: 'By Constituency'),
                Tab(text: 'By Ward'),
              ],
            ),
          ),
          SliverToBoxAdapter(child: _buildSortBar()),
          SliverFillRemaining(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator())
                : TabBarView(
                    controller: _tabController,
                    children: [
                      _buildConstituencyTab(),
                      _buildWardTab(),
                    ],
                  ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _shareReport,
        backgroundColor: const Color(0xFF1A237E),
        icon: const Icon(Icons.share, color: Colors.white),
        label: const Text(
          'Share Report',
          style: TextStyle(color: Colors.white),
        ),
      ),
    );
  }

  Widget _buildSummaryPills() {
    final total = _report!['total_complaints'] as int;
    final unresolved = _report!['total_unresolved'] as int;
    final resolved = _report!['total_resolved'] as int;
    return Row(
      children: [
        _summaryPill('$total', 'Total', Colors.white),
        const SizedBox(width: 8),
        _summaryPill('$unresolved', 'Unresolved', const Color(0xFFFFCDD2)),
        const SizedBox(width: 8),
        _summaryPill('$resolved', 'Resolved', const Color(0xFFC8E6C9)),
      ],
    );
  }

  Widget _summaryPill(String value, String label, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
      decoration: BoxDecoration(
        color: color.withOpacity(0.2),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withOpacity(0.5)),
      ),
      child: Column(
        children: [
          Text(
            value,
            style: TextStyle(
              color: color,
              fontWeight: FontWeight.bold,
              fontSize: 16,
            ),
          ),
          Text(
            label,
            style: TextStyle(color: color.withOpacity(0.8), fontSize: 10),
          ),
        ],
      ),
    );
  }

  Widget _buildSortBar() {
    return Container(
      color: Colors.white,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Row(
        children: [
          const Text(
            'Sort by: ',
            style: TextStyle(fontSize: 12, color: Colors.grey),
          ),
          ...['unresolved', 'time', 'budget', 'grade'].map((s) {
            return GestureDetector(
              onTap: () => setState(() => _sortBy = s),
              child: Container(
                margin: const EdgeInsets.only(right: 8),
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: _sortBy == s
                      ? const Color(0xFF1A237E)
                      : Colors.grey.shade100,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Text(
                  _sortLabel(s),
                  style: TextStyle(
                    fontSize: 11,
                    color: _sortBy == s
                        ? Colors.white
                        : Colors.grey.shade700,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            );
          }),
        ],
      ),
    );
  }

  String _sortLabel(String s) {
    switch (s) {
      case 'unresolved':
        return 'Unresolved';
      case 'time':
        return 'Avg Time';
      case 'budget':
        return 'Budget';
      case 'grade':
        return 'Grade';
      default:
        return s;
    }
  }

  Widget _buildConstituencyTab() {
    if (_report == null) return const SizedBox.shrink();
    var constituencies = List<ConstituencyStats>.from(
        _report!['constituency_stats'] as List);
    constituencies = _sortConstituencies(constituencies);
    return ListView.builder(
      padding: const EdgeInsets.all(12),
      itemCount: constituencies.length,
      itemBuilder: (ctx, i) => _buildConstituencyCard(constituencies[i]),
    );
  }

  List<ConstituencyStats> _sortConstituencies(
      List<ConstituencyStats> list) {
    final sorted = [...list];
    switch (_sortBy) {
      case 'unresolved':
        sorted.sort((a, b) =>
            b.unresolvedCount.compareTo(a.unresolvedCount));
        break;
      case 'time':
        sorted.sort((a, b) => b.avgResolutionHours
            .compareTo(a.avgResolutionHours));
        break;
      case 'budget':
        sorted.sort((a, b) => (b.totalBudgetRequired ?? 0)
            .compareTo(a.totalBudgetRequired ?? 0));
        break;
      case 'grade':
        sorted.sort((a, b) =>
            b.grade.index.compareTo(a.grade.index));
        break;
    }
    return sorted;
  }

  Widget _buildConstituencyCard(ConstituencyStats cs) {
    return GestureDetector(
      onTap: () => _showConstituencyDetail(cs),
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: cs.grade.color.withOpacity(0.3),
            width: 2,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.05),
              blurRadius: 8,
            ),
          ],
        ),
        child: Column(
          children: [
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: cs.grade.color.withOpacity(0.08),
                borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(14)),
              ),
              child: Row(
                children: [
                  Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      color: cs.grade.color,
                      shape: BoxShape.circle,
                    ),
                    child: Center(
                      child: Text(
                        cs.grade.label,
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                          fontSize: 20,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          cs.constituency,
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 16,
                          ),
                        ),
                        Row(
                          children: [
                            const Icon(Icons.person,
                                size: 12, color: Colors.grey),
                            const SizedBox(width: 4),
                            Text(
                              'MLA: ${cs.mlaName}',
                              style: TextStyle(
                                color: Colors.grey.shade600,
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  Column(
                    children: [
                      Text(
                        '#${cs.rank}',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 18,
                          color: cs.rank == 1 ? Colors.red : Colors.grey,
                        ),
                      ),
                      Text(
                        cs.rank == 1 ? 'Worst' : 'Rank',
                        style: const TextStyle(
                          fontSize: 9,
                          color: Colors.grey,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                children: [
                  Row(
                    children: [
                      _statItem(
                        '${cs.unresolvedCount}',
                        'Unresolved',
                        cs.unresolvedCount > 5 ? Colors.red : Colors.orange,
                      ),
                      _statItem(
                        AccountabilityAnalyticsService.formatHours(
                            cs.avgResolutionHours),
                        'Avg Time',
                        Colors.blue,
                      ),
                      _statItem(
                        '${cs.totalComplaints}',
                        'Total',
                        Colors.grey,
                      ),
                      _statItem(
                        '${(cs.resolutionRate * 100).toInt()}%',
                        'Resolved',
                        Colors.green,
                      ),
                    ],
                  ),
                  if (cs.totalBudgetRequired != null) ...[
                    const SizedBox(height: 10),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 8),
                      decoration: BoxDecoration(
                        color: const Color(0xFFE8F5E9),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.account_balance_wallet,
                            size: 16,
                            color: Color(0xFF2E7D32),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            'Budget Required: ${_formatBudget(cs.totalBudgetRequired!)}',
                            style: const TextStyle(
                              color: Color(0xFF2E7D32),
                              fontWeight: FontWeight.bold,
                              fontSize: 13,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  if (cs.criticalCount > 0) ...[
                    const SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 6),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFFEBEE),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.warning_amber,
                            size: 14,
                            color: Colors.red,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            '${cs.criticalCount} critical unresolved issues need immediate action',
                            style: const TextStyle(
                              color: Colors.red,
                              fontSize: 11,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 8),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        'Tap for ward breakdown',
                        style: TextStyle(
                          color: Colors.grey.shade400,
                          fontSize: 11,
                        ),
                      ),
                      const Icon(
                        Icons.keyboard_arrow_down,
                        size: 14,
                        color: Colors.grey,
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _statItem(String value, String label, Color color) {
    return Expanded(
      child: Column(
        children: [
          Text(
            value,
            style: TextStyle(
              fontWeight: FontWeight.bold,
              fontSize: 15,
              color: color,
            ),
          ),
          Text(
            label,
            style: const TextStyle(color: Colors.grey, fontSize: 10),
          ),
        ],
      ),
    );
  }

  Widget _buildWardTab() {
    if (_report == null) return const SizedBox.shrink();
    var wards = List<WardStats>.from(_report!['ward_stats'] as List);
    switch (_sortBy) {
      case 'unresolved':
        wards.sort((a, b) =>
            b.unresolvedCount.compareTo(a.unresolvedCount));
        break;
      case 'time':
        wards.sort((a, b) => b.avgResolutionHours
            .compareTo(a.avgResolutionHours));
        break;
      case 'budget':
        wards.sort((a, b) => (b.totalBudgetRequired ?? 0)
            .compareTo(a.totalBudgetRequired ?? 0));
        break;
      case 'grade':
        wards.sort((a, b) =>
            b.grade.index.compareTo(a.grade.index));
        break;
    }
    return ListView.builder(
      padding: const EdgeInsets.all(12),
      itemCount: wards.length,
      itemBuilder: (ctx, i) => _buildWardRow(wards[i], i + 1),
    );
  }

  Widget _buildWardRow(WardStats ward, int rank) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: ward.grade.color.withOpacity(0.3),
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: ward.grade.color,
              shape: BoxShape.circle,
            ),
            child: Center(
              child: Text(
                ward.grade.label,
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                  fontSize: 14,
                ),
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Ward ${ward.wardNo}: ${ward.wardName}',
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 13,
                  ),
                ),
                Text(
                  ward.constituency,
                  style: TextStyle(
                    color: Colors.grey.shade500,
                    fontSize: 11,
                  ),
                ),
              ],
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                '${ward.unresolvedCount} unresolved',
                style: TextStyle(
                  color: ward.unresolvedCount > 3 ? Colors.red : Colors.orange,
                  fontWeight: FontWeight.bold,
                  fontSize: 12,
                ),
              ),
              Text(
                AccountabilityAnalyticsService.formatHours(
                    ward.avgResolutionHours),
                style: TextStyle(
                  color: Colors.grey.shade500,
                  fontSize: 11,
                ),
              ),
              if (ward.overdueCount > 0)
                Text(
                  '${ward.overdueCount} overdue',
                  style: const TextStyle(
                    color: Colors.red,
                    fontSize: 10,
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  void _showConstituencyDetail(ConstituencyStats cs) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => _ConstituencyDetailSheet(cs: cs),
    );
  }

  Future<void> _shareReport() async {
    if (_report == null) return;
    final constituencies = List<ConstituencyStats>.from(
        _report!['constituency_stats'] as List);
    final worst =
        constituencies.isNotEmpty ? constituencies.first : null;
    final text = StringBuffer();
    text.writeln(
        '📊 CivicHero — Coimbatore Road Maintenance Report');
    text.writeln(
        '📅 ${DateTime.now().toString().substring(0, 10)}');
    text.writeln('');
    text.writeln(
        '🔴 Total Unresolved: ${_report!['total_unresolved']}');
    text.writeln(
        '✅ Total Resolved: ${_report!['total_resolved']}');
    if (worst != null) {
      text.writeln(
          '⚠️ Worst Constituency: ${worst.constituency} '
          '(Grade ${worst.grade.label}) — ${worst.unresolvedCount} unresolved');
    }
    text.writeln('');
    text.writeln(
        'Download CivicHero to report civic issues in your area!');
    try {
      await Clipboard.setData(
          ClipboardData(text: text.toString()));
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('📋 Report copied to clipboard!'),
            backgroundColor: Color(0xFF1A237E),
          ),
        );
      }
    } catch (_) {}
  }

  String _formatBudget(double amount) {
    if (amount >= 10000000) {
      return '₹${(amount / 10000000).toStringAsFixed(2)} Cr';
    } else if (amount >= 100000) {
      return '₹${(amount / 100000).toStringAsFixed(1)} L';
    }
    return '₹${amount.toInt()}';
  }
}

class _ConstituencyDetailSheet extends StatelessWidget {
  final ConstituencyStats cs;

  const _ConstituencyDetailSheet({required this.cs});

  @override
  Widget build(BuildContext context) {
    return DraggableScrollableSheet(
      initialChildSize: 0.7,
      maxChildSize: 0.95,
      minChildSize: 0.4,
      expand: false,
      builder: (ctx, scroll) => SingleChildScrollView(
        controller: scroll,
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                margin: const EdgeInsets.only(bottom: 16),
                decoration: BoxDecoration(
                  color: Colors.grey.shade300,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            Row(
              children: [
                Container(
                  width: 50,
                  height: 50,
                  decoration: BoxDecoration(
                    color: cs.grade.color,
                    shape: BoxShape.circle,
                  ),
                  child: Center(
                    child: Text(
                      cs.grade.label,
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                        fontSize: 22,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        cs.constituency,
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 18,
                        ),
                      ),
                      Text(
                        'MLA: ${cs.mlaName}',
                        style: TextStyle(
                          color: Colors.grey.shade600,
                          fontSize: 13,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),
            const Text(
              'Resolution Rate',
              style: TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 13,
              ),
            ),
            const SizedBox(height: 6),
            ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: LinearProgressIndicator(
                value: cs.resolutionRate,
                backgroundColor: Colors.grey.shade200,
                valueColor: AlwaysStoppedAnimation(cs.grade.color),
                minHeight: 10,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              '${(cs.resolutionRate * 100).toInt()}% resolved (${cs.resolvedCount}/${cs.totalComplaints})',
              style: TextStyle(
                color: Colors.grey.shade600,
                fontSize: 12,
              ),
            ),
            const SizedBox(height: 16),
            const Text(
              'Issue Breakdown',
              style: TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 13,
              ),
            ),
            const SizedBox(height: 8),
            ..._aggregateIssueTypes()
                .entries
                .take(5)
                .map((e) {
              final total = cs.totalComplaints;
              final pct = total > 0 ? e.value / total : 0.0;
              return Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Row(
                  children: [
                    SizedBox(
                      width: 130,
                      child: Text(e.key, style: const TextStyle(fontSize: 12)),
                    ),
                    Expanded(
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(4),
                        child: LinearProgressIndicator(
                          value: pct.toDouble(),
                          backgroundColor: Colors.grey.shade200,
                          valueColor: const AlwaysStoppedAnimation(
                              Color(0xFF1A237E)),
                          minHeight: 8,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      '${e.value}',
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              );
            }),
            const SizedBox(height: 16),
            const Text(
              'Ward Performance',
              style: TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 13,
              ),
            ),
            const SizedBox(height: 8),
            ...cs.wards.map((w) => _wardMiniRow(w)),
            const SizedBox(height: 20),
          ],
        ),
      ),
    );
  }

  Map<String, int> _aggregateIssueTypes() {
    final Map<String, int> agg = {};
    for (final w in cs.wards) {
      for (final e in w.issueTypeBreakdown.entries) {
        agg[e.key] = (agg[e.key] ?? 0) + e.value;
      }
    }
    final sorted = Map.fromEntries(agg.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value)));
    return sorted;
  }

  Widget _wardMiniRow(WardStats ward) {
    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.grey.shade50,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Row(
        children: [
          Container(
            width: 26,
            height: 26,
            decoration: BoxDecoration(
              color: ward.grade.color,
              shape: BoxShape.circle,
            ),
            child: Center(
              child: Text(
                ward.grade.label,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 10,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'Ward ${ward.wardNo}: ${ward.wardName}',
              style: const TextStyle(fontSize: 12),
            ),
          ),
          Text(
            '${ward.unresolvedCount} open',
            style: TextStyle(
              color: ward.unresolvedCount > 0 ? Colors.red : Colors.green,
              fontSize: 11,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}
