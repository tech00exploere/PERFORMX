class FocusSession {
  final String id;
  final String tagOrGoal;
  final int durationMinutes;
  final DateTime completedAt;
  final String type; // 'Pomodoro', 'Custom', 'Deep Work'

  FocusSession({
    required this.id,
    required this.tagOrGoal,
    required this.durationMinutes,
    required this.completedAt,
    this.type = 'Pomodoro',
  });
}
