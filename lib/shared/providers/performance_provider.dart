import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/goal.dart';
import '../models/focus_session.dart';
import '../models/attendance_record.dart';
import '../models/performance_score.dart';

// State holding all app performance data
class PerformanceState {
  final PerformanceScore todayScore;
  final List<Goal> goals;
  final List<FocusSession> focusSessions;
  final List<AttendanceCategory> attendanceCategories;
  final bool isTimerRunning;
  final int remainingTimerSeconds;
  final String activeTimerTag;

  PerformanceState({
    required this.todayScore,
    required this.goals,
    required this.focusSessions,
    required this.attendanceCategories,
    this.isTimerRunning = false,
    this.remainingTimerSeconds = 25 * 60,
    this.activeTimerTag = 'Learning Flutter',
  });

  PerformanceState copyWith({
    PerformanceScore? todayScore,
    List<Goal>? goals,
    List<FocusSession>? focusSessions,
    List<AttendanceCategory>? attendanceCategories,
    bool? isTimerRunning,
    int? remainingTimerSeconds,
    String? activeTimerTag,
  }) {
    return PerformanceState(
      todayScore: todayScore ?? this.todayScore,
      goals: goals ?? this.goals,
      focusSessions: focusSessions ?? this.focusSessions,
      attendanceCategories: attendanceCategories ?? this.attendanceCategories,
      isTimerRunning: isTimerRunning ?? this.isTimerRunning,
      remainingTimerSeconds:
          remainingTimerSeconds ?? this.remainingTimerSeconds,
      activeTimerTag: activeTimerTag ?? this.activeTimerTag,
    );
  }
}

class PerformanceNotifier extends Notifier<PerformanceState> {
  @override
  PerformanceState build() {
    return PerformanceState(
      todayScore: PerformanceScore(
        score: 82,
        statusText: 'Great progress!',
        completedTargets: 7,
        totalTargets: 9,
        focusMinutesToday: 155, // 2h 35m
        attendancePercentage: 92.0,
        currentStreakDays: 8,
      ),
      goals: [
        Goal(
          id: '1',
          title: 'Complete 50 DSA problems',
          category: 'Coding',
          completedUnits: 32,
          totalUnits: 50,
          unitLabel: 'problems',
          deadline: DateTime.now().add(const Duration(days: 18)),
          timeframe: GoalTimeframe.monthly,
        ),
        Goal(
          id: '2',
          title: 'Learn Flutter & Riverpod',
          category: 'Skill',
          completedUnits: 8,
          totalUnits: 20,
          unitLabel: 'topics',
          deadline: DateTime.now().add(const Duration(days: 10)),
          timeframe: GoalTimeframe.monthly,
        ),
        Goal(
          id: '3',
          title: 'Daily Gym & Workout',
          category: 'Health',
          completedUnits: 16,
          totalUnits: 20,
          unitLabel: 'days',
          deadline: DateTime.now().add(const Duration(days: 5)),
          timeframe: GoalTimeframe.weekly,
        ),
      ],
      focusSessions: [
        FocusSession(
          id: 'fs1',
          tagOrGoal: 'Learning Flutter',
          durationMinutes: 45,
          completedAt: DateTime.now().subtract(const Duration(hours: 4)),
        ),
        FocusSession(
          id: 'fs2',
          tagOrGoal: 'DSA Array & Strings',
          durationMinutes: 60,
          completedAt: DateTime.now().subtract(const Duration(hours: 2)),
        ),
        FocusSession(
          id: 'fs3',
          tagOrGoal: 'Go REST API Architecture',
          durationMinutes: 50,
          completedAt: DateTime.now().subtract(const Duration(minutes: 40)),
        ),
      ],
      attendanceCategories: [
        AttendanceCategory(
          id: 'cat1',
          name: 'College / Work',
          attendedDays: 23,
          totalScheduledDays: 25,
          iconName: 'school',
        ),
        AttendanceCategory(
          id: 'cat2',
          name: 'Gym & Fitness',
          attendedDays: 16,
          totalScheduledDays: 20,
          iconName: 'fitness',
        ),
        AttendanceCategory(
          id: 'cat3',
          name: 'Daily Study Session',
          attendedDays: 27,
          totalScheduledDays: 30,
          iconName: 'book',
        ),
      ],
    );
  }

  void toggleTimer() {
    state = state.copyWith(isTimerRunning: !state.isTimerRunning);
  }

  void updateTimerTag(String tag) {
    state = state.copyWith(activeTimerTag: tag);
  }

  void addGoal(Goal goal) {
    state = state.copyWith(goals: [...state.goals, goal]);
  }

  void incrementGoalProgress(String id) {
    final updatedGoals = state.goals.map((g) {
      if (g.id == id && g.completedUnits < g.totalUnits) {
        final newUnits = g.completedUnits + 1;
        return g.copyWith(
          completedUnits: newUnits,
          isCompleted: newUnits == g.totalUnits,
        );
      }
      return g;
    }).toList();

    state = state.copyWith(goals: updatedGoals);
    _recalculateScore();
  }

  void _recalculateScore() {
    final completedCount = state.goals.where((g) => g.isCompleted).length;
    final total = state.goals.length;
    final calculatedScore = total > 0
        ? ((completedCount / total * 40) + (state.todayScore.attendancePercentage * 0.4) + 18).round().clamp(0, 100)
        : 82;

    state = state.copyWith(
      todayScore: PerformanceScore(
        score: calculatedScore,
        statusText: calculatedScore >= 80
            ? 'Great progress!'
            : calculatedScore >= 60
                ? 'On track'
                : 'Needs push',
        completedTargets: completedCount + 5,
        totalTargets: total + 6,
        focusMinutesToday: state.todayScore.focusMinutesToday,
        attendancePercentage: state.todayScore.attendancePercentage,
        currentStreakDays: state.todayScore.currentStreakDays,
      ),
    );
  }
}

final performanceProvider =
    NotifierProvider<PerformanceNotifier, PerformanceState>(PerformanceNotifier.new);
