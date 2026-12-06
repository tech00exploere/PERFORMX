import 'dart:async';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/adaptive_box_holder.dart';
import '../models/tracker.dart';
import '../models/tracker_entry.dart';

class TrackerCard extends StatefulWidget {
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
  State<TrackerCard> createState() => _TrackerCardState();
}

class _TrackerCardState extends State<TrackerCard> {
  Timer? _liveTimer;

  @override
  void initState() {
    super.initState();
    _syncLiveTimer();
  }

  @override
  void didUpdateWidget(covariant TrackerCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.occurrence?.hasOpenCheckIn !=
        widget.occurrence?.hasOpenCheckIn) {
      _syncLiveTimer();
    }
  }

  @override
  void dispose() {
    _liveTimer?.cancel();
    super.dispose();
  }

  void _syncLiveTimer() {
    final isCheckedIn = widget.occurrence?.hasOpenCheckIn ?? false;
    if (isCheckedIn && _liveTimer == null) {
      _liveTimer = Timer.periodic(const Duration(seconds: 1), (_) {
        if (mounted) {
          setState(() {});
        }
      });
    } else if (!isCheckedIn && _liveTimer != null) {
      _liveTimer?.cancel();
      _liveTimer = null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final tracker = widget.tracker;
    final occurrence = widget.occurrence;
    final isHabit = tracker.type == TrackerType.habit;
    final status = occurrence?.status ?? TrackAttendanceStatus.pending;

    final Color statusColor;
    final String statusLabel;
    final IconData statusIcon;

    switch (status) {
      case TrackAttendanceStatus.present:
        statusColor = AppColors.success;
        statusLabel = isHabit ? 'Completed' : 'Present';
        statusIcon = Icons.check_circle_rounded;
      case TrackAttendanceStatus.late:
        statusColor = AppColors.warning;
        statusLabel = 'Late';
        statusIcon = Icons.access_time_filled_rounded;
      case TrackAttendanceStatus.absent:
        statusColor = AppColors.danger;
        statusLabel = 'Missed';
        statusIcon = Icons.cancel_rounded;
      case TrackAttendanceStatus.excused:
        statusColor = AppColors.focusPurple;
        statusLabel = 'Excused';
        statusIcon = Icons.info_rounded;
      case TrackAttendanceStatus.pending:
        statusColor = AppColors.attendanceOrange;
        statusLabel = 'Pending';
        statusIcon = Icons.schedule_rounded;
    }

    final measured = occurrence?.totalMeasuredValue ?? 0.0;
    final progressRatio = tracker.targetQuantity > 0
        ? (measured / tracker.targetQuantity).clamp(0.0, 1.0)
        : 0.0;
    final isCheckedIn = occurrence?.hasOpenCheckIn ?? false;

    String? timeSummary;
    if (!isHabit && (occurrence?.entries.isNotEmpty ?? false)) {
      for (final entry in occurrence!.entries.reversed) {
        if (entry.checkInTime != null) {
          final inLocal = entry.checkInTime!.toLocal();
          final inStr = DateFormat('HH:mm').format(inLocal);
          if (entry.checkOutTime != null) {
            final outStr =
                DateFormat('HH:mm').format(entry.checkOutTime!.toLocal());
            timeSummary = 'Checked in $inStr • Out $outStr';
          } else {
            final elapsed = DateTime.now().difference(inLocal);
            final totalSec = elapsed.isNegative ? 0 : elapsed.inSeconds;
            final hrs = totalSec ~/ 3600;
            final mins = (totalSec % 3600) ~/ 60;
            final secs = totalSec % 60;
            final elapsedLabel = hrs > 0
                ? '${hrs}h ${mins.toString().padLeft(2, '0')}m'
                : '${mins.toString().padLeft(2, '0')}:${secs.toString().padLeft(2, '0')}';
            timeSummary = 'Checked in at $inStr • Live $elapsedLabel';
          }
          break;
        }
      }
    }

    return AdaptiveBoxHolder(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      color: AppColors.cardBackground,
      border: Border.all(color: AppColors.border),
      onTap: widget.onTap,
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
                  'Progress: ${_formatNumber(measured)} / ${_formatNumber(tracker.targetQuantity)} ${tracker.habitUnit.name}',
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
          ] else if (timeSummary != null) ...[
            Text(
              timeSummary,
              style: TextStyle(
                color: isCheckedIn ? AppColors.success : AppColors.textSecondary,
                fontSize: 12,
                fontWeight: isCheckedIn ? FontWeight.w600 : FontWeight.normal,
              ),
            ),
            const SizedBox(height: 10),
          ],

          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              if (!isHabit && widget.onCheckIn != null)
                AdaptiveBoxHolder(
                  onTap: widget.onCheckIn,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                  color: (isCheckedIn ? AppColors.warning : AppColors.primary)
                      .withValues(alpha: 0.15),
                  border: Border.all(
                      color:
                          (isCheckedIn ? AppColors.warning : AppColors.primary)
                              .withValues(alpha: 0.4)),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        isCheckedIn ? Icons.logout_rounded : Icons.login_rounded,
                        color: isCheckedIn
                            ? AppColors.warning
                            : AppColors.primary,
                        size: 14,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        isCheckedIn ? 'Check Out / Edit' : 'Check-In / Out',
                        style: TextStyle(
                          color: isCheckedIn
                              ? AppColors.warning
                              : AppColors.primary,
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ),
              if (isHabit && widget.onLogProgress != null)
                AdaptiveBoxHolder(
                  onTap: widget.onLogProgress,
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

  String _formatNumber(double val) {
    return val == val.roundToDouble()
        ? val.toInt().toString()
        : val.toStringAsFixed(1);
  }
}
