enum GoalTimeframe { daily, weekly, monthly, yearly }

class Goal {
  final String id;
  final String title;
  final String category;
  final int completedUnits;
  final int totalUnits;
  final String unitLabel;
  final DateTime deadline;
  final GoalTimeframe timeframe;
  final bool isCompleted;

  Goal({
    required this.id,
    required this.title,
    required this.category,
    required this.completedUnits,
    required this.totalUnits,
    required this.unitLabel,
    required this.deadline,
    required this.timeframe,
    this.isCompleted = false,
  });

  double get progressPercentage =>
      totalUnits == 0 ? 0 : (completedUnits / totalUnits).clamp(0.0, 1.0);

  int get remainingUnits => (totalUnits - completedUnits).clamp(0, totalUnits);

  factory Goal.fromJson(Map<String, dynamic> json) {
    return Goal(
      id: json['id']?.toString() ?? '',
      title: json['title']?.toString() ?? '',
      category: json['category']?.toString() ?? 'General',
      completedUnits: (json['completed_units'] as num?)?.toInt() ?? 0,
      totalUnits: (json['total_units'] as num?)?.toInt() ?? 10,
      unitLabel: json['unit_label']?.toString() ?? 'tasks',
      deadline: DateTime.tryParse(json['deadline']?.toString() ?? '') ??
          DateTime.now().add(const Duration(days: 30)),
      timeframe: parseTimeframe(json['timeframe']?.toString()),
      isCompleted: json['is_completed'] == true,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'category': category,
        'completed_units': completedUnits,
        'total_units': totalUnits,
        'unit_label': unitLabel,
        'deadline': deadline.toIso8601String(),
        'timeframe': timeframe.name,
        'is_completed': isCompleted,
      };

  static GoalTimeframe parseTimeframe(String? timeframe) {
    switch (timeframe?.toLowerCase()) {
      case 'daily':
        return GoalTimeframe.daily;
      case 'weekly':
        return GoalTimeframe.weekly;
      case 'yearly':
        return GoalTimeframe.yearly;
      default:
        return GoalTimeframe.monthly;
    }
  }

  Goal copyWith({
    String? id,
    String? title,
    String? category,
    int? completedUnits,
    int? totalUnits,
    String? unitLabel,
    DateTime? deadline,
    GoalTimeframe? timeframe,
    bool? isCompleted,
  }) {
    return Goal(
      id: id ?? this.id,
      title: title ?? this.title,
      category: category ?? this.category,
      completedUnits: completedUnits ?? this.completedUnits,
      totalUnits: totalUnits ?? this.totalUnits,
      unitLabel: unitLabel ?? this.unitLabel,
      deadline: deadline ?? this.deadline,
      timeframe: timeframe ?? this.timeframe,
      isCompleted: isCompleted ?? this.isCompleted,
    );
  }
}
