import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/adaptive_box_holder.dart';
import '../models/tracker.dart';
import '../models/tracker_entry.dart';
import '../providers/track_provider.dart';

class TrackerDetailsScreen extends ConsumerStatefulWidget {
  final String trackerId;

  const TrackerDetailsScreen({
    super.key,
    required this.trackerId,
  });

  @override
  ConsumerState<TrackerDetailsScreen> createState() =>
      _TrackerDetailsScreenState();
}

class _TrackerDetailsScreenState extends ConsumerState<TrackerDetailsScreen> {
  bool _isLoading = true;
  TrackHistoryResult? _history;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    Future.microtask(_loadHistory);
  }

  Future<void> _loadHistory() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });
    try {
      final result = await ref
          .read(trackProvider.notifier)
          .fetchHistory(trackerId: widget.trackerId);
      if (!mounted) return;
      setState(() {
        _history = result;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = e.toString();
        _isLoading = false;
      });
    }
  }

  Future<void> _confirmArchive(Tracker tracker) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: AppColors.cardBackground,
        title: const Text('Archive Activity?'),
        content: Text('Remove "${tracker.name}" from your active schedule?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.danger,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Archive'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    try {
      await ref.read(trackProvider.notifier).archiveTracker(tracker.id);
      if (!mounted) return;
      context.pop();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Failed to archive tracker: $e'),
          backgroundColor: AppColors.danger,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(trackProvider);
    final tracker = state.trackers.firstWhere(
      (t) => t.id == widget.trackerId,
      orElse: () => Tracker(
        id: widget.trackerId,
        name: 'Activity #${widget.trackerId}',
        category: 'General',
        type: TrackerType.attendance,
      ),
    );

    final occs = _history?.occurrences ?? const <DailyOccurrence>[];
    final summary = _history?.summary ?? const TrackHistorySummary();
    final resolved =
        summary.presentCount + summary.lateCount + summary.absentCount;
    final consistencyStr = resolved > 0
        ? '${(((summary.presentCount + summary.lateCount) / resolved) * 100).round()}%'
        : '0%';
    final streak = _computeTrackerStreak(occs);

    final scheduleText = tracker.schedules.isNotEmpty
        ? tracker.schedules
            .map((s) =>
                '${s.weekdays.map((d) => d.toUpperCase()).join(", ")} • ${s.startTime}${s.endTime.isNotEmpty ? " - ${s.endTime}" : ""}')
            .join('\n')
        : 'No recurring schedule';

    return Scaffold(
      appBar: AppBar(
        title: Text(tracker.name),
        actions: [
          IconButton(
            tooltip: 'Archive Tracker',
            icon: const Icon(Icons.delete_outline_rounded),
            color: AppColors.danger,
            onPressed: () => _confirmArchive(tracker),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _loadHistory,
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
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
                    const SizedBox(height: 6),
                    Text(
                      scheduleText,
                      style: const TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 12,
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
                          value: tracker.type == TrackerType.habit
                              ? '${tracker.targetQuantity.toInt()} ${tracker.habitUnit.name}'
                              : 'Attendance',
                        ),
                        _StatColumn(
                          label: 'Month Streak',
                          value: '$streak Days',
                        ),
                        _StatColumn(
                          label: 'Consistency',
                          value: consistencyStr,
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
              if (_errorMessage != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Text(
                    _errorMessage!,
                    style: const TextStyle(color: AppColors.danger),
                  ),
                ),
              if (_isLoading)
                const Center(
                  child: Padding(
                    padding: EdgeInsets.all(24.0),
                    child: CircularProgressIndicator(),
                  ),
                )
              else if (occs.isEmpty)
                AdaptiveBoxHolder(
                  padding: const EdgeInsets.all(20),
                  color: AppColors.cardBackground,
                  border: Border.all(color: AppColors.border),
                  child: const Center(
                    child: Text(
                      'No activity logs recorded this month yet',
                      style: TextStyle(color: AppColors.textMuted),
                    ),
                  ),
                )
              else
                AdaptiveBoxHolder(
                  padding: const EdgeInsets.all(16),
                  color: AppColors.cardBackground,
                  border: Border.all(color: AppColors.border),
                  child: Column(
                    children: [
                      for (var i = 0; i < occs.length; i++) ...[
                        if (i > 0) const Divider(),
                        _HistoryRow(
                          occurrence: occs[i],
                          tracker: tracker,
                        ),
                      ],
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  int _computeTrackerStreak(List<DailyOccurrence> occs) {
    int streak = 0;
    for (final occ in occs) {
      if (occ.status == TrackAttendanceStatus.present ||
          occ.status == TrackAttendanceStatus.late) {
        streak++;
      } else if (occ.status == TrackAttendanceStatus.absent) {
        break;
      }
    }
    return streak;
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
  final DailyOccurrence occurrence;
  final Tracker tracker;

  const _HistoryRow({
    required this.occurrence,
    required this.tracker,
  });

  @override
  Widget build(BuildContext context) {
    final statusStyle = _statusMeta(occurrence.status);
    final subtitle = _buildSubtitle();

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8.0),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  occurrence.occurrenceDate,
                  style: const TextStyle(
                    color: AppColors.textPrimary,
                    fontWeight: FontWeight.bold,
                    fontSize: 13,
                  ),
                ),
                Text(
                  subtitle,
                  style: const TextStyle(
                    color: AppColors.textMuted,
                    fontSize: 11,
                  ),
                ),
              ],
            ),
          ),
          AdaptiveBoxHolder(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            color: statusStyle.color.withValues(alpha: 0.15),
            child: Text(
              statusStyle.label,
              style: TextStyle(
                color: statusStyle.color,
                fontSize: 11,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );
  }

  String _buildSubtitle() {
    if (tracker.type == TrackerType.habit && occurrence.totalMeasuredValue > 0) {
      return 'Logged ${occurrence.totalMeasuredValue.toStringAsFixed(occurrence.totalMeasuredValue == occurrence.totalMeasuredValue.roundToDouble() ? 0 : 1)} ${tracker.habitUnit.name}';
    }
    for (final e in occurrence.entries.reversed) {
      if (e.checkInTime != null) {
        final inTime = DateFormat('HH:mm').format(e.checkInTime!.toLocal());
        if (e.checkOutTime != null) {
          final outTime = DateFormat('HH:mm').format(e.checkOutTime!.toLocal());
          return 'Check-in $inTime • Out $outTime';
        }
        return 'Checked in at $inTime';
      }
      if (e.notes.isNotEmpty) {
        return e.notes;
      }
    }
    return '${occurrence.entries.length} log entries';
  }

  ({String label, Color color}) _statusMeta(TrackAttendanceStatus status) {
    switch (status) {
      case TrackAttendanceStatus.present:
        return (label: 'Present', color: AppColors.success);
      case TrackAttendanceStatus.late:
        return (label: 'Late', color: AppColors.warning);
      case TrackAttendanceStatus.absent:
        return (label: 'Missed', color: AppColors.danger);
      case TrackAttendanceStatus.excused:
        return (label: 'Excused', color: AppColors.focusPurple);
      case TrackAttendanceStatus.pending:
        return (label: 'Pending', color: AppColors.attendanceOrange);
    }
  }
}
