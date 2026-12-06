import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/network/api_client.dart';
import '../../core/network/api_endpoints.dart';
import '../../core/services/local_storage_service.dart';
import '../models/focus_session.dart';
import '../models/goal.dart';
import '../models/performance_score.dart';

final localStorageServiceProvider = Provider<LocalStorageService>((ref) {
  return LocalStorageService();
});

final performxRepositoryProvider = Provider<PerformxRepository>((ref) {
  return PerformxRepository(
    ref.watch(apiClientProvider),
    ref.watch(localStorageServiceProvider),
  );
});

class PerformxApiException implements Exception {
  final String message;
  final int? statusCode;

  const PerformxApiException(this.message, {this.statusCode});

  @override
  String toString() => message;
}

class PerformxRepository {
  final ApiClient _apiClient;
  final LocalStorageService _localStorage;

  PerformxRepository(this._apiClient, this._localStorage);

  bool get isRemoteEnabled => _apiClient.hasAuthToken;

  bool _isNetworkError(DioException e) {
    return e.response == null &&
        (e.type == DioExceptionType.connectionTimeout ||
            e.type == DioExceptionType.sendTimeout ||
            e.type == DioExceptionType.receiveTimeout ||
            e.type == DioExceptionType.connectionError ||
            e.type == DioExceptionType.unknown);
  }

  String _extractError(DioException e, String fallback) {
    final data = e.response?.data;
    if (data is Map<String, dynamic> && data['error'] != null) {
      return data['error'].toString();
    }
    return fallback;
  }

  Future<void> syncOfflineQueue() async {
    if (!isRemoteEnabled) return;
    final queue = await _localStorage.getOfflineQueue();
    if (queue.isEmpty) return;

    final remaining = <Map<String, dynamic>>[];
    final localToRemoteGoalId = <String, String>{};
    var stoppedOffline = false;

    for (final item in queue) {
      if (stoppedOffline) {
        remaining.add(item);
        continue;
      }

      try {
        switch (item['action']?.toString()) {
          case 'create_goal':
            final res = await _apiClient.dio.post(
              ApiEndpoints.goals,
              data: item['payload'],
            );
            if (res.statusCode == 201 && res.data is Map<String, dynamic>) {
              final remoteId = res.data['id']?.toString();
              final localId = item['local_goal_id']?.toString();
              if (remoteId != null && localId != null) {
                localToRemoteGoalId[localId] = remoteId;
              }
            }

          case 'increment_goal':
            final rawId = item['goal_id']?.toString() ?? '';
            final resolvedId = localToRemoteGoalId[rawId] ?? rawId;
            if (int.tryParse(resolvedId) != null) {
              await _apiClient.dio.patch(
                ApiEndpoints.incrementGoal(resolvedId),
                data: {'increment_by': item['increment_by'] ?? 1},
              );
            }

          case 'delete_goal':
            final rawId = item['goal_id']?.toString() ?? '';
            final resolvedId = localToRemoteGoalId[rawId] ?? rawId;
            if (int.tryParse(resolvedId) != null) {
              await _apiClient.dio.delete(ApiEndpoints.deleteGoal(resolvedId));
            }

          case 'log_focus':
            await _apiClient.dio.post(
              ApiEndpoints.focus,
              data: item['payload'],
            );
        }
      } on DioException catch (e) {
        if (_isNetworkError(e) || e.response?.statusCode == 401) {
          remaining.add(item);
          stoppedOffline = true;
        }
      }
    }

    if (remaining.isEmpty) {
      await _localStorage.clearOfflineQueue();
    } else {
      await _localStorage.setOfflineQueue(remaining);
    }
  }

  Future<List<Goal>> fetchGoals() async {
    if (isRemoteEnabled) {
      try {
        await syncOfflineQueue();
        final response = await _apiClient.dio.get(ApiEndpoints.goals);
        if (response.statusCode == 200 && response.data['goals'] != null) {
          final goals = (response.data['goals'] as List)
              .map((g) => Goal.fromJson(g as Map<String, dynamic>))
              .toList();
          await _localStorage.cacheGoals(goals);
          return goals;
        }
      } on DioException catch (e) {
        if (!_isNetworkError(e)) {
          throw PerformxApiException(
            _extractError(e, 'Failed to fetch goals'),
            statusCode: e.response?.statusCode,
          );
        }
      }
    }

    if (await _localStorage.hasCachedGoals()) {
      return _localStorage.getCachedGoals();
    }

    final initial = _starterGoals();
    await _localStorage.cacheGoals(initial);
    return initial;
  }

  Future<Goal> createGoal(Goal goal) async {
    final payload = {
      'title': goal.title,
      'category': goal.category,
      'total_units': goal.totalUnits,
      'unit_label': goal.unitLabel,
      'deadline': goal.deadline.toUtc().toIso8601String(),
      'timeframe': goal.timeframe.name,
    };

    if (isRemoteEnabled) {
      try {
        final response = await _apiClient.dio.post(
          ApiEndpoints.goals,
          data: payload,
        );
        if (response.statusCode == 201 &&
            response.data is Map<String, dynamic>) {
          final created = Goal.fromJson(response.data as Map<String, dynamic>);
          final current = await _localStorage.getCachedGoals();
          await _localStorage.cacheGoals([...current, created]);
          return created;
        }
      } on DioException catch (e) {
        if (!_isNetworkError(e)) {
          throw PerformxApiException(
            _extractError(e, 'Failed to create goal'),
            statusCode: e.response?.statusCode,
          );
        }
      }
    }

    final current = await fetchGoals();
    await _localStorage.cacheGoals([...current, goal]);
    if (isRemoteEnabled) {
      await _localStorage.queueOfflineAction({
        'action': 'create_goal',
        'local_goal_id': goal.id,
        'payload': payload,
      });
    }
    return goal;
  }

