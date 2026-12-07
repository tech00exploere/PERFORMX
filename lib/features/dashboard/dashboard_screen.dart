import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import '../../core/theme/app_colors.dart';
import '../../core/widgets/adaptive_box_holder.dart';
import '../../core/widgets/performance_score_badge.dart';
import '../../core/widgets/stat_tile.dart';
import '../../shared/providers/performance_provider.dart';
import '../auth/providers/auth_provider.dart';
import '../track/providers/track_provider.dart';
import 'daily_review_dialog.dart';

class DashboardScreen extends ConsumerWidget {
  const DashboardScreen({super.key});

  String _greetingForHour(int hour) {
    if (hour < 12) return 'Good morning';
    if (hour < 17) return 'Good afternoon';
    return 'Good evening';
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(performanceProvider);
    final authState = ref.watch(authProvider);
    final todayScore = state.todayScore;

    final now = DateTime.now();
    final formattedDate = DateFormat('EEEE, d MMM').format(now);
    final displayName = (authState.user?.name.trim().isNotEmpty ?? false)
        ? authState.user!.name.trim().split(' ').first
        : 'Achiever';
    final avatarInitial = displayName.substring(0, 1).toUpperCase();
    final hasSavedReview = state.todayReview != null;

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 20,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '${_greetingForHour(now.hour)}, $displayName',
              style: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: AppColors.textPrimary,
              ),
            ),
            Text(
              formattedDate,
              style: const TextStyle(
                fontSize: 12,
                color: AppColors.textMuted,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'AI Growth Coach',
            onPressed: () => context.push('/ai-coach'),
            icon: const Icon(Icons.auto_awesome_rounded),
            color: AppColors.primary,
          ),
          IconButton(
            tooltip: authState.isAuthenticated ? 'Sync Status' : 'Sign In',
            onPressed: () =>
                context.push(authState.isAuthenticated ? '/profile' : '/auth'),
            icon: Icon(
              authState.isAuthenticated
                  ? Icons.cloud_done_outlined
                  : Icons.cloud_off_rounded,
            ),
            color: authState.isAuthenticated
                ? AppColors.success
                : AppColors.warning,
          ),
          Padding(
            padding: const EdgeInsets.only(right: 16.0),
            child: GestureDetector(
              onTap: () => context.push('/profile'),
              child: CircleAvatar(
                radius: 18,
                backgroundColor: AppColors.primary,
                child: Text(
                  avatarInitial,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          await Future.wait([
            ref.read(trackProvider.notifier).refresh(),
            ref.read(performanceProvider.notifier).refresh(),
          ]);
        },
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(20.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Performance Score Card (The Hero Component)
              PerformanceScoreBadge(
                score: todayScore.score,
                statusText: todayScore.statusText,
                completedTargets: todayScore.completedTargets,
                totalTargets: todayScore.totalTargets,
              ),
              const SizedBox(height: 16),

              // RAG AI Coach Callout Banner
              AdaptiveBoxHolder(
                onTap: () => context.push('/ai-coach'),
                padding: const EdgeInsets.all(14),
                gradient: LinearGradient(
                  colors: [
                    AppColors.focusPurple.withValues(alpha: 0.25),
                    AppColors.cardBackground,
                  ],
                  begin: Alignment.centerLeft,
                  end: Alignment.centerRight,
                ),
                border: Border.all(
                  color: AppColors.focusPurple.withValues(alpha: 0.4),
                ),
                child: Row(
                  children: [
                    AdaptiveBoxHolder(
                      width: 40,
                      height: 40,
                      color: AppColors.focusPurple,
                      child: const Center(
                        child: Icon(
                          Icons.psychology_rounded,
                          color: Colors.white,
                          size: 20,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'AI Performance & Growth Agent',
                            style: TextStyle(
                              color: AppColors.textPrimary,
                              fontWeight: FontWeight.bold,
                              fontSize: 14,
                            ),
                          ),
                          SizedBox(height: 2),
                          Text(
                            'RAG-analyzed guidance for day-to-day work & goals',
                            style: TextStyle(
                              color: AppColors.textSecondary,
                              fontSize: 11,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const Icon(
                      Icons.chevron_right_rounded,
                      color: AppColors.focusPurple,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),

              // 2x2 Metric Grid
              Row(
                children: [
                  Expanded(
                    child: StatTile(
                      title: 'Focus Time',
                      value: todayScore.formattedFocusTime,
                      icon: Icons.timer_outlined,
                      iconColor: AppColors.focusPurple,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: StatTile(
                      title: 'Attendance',
                      value: '${todayScore.attendancePercentage.toInt()}%',
                      icon: Icons.calendar_month_outlined,
                      iconColor: AppColors.attendanceOrange,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: StatTile(
                      title: 'Targets Done',
                      value:
                          '${todayScore.completedTargets} / ${todayScore.totalTargets}',
                      icon: Icons.check_circle_outline,
                      iconColor: AppColors.success,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: StatTile(
                      title: 'Current Streak',
                      value: '${todayScore.currentStreakDays} days',
                      icon: Icons.local_fire_department_outlined,
                      iconColor: AppColors.warning,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 24),

              // Active Goals Preview Section
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'Active Goals',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  TextButton(
                    onPressed: () {
                      ref.read(mainTabIndexProvider.notifier).setTab(1);
                    },
                    child: const Text(
                      'View all',
                      style: TextStyle(
                        color: AppColors.primary,
                        fontSize: 13,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),

              if (state.goals.isEmpty)
                AdaptiveBoxHolder(
                  margin: const EdgeInsets.only(bottom: 12),
                  padding: const EdgeInsets.all(16),
                  color: AppColors.cardBackground,
                  border: Border.all(color: AppColors.border),
                  onTap: () => ref.read(mainTabIndexProvider.notifier).setTab(1),
                  child: const Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'No goals yet — tap to create your first goal',
                        style: TextStyle(
                          color: AppColors.textSecondary,
                          fontSize: 13,
                        ),
                      ),
                      Icon(Icons.add, color: AppColors.primary, size: 18),
                    ],
                  ),
                )
              else
                ...state.goals.take(2).map((goal) {
                  return AdaptiveBoxHolder(
                    margin: const EdgeInsets.only(bottom: 12),
                    padding: const EdgeInsets.all(16),
                    color: AppColors.cardBackground,
                    border: Border.all(color: AppColors.border),
                    onTap: () =>
                        ref.read(mainTabIndexProvider.notifier).setTab(1),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: Text(
                                goal.title,
                                style: const TextStyle(
                                  color: AppColors.textPrimary,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 14,
                                ),
                              ),
                            ),
                            Text(
                              '${(goal.progressPercentage * 100).toInt()}%',
                              style: const TextStyle(
                                color: AppColors.primary,
                                fontWeight: FontWeight.bold,
                                fontSize: 14,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(4),
                          child: LinearProgressIndicator(
                            value: goal.progressPercentage,
                            backgroundColor: AppColors.cardSecondary,
                            color: AppColors.primary,
                            minHeight: 6,
                          ),
                        ),
                        const SizedBox(height: 10),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              '${goal.completedUnits} / ${goal.totalUnits} ${goal.unitLabel}',
                              style: const TextStyle(
                                color: AppColors.textSecondary,
                                fontSize: 12,
                              ),
                            ),
                            Text(
                              '${goal.remainingUnits} remaining',
                              style: const TextStyle(
                                color: AppColors.textMuted,
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  );
                }),

              const SizedBox(height: 16),

              // Daily Review Callout Banner
              AdaptiveBoxHolder(
                onTap: () {
                  showDialog(
                    context: context,
                    builder: (context) => const DailyReviewDialog(),
                  );
                },
                padding: const EdgeInsets.all(16),
                gradient: LinearGradient(
                  colors: [
                    (hasSavedReview ? AppColors.success : AppColors.primary)
                        .withValues(alpha: 0.2),
                    AppColors.cardBackground,
                  ],
                  begin: Alignment.centerLeft,
                  end: Alignment.centerRight,
                ),
                border: Border.all(
                  color:
                      (hasSavedReview ? AppColors.success : AppColors.primary)
                          .withValues(alpha: 0.4),
                ),
                child: Row(
                  children: [
                    AdaptiveBoxHolder(
                      width: 46,
                      height: 46,
                      color: hasSavedReview
                          ? AppColors.success
                          : AppColors.primary,
                      child: Center(
                        child: Icon(
                          hasSavedReview
                              ? Icons.check_rounded
                              : Icons.rate_review_rounded,
                          color: Colors.white,
                          size: 22,
                        ),
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            hasSavedReview
                                ? 'Today\'s Review Saved (${state.todayReview?['rating'] ?? 4}/5)'
                                : 'Complete Daily Review',
                            style: const TextStyle(
                              color: AppColors.textPrimary,
                              fontWeight: FontWeight.bold,
                              fontSize: 15,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            hasSavedReview
                                ? 'Tap to view or update today\'s reflection'
                                : 'Reflect on today\'s achievements & set tomorrow\'s focus',
                            style: const TextStyle(
                              color: AppColors.textSecondary,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Icon(
                      Icons.chevron_right_rounded,
                      color: hasSavedReview
                          ? AppColors.success
                          : AppColors.primary,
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
}
