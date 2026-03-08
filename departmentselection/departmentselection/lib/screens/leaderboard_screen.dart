import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../models/user_stats.dart';
import '../services/gamification_service.dart';

class LeaderboardScreen extends StatelessWidget {
  const LeaderboardScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final currentUid = FirebaseAuth.instance.currentUser?.uid;

    return Scaffold(
      backgroundColor: const Color(0xFFF5F5F5),
      body: CustomScrollView(
        slivers: [
          SliverAppBar(
            expandedHeight: 180,
            pinned: true,
            flexibleSpace: FlexibleSpaceBar(
              background: Container(
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    colors: [Color(0xFF1565C0), Color(0xFF0097A7)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                ),
                child: SafeArea(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: const [
                      Text('🏆', style: TextStyle(fontSize: 40)),
                      SizedBox(height: 8),
                      Text(
                        'City Leaderboard',
                        style: TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                          fontSize: 22,
                        ),
                      ),
                      Text(
                        "Coimbatore's Top Reporters",
                        style: TextStyle(
                          color: Colors.white70,
                          fontSize: 13,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: StreamBuilder<List<UserStats>>(
              stream: GamificationService.getLeaderboardStream(limit: 50),
              builder: (ctx, snap) {
                if (snap.connectionState == ConnectionState.waiting) {
                  return const Center(
                    child: Padding(
                      padding: EdgeInsets.all(40),
                      child: CircularProgressIndicator(),
                    ),
                  );
                }

                final users = snap.data ?? [];

                if (users.isEmpty) {
                  return _emptyLeaderboard();
                }

                return Column(
                  children: [
                    if (users.length >= 3)
                      _buildPodium(
                        context,
                        users.take(3).toList(),
                        currentUid,
                      ),
                    ...users.skip(3).map(
                          (u) => _buildLeaderboardRow(context, u, currentUid),
                        ),
                    const SizedBox(height: 80),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPodium(
    BuildContext context,
    List<UserStats> top3,
    String? currentUid,
  ) {
    final first = top3[0];
    final second = top3.length > 1 ? top3[1] : null;
    final third = top3.length > 2 ? top3[2] : null;

    return Container(
      margin: const EdgeInsets.all(16),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF1565C0), Color(0xFF0097A7)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        children: [
          const Text(
            '🏆 Top 3 Citizens',
            style: TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.bold,
              fontSize: 16,
            ),
          ),
          const SizedBox(height: 20),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (second != null)
                _podiumItem(
                  user: second,
                  medal: '🥈',
                  height: 80,
                  isCurrentUser: second.userId == currentUid,
                ),
              const SizedBox(width: 12),
              _podiumItem(
                user: first,
                medal: '🥇',
                height: 110,
                isCurrentUser: first.userId == currentUid,
              ),
              const SizedBox(width: 12),
              if (third != null)
                _podiumItem(
                  user: third,
                  medal: '🥉',
                  height: 65,
                  isCurrentUser: third.userId == currentUid,
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _podiumItem({
    required UserStats user,
    required String medal,
    required double height,
    required bool isCurrentUser,
  }) {
    final namePart = user.displayName.isNotEmpty
        ? user.displayName.split(' ').first
        : '?';
    return Column(
      children: [
        Container(
          width: 52,
          height: 52,
          decoration: BoxDecoration(
            color: isCurrentUser ? Colors.amber : Colors.white.withOpacity(0.25),
            shape: BoxShape.circle,
            border: Border.all(
              color: isCurrentUser ? Colors.amber : Colors.white54,
              width: 2,
            ),
          ),
          child: Center(
            child: Text(
              user.displayName.isNotEmpty
                  ? user.displayName[0].toUpperCase()
                  : '?',
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.bold,
                fontSize: 20,
              ),
            ),
          ),
        ),
        const SizedBox(height: 6),
        Text(medal, style: const TextStyle(fontSize: 20)),
        Text(
          namePart,
          style: const TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.w600,
            fontSize: 12,
          ),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        Text(
          '${user.totalPoints} pts',
          style: const TextStyle(color: Colors.white70, fontSize: 11),
        ),
        const SizedBox(height: 4),
        Container(
          width: 70,
          height: height * 0.35,
          decoration: BoxDecoration(
            color: Colors.white.withOpacity(0.2),
            borderRadius: const BorderRadius.vertical(top: Radius.circular(6)),
          ),
        ),
      ],
    );
  }

  Widget _buildLeaderboardRow(
    BuildContext context,
    UserStats user,
    String? currentUid,
  ) {
    final isCurrentUser = user.userId == currentUid;

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: isCurrentUser ? const Color(0xFFE3F2FD) : Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: isCurrentUser
            ? Border.all(color: const Color(0xFF1565C0), width: 2)
            : null,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.04),
            blurRadius: 6,
          ),
        ],
      ),
      child: Row(
        children: [
          SizedBox(
            width: 32,
            child: Text(
              '#${user.rank}',
              style: TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 14,
                color: isCurrentUser
                    ? const Color(0xFF1565C0)
                    : Colors.grey,
              ),
            ),
          ),
          CircleAvatar(
            radius: 20,
            backgroundColor: isCurrentUser
                ? const Color(0xFF1565C0)
                : Colors.grey.shade300,
            child: Text(
              user.displayName.isNotEmpty
                  ? user.displayName[0].toUpperCase()
                  : '?',
              style: TextStyle(
                color: isCurrentUser ? Colors.white : Colors.grey.shade700,
                fontWeight: FontWeight.bold,
                fontSize: 16,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        user.displayName + (isCurrentUser ? ' (You)' : ''),
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 14,
                          color: isCurrentUser
                              ? const Color(0xFF1565C0)
                              : Colors.black,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    ...user.earnedBadges.take(3).map(
                          (b) => Text(
                            GamificationService.getBadgeConfig(b)['emoji']
                                as String,
                            style: const TextStyle(fontSize: 12),
                          ),
                        ),
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  '${user.totalReports} reports • ${user.resolvedReports} resolved',
                  style: TextStyle(
                    color: Colors.grey.shade600,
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
                '${user.totalPoints}',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  color: isCurrentUser
                      ? const Color(0xFF1565C0)
                      : const Color(0xFFFF9800),
                ),
              ),
              const Text(
                'pts',
                style: TextStyle(fontSize: 10, color: Colors.grey),
              ),
              if (user.currentStreak > 1)
                Text(
                  '🔥${user.currentStreak}d',
                  style: const TextStyle(fontSize: 11),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _emptyLeaderboard() {
    return const Padding(
      padding: EdgeInsets.all(60),
      child: Column(
        children: [
          Text('🏆', style: TextStyle(fontSize: 60)),
          SizedBox(height: 16),
          Text(
            'No reporters yet!',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
            ),
          ),
          SizedBox(height: 8),
          Text(
            'Be the first to report a civic issue and earn points.',
            textAlign: TextAlign.center,
            style: TextStyle(color: Colors.grey),
          ),
        ],
      ),
    );
  }
}
