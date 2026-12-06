import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/adaptive_box_holder.dart';
import '../models/tracker.dart';
import '../providers/track_provider.dart';

class TrackerDetailsScreen extends ConsumerWidget {
  final String trackerId;

  const TrackerDetailsScreen({
    super.key,
    required this.trackerId,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(trackProvider);
    final tracker = state.trackers.firstWhere(
      (t) => t.id == trackerId,
      orElse: () => Tracker(
        id: trackerId,
        name: 'Activity #$trackerId',
        category: 'General',
        type: TrackerType.attendance,
      ),
    );

    return Scaffold(
      appBar: AppBar(
        title: Text(tracker.name),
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
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        tracker.category.toUpperCase(),
                        style: const TextStyle(
                          color: AppColors.textMuted,
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      AdaptiveBoxHolder(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 4),
                        color: AppColors.primary.withValues(alpha: 0.15),
                        child: Text(
                          tracker.type.name.toUpperCase(),
                          style: const TextStyle(
                            color: AppColors.primary,
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Text(
                    tracker.name,
                    style: const TextStyle(
                      color: AppColors.textPrimary,
                      fontSize: 22,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 16),
                  const Divider(),
                  const SizedBox(height: 12),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceAround,
                    children: [
                      _StatColumn(
                        label: 'Target',
                        value:
                            '${tracker.targetQuantity.toInt()} ${tracker.habitUnit.name}',
                      ),
                      const _StatColumn(
                        label: 'Streak',
                        value: '8 Days',
                      ),
                      const _StatColumn(
                        label: 'Consistency',
                        value: '94%',
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),
            const Text(
              'Activity Log History',
              style: TextStyle(
                color: AppColors.textPrimary,
                fontSize: 16,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 12),
            AdaptiveBoxHolder(
              padding: const EdgeInsets.all(16),
              color: AppColors.cardBackground,
              border: Border.all(color: AppColors.border),
              child: const Column(
                children: [
                  _HistoryRow(
                    date: 'Today',
                    status: 'Present',
                    color: AppColors.success,
                    time: '08:02 AM',
                  ),
                  Divider(),
                  _HistoryRow(
                    date: 'Yesterday',
                    status: 'Present',
                    color: AppColors.success,
                    time: '08:05 AM',
                  ),
                  Divider(),
                  _HistoryRow(
                    date: '2 Dec 2026',
                    status: 'Late',
                    color: AppColors.warning,
                    time: '08:22 AM',
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StatColumn extends StatelessWidget {
  final String label;
  final String value;

  const _StatColumn({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(
          value,
          style: const TextStyle(
            color: AppColors.textPrimary,
            fontSize: 16,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          label,
          style: const TextStyle(
            color: AppColors.textMuted,
            fontSize: 11,
          ),
        ),
      ],
    );
  }
}

class _HistoryRow extends StatelessWidget {
  final String date;
  final String status;
  final Color color;
  final String time;

  const _HistoryRow({
    required this.date,
    required this.status,
    required this.color,
    required this.time,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8.0),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                date,
                style: const TextStyle(
                  color: AppColors.textPrimary,
                  fontWeight: FontWeight.bold,
                  fontSize: 13,
                ),
              ),
              Text(
                time,
                style: const TextStyle(
                  color: AppColors.textMuted,
                  fontSize: 11,
                ),
              ),
            ],
          ),
          AdaptiveBoxHolder(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            color: color.withValues(alpha: 0.15),
            child: Text(
              status,
              style: TextStyle(
                color: color,
                fontSize: 11,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
