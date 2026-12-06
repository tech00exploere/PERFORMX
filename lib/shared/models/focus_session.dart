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

  factory FocusSession.fromJson(Map<String, dynamic> json) {
    return FocusSession(
      id: json['id']?.toString() ?? '',
      tagOrGoal: json['tag_or_goal']?.toString() ?? '',
      durationMinutes: (json['duration_minutes'] as num?)?.toInt() ?? 0,
      completedAt:
          DateTime.tryParse(json['completed_at']?.toString() ?? '') ??
              DateTime.now(),
      type: json['type']?.toString() ?? 'Pomodoro',
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'tag_or_goal': tagOrGoal,
        'duration_minutes': durationMinutes,
        'completed_at': completedAt.toIso8601String(),
        'type': type,
      };
}
