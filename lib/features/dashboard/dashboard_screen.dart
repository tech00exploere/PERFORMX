import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import '../../core/theme/app_colors.dart';
import '../../core/widgets/ai_insight_card.dart';
import '../../core/widgets/performance_score_badge.dart';
import '../../core/widgets/stat_tile.dart';
import '../../data/repositories/performance_repository.dart';
import '../../shared/providers/performance_provider.dart';
import 'daily_review_dialog.dart';

class DashboardScreen extends ConsumerWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(performanceProvider);
    final userProfile = ref.watch(userProfileProvider);
    final notifier = ref.read(performanceProvider.notifier);
    final tabNotifier = ref.read(mainTabIndexProvider.notifier);
    final todayScore = state.todayScore;
    final formattedDate = DateFormat('EEEE, d MMM').format(DateTime.now());

    // Dynamic Time of Day Greeting
    final hour = DateTime.now().hour;
    final greetingPrefix = hour < 12
        ? 'Good morning'
        : hour < 17
            ? 'Good afternoon'
            : 'Good evening';

    final firstName = userProfile.name.split(' ').first;

    // Dynamic PERFORMX AI Contextual Message
    final topGoalTitle = state.goals.isNotEmpty
        ? state.goals.first.title
        : 'your top priority task';
    final aiMessage = todayScore.focusMinutesToday < 30
        ? "You usually focus best in blocks. Want to lock in '$topGoalTitle' now?"
        : "Great momentum today! You've logged ${todayScore.formattedFocusTime} of quiet focus.";

    IconData avatarIcon;
    Color avatarColor;
    switch (userProfile.avatarUrl) {
      case 'preset_2':
        avatarIcon = Icons.terminal_rounded;
        avatarColor = AppColors.accentIris;
        break;
      case 'preset_3':
        avatarIcon = Icons.psychology_rounded;
        avatarColor = AppColors.accentCyan;
        break;
      case 'preset_4':
        avatarIcon = Icons.fitness_center_rounded;
        avatarColor = AppColors.accentSage;
        break;
      case 'preset_5':
        avatarIcon = Icons.bolt_rounded;
        avatarColor = AppColors.primaryLight;
        break;
      default:
        avatarIcon = Icons.person_rounded;
        avatarColor = AppColors.primary;
    }

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 20,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '$greetingPrefix, $firstName 👋',
              style: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: AppColors.textPrimary,
              ),
            ),
            Text(
              "Let's make space for what matters today • $formattedDate",
              style: const TextStyle(
                fontSize: 11,
                color: AppColors.textMuted,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
        actions: [
          // Dedicated PERFORMX AI Coach Icon Button
          IconButton(
            onPressed: () => context.push('/ai-coach'),
            icon: const Icon(Icons.auto_awesome_rounded),
            color: AppColors.accentIris,
            tooltip: 'Open PERFORMX AI Coach',
          ),
          IconButton(
            onPressed: () => context.push('/profile'),
            icon: const Icon(Icons.tune_rounded, size: 20),
            color: AppColors.textSecondary,
            tooltip: 'Preferences',
          ),
          Padding(
            padding: const EdgeInsets.only(right: 16.0),
            child: GestureDetector(
              onTap: () => context.push('/profile'),
              child: CircleAvatar(
                radius: 16,
                backgroundColor: avatarColor.withValues(alpha: 0.2),
                child: Icon(
                  avatarIcon,
                  size: 18,
                  color: avatarColor,
                ),
              ),
            ),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () => notifier.refresh(),
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(20.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Hero Daily Harmony Score Card
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(22.0),
                decoration: BoxDecoration(
                  color: AppColors.cardBackground,
                  borderRadius: BorderRadius.circular(24.0),
                  border: Border.all(color: AppColors.border),
                  gradient: LinearGradient(
                    colors: [
                      AppColors.cardBackground,
                      AppColors.cardSecondary.withValues(alpha: 0.5),
                    ],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                ),
                child: Column(
                  children: [
                    PerformanceScoreBadge(
                      score: todayScore.score,
                      statusText: todayScore.statusText,
                      completedTargets: todayScore.completedTargets,
                      totalTargets: todayScore.totalTargets,
                    ),
                    const SizedBox(height: 16),
                    Text(
                      todayScore.statusText.toUpperCase(),
                      style: const TextStyle(
                        color: AppColors.primary,
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 1.2,
                      ),
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      'Balanced pace across targets, focus & daily consistency',
                      style: TextStyle(
                        color: AppColors.textMuted,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),

              // PERFORMX AI Coach Contextual Insight Card
              AiInsightCard(
                title: 'PERFORMX AI • Today\'s Focus',
                message: aiMessage,
                actionChips: const [
                  'Lock in top task',
                  'Start 25m focus',
                  'Evening review',
                ],
                onChipTap: (chip) {
                  if (chip == 'Lock in top task') {
                    tabNotifier.setTab(1);
                  } else if (chip == 'Start 25m focus') {
                    tabNotifier.setTab(2);
                  } else {
                    showDialog(
                      context: context,
                      builder: (context) => const DailyReviewDialog(),
                    );
                  }
                },
                onCardTap: () => context.push('/ai-coach'),
              ),
              const SizedBox(height: 20),

              // 2x2 Bento Grid Metrics
              GridView.count(
                crossAxisCount: 2,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                mainAxisSpacing: 14,
                crossAxisSpacing: 14,
                childAspectRatio: 1.3,
                children: [
                  StatTile(
                    title: 'Focus Hours',
                    value: todayScore.formattedFocusTime,
                    subtitle: 'Today\'s deep work',
                    icon: Icons.timer_outlined,
                    iconColor: AppColors.focusPurple,
                  ),
                  StatTile(
                    title: 'Consistency',
                    value:
                        '${todayScore.attendancePercentage.toStringAsFixed(0)}%',
                    subtitle: 'Monthly attendance',
                    icon: Icons.calendar_today_outlined,
                    iconColor: AppColors.attendanceOrange,
                  ),
                  StatTile(
                    title: 'Goals Achieved',
                    value:
                        '${todayScore.completedTargets}/${todayScore.totalTargets}',
                    subtitle: 'Targets completed',
                    icon: Icons.flag_outlined,
                    iconColor: AppColors.goalsCyan,
                  ),
                  StatTile(
                    title: 'Momentum Streak',
                    value: '${todayScore.currentStreakDays}d',
                    subtitle: 'Current daily streak',
                    icon: Icons.local_fire_department_outlined,
                    iconColor: AppColors.primary,
                  ),
                ],
              ),
              const SizedBox(height: 24),

              // Priority Goals & Targets Section Header
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'Priority Targets',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  TextButton(
                    onPressed: () => tabNotifier.setTab(1),
                    child: const Text(
                      'View All ➔',
                      style: TextStyle(
                        color: AppColors.primary,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),

              // Priority Goals Preview Card
              if (state.goals.isEmpty) ...[
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: AppColors.cardBackground,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: AppColors.primary.withValues(alpha: 0.1),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(Icons.flag_outlined,
                            color: AppColors.primary),
                      ),
                      const SizedBox(width: 16),
                      const Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Set your first priority goal',
                              style: TextStyle(
                                color: AppColors.textPrimary,
                                fontWeight: FontWeight.bold,
                                fontSize: 14,
                              ),
                            ),
                            SizedBox(height: 4),
                            Text(
                              'Break down big ambitions into daily actionable units.',
                              style: TextStyle(
                                color: AppColors.textMuted,
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ] else ...[
                ...state.goals.take(2).map((goal) {
                  return Container(
                    margin: const EdgeInsets.only(bottom: 10),
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: AppColors.cardBackground,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: AppColors.goalsCyan.withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: const Icon(
                            Icons.track_changes_rounded,
                            color: AppColors.goalsCyan,
                            size: 20,
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                goal.title,
                                style: const TextStyle(
                                  color: AppColors.textPrimary,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 14,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                '${goal.completedUnits} / ${goal.totalUnits} ${goal.unitLabel} • ${goal.category}',
                                style: const TextStyle(
                                  color: AppColors.textMuted,
                                  fontSize: 12,
                                ),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.add_circle_outline,
                              color: AppColors.primary),
                          onPressed: () => notifier.incrementGoalProgress(
                            goal.id,
                          ),
                        ),
                      ],
                    ),
                  );
                }),
              ],
              const SizedBox(height: 24),

              // Daily Evening Review Section Header
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: AppColors.cardBackground,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: AppColors.border),
                ),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: AppColors.primary.withValues(alpha: 0.15),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.rate_review_outlined,
                        color: AppColors.primary,
                        size: 22,
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Evening Reflection',
                            style: TextStyle(
                              color: AppColors.textPrimary,
                              fontWeight: FontWeight.bold,
                              fontSize: 14,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            state.todayReview != null
                                ? 'Completed for today • Rating: ${state.todayReview!['rating']}/5 ⭐'
                                : 'Log accomplishments & review your daily pace',
                            style: const TextStyle(
                              color: AppColors.textMuted,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                    ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.primary,
                        foregroundColor: AppColors.textOnPrimary,
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      onPressed: () {
                        showDialog(
                          context: context,
                          builder: (context) => const DailyReviewDialog(),
                        );
                      },
                      child: Text(
                        state.todayReview != null ? 'Edit' : 'Review',
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
            ],
          ),
        ),
      ),
    );
  }
}
