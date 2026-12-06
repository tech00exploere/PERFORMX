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

  String get formattedFocusTime {
    final hours = focusMinutesToday ~/ 60;
    final mins = focusMinutesToday % 60;
    return '${hours}h ${mins}m';
  }
}
