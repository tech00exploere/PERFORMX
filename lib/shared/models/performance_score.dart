class PerformanceScore {
  final int score; // 0 - 100
  final String statusText; // 'Great progress!', 'On track', etc.
  final int completedTargets;
  final int totalTargets;
  final int focusMinutesToday;
  final double attendancePercentage;
  final int currentStreakDays;

  PerformanceScore({
    required this.score,
    required this.statusText,
    required this.completedTargets,
    required this.totalTargets,
    required this.focusMinutesToday,
    required this.attendancePercentage,
    required this.currentStreakDays,
  });

  factory PerformanceScore.fromJson(Map<String, dynamic> json) {
    return PerformanceScore(
      score: (json['score'] as num?)?.toInt() ?? 0,
      statusText: json['status_text']?.toString() ?? 'Getting started',
      completedTargets: (json['completed_targets'] as num?)?.toInt() ?? 0,
      totalTargets: (json['total_targets'] as num?)?.toInt() ?? 0,
      focusMinutesToday: (json['focus_minutes_today'] as num?)?.toInt() ?? 0,
      attendancePercentage:
          (json['attendance_percentage'] as num?)?.toDouble() ?? 0.0,
      currentStreakDays: (json['current_streak_days'] as num?)?.toInt() ?? 0,
    );
  }

  String get formattedFocusTime {
    final hours = focusMinutesToday ~/ 60;
    final mins = focusMinutesToday % 60;
    return '${hours}h ${mins}m';
  }
}

class WeeklyTrendPoint {
  final String day;
  final String date;
  final int score;
  final double focusHours;

  const WeeklyTrendPoint({
    required this.day,
    this.date = '',
    required this.score,
    this.focusHours = 0.0,
  });

  factory WeeklyTrendPoint.fromJson(Map<String, dynamic> json) {
    return WeeklyTrendPoint(
      day: json['day']?.toString() ?? '',
      date: json['date']?.toString() ?? '',
      score: (json['score'] as num?)?.toInt() ?? 0,
      focusHours: (json['focus_hours'] as num?)?.toDouble() ?? 0.0,
    );
  }
}

class AnalyticsReport {
  final PerformanceScore summary;
  final List<WeeklyTrendPoint> weeklyTrends;
  final double totalFocusHours;
  final double goalCompletionRate;

  const AnalyticsReport({
    required this.summary,
    required this.weeklyTrends,
    required this.totalFocusHours,
    required this.goalCompletionRate,
  });

  factory AnalyticsReport.fromJson(Map<String, dynamic> json) {
    final rawTrends = json['weekly_trends'] as List? ?? const [];
    return AnalyticsReport(
      summary: PerformanceScore.fromJson(
        (json['summary'] as Map<String, dynamic>?) ?? const {},
      ),
      weeklyTrends: rawTrends
          .map((e) => WeeklyTrendPoint.fromJson(e as Map<String, dynamic>))
          .toList(),
      totalFocusHours: (json['total_focus_hours'] as num?)?.toDouble() ?? 0.0,
      goalCompletionRate:
          (json['goal_completion_rate'] as num?)?.toDouble() ?? 0.0,
    );
  }
}
