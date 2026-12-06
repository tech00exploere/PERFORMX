import 'package:flutter/material.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/adaptive_box_holder.dart';
import '../models/tracker.dart';
import '../models/tracker_entry.dart';

class TrackerCard extends StatelessWidget {
  final Tracker tracker;
  final DailyOccurrence? occurrence;
  final VoidCallback? onCheckIn;
  final VoidCallback? onLogProgress;
  final VoidCallback? onTap;

  const TrackerCard({
    super.key,
    required this.tracker,
    this.occurrence,
    this.onCheckIn,
    this.onLogProgress,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isHabit = tracker.type == TrackerType.habit;
    final status = occurrence?.status ?? TrackAttendanceStatus.pending;

    Color statusColor;
    String statusLabel;
    IconData statusIcon;

    switch (status) {
      case TrackAttendanceStatus.present:
        statusColor = AppColors.success;
        statusLabel = isHabit ? 'Completed' : 'Present';
        statusIcon = Icons.check_circle_rounded;
        break;
      case TrackAttendanceStatus.late:
        statusColor = AppColors.warning;
        statusLabel = 'Late';
        statusIcon = Icons.access_time_filled_rounded;
        break;
      case TrackAttendanceStatus.absent:
        statusColor = AppColors.danger;
        statusLabel = 'Missed';
        statusIcon = Icons.cancel_rounded;
        break;
      case TrackAttendanceStatus.excused:
        statusColor = AppColors.focusPurple;
        statusLabel = 'Excused';
        statusIcon = Icons.info_rounded;
        break;
      case TrackAttendanceStatus.pending:
      default:
        statusColor = AppColors.attendanceOrange;
        statusLabel = 'Pending';
        statusIcon = Icons.schedule_rounded;
        break;
    }

    final measured = (occurrence?.entries.isNotEmpty ?? false)
        ? occurrence!.entries.first.measuredValue
        : 0.0;
    final progressRatio = tracker.targetQuantity > 0
        ? (measured / tracker.targetQuantity).clamp(0.0, 1.0)
        : 0.0;

    return AdaptiveBoxHolder(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      color: AppColors.cardBackground,
      border: Border.all(color: AppColors.border),
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              AdaptiveBoxHolder(
                width: 42,
                height: 42,
                color: statusColor.withValues(alpha: 0.15),
                child: Center(
                  child: Icon(
                    isHabit ? Icons.repeat_rounded : Icons.event_available_rounded,
                    color: statusColor,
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
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '${tracker.category} • ${tracker.type.name.toUpperCase()}',
                      style: const TextStyle(
                        color: AppColors.textMuted,
                        fontSize: 11,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
              AdaptiveBoxHolder(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                color: statusColor.withValues(alpha: 0.15),
                border: Border.all(color: statusColor.withValues(alpha: 0.4)),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(statusIcon, color: statusColor, size: 12),
                    const SizedBox(width: 4),
                    Text(
                      statusLabel,
                      style: TextStyle(
                        color: statusColor,
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),

          if (isHabit) ...[
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Progress: ${measured.toInt()} / ${tracker.targetQuantity.toInt()} ${tracker.habitUnit.name}',
                  style: const TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                Text(
                  '${(progressRatio * 100).toInt()}%',
                  style: const TextStyle(
                    color: AppColors.primary,
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(
                value: progressRatio,
                backgroundColor: AppColors.cardSecondary,
                color: statusColor,
                minHeight: 6,
              ),
            ),
            const SizedBox(height: 12),
          ],

          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              if (!isHabit && onCheckIn != null)
                AdaptiveBoxHolder(
                  onTap: onCheckIn,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                  color: AppColors.primary.withValues(alpha: 0.15),
                  border: Border.all(
                      color: AppColors.primary.withValues(alpha: 0.4)),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.login_rounded,
                          color: AppColors.primary, size: 14),
                      SizedBox(width: 6),
                      Text(
                        'Check-In / Out',
                        style: TextStyle(
                          color: AppColors.primary,
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ),
              if (isHabit && onLogProgress != null)
                AdaptiveBoxHolder(
                  onTap: onLogProgress,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                  color: AppColors.success.withValues(alpha: 0.15),
                  border: Border.all(
                      color: AppColors.success.withValues(alpha: 0.4)),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.add_circle_outline_rounded,
                          color: AppColors.success, size: 14),
                      SizedBox(width: 6),
                      Text(
                        'Log Value',
                        style: TextStyle(
                          color: AppColors.success,
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
