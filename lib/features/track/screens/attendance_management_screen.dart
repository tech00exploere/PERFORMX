import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/adaptive_box_holder.dart';
import '../models/tracker.dart';
import '../providers/track_provider.dart';

class AttendanceManagementScreen extends ConsumerWidget {
  const AttendanceManagementScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(trackProvider);
    final attendanceTrackers = state.trackers
        .where((t) => t.type == TrackerType.attendance)
        .toList();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Attendance Trackers'),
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
                          'Attendance Rate',
                          style: TextStyle(
                            color: AppColors.textMuted,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          '${(state.summary?.attendancePercentage ?? 0.0).toInt()}% Present',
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
                    color: AppColors.attendanceOrange.withValues(alpha: 0.2),
                    child: const Center(
                      child: Icon(
                        Icons.event_available_rounded,
                        color: AppColors.attendanceOrange,
                        size: 28,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),
            const Text(
              'Custom Attendance Trackers',
              style: TextStyle(
                color: AppColors.textPrimary,
                fontSize: 16,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 12),
            if (attendanceTrackers.isEmpty)
              const Center(
                child: Padding(
                  padding: EdgeInsets.symmetric(vertical: 40),
                  child: Text(
                    'No attendance trackers defined yet',
                    style: TextStyle(color: AppColors.textMuted),
                  ),
                ),
              )
            else
              ...attendanceTrackers.map((tracker) {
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
                        color: AppColors.attendanceOrange.withValues(alpha: 0.15),
                        child: const Center(
                          child: Icon(
                            Icons.check_box_outlined,
                            color: AppColors.attendanceOrange,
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
                              tracker.schedules.isNotEmpty
                                  ? '${tracker.category} • ${tracker.schedules.first.weekdays.map((d) => d.toUpperCase()).join(", ")}'
                                  : '${tracker.category} • Scheduled',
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
