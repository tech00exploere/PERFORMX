import 'dart:async';
import 'dart:math' as math;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../core/services/local_storage_service.dart';
import '../../data/repositories/performance_repository.dart';
import '../../features/track/models/tracker_entry.dart';
import '../../features/track/providers/track_provider.dart';
import '../models/focus_session.dart';
import '../models/goal.dart';
import '../models/performance_score.dart';
import '../repositories/performx_repository.dart';

class MainTabNotifier extends Notifier<int> {
  @override
  int build() => 0;

  void setTab(int index) {
    state = index;
  }
}

final mainTabIndexProvider = NotifierProvider<MainTabNotifier, int>(
  MainTabNotifier.new,
);

class PerformanceState {
  final bool isLoading;
  final PerformanceScore todayScore;
  final List<Goal> goals;
  final List<FocusSession> focusSessions;
  final List<WeeklyTrendPoint> weeklyTrends;
  final double totalFocusHours;
  final double goalCompletionRate;
  final String activeTimerTag;
  final Map<String, dynamic>? todayReview;
  final String? errorMessage;

  const PerformanceState({
    this.isLoading = false,
    required this.todayScore,
    this.goals = const [],
    this.focusSessions = const [],
    this.weeklyTrends = const [],
    this.totalFocusHours = 0.0,
    this.goalCompletionRate = 0.0,
    this.activeTimerTag = 'Deep Focus',
    this.todayReview,
    this.errorMessage,
  });

  PerformanceState copyWith({
    bool? isLoading,
    PerformanceScore? todayScore,
    List<Goal>? goals,
    List<FocusSession>? focusSessions,
    List<WeeklyTrendPoint>? weeklyTrends,
    double? totalFocusHours,
    double? goalCompletionRate,
    String? activeTimerTag,
    Map<String, dynamic>? todayReview,
    bool clearReview = false,
    String? errorMessage,
    bool clearError = false,
  }) {
    return PerformanceState(
      isLoading: isLoading ?? this.isLoading,
      todayScore: todayScore ?? this.todayScore,
      goals: goals ?? this.goals,
      focusSessions: focusSessions ?? this.focusSessions,
      weeklyTrends: weeklyTrends ?? this.weeklyTrends,
      totalFocusHours: totalFocusHours ?? this.totalFocusHours,
      goalCompletionRate: goalCompletionRate ?? this.goalCompletionRate,
      activeTimerTag: activeTimerTag ?? this.activeTimerTag,
      todayReview: clearReview ? null : (todayReview ?? this.todayReview),
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}

class PerformanceNotifier extends Notifier<PerformanceState> {
  late final PerformanceRepository _repository;
  late final LocalStorageService _storage;
  StreamSubscription<List<Goal>>? _goalsSub;
  StreamSubscription<List<FocusSession>>? _sessionsSub;

  @override
  PerformanceState build() {
    _repository = ref.watch(performanceRepositoryProvider);
    _storage = ref.watch(localStorageServiceProvider);

    _goalsSub?.cancel();
    _sessionsSub?.cancel();

    _goalsSub = _repository.watchGoals().listen((goals) {
      _recomputeFromState(
        goals: goals,
        sessions: state.focusSessions,
        trackState: ref.read(trackProvider),
        isLoading: false,
      );
    });

    _sessionsSub = _repository.watchFocusSessions().listen((sessions) {
      _recomputeFromState(
        goals: state.goals,
        sessions: sessions,
        trackState: ref.read(trackProvider),
        isLoading: false,
      );
    });

    ref.onDispose(() {
      _goalsSub?.cancel();
      _sessionsSub?.cancel();
    });

    ref.listen<TrackState>(trackProvider, (prev, next) {
      if (!next.isLoading) {
        _recomputeFromState(
          goals: state.goals,
          sessions: state.focusSessions,
          trackState: next,
        );
      }
    });

    Future.microtask(_loadAll);

    return PerformanceState(
      isLoading: true,
      todayScore: PerformanceScore(
        score: 0,
        statusText: 'Getting started',
        completedTargets: 0,
        totalTargets: 0,
        focusMinutesToday: 0,
        attendancePercentage: 0.0,
        currentStreakDays: 0,
      ),
    );
  }

  Future<void> _loadAll() async {
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final goals = await _repository.getAllGoals();
      final sessions = await _repository.getAllFocusSessions();
      final todayKey = DateFormat('yyyy-MM-dd').format(DateTime.now());
      final review = await _storage.getDailyReview(todayKey);
      final trackState = ref.read(trackProvider);

      _recomputeFromState(
        goals: goals,
        sessions: sessions,
        trackState: trackState,
        todayReview: review,
        isLoading: false,
      );
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: 'Failed to load performance data: $e',
      );
    }
  }

  Future<void> refresh() => _loadAll();

  void updateTimerTag(String tag) {
    final trimmed = tag.trim();
    if (trimmed.isNotEmpty) {
      state = state.copyWith(activeTimerTag: trimmed);
    }
  }

  Future<void> addGoal(Goal goal) async {
    await _repository.createGoal(
      title: goal.title,
      category: goal.category,
      totalUnits: goal.totalUnits,
      unitLabel: goal.unitLabel,
      dueDate: goal.deadline,
      timeframe: goal.timeframe,
    );
    await refresh();
  }

  Future<void> incrementGoalProgress(String id, {int incrementBy = 1}) async {
    await _repository.incrementGoal(id, incrementBy: incrementBy);
    await refresh();
  }

