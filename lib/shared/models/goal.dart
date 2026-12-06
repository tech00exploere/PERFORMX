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
