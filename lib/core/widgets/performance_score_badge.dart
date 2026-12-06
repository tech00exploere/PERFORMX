import 'package:flutter/material.dart';
import 'package:percent_indicator/circular_percent_indicator.dart';
import '../theme/app_colors.dart';
import 'adaptive_box_holder.dart';

class PerformanceScoreBadge extends StatelessWidget {
  final int score;
  final String statusText;
  final int completedTargets;
  final int totalTargets;

  const PerformanceScoreBadge({
    super.key,
    required this.score,
    required this.statusText,
    required this.completedTargets,
    required this.totalTargets,
  });

  @override
  Widget build(BuildContext meContext) {
    final theme = Theme.of(meContext);
    final remainingTargets =
        (totalTargets - completedTargets).clamp(0, totalTargets);

    return AdaptiveBoxHolder(
      padding: const EdgeInsets.all(20.0),
      gradient: const LinearGradient(
        colors: [
          Color(0xFF192238),
          Color(0xFF151D30),
        ],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      ),
      border: Border.all(color: AppColors.border, width: 1),
      boxShadow: [
        BoxShadow(
          color: AppColors.primary.withValues(alpha: 0.1),
          blurRadius: 16,
          offset: const Offset(0, 6),
        )
      ],
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    "TODAY'S PERFORMANCE",
                    style: TextStyle(
                      color: AppColors.textMuted,
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 1.2,
                    ),
                  ),
                  const SizedBox(height: 6),
                  AdaptiveBoxHolder(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 10, vertical: 4),
                    color: AppColors.success.withValues(alpha: 0.15),
                    border: Border.all(
                      color: AppColors.success.withValues(alpha: 0.4),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.trending_up,
                          color: AppColors.success,
                          size: 14,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          statusText,
                          style: const TextStyle(
                            color: AppColors.success,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              CircularPercentIndicator(
                radius: 42.0,
                lineWidth: 7.0,
                percent: (score / 100).clamp(0.0, 1.0),
                center: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      '$score',
                      style: theme.textTheme.headlineSmall?.copyWith(
                        color: AppColors.textPrimary,
                        fontWeight: FontWeight.bold,
                        height: 1.0,
                      ),
                    ),
                    const Text(
                      '/100',
                      style: TextStyle(
                        color: AppColors.textMuted,
                        fontSize: 10,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
                progressColor: AppColors.primary,
                backgroundColor: AppColors.cardSecondary,
                circularStrokeCap: CircularStrokeCap.round,
                animation: true,
              ),
            ],
          ),
          const SizedBox(height: 16),
          const Divider(height: 1),
          const SizedBox(height: 14),
          Row(
            children: [
              const Icon(
                Icons.check_circle_outline,
                color: AppColors.goalsCyan,
                size: 18,
              ),
              const SizedBox(width: 8),
              Text(
                "You've completed $completedTargets of $totalTargets daily targets.",
                style: const TextStyle(
                  color: AppColors.textSecondary,
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Padding(
            padding: const EdgeInsets.only(left: 26.0),
            child: Text(
              '$remainingTargets targets remaining today',
              style: const TextStyle(
                color: AppColors.primaryLight,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