  Future<void> deleteGoal(String id) async {
    await _repository.deleteGoal(id);
    await refresh();
  }

  Future<void> logFocusSession({
    required String tagOrGoal,
    required int durationMinutes,
    String type = 'Pomodoro',
  }) async {
    if (durationMinutes <= 0) return;
    final tag = tagOrGoal.trim().isEmpty ? state.activeTimerTag : tagOrGoal.trim();
    await _repository.logFocusSession(
      tag: tag,
      durationMinutes: durationMinutes,
      type: type,
    );
    await refresh();
  }

  Future<void> saveDailyReview({
    required String accomplished,
    required String missed,
    required String improvement,
    required int rating,
  }) async {
    final todayKey = DateFormat('yyyy-MM-dd').format(DateTime.now());
    final payload = {
      'date': todayKey,
      'accomplished': accomplished.trim(),
      'missed': missed.trim(),
      'improvement': improvement.trim(),
      'rating': rating,
      'saved_at': DateTime.now().toIso8601String(),
    };
    await _storage.saveDailyReview(todayKey, payload);
    state = state.copyWith(todayReview: payload);
  }

  void _recomputeFromState({
    required List<Goal> goals,
    required List<FocusSession> sessions,
    required TrackState trackState,
    Map<String, dynamic>? todayReview,
    bool? isLoading,
  }) {
    final now = DateTime.now();
    final todayDate = DateTime(now.year, now.month, now.day);
    final todayKey = DateFormat('yyyy-MM-dd').format(todayDate);

    final completedGoals = goals.where((g) => g.isCompleted).length;
    final goalCompletionRate =
        goals.isEmpty ? 0.0 : (completedGoals / goals.length) * 100.0;

    int totalFocusMins = 0;
    int focusMinsToday = 0;
    final focusMinsByDay = <String, int>{};

    for (final s in sessions) {
      totalFocusMins += s.durationMinutes;
      final localTime = s.completedAt.toLocal();
      final dayKey = DateFormat('yyyy-MM-dd').format(localTime);
      focusMinsByDay[dayKey] = (focusMinsByDay[dayKey] ?? 0) + s.durationMinutes;
      if (dayKey == todayKey) {
        focusMinsToday += s.durationMinutes;
      }
    }

    final trackOccurrences = trackState.todayOccurrences;
    final trackDone = trackOccurrences
        .where((o) =>
            o.status != TrackAttendanceStatus.pending &&
            o.status != TrackAttendanceStatus.absent)
        .length;
    final trackTotal = trackOccurrences.length;

    final totalTargets = goals.length + trackTotal;
    final completedTargets = completedGoals + trackDone;

    final attendancePct = trackState.summary?.attendancePercentage ??
        (trackTotal > 0 ? (trackDone / trackTotal) * 100.0 : 0.0);
    final streakDays =
        trackState.summary?.consistencyStreak ?? (focusMinsToday > 0 || trackDone > 0 ? 1 : 0);

    int computedScore = 0;
    if (totalTargets > 0 || focusMinsToday > 0) {
      if (totalTargets > 0) {
        final targetPart = (completedTargets / totalTargets) * 70.0;
        final focusPart = math.min(focusMinsToday / 120.0, 1.0) * 30.0;
        computedScore = (targetPart + focusPart).round().clamp(0, 100);
      } else {
        computedScore =
            (math.min(focusMinsToday / 120.0, 1.0) * 100.0).round().clamp(0, 100);
      }
    }

    final trends = List<WeeklyTrendPoint>.generate(7, (idx) {
      final dayDate = todayDate.subtract(Duration(days: 6 - idx));
      final dayKey = DateFormat('yyyy-MM-dd').format(dayDate);
      final dayLabel = DateFormat('E').format(dayDate);
      final mins = focusMinsByDay[dayKey] ?? 0;
      final hours = double.parse((mins / 60.0).toStringAsFixed(2));
      final dayScore = dayKey == todayKey
          ? computedScore
          : (math.min(mins / 120.0, 1.0) * 100.0).round().clamp(0, 100);
      return WeeklyTrendPoint(
        day: dayLabel,
        date: dayKey,
        score: dayScore,
        focusHours: hours,
      );
    });

    String statusText = 'Getting started';
    if (computedScore >= 80) {
      statusText = 'Great progress!';
    } else if (computedScore >= 50) {
      statusText = 'On track';
    } else if (totalTargets > 0 || focusMinsToday > 0) {
      statusText = 'Needs push';
    }

    final totalHours = double.parse((totalFocusMins / 60.0).toStringAsFixed(2));
    _storage.saveDailyScore(computedScore);

    state = state.copyWith(
      isLoading: isLoading ?? state.isLoading,
      goals: goals,
      focusSessions: sessions,
      weeklyTrends: trends,
      totalFocusHours: totalHours,
      goalCompletionRate: goalCompletionRate,
      todayReview: todayReview ?? state.todayReview,
      clearError: true,
      todayScore: PerformanceScore(
        score: computedScore,
        statusText: statusText,
        completedTargets: completedTargets,
        totalTargets: totalTargets,
        focusMinutesToday: focusMinsToday,
        attendancePercentage: attendancePct,
        currentStreakDays: streakDays,
      ),
    );
  }
}

final performanceProvider =
    NotifierProvider<PerformanceNotifier, PerformanceState>(
        PerformanceNotifier.new);
