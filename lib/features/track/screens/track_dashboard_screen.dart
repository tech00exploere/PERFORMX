import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/adaptive_box_holder.dart';
import '../models/tracker.dart';
import '../models/tracker_entry.dart';
import '../providers/track_provider.dart';
import '../widgets/check_in_out_dialog.dart';
import '../widgets/habit_progress_dialog.dart';
import '../widgets/tracker_card.dart';

class TrackDashboardScreen extends ConsumerStatefulWidget {
  const TrackDashboardScreen({super.key});

  @override
  ConsumerState<TrackDashboardScreen> createState() =>
      _TrackDashboardScreenState();
}

class _TrackDashboardScreenState extends ConsumerState<TrackDashboardScreen> {
  String _selectedTab = 'all'; // all, attendance, habit

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(trackProvider);
    final notifier = ref.read(trackProvider.notifier);

    final formattedDate = DateFormat('EEEE, d MMM').format(DateTime.now());

    final occurrences = state.todayOccurrences;
    final trackersMap = {for (var t in state.trackers) t.id: t};

    final filteredOccurrences = occurrences.where((occ) {
      final tracker = trackersMap[occ.trackerId];
      if (tracker == null) return true;
      if (_selectedTab == 'attendance') {
        return tracker.type == TrackerType.attendance;
      }
      if (_selectedTab == 'habit') {
        return tracker.type == TrackerType.habit;
      }
      return true;
    }).toList();

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Track & Consistency'),
            Text(
              formattedDate,
              style: const TextStyle(
                fontSize: 12,
                color: AppColors.textMuted,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.calendar_month_rounded),
            color: AppColors.primary,
            onPressed: () => context.push('/track/calendar'),
          ),
          IconButton(
            icon: const Icon(Icons.add_circle_outline_rounded),
            color: AppColors.primary,
            onPressed: () => context.push('/track/create'),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () => notifier.refresh(),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Dashboard Metrics Header Card
              AdaptiveBoxHolder(
                padding: const EdgeInsets.all(20),
                gradient: const LinearGradient(
                  colors: [Color(0xFF231E3D), Color(0xFF151D30)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                border: Border.all(color: AppColors.border),
                child: Column(
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceAround,
                      children: [
                        _SummaryStat(
                          label: 'Completed',
                          value: '${state.summary?.completedCount ?? 0}',
                          color: AppColors.success,
                        ),
                        _SummaryStat(
                          label: 'Pending',
                          value: '${state.summary?.pendingCount ?? 0}',
                          color: AppColors.warning,
                        ),
                        _SummaryStat(
                          label: 'Streak',
                          value: '${state.summary?.consistencyStreak ?? 0}d',
                          color: AppColors.attendanceOrange,
                        ),
                        _SummaryStat(
                          label: 'Attendance',
                          value: '${(state.summary?.attendancePercentage ?? 92.0).toInt()}%',
                          color: AppColors.goalsCyan,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),

              // Filter Tabs (All, Attendance, Habits)
              Row(
                children: [
                  _buildTab('all', 'ALL TODAY'),
                  const SizedBox(width: 8),
                  _buildTab('attendance', 'ATTENDANCE'),
                  const SizedBox(width: 8),
                  _buildTab('habit', 'HABITS'),
                ],
              ),
              const SizedBox(height: 20),

              // Today's Scheduled Activities List
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    "Today's Schedule",
                    style: TextStyle(
                      color: AppColors.textPrimary,
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  Text(
                    '${filteredOccurrences.where((o) => o.status != TrackAttendanceStatus.pending).length} / ${filteredOccurrences.length} Done',
                    style: const TextStyle(
                      color: AppColors.textMuted,
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),

              if (state.isLoading)
                const Center(
                  child: Padding(
                    padding: EdgeInsets.all(30.0),
                    child: CircularProgressIndicator(),
                  ),
                )
              else if (filteredOccurrences.isEmpty)
                Center(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 40.0),
                    child: Column(
                      children: [
                        Icon(
                          Icons.event_available_outlined,
                          size: 48,
                          color: AppColors.textMuted.withValues(alpha: 0.5),
                        ),
                        const SizedBox(height: 12),
                        const Text(
                          'No activities scheduled for today',
                          style: TextStyle(color: AppColors.textMuted),
                        ),
                      ],
                    ),
                  ),
                )
              else
                ...filteredOccurrences.map((occ) {
                  final tracker = trackersMap[occ.trackerId] ??
                      Tracker(
                        id: occ.trackerId,
                        name: 'Activity #${occ.trackerId}',
                        category: 'General',
                        type: TrackerType.attendance,
                      );

                  return TrackerCard(
                    tracker: tracker,
                    occurrence: occ,
                    onTap: () => context.push('/track/details/${tracker.id}'),
                    onCheckIn: () {
                      showDialog(
                        context: context,
                        builder: (context) => CheckInOutDialog(
                          occurrence: occ,
                          onSave: (action, notes, status) {
                            notifier.logOccurrence(occ.id, status, 1.0, notes);
                          },
                        ),
                      );
                    },
                    onLogProgress: () {
                      showDialog(
                        context: context,
                        builder: (context) => HabitProgressDialog(
                          tracker: tracker,
                          onSave: (value, notes) {
                            notifier.logOccurrence(
                              occ.id,
                              TrackAttendanceStatus.present,
                              value,
                              notes,
                            );
                          },
                        ),
                      );
                    },
                  );
                }),
            ],
          ),
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        onPressed: () => context.push('/track/create'),
        icon: const Icon(Icons.add),
        label: const Text('New Activity'),
      ),
    );
  }

  Widget _buildTab(String tabKey, String label) {
    final isSelected = _selectedTab == tabKey;
    return GestureDetector(
      onTap: () {
        setState(() {
          _selectedTab = tabKey;
        });
      },
      child: AdaptiveBoxHolder(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        color: isSelected ? AppColors.primary : AppColors.cardBackground,
        border: Border.all(
          color: isSelected ? AppColors.primary : AppColors.border,
        ),
        child: Text(
          label,
          style: TextStyle(
            color: isSelected ? Colors.white : AppColors.textSecondary,
            fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
            fontSize: 11,
          ),
        ),
      ),
    );
  }
}

class _SummaryStat extends StatelessWidget {
  final String label;
  final String value;
  final Color color;

  const _SummaryStat({
    required this.label,
    required this.value,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(
          value,
          style: TextStyle(
            color: color,
            fontSize: 20,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          label,
          style: const TextStyle(
            color: AppColors.textMuted,
            fontSize: 11,
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
  }
}
