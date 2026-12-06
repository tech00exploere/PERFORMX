class TrackDashboardSummary {
  final String date;
  final int completedCount;
  final int pendingCount;
  final int totalTrackedMinutes;
  final int consistencyStreak;
  final double attendancePercentage;
  final double habitProgress;

  TrackDashboardSummary({
    required this.date,
    required this.completedCount,
    required this.pendingCount,
    required this.totalTrackedMinutes,
    required this.consistencyStreak,
    required this.attendancePercentage,
    required this.habitProgress,
  });

  factory TrackDashboardSummary.fromJson(Map<String, dynamic> json) {
    return TrackDashboardSummary(
      date: json['date'] ?? '',
      completedCount: json['completed_count'] ?? 0,
      pendingCount: json['pending_count'] ?? 0,
      totalTrackedMinutes: json['total_tracked_minutes'] ?? 0,
      consistencyStreak: json['consistency_streak'] ?? 0,
      attendancePercentage:
          (json['attendance_percentage'] as num?)?.toDouble() ?? 0.0,
      habitProgress: (json['habit_progress'] as num?)?.toDouble() ?? 0.0,
    );
  }

  Map<String, dynamic> toJson() => {
        'date': date,
        'completed_count': completedCount,
        'pending_count': pendingCount,
        'total_tracked_minutes': totalTrackedMinutes,
        'consistency_streak': consistencyStreak,
        'attendance_percentage': attendancePercentage,
        'habit_progress': habitProgress,
      };
}
