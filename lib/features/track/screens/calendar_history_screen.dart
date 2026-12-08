import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../../shared/repositories/performx_repository.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/duration_formatter.dart';
import '../../../core/widgets/adaptive_box_holder.dart';
import '../../dashboard/daily_review_dialog.dart';

import '../models/tracker.dart';
import '../models/tracker_entry.dart';
import '../providers/track_provider.dart';

class CalendarHistoryScreen extends ConsumerStatefulWidget {
  const CalendarHistoryScreen({super.key});

  @override
  ConsumerState<CalendarHistoryScreen> createState() =>
      _CalendarHistoryScreenState();
}

class _CalendarHistoryScreenState extends ConsumerState<CalendarHistoryScreen> {
  DateTime _selectedMonth = DateTime(DateTime.now().year, DateTime.now().month);
  DateTime _selectedDate = DateTime.now();
  bool _isLoading = true;
  String? _errorMessage;
  TrackHistoryResult? _history;
  Map<String, dynamic>? _selectedDateReview;

  @override
  void initState() {
    super.initState();
    Future.microtask(_loadMonthAndSelectedDate);
  }

  Future<void> _loadMonthAndSelectedDate() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });
    final monthKey = DateFormat('yyyy-MM').format(_selectedMonth);
    final dateKey = DateFormat('yyyy-MM-dd').format(_selectedDate);

    try {
      final result =
          await ref.read(trackProvider.notifier).fetchHistory(month: monthKey);
      final review = await ref
          .read(localStorageServiceProvider)
          .getDailyReview(dateKey);

      if (!mounted) return;
      setState(() {
        _history = result;
        _selectedDateReview = review;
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

  void _onDateSelected(DateTime date) async {
    setState(() {
      _selectedDate = date;
    });
    final dateKey = DateFormat('yyyy-MM-dd').format(date);
    final review = await ref
        .read(localStorageServiceProvider)
        .getDailyReview(dateKey);
    if (!mounted) return;
    setState(() {
      _selectedDateReview = review;
    });
  }

  void _changeMonth(int delta) {
    setState(() {
      _selectedMonth = DateTime(
        _selectedMonth.year,
        _selectedMonth.month + delta,
      );
      _selectedDate = DateTime(_selectedMonth.year, _selectedMonth.month, 1);
    });
    _loadMonthAndSelectedDate();
  }

  String _formatMinutes(int minutes) {
    if (minutes <= 0) return '0 mins';
    final hrs = minutes ~/ 60;
    final mins = minutes % 60;
    if (hrs == 0) return '$mins mins';
    if (mins == 0) return '$hrs hrs';
    return '$hrs hrs $mins mins';
  }

  Color _categoryColor(int index) {
    const colors = [
      AppColors.primary,
      AppColors.goalsCyan,
      AppColors.focusPurple,
      AppColors.attendanceOrange,
      AppColors.success,
      AppColors.warning,
    ];
    return colors[index % colors.length];
  }

  @override
  Widget build(BuildContext context) {
    final monthStr = DateFormat('MMMM yyyy').format(_selectedMonth);
    final selectedDateStr = DateFormat('EEEE, d MMM yyyy').format(_selectedDate);
    final selectedDateKey = DateFormat('yyyy-MM-dd').format(_selectedDate);

    final daysInMonth =
        DateTime(_selectedMonth.year, _selectedMonth.month + 1, 0).day;
    final leadingEmpty =
        DateTime(_selectedMonth.year, _selectedMonth.month, 1).weekday - 1;
    final totalCells = leadingEmpty + daysInMonth;

    final byDate = <String, List<DailyOccurrence>>{};
    for (final occ in _history?.occurrences ?? const <DailyOccurrence>[]) {
      byDate.putIfAbsent(occ.occurrenceDate, () => []).add(occ);
    }
    final summary = _history?.summary ?? const TrackHistorySummary();

    final selectedOccs = byDate[selectedDateKey] ?? const <DailyOccurrence>[];
    final selectedTimeStat = _history?.dailyTimeStats[selectedDateKey] ??
        const DailyTimeStat(totalMinutes: 0, categories: {});

    final trackersMap = {
      for (var t in ref.watch(trackProvider).trackers) t.id: t
    };

    return Scaffold(
      appBar: AppBar(
        title: const Text('Calendar & History'),
      ),
      body: RefreshIndicator(
        onRefresh: _loadMonthAndSelectedDate,
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(20.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Month Header Selector
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    monthStr,
                    style: const TextStyle(
                      color: AppColors.textPrimary,
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  Row(
                    children: [
                      IconButton(
                        icon: const Icon(Icons.chevron_left_rounded),
                        color: AppColors.textPrimary,
                        onPressed: () => _changeMonth(-1),
                      ),
                      IconButton(
                        icon: const Icon(Icons.chevron_right_rounded),
                        color: AppColors.textPrimary,
                        onPressed: () => _changeMonth(1),
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 12),

              if (_errorMessage != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Text(
                    _errorMessage!,
                    style:
                        const TextStyle(color: AppColors.danger, fontSize: 13),
                  ),
                ),

              // Monthly Heatmap Calendar Grid Box
              AdaptiveBoxHolder(
                padding: const EdgeInsets.all(16),
                color: AppColors.cardBackground,
                border: Border.all(color: AppColors.border),
                child: Column(
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceAround,
                      children: ['M', 'T', 'W', 'T', 'F', 'S', 'S']
                          .map((day) => Text(
                                day,
                                style: const TextStyle(
                                  color: AppColors.textMuted,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 12,
                                ),
                              ))
                          .toList(),
                    ),
                    const SizedBox(height: 12),
                    if (_isLoading)
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 40),
                        child: CircularProgressIndicator(),
                      )
                    else
                      GridView.builder(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        gridDelegate:
                            const SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 7,
                          crossAxisSpacing: 6,
                          mainAxisSpacing: 6,
                          childAspectRatio: 0.82,
                        ),
                        itemCount: totalCells,
                        itemBuilder: (context, index) {
                          if (index < leadingEmpty) {
                            return const SizedBox.shrink();
                          }
                          final dayNum = index - leadingEmpty + 1;
                          final cellDate = DateTime(
                            _selectedMonth.year,
                            _selectedMonth.month,
                            dayNum,
                          );
                          final dateKey =
                              DateFormat('yyyy-MM-dd').format(cellDate);
                          final isSelected = cellDate.year == _selectedDate.year &&
                              cellDate.month == _selectedDate.month &&
                              cellDate.day == _selectedDate.day;

                          final dayOccs = byDate[dateKey] ?? const [];
                          final cellTimeStat = _history?.dailyTimeStats[dateKey];
                          final durationBadge = cellTimeStat != null
                              ? DurationFormatter.formatShort(
                                  cellTimeStat.totalMinutes)
                              : '';
                          final cellStyle = _styleForDay(dayOccs, isSelected);

                          return GestureDetector(
                            onTap: () => _onDateSelected(cellDate),
                            child: Container(
                              decoration: BoxDecoration(
                                color: cellStyle.backgroundColor,
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(
                                  color: cellStyle.borderColor,
                                  width: isSelected ? 2.0 : 1.0,
                                ),
                              ),
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Text(
                                    '$dayNum',
                                    style: TextStyle(
                                      color: cellStyle.textColor,
                                      fontSize: 11,
                                      fontWeight: isSelected
                                          ? FontWeight.w900
                                          : FontWeight.bold,
                                    ),
                                  ),
                                  if (durationBadge.isNotEmpty) ...[
                                    const SizedBox(height: 2),
                                    AdaptiveBoxHolder(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 4,
                                        vertical: 1,
                                      ),
                                      color: AppColors.focusPurple
                                          .withValues(alpha: 0.25),
                                      child: Text(
                                        durationBadge,
                                        style: const TextStyle(
                                          color: AppColors.focusPurple,
                                          fontSize: 9,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          );
                        },
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 24),

              // Selected Date Details Section Header
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    selectedDateStr,
                    style: const TextStyle(
                      color: AppColors.textPrimary,
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  AdaptiveBoxHolder(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 8, vertical: 3),
                    color: AppColors.primary.withValues(alpha: 0.15),
                    child: const Text(
                      'SELECTED DATE',
                      style: TextStyle(
                        color: AppColors.primary,
                        fontSize: 10,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),

              // 1. Total Worked Time & Category Distribution Card
              AdaptiveBoxHolder(
                padding: const EdgeInsets.all(16),
                color: AppColors.cardBackground,
                border: Border.all(color: AppColors.border),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Row(
                          children: [
                            Icon(Icons.timer_outlined,
                                color: AppColors.focusPurple, size: 18),
                            SizedBox(width: 8),
                            Text(
                              'Total Worked Time',
                              style: TextStyle(
                                color: AppColors.textPrimary,
                                fontWeight: FontWeight.bold,
                                fontSize: 14,
                              ),
                            ),
                          ],
                        ),
                        AdaptiveBoxHolder(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 10, vertical: 4),
                          color: AppColors.focusPurple.withValues(alpha: 0.15),
                          child: Text(
                            _formatMinutes(selectedTimeStat.totalMinutes),
                            style: const TextStyle(
                              color: AppColors.focusPurple,
                              fontWeight: FontWeight.bold,
                              fontSize: 13,
                            ),
                          ),
                        ),
                      ],
                    ),
                    if (selectedTimeStat.totalMinutes > 0 &&
                        selectedTimeStat.categories.isNotEmpty) ...[
                      const SizedBox(height: 16),
                      const Text(
                        'Category Time Distribution:',
                        style: TextStyle(
                          color: AppColors.textSecondary,
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 8),

                      // Multi-colored distribution bar
                      ClipRRect(
                        borderRadius: BorderRadius.circular(4),
                        child: SizedBox(
                          height: 10,
                          child: Row(
                            children: selectedTimeStat.categories.entries
                                .toList()
                                .asMap()
                                .entries
                                .map((entry) {
                              final idx = entry.key;
                              final catMins = entry.value.value;
                              final flex = (catMins /
                                      selectedTimeStat.totalMinutes *
                                      100)
                                  .round();
                              return Expanded(
                                flex: flex > 0 ? flex : 1,
                                child: Container(
                                  color: _categoryColor(idx),
                                ),
                              );
                            }).toList(),
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),

                      // Category Legend
                      Wrap(
                        spacing: 12,
                        runSpacing: 8,
                        children: selectedTimeStat.categories.entries
                            .toList()
                            .asMap()
                            .entries
                            .map((entry) {
                          final idx = entry.key;
                          final catName = entry.value.key;
                          final mins = entry.value.value;
                          final pct = ((mins / selectedTimeStat.totalMinutes) *
                                  100)
                              .toInt();

                          return Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(
                                width: 8,
                                height: 8,
                                decoration: BoxDecoration(
                                  color: _categoryColor(idx),
                                  shape: BoxShape.circle,
                                ),
                              ),
                              const SizedBox(width: 6),
                              Text(
                                '$catName: ${_formatMinutes(mins)} ($pct%)',
                                style: const TextStyle(
                                  color: AppColors.textSecondary,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ],
                          );
                        }).toList(),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // 2. Time-Locked Attendance & Activity Records Panel
              AdaptiveBoxHolder(
                padding: const EdgeInsets.all(16),
                color: AppColors.cardBackground,
                border: Border.all(color: AppColors.border),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Row(
                      children: [
                        Icon(Icons.lock_clock_rounded,
                            color: AppColors.attendanceOrange, size: 18),
                        SizedBox(width: 8),
                        Text(
                          'Time-Locked Attendance & Activity Logs',
                          style: TextStyle(
                            color: AppColors.textPrimary,
                            fontWeight: FontWeight.bold,
                            fontSize: 14,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    if (selectedOccs.isEmpty)
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 12),
                        child: Text(
                          'No scheduled activities logged on this date.',
                          style: TextStyle(
                            color: AppColors.textMuted,
                            fontSize: 12,
                          ),
                        ),
                      )
                    else
                      ...selectedOccs.map((occ) {
                        final tracker = trackersMap[occ.trackerId] ??
                            Tracker(
                              id: occ.trackerId,
                              name: 'Activity #${occ.trackerId}',
                              category: 'General',
                              type: TrackerType.attendance,
                            );
                        final checkInTime = occ.entries.isNotEmpty &&
                                occ.entries.first.checkInTime != null
                            ? DateFormat('hh:mm a').format(
                                occ.entries.first.checkInTime!.toLocal(),
                              )
                            : 'N/A';
                        final isLocked = occ.status != TrackAttendanceStatus.pending;

                        return Container(
                          margin: const EdgeInsets.only(bottom: 10),
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: AppColors.cardSecondary,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: AppColors.border),
                          ),
                          child: Row(
                            children: [
                              AdaptiveBoxHolder(
                                width: 36,
                                height: 36,
                                color: _statusColor(occ.status)
                                    .withValues(alpha: 0.15),
                                child: Center(
                                  child: Icon(
                                    _statusIcon(occ.status),
                                    color: _statusColor(occ.status),
                                    size: 18,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      tracker.name,
                                      style: const TextStyle(
                                        color: AppColors.textPrimary,
                                        fontWeight: FontWeight.bold,
                                        fontSize: 13,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      'Check-In: $checkInTime • ${occ.status.name.toUpperCase()}',
                                      style: const TextStyle(
                                        color: AppColors.textSecondary,
                                        fontSize: 11,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              if (isLocked)
                                AdaptiveBoxHolder(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 8, vertical: 3),
                                  color: AppColors.cardBackground,
                                  border: Border.all(color: AppColors.border),
                                  child: const Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(Icons.lock_rounded,
                                          size: 10, color: AppColors.textMuted),
                                      SizedBox(width: 4),
                                      Text(
                                        'LOCKED',
                                        style: TextStyle(
                                          color: AppColors.textMuted,
                                          fontSize: 9,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                            ],
                          ),
                        );
                      }),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // 3. Calendar Daily Performance Report Panel
              AdaptiveBoxHolder(
                padding: const EdgeInsets.all(16),
                color: AppColors.cardBackground,
                border: Border.all(color: AppColors.border),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Row(
                          children: [
                            Icon(Icons.rate_review_rounded,
                                color: AppColors.primary, size: 18),
                            SizedBox(width: 8),
                            Text(
                              'Daily Performance Report',
                              style: TextStyle(
                                color: AppColors.textPrimary,
                                fontWeight: FontWeight.bold,
                                fontSize: 14,
                              ),
                            ),
                          ],
                        ),
                        if (_selectedDateReview != null)
                          Row(
                            children: [
                              Text(
                                '${_selectedDateReview!['rating'] ?? 4} / 5 ',
                                style: const TextStyle(
                                  color: AppColors.warning,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 12,
                                ),
                              ),
                              const Icon(
                                Icons.star_rounded,
                                size: 14,
                                color: AppColors.warning,
                              ),
                            ],
                          ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    if (_selectedDateReview == null) ...[
                      const Text(
                        'No reflection report recorded for this date.',
                        style: TextStyle(
                          color: AppColors.textMuted,
                          fontSize: 12,
                        ),
                      ),
                      const SizedBox(height: 8),
                      TextButton.icon(
                        style: TextButton.styleFrom(
                          padding: EdgeInsets.zero,
                          minimumSize: Size.zero,
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        ),
                        onPressed: () {
                          showDialog(
                            context: context,
                            builder: (context) => const DailyReviewDialog(),
                          ).then((_) => _loadMonthAndSelectedDate());
                        },
                        icon: const Icon(Icons.add,
                            size: 16, color: AppColors.primary),
                        label: const Text(
                          'Record Reflection Report',
                          style: TextStyle(
                            color: AppColors.primary,
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ] else ...[
                      if ((_selectedDateReview!['accomplished'] ?? '')
                          .toString()
                          .isNotEmpty) ...[
                        const Text(
                          'Accomplishments:',
                          style: TextStyle(
                            color: AppColors.success,
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          _selectedDateReview!['accomplished'].toString(),
                          style: const TextStyle(
                            color: AppColors.textPrimary,
                            fontSize: 12,
                          ),
                        ),
                        const SizedBox(height: 8),
                      ],
                      if ((_selectedDateReview!['improvement'] ?? '')
                          .toString()
                          .isNotEmpty) ...[
                        const Text(
                          'Focus / Improvement:',
                          style: TextStyle(
                            color: AppColors.goalsCyan,
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          _selectedDateReview!['improvement'].toString(),
                          style: const TextStyle(
                            color: AppColors.textPrimary,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 24),

              // Monthly Summary Box
              const Text(
                'Monthly Summary Breakdown',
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
                child: Column(
                  children: [
                    _SummaryRow(
                      label: 'Total Scheduled Occurrences',
                      value: '${summary.totalOccurrences}',
                    ),
                    const Divider(),
                    _SummaryRow(
                      label: 'Present / Completed',
                      value: '${summary.presentCount}',
                    ),
                    const Divider(),
                    _SummaryRow(
                      label: 'Late Check-ins',
                      value: '${summary.lateCount}',
                    ),
                    const Divider(),
                    _SummaryRow(
                      label: 'Missed / Absent',
                      value: '${summary.absentCount}',
                    ),
                    const Divider(),
                    _SummaryRow(
                      label: 'Pending',
                      value: '${summary.pendingCount}',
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

  Color _statusColor(TrackAttendanceStatus status) {
    switch (status) {
      case TrackAttendanceStatus.present:
        return AppColors.success;
      case TrackAttendanceStatus.late:
        return AppColors.warning;
      case TrackAttendanceStatus.absent:
        return AppColors.danger;
      case TrackAttendanceStatus.excused:
        return AppColors.focusPurple;
      case TrackAttendanceStatus.pending:
        return AppColors.attendanceOrange;
    }
  }

  IconData _statusIcon(TrackAttendanceStatus status) {
    switch (status) {
      case TrackAttendanceStatus.present:
        return Icons.check_circle_rounded;
      case TrackAttendanceStatus.late:
        return Icons.access_time_filled_rounded;
      case TrackAttendanceStatus.absent:
        return Icons.cancel_rounded;
      case TrackAttendanceStatus.excused:
        return Icons.info_rounded;
      case TrackAttendanceStatus.pending:
        return Icons.schedule_rounded;
    }
  }

  _DayCellStyle _styleForDay(List<DailyOccurrence> occs, bool isSelected) {
    if (occs.isEmpty) {
      return _DayCellStyle(
        backgroundColor: isSelected
            ? AppColors.primary.withValues(alpha: 0.25)
            : AppColors.cardSecondary,
        borderColor: isSelected ? AppColors.primary : AppColors.border,
        textColor: AppColors.textMuted,
      );
    }

    final hasAbsent =
        occs.any((o) => o.status == TrackAttendanceStatus.absent);
    final hasLate = occs.any((o) => o.status == TrackAttendanceStatus.late);
    final hasDone = occs.any((o) =>
        o.status == TrackAttendanceStatus.present ||
        o.status == TrackAttendanceStatus.excused);

    if (hasAbsent) {
      return _DayCellStyle(
        backgroundColor: AppColors.danger.withValues(alpha: 0.22),
        borderColor: isSelected ? Colors.white : AppColors.danger.withValues(alpha: 0.6),
        textColor: AppColors.textPrimary,
      );
    }
    if (hasLate) {
      return _DayCellStyle(
        backgroundColor: AppColors.warning.withValues(alpha: 0.22),
        borderColor: isSelected ? Colors.white : AppColors.warning.withValues(alpha: 0.6),
        textColor: AppColors.textPrimary,
      );
    }
    if (hasDone) {
      return _DayCellStyle(
        backgroundColor: AppColors.success.withValues(alpha: 0.28),
        borderColor: isSelected ? Colors.white : AppColors.success.withValues(alpha: 0.6),
        textColor: AppColors.textPrimary,
      );
    }
    return _DayCellStyle(
      backgroundColor: AppColors.primary.withValues(alpha: 0.15),
      borderColor: isSelected ? AppColors.primary : AppColors.primary.withValues(alpha: 0.4),
      textColor: AppColors.textPrimary,
    );
  }
}

class _DayCellStyle {
  final Color backgroundColor;
  final Color borderColor;
  final Color textColor;

  const _DayCellStyle({
    required this.backgroundColor,
    required this.borderColor,
    required this.textColor,
  });
}

class _SummaryRow extends StatelessWidget {
  final String label;
  final String value;

  const _SummaryRow({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8.0),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: const TextStyle(
              color: AppColors.textSecondary,
              fontSize: 13,
            ),
          ),
          Text(
            value,
            style: const TextStyle(
              color: AppColors.textPrimary,
              fontWeight: FontWeight.bold,
              fontSize: 14,
            ),
          ),
        ],
      ),
    );
  }
}
