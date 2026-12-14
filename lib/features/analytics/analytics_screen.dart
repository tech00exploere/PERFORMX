import 'dart:math' as math;
import 'dart:ui';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../core/theme/app_colors.dart';
import '../../shared/providers/performance_provider.dart';
import '../track/providers/track_provider.dart';

class AnalyticsScreen extends ConsumerWidget {
  const AnalyticsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(performanceProvider);
    final trends = state.weeklyTrends;

    final avgScore = trends.isEmpty
        ? state.todayScore.score
        : (trends.fold<int>(0, (sum, p) => sum + p.score) / trends.length)
            .round();

    final isAllZeroScores = trends.isEmpty || trends.every((p) => p.score == 0);

    final goalCompletionPct = state.goalCompletionRate.round();
    final totalFocusHours = state.totalFocusHours;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Performance Insights'),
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
              // 1. Top KPI Summary Card (3-Metric Bento Row)
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: AppColors.cardBackground,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: AppColors.border, width: 1),
                ),
                child: IntrinsicHeight(
                  child: Row(
                    children: [
                      Expanded(
                        child: _BentoKpiMetric(
                          label: 'Goal Completion',
                          value: '$goalCompletionPct%',
                          color: AppColors.accentSage,
                        ),
                      ),
                      const VerticalDivider(
                        color: AppColors.border,
                        width: 1,
                        thickness: 1,
                      ),
                      Expanded(
                        child: _BentoKpiMetric(
                          label: 'Focus Hours',
                          value: '${totalFocusHours.toStringAsFixed(1)}h',
                          color: AppColors.accentIris,
                        ),
                      ),
                      const VerticalDivider(
                        color: AppColors.border,
                        width: 1,
                        thickness: 1,
                      ),
                      Expanded(
                        child: _BentoKpiMetric(
                          label: '7d Avg Score',
                          value: '$avgScore',
                          color: AppColors.primary,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 20),

              // 2. Weekly Productivity Score Trends Card
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: AppColors.cardBackground,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: AppColors.border, width: 1),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'Weekly Score Trends',
                          style: TextStyle(
                            color: AppColors.textPrimary,
                            fontSize: 15,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        _TimeframePill(label: 'This Week'),
                      ],
                    ),
                    const SizedBox(height: 20),

                    // Chart Container / Empty State Glass Overlay
                    SizedBox(
                      height: 180,
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          BarChart(
                            BarChartData(
                              alignment: BarChartAlignment.spaceAround,
                              maxY: 100,
                              barTouchData: BarTouchData(enabled: !isAllZeroScores),
                              titlesData: FlTitlesData(
                                show: true,
                                topTitles: const AxisTitles(
                                    sideTitles: SideTitles(showTitles: false)),
                                rightTitles: const AxisTitles(
                                    sideTitles: SideTitles(showTitles: false)),
                                leftTitles: AxisTitles(
                                  sideTitles: SideTitles(
                                    showTitles: true,
                                    reservedSize: 28,
                                    getTitlesWidget: (value, meta) {
                                      if (value == 0 ||
                                          value == 50 ||
                                          value == 100) {
                                        return Text(
                                          '${value.toInt()}',
                                          style: GoogleFonts.jetBrainsMono(
                                            color: AppColors.textMuted,
                                            fontSize: 10,
                                            fontFeatures: const [
                                              FontFeature.tabularFigures()
                                            ],
                                          ),
                                        );
                                      }
                                      return const SizedBox.shrink();
                                    },
                                  ),
                                ),
                                bottomTitles: AxisTitles(
                                  sideTitles: SideTitles(
                                    showTitles: true,
                                    getTitlesWidget: (value, meta) {
                                      final idx = value.toInt();
                                      if (idx >= 0 && idx < trends.length) {
                                        return Padding(
                                          padding:
                                              const EdgeInsets.only(top: 8.0),
                                          child: Text(
                                            trends[idx].day,
                                            style: const TextStyle(
                                              color: AppColors.textSecondary,
                                              fontSize: 11,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                        );
                                      }
                                      return const SizedBox.shrink();
                                    },
                                  ),
                                ),
                              ),
                              gridData: FlGridData(
                                show: true,
                                drawVerticalLine: false,
                                getDrawingHorizontalLine: (value) {
                                  return const FlLine(
                                    color: AppColors.borderSubtle,
                                    strokeWidth: 1,
                                    dashArray: [4, 4],
                                  );
                                },
                              ),
                              borderData: FlBorderData(show: false),
                              barGroups: [
                                for (var i = 0; i < trends.length; i++)
                                  _makeScoreBarGroup(i, trends[i].score.toDouble()),
                              ],
                            ),
                          ),

                          // Low-profile Glass Pill for Empty Trend State
                          if (isAllZeroScores)
                            ClipRRect(
                              borderRadius: BorderRadius.circular(16),
                              child: BackdropFilter(
                                filter:
                                    ImageFilter.blur(sigmaX: 12, sigmaY: 12),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 16, vertical: 12),
                                  decoration: BoxDecoration(
                                    color: AppColors.cardSecondary
                                        .withValues(alpha: 0.85),
                                    borderRadius: BorderRadius.circular(16),
                                    border: Border.all(
                                      color:
                                          Colors.white.withValues(alpha: 0.1),
                                    ),
                                  ),
                                  child: const Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(
                                        Icons.info_outline_rounded,
                                        color: AppColors.textMuted,
                                        size: 16,
                                      ),
                                      SizedBox(width: 8),
                                      Flexible(
                                        child: Text(
                                          'No sessions logged yet — trend will appear after your first check-in.',
                                          style: TextStyle(
                                            color: AppColors.textSecondary,
                                            fontSize: 11.5,
                                            fontWeight: FontWeight.w500,
                                          ),
                                          textAlign: TextAlign.center,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),

              // 3. Focus Hours (Last 7 Days) Capacity Track Bars Card
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: AppColors.cardBackground,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: AppColors.border, width: 1),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'Focus Hours',
                          style: TextStyle(
                            color: AppColors.textPrimary,
                            fontSize: 15,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        _TimeframePill(label: 'Last 7 Days'),
                      ],
                    ),
                    const SizedBox(height: 22),

                    // Custom Rounded Track Bars (Capacity 4h Max)
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceAround,
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        for (var i = 0; i < trends.length; i++)
                          _FocusTrackBar(
                            dayLabel: trends[i].day,
                            hoursLogged: trends[i].focusHours,
                            maxCapacity: 4.0,
                            isToday: i == trends.length - 1, // Highlight current day
                          ),
                      ],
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

  BarChartGroupData _makeScoreBarGroup(int x, double y) {
    return BarChartGroupData(
      x: x,
      barRods: [
        BarChartRodData(
          toY: math.max(y, 4.0), // Minimum visible height
          color: y >= 80
              ? AppColors.primary
              : (y > 0 ? AppColors.accentSage : AppColors.cardSecondary),
          width: 14,
          borderRadius: BorderRadius.circular(6),
        ),
      ],
    );
  }
}

class _BentoKpiMetric extends StatelessWidget {
  final String label;
  final String value;
  final Color color;

  const _BentoKpiMetric({
    required this.label,
    required this.value,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 6.0),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            value,
            style: GoogleFonts.jetBrainsMono(
              color: color,
              fontSize: 22,
              fontWeight: FontWeight.w700,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
          const SizedBox(height: 6),
          Text(
            label,
            style: const TextStyle(
              color: AppColors.textSecondary,
              fontSize: 11.5,
              fontWeight: FontWeight.w500,
            ),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}

class _TimeframePill extends StatelessWidget {
  final String label;

  const _TimeframePill({required this.label});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: AppColors.cardSecondary,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.borderSubtle),
      ),
      child: Text(
        label,
        style: const TextStyle(
          color: AppColors.textMuted,
          fontSize: 11,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

class _FocusTrackBar extends StatelessWidget {
  final String dayLabel;
  final double hoursLogged;
  final double maxCapacity;
  final bool isToday;

  const _FocusTrackBar({
    required this.dayLabel,
    required this.hoursLogged,
    required this.maxCapacity,
    required this.isToday,
  });

  @override
  Widget build(BuildContext context) {
    final fillRatio = (hoursLogged / maxCapacity).clamp(0.0, 1.0);
    const trackHeight = 110.0;
    final fillHeight = (trackHeight * fillRatio).clamp(0.0, trackHeight);

    return Column(
      children: [
        // Track Bar
        Container(
          width: 14,
          height: trackHeight,
          decoration: BoxDecoration(
            color: AppColors.cardSecondary,
            borderRadius: BorderRadius.circular(6),
          ),
          child: Stack(
            alignment: Alignment.bottomCenter,
            children: [
              if (fillHeight > 0)
                Container(
                  width: 14,
                  height: fillHeight,
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [
                        AppColors.accentIris,
                        Color(0xFFA78BFA),
                      ],
                      begin: Alignment.bottomCenter,
                      end: Alignment.topCenter,
                    ),
                    borderRadius: BorderRadius.circular(6),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 10),

        // Day Label + Today Warm Gold Dot Indicator
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              dayLabel,
              style: TextStyle(
                color: isToday ? AppColors.textPrimary : AppColors.textSecondary,
                fontSize: 11,
                fontWeight: isToday ? FontWeight.bold : FontWeight.w500,
              ),
            ),
            if (isToday) ...[
              const SizedBox(width: 3),
              Container(
                width: 4,
                height: 4,
                decoration: const BoxDecoration(
                  color: AppColors.primary,
                  shape: BoxShape.circle,
                ),
              ),
            ],
          ],
        ),
      ],
    );
  }
}
