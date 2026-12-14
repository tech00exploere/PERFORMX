import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import '../../core/theme/app_colors.dart';
import '../../data/repositories/performance_repository.dart';
import '../../shared/models/focus_session.dart';
import '../../shared/models/goal.dart';
import '../../shared/providers/performance_provider.dart';
import '../track/providers/track_provider.dart';
import 'day_detail_bottom_sheet.dart';

class AttendanceScreen extends ConsumerWidget {
  const AttendanceScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(performanceProvider);
    final trackState = ref.watch(trackProvider);
    final trackers = trackState.trackers;

    // Local Drift Database Reactive Streams
    final localSessionsAsync = ref.watch(focusSessionsStreamProvider);
    final localGoalsAsync = ref.watch(goalsStreamProvider);

    final focusSessions = localSessionsAsync.value ?? state.focusSessions;
    final goals = localGoalsAsync.value ?? state.goals;

    final now = DateTime.now();
    final todayKey = DateFormat('yyyy-MM-dd').format(now);

    // Map focus sessions & completed goals by date key YYYY-MM-DD
    final sessionsByDate = <String, List<FocusSession>>{};
    final goalsByDate = <String, List<Goal>>{};
    final minsByDate = <String, int>{};

    // 1. Focus Sessions worked minutes (sum exact session duration)
    for (final s in focusSessions) {
      final key = DateFormat('yyyy-MM-dd').format(s.completedAt.toLocal());
      sessionsByDate.putIfAbsent(key, () => []).add(s);
      minsByDate[key] = (minsByDate[key] ?? 0) + s.durationMinutes;
    }

    // Completed or progressed goals add 30 mins to today's worked time
    for (final g in goals) {
      if (g.isCompleted || g.completedUnits > 0) {
        final localDeadline = g.deadline.toLocal();
        final targetKey = localDeadline.isAfter(now)
            ? todayKey
            : DateFormat('yyyy-MM-dd').format(localDeadline);

        goalsByDate.putIfAbsent(targetKey, () => []).add(g);
        minsByDate[targetKey] = (minsByDate[targetKey] ?? 0) + 30;
      }
    }

