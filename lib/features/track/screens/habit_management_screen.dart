import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/adaptive_box_holder.dart';
import '../models/tracker.dart';
import '../providers/track_provider.dart';

class HabitManagementScreen extends ConsumerWidget {
  const HabitManagementScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(trackProvider);
    final habitTrackers = state.trackers
        .where((t) => t.type == TrackerType.habit)
        .toList();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Daily Habits'),
        actions: [
          IconButton(
            icon: const Icon(Icons.add_circle_outline_rounded),
            color: AppColors.primary,
            onPressed: () => context.push('/track/create'),
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AdaptiveBoxHolder(
              padding: const EdgeInsets.all(20),
              color: AppColors.cardBackground,
              border: Border.all(color: AppColors.border),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Habit Consistency Rate',
                        style: TextStyle(
                          color: AppColors.textMuted,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        '${(state.summary?.habitProgress ?? 0.0).toInt()}% Daily Target',
                        style: const TextStyle(
                          color: AppColors.textPrimary,
                          fontSize: 24,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                  AdaptiveBoxHolder(
                    width: 52,
                    height: 52,
                    color: AppColors.success.withValues(alpha: 0.2),
                    child: const Center(
                      child: Icon(
                        Icons.repeat_rounded,
                        color: AppColors.success,
                        size: 28,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),
            const Text(
              'Active Habits',
              style: TextStyle(
                color: AppColors.textPrimary,
                fontSize: 16,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 12),
            if (habitTrackers.isEmpty)
              const Center(
                child: Padding(
                  padding: EdgeInsets.symmetric(vertical: 40),
                  child: Text(
                    'No daily habits configured yet',
                    style: TextStyle(color: AppColors.textMuted),
                  ),
                ),
              )
            else
              ...habitTrackers.map((tracker) {
                return AdaptiveBoxHolder(
                  margin: const EdgeInsets.only(bottom: 12),
                  padding: const EdgeInsets.all(16),
                  color: AppColors.cardBackground,
                  border: Border.all(color: AppColors.border),
                  onTap: () => context.push('/track/details/${tracker.id}'),
                  child: Row(
                    children: [
                      AdaptiveBoxHolder(
                        width: 44,
                        height: 44,
                        color: AppColors.success.withValues(alpha: 0.15),
                        child: const Center(
                          child: Icon(
                            Icons.check_circle_outline_rounded,
                            color: AppColors.success,
                            size: 22,
                          ),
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
                                fontWeight: FontWeight.bold,
                                fontSize: 14,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Target: ${tracker.targetQuantity.toInt()} ${tracker.habitUnit.name}',
                              style: const TextStyle(
                                color: AppColors.textSecondary,
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const Icon(
                        Icons.chevron_right_rounded,
                        color: AppColors.textMuted,
                      ),
                    ],
                  ),
                );
              }),
          ],
        ),
      ),
    );
  }
}