  Future<Goal?> incrementGoal(String goalId, {int incrementBy = 1}) async {
    if (isRemoteEnabled && int.tryParse(goalId) != null) {
      try {
        final response = await _apiClient.dio.patch(
          ApiEndpoints.incrementGoal(goalId),
          data: {'increment_by': incrementBy},
        );
        if (response.statusCode == 200 &&
            response.data is Map<String, dynamic>) {
          final updated = Goal.fromJson(response.data as Map<String, dynamic>);
          final current = await _localStorage.getCachedGoals();
          await _localStorage.cacheGoals(
            current.map((g) => g.id == goalId ? updated : g).toList(),
          );
          return updated;
        }
      } on DioException catch (e) {
        if (!_isNetworkError(e)) {
          throw PerformxApiException(
            _extractError(e, 'Failed to increment goal'),
            statusCode: e.response?.statusCode,
          );
        }
      }
    }

    final current = await fetchGoals();
    Goal? updatedGoal;
    final next = current.map((g) {
      if (g.id != goalId) return g;
      final newUnits = (g.completedUnits + incrementBy).clamp(0, g.totalUnits);
      updatedGoal = g.copyWith(
        completedUnits: newUnits,
        isCompleted: newUnits >= g.totalUnits,
      );
      return updatedGoal!;
    }).toList();
    await _localStorage.cacheGoals(next);

    if (isRemoteEnabled) {
      await _localStorage.queueOfflineAction({
        'action': 'increment_goal',
        'goal_id': goalId,
        'increment_by': incrementBy,
      });
    }
    return updatedGoal;
  }

  Future<void> deleteGoal(String goalId) async {
    if (isRemoteEnabled && int.tryParse(goalId) != null) {
      try {
        final response = await _apiClient.dio.delete(
          ApiEndpoints.deleteGoal(goalId),
        );
        if (response.statusCode == 200) {
          final current = await _localStorage.getCachedGoals();
          await _localStorage
              .cacheGoals(current.where((g) => g.id != goalId).toList());
          return;
        }
      } on DioException catch (e) {
        if (!_isNetworkError(e)) {
          throw PerformxApiException(
            _extractError(e, 'Failed to delete goal'),
            statusCode: e.response?.statusCode,
          );
        }
      }
    }

    final current = await fetchGoals();
    await _localStorage
        .cacheGoals(current.where((g) => g.id != goalId).toList());
    if (isRemoteEnabled) {
      await _localStorage.queueOfflineAction({
        'action': 'delete_goal',
        'goal_id': goalId,
      });
    }
  }

  Future<List<FocusSession>> fetchFocusSessions() async {
    if (isRemoteEnabled) {
      try {
        await syncOfflineQueue();
        final response = await _apiClient.dio.get(ApiEndpoints.focus);
        if (response.statusCode == 200 &&
            response.data['focus_sessions'] != null) {
          final list = (response.data['focus_sessions'] as List)
              .map((s) => FocusSession.fromJson(s as Map<String, dynamic>))
              .toList();
          await _localStorage.cacheFocusSessions(list);
          return list;
        }
      } on DioException catch (e) {
        if (!_isNetworkError(e)) {
          throw PerformxApiException(
            _extractError(e, 'Failed to fetch focus sessions'),
            statusCode: e.response?.statusCode,
          );
        }
      }
    }

    if (await _localStorage.hasCachedFocusSessions()) {
      return _localStorage.getCachedFocusSessions();
    }

    final initial = _starterFocusSessions();
    await _localStorage.cacheFocusSessions(initial);
    return initial;
  }

  Future<FocusSession> logFocusSession(FocusSession session) async {
    final payload = {
      'tag_or_goal': session.tagOrGoal,
      'duration_minutes': session.durationMinutes,
      'type': session.type,
    };

    if (isRemoteEnabled) {
      try {
        final response = await _apiClient.dio.post(
          ApiEndpoints.focus,
          data: payload,
        );
        if (response.statusCode == 201 &&
            response.data is Map<String, dynamic>) {
          final created =
              FocusSession.fromJson(response.data as Map<String, dynamic>);
          final current = await _localStorage.getCachedFocusSessions();
          await _localStorage.cacheFocusSessions([created, ...current]);
          return created;
        }
      } on DioException catch (e) {
        if (!_isNetworkError(e)) {
          throw PerformxApiException(
            _extractError(e, 'Failed to log focus session'),
            statusCode: e.response?.statusCode,
          );
        }
      }
    }

    final current = await fetchFocusSessions();
    await _localStorage.cacheFocusSessions([session, ...current]);
    if (isRemoteEnabled) {
      await _localStorage.queueOfflineAction({
        'action': 'log_focus',
        'payload': payload,
      });
    }
    return session;
  }

  Future<AnalyticsReport?> fetchAnalyticsSummary() async {
    if (!isRemoteEnabled) return null;
    try {
      final response = await _apiClient.dio.get(
        ApiEndpoints.analyticsSummary,
        queryParameters: {
          'tz_offset_minutes': DateTime.now().timeZoneOffset.inMinutes,
        },
      );
      if (response.statusCode == 200 && response.data is Map<String, dynamic>) {
        return AnalyticsReport.fromJson(
          response.data as Map<String, dynamic>,
        );
      }
    } on DioException catch (e) {
      if (!_isNetworkError(e)) {
        throw PerformxApiException(
          _extractError(e, 'Failed to load analytics'),
          statusCode: e.response?.statusCode,
        );
      }
    }
    return null;
  }

  List<Goal> _starterGoals() {
    return [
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
    ];
  }

  List<FocusSession> _starterFocusSessions() {
    return [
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
        type: 'Deep Work',
      ),
    ];
  }
}