    final monthName = DateFormat('MMMM yyyy').format(now);
    final daysInMonth = DateTime(now.year, now.month + 1, 0).day;
    final firstDayOfMonth = DateTime(now.year, now.month, 1);
    final leadingOffset = (firstDayOfMonth.weekday - 1); // 0 = Monday, 6 = Sunday
    final totalCells = leadingOffset + daysInMonth;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Consistency & Heatmap'),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Month Overview Header Card with Specular Border
            Container(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(20),
                gradient: LinearGradient(
                  colors: [
                    AppColors.primary.withValues(alpha: 0.3),
                    AppColors.border,
                  ],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
              ),
              padding: const EdgeInsets.all(1),
              child: Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: AppColors.cardBackground,
                  borderRadius: BorderRadius.circular(19),
                  gradient: RadialGradient(
                    center: const Alignment(-0.8, -0.8),
                    radius: 1.3,
                    colors: [
                      AppColors.primary.withValues(alpha: 0.12),
                      AppColors.cardBackground,
                    ],
                  ),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${monthName.toUpperCase()} CONSISTENCY',
                          style: const TextStyle(
                            color: AppColors.textMuted,
                            fontSize: 10,
                            fontWeight: FontWeight.bold,
                            letterSpacing: 1.2,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          '${(trackState.summary?.attendancePercentage ?? state.todayScore.attendancePercentage).toInt()}%',
                          style: GoogleFonts.jetBrainsMono(
                            color: AppColors.textPrimary,
                            fontSize: 30,
                            fontWeight: FontWeight.bold,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                        const SizedBox(height: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(
                            color: AppColors.accentSage.withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: AppColors.accentSage.withValues(alpha: 0.3),
                            ),
                          ),
                          child: Text(
                            'Steady Pace • ${state.todayScore.currentStreakDays}d Momentum Streak',
                            style: const TextStyle(
                              color: AppColors.accentSage,
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ],
                    ),
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: AppColors.primary.withValues(alpha: 0.15),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.calendar_today_rounded,
                        color: AppColors.primary,
                        size: 28,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 20),

            // Dynamic Heatmap Section Header (Tight 3px Border Gaps)
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  '$monthName Heatmap',
                  style: const TextStyle(
                    color: AppColors.textPrimary,
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                Row(
                  children: [
                    _LegendDot(
                      color: AppColors.background,
                      borderColor: AppColors.borderSubtle,
                      label: '0h',
                    ),
                    const SizedBox(width: 6),
                    _LegendDot(
                      color: AppColors.primary.withValues(alpha: 0.3),
                      label: '<1h',
                    ),
                    const SizedBox(width: 6),
                    _LegendDot(
                      color: AppColors.primary,
                      label: '>1.5h',
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 4),
            const Text(
              'High-density 3px tile spacing. Darkness formula: (min / 10) * Yellow.',
              style: TextStyle(
                color: AppColors.textMuted,
                fontSize: 11.5,
              ),
            ),
            const SizedBox(height: 12),

            // Compact Monthly Square Heatmap Grid (3px Tight Gap)
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: AppColors.cardBackground,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: AppColors.border),
              ),
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceAround,
                    children: ['M', 'T', 'W', 'T', 'F', 'S', 'S']
                        .map((day) => Text(
                              day,
                              style: GoogleFonts.jetBrainsMono(
                                color: AppColors.textMuted,
                                fontWeight: FontWeight.bold,
                                fontSize: 11,
                              ),
                            ))
                        .toList(),
                  ),
                  const SizedBox(height: 10),
                  GridView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    gridDelegate:
                        const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 7,
                      crossAxisSpacing: 3, // Reduced 3px tight gap
                      mainAxisSpacing: 3,  // Reduced 3px tight gap
                      childAspectRatio: 1.0, // 100% Square Tiles
                    ),
                    itemCount: totalCells,
                    itemBuilder: (context, index) {
                      // Leading empty cells before Day 1 of month
                      if (index < leadingOffset) {
                        return const SizedBox.shrink();
                      }

                      final dayNum = index - leadingOffset + 1;
                      final cellDate = DateTime(now.year, now.month, dayNum);
                      final dateKey = DateFormat('yyyy-MM-dd').format(cellDate);
                      final isFutureDay = cellDate.isAfter(now);

                      // Worked minutes from local store & task completions
                      final workedMins = minsByDate[dateKey] ?? 0;
                      final daySessions = sessionsByDate[dateKey] ?? [];
                      final dayGoals = goalsByDate[dateKey] ?? [];

                      // Yellow Intensity Darkness Formula: (min / 10) * yellow opacity
                      Color tileColor;
                      Color borderColor;
                      Color textColor;

                      if (isFutureDay) {
                        // Future day of the month: Disabled subtle dark square cell
                        tileColor = AppColors.cardSecondary.withValues(alpha: 0.4);
                        borderColor = AppColors.borderSubtle;
                        textColor = AppColors.textMuted.withValues(alpha: 0.4);
                      } else if (workedMins <= 0) {
                        // 0 work done: Pure Black / Unlogged Square Tile
                        tileColor = AppColors.background; // #0F1115
                        borderColor = AppColors.borderSubtle;
                        textColor = AppColors.textMuted;
                      } else {
                        // (workedMins / 10) continuous yellow darkness scaling
                        final alphaFactor =
                            (workedMins / 10.0 * 0.10).clamp(0.18, 1.0);
                        tileColor = AppColors.primary.withValues(alpha: alphaFactor);
                        borderColor = alphaFactor > 0.6
                            ? AppColors.primaryLight
                            : AppColors.primary.withValues(alpha: alphaFactor + 0.15);
                        textColor = alphaFactor > 0.6
                            ? AppColors.textOnPrimary
                            : AppColors.textPrimary;
                      }

                      return InkWell(
                        onTap: isFutureDay
                            ? null
                            : () {
                                HapticFeedback.selectionClick();
                                showModalBottomSheet(
                                  context: context,
                                  backgroundColor: Colors.transparent,
                                  isScrollControlled: true,
                                  builder: (context) => DayDetailBottomSheet(
                                    date: cellDate,
                                    focusMinutes: workedMins,
                                    focusSessions: daySessions,
                                    completedGoals: dayGoals,
                                  ),
                                );
                              },
                        borderRadius: BorderRadius.circular(2),
                        child: Container(
                          decoration: BoxDecoration(
                            color: tileColor,
                            borderRadius: BorderRadius.circular(2), // Sharp Square Tile
                            border: Border.all(color: borderColor, width: 1),
                          ),
                          child: Center(
                            child: Text(
                              '$dayNum',
                              style: GoogleFonts.jetBrainsMono(
                                color: textColor,
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                                fontFeatures: const [
                                  FontFeature.tabularFigures()
                                ],
                              ),
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),

            // Active Habits & Commitments
            const Text(
              'Habits & Commitments',
              style: TextStyle(
                color: AppColors.textPrimary,
                fontSize: 15,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 10),

            if (trackers.isEmpty) ...[
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppColors.cardBackground,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: AppColors.border),
                ),
                child: const Row(
                  children: [
                    Icon(Icons.check_circle_outline, color: AppColors.primary),
                    SizedBox(width: 12),
                    Text(
                      'College, Gym, & Daily Study Trackers active',
                      style: TextStyle(
                        color: AppColors.textPrimary,
                        fontSize: 13.5,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
            ] else ...[
              ...trackers.map((tracker) {
                return Container(
                  margin: const EdgeInsets.only(bottom: 10),
                  padding: const EdgeInsets.all(14),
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
                          color: AppColors.primary.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Icon(
                          Icons.check_box_outlined,
                          color: AppColors.primary,
                          size: 18,
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              tracker.name,
                              style: const TextStyle(
                                color: AppColors.textPrimary,
                                fontWeight: FontWeight.w600,
                                fontSize: 13.5,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              tracker.type.name.toUpperCase(),
                              style: const TextStyle(
                                color: AppColors.textSecondary,
                                fontSize: 10.5,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Text(
                        '${tracker.targetQuantity.toInt()} days',
                        style: GoogleFonts.jetBrainsMono(
                          color: AppColors.textPrimary,
                          fontWeight: FontWeight.bold,
                          fontSize: 13,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ],
                  ),
                );
              }),
            ],
          ],
        ),
      ),
    );
  }
}

class _LegendDot extends StatelessWidget {
  final Color color;
  final Color? borderColor;
  final String label;

  const _LegendDot({
    required this.color,
    this.borderColor,
    required this.label,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(2),
            border: Border.all(
              color: borderColor ?? color,
              width: 1,
            ),
          ),
        ),
        const SizedBox(width: 4),
        Text(
          label,
          style: const TextStyle(
            color: AppColors.textMuted,
            fontSize: 10,
            fontWeight: FontWeight.bold,
          ),
        ),
      ],
    );
  }
}
