import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/adaptive_box_holder.dart';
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
  bool _isLoading = true;
  String? _errorMessage;
  TrackHistoryResult? _history;

  @override
  void initState() {
    super.initState();
    Future.microtask(_loadMonth);
  }

  Future<void> _loadMonth() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });
    final monthKey = DateFormat('yyyy-MM').format(_selectedMonth);
    try {
      final result =
          await ref.read(trackProvider.notifier).fetchHistory(month: monthKey);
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

  void _changeMonth(int delta) {
    setState(() {
      _selectedMonth = DateTime(
        _selectedMonth.year,
        _selectedMonth.month + delta,
      );
    });
    _loadMonth();
  }

  @override
  Widget build(BuildContext context) {
    final monthStr = DateFormat('MMMM yyyy').format(_selectedMonth);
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

    return Scaffold(
      appBar: AppBar(
        title: const Text('Calendar & History'),
      ),
      body: RefreshIndicator(
        onRefresh: _loadMonth,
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
                    style: const TextStyle(color: AppColors.danger, fontSize: 13),
                  ),
                ),

              // Monthly Heatmap Calendar Box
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
                        ),
                        itemCount: totalCells,
                        itemBuilder: (context, index) {
                          if (index < leadingEmpty) {
                            return const SizedBox.shrink();
                          }
                          final dayNum = index - leadingEmpty + 1;
                          final dateKey = DateFormat('yyyy-MM-dd').format(
                            DateTime(
                              _selectedMonth.year,
                              _selectedMonth.month,
                              dayNum,
                            ),
                          );
                          final dayOccs = byDate[dateKey] ?? const [];
                          final cellStyle = _styleForDay(dayOccs);

                          return Container(
                            decoration: BoxDecoration(
                              color: cellStyle.backgroundColor,
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: cellStyle.borderColor),
                            ),
                            child: Center(
                              child: Text(
                                '$dayNum',
                                style: TextStyle(
                                  color: cellStyle.textColor,
                                  fontSize: 11,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 24),

              const Text(
                'Monthly Progress Summary',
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

  _DayCellStyle _styleForDay(List<DailyOccurrence> occs) {
    if (occs.isEmpty) {
      return const _DayCellStyle(
        backgroundColor: AppColors.cardSecondary,
        borderColor: AppColors.border,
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
        borderColor: AppColors.danger.withValues(alpha: 0.6),
        textColor: AppColors.textPrimary,
      );
    }
    if (hasLate) {
      return _DayCellStyle(
        backgroundColor: AppColors.warning.withValues(alpha: 0.22),
        borderColor: AppColors.warning.withValues(alpha: 0.6),
        textColor: AppColors.textPrimary,
      );
    }
    if (hasDone) {
      return _DayCellStyle(
        backgroundColor: AppColors.success.withValues(alpha: 0.28),
        borderColor: AppColors.success.withValues(alpha: 0.6),
        textColor: AppColors.textPrimary,
      );
    }
    return _DayCellStyle(
      backgroundColor: AppColors.primary.withValues(alpha: 0.15),
      borderColor: AppColors.primary.withValues(alpha: 0.4),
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
