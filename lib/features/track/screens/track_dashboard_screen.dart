import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/adaptive_box_holder.dart';
import '../../auth/providers/auth_provider.dart';
import '../models/tracker.dart';
import '../models/tracker_entry.dart';
import '../providers/track_provider.dart';
import '../repositories/track_repository.dart';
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

  Future<void> _runTrackAction(Future<void> Function() action) async {
    try {
      await action();
    } on TrackApiException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.message),
          backgroundColor: AppColors.danger,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Failed to update activity: $e'),
          backgroundColor: AppColors.danger,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(trackProvider);
    final authState = ref.watch(authProvider);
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
            tooltip: authState.isAuthenticated ? 'Account & Sync' : 'Sign In',
            icon: Icon(
              authState.isAuthenticated
                  ? Icons.cloud_done_outlined
                  : Icons.login_rounded,
            ),
            color: authState.isAuthenticated
                ? AppColors.success
                : AppColors.warning,
            onPressed: () {
              if (authState.isAuthenticated) {
                ref.read(authProvider.notifier).logout();
              } else {
                context.push('/auth');
              }
            },
          ),
          IconButton(
            tooltip: 'Calendar History',
            icon: const Icon(Icons.calendar_month_rounded),
            color: AppColors.primary,
            onPressed: () => context.push('/track/calendar'),
          ),
          IconButton(
            tooltip: 'Create Tracker',
            icon: const Icon(Icons.add_circle_outline_rounded),
            color: AppColors.primary,
            onPressed: () => context.push('/track/create'),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () => notifier.refresh(),
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(20.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Sync Status Banner
              Container(
                margin: const EdgeInsets.only(bottom: 14),
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                decoration: BoxDecoration(
                  color: AppColors.cardBackground,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: authState.isAuthenticated
                        ? AppColors.success.withValues(alpha: 0.4)
                        : AppColors.border,
                  ),
                ),
                child: Row(
                  children: [
                    Icon(
                      authState.isAuthenticated
                          ? Icons.sync_rounded
                          : Icons.cloud_off_rounded,
                      size: 16,
                      color: authState.isAuthenticated
                          ? AppColors.success
                          : AppColors.warning,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        authState.isAuthenticated
                            ? 'Synced as ${authState.user?.email ?? 'account'}'
                            : 'Local device storage active • Sign in to sync',
                        style: const TextStyle(
                          color: AppColors.textSecondary,
                          fontSize: 12,
                        ),
                      ),
                    ),
                    if (!authState.isAuthenticated)
                      TextButton(
                        onPressed: () => context.push('/auth'),
                        style: TextButton.styleFrom(
                          padding: const EdgeInsets.symmetric(horizontal: 10),
                          minimumSize: Size.zero,
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        ),
                        child: const Text(
                          'Sign In',
                          style: TextStyle(
                            color: AppColors.primary,
                            fontWeight: FontWeight.bold,
                            fontSize: 12,
                          ),
                        ),
                      ),
                  ],
                ),
              ),

              if (state.errorMessage != null) ...[
                Container(
                  margin: const EdgeInsets.only(bottom: 14),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  decoration: BoxDecoration(
                    color: AppColors.danger.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: AppColors.danger.withValues(alpha: 0.4),
                    ),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.error_outline,
                          color: AppColors.danger, size: 18),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          state.errorMessage!,
                          style: const TextStyle(
                            color: AppColors.textPrimary,
                            fontSize: 12,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],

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
                          value:
                              '${(state.summary?.attendancePercentage ?? 0.0).toInt()}%',
                          color: AppColors.goalsCyan,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // Quick Management Links
              Row(
                children: [
                  Expanded(
                    child: _QuickNavCard(
                      icon: Icons.event_available_rounded,
                      label: 'Attendance',
                      color: AppColors.attendanceOrange,
                      onTap: () => context.push('/track/attendance'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _QuickNavCard(
                      icon: Icons.repeat_rounded,
                      label: 'Habits',
                      color: AppColors.success,
                      onTap: () => context.push('/track/habits'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),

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
                            if (action == 'check_in' || action == 'check_out') {
                              _runTrackAction(
                                () => notifier.checkInOrOut(
                                  occ.id,
                                  action,
                                  notes,
                                ),
                              );
                            } else {
                              _runTrackAction(
                                () => notifier.logOccurrence(
                                  occ.id,
                                  status,
                                  1.0,
                                  notes,
                                ),
                              );
                            }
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
                            _runTrackAction(
                              () => notifier.logOccurrence(
                                occ.id,
                                TrackAttendanceStatus.present,
                                value,
                                notes,
                              ),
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

class _QuickNavCard extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  const _QuickNavCard({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: AppColors.cardBackground,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppColors.border),
        ),
        child: Row(
          children: [
            Icon(icon, color: color, size: 18),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                label,
                style: const TextStyle(
                  color: AppColors.textPrimary,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            const Icon(
              Icons.chevron_right_rounded,
              color: AppColors.textMuted,
              size: 18,
            ),
          ],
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
