import 'package:dio/dio.dart';
import '../../core/network/api_client.dart';
import '../../core/network/api_endpoints.dart';
import '../models/goal.dart';
import '../models/focus_session.dart';
import '../models/attendance_record.dart';

class PerformxRepository {
  final ApiClient _apiClient;

  PerformxRepository(this._apiClient);

  Future<Map<String, dynamic>?> login(String email, String password) async {
    try {
      final response = await _apiClient.dio.post(
        ApiEndpoints.login,
        data: {'email': email, 'password': password},
      );
      if (response.statusCode == 200) {
        final token = response.data['token'];
        if (token != null) {
          _apiClient.setAuthToken(token.toString());
        }
        return response.data;
      }
    } catch (e) {
      // Fallback for offline mode
    }
    return null;
  }

  Future<List<Goal>> fetchGoals() async {
    try {
      final response = await _apiClient.dio.get(ApiEndpoints.goals);
      if (response.statusCode == 200 && response.data['goals'] != null) {
        final list = response.data['goals'] as List;
        return list.map((g) {
          return Goal(
            id: g['id'].toString(),
            title: g['title'] ?? '',
            category: g['category'] ?? 'General',
            completedUnits: g['completed_units'] ?? 0,
            totalUnits: g['total_units'] ?? 10,
            unitLabel: g['unit_label'] ?? 'tasks',
            deadline: DateTime.tryParse(g['deadline'] ?? '') ??
                DateTime.now().add(const Duration(days: 30)),
            timeframe: _parseTimeframe(g['timeframe']),
            isCompleted: g['is_completed'] ?? false,
          );
        }).toList();
      }
    } catch (e) {
      // Network error or offline
    }
    return [];
  }

  GoalTimeframe _parseTimeframe(String? timeframe) {
    switch (timeframe) {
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

  Future<bool> createGoal(Goal goal) async {
    try {
      final response = await _apiClient.dio.post(
        ApiEndpoints.goals,
        data: {
          'title': goal.title,
          'category': goal.category,
          'total_units': goal.totalUnits,
          'unit_label': goal.unitLabel,
          'deadline': goal.deadline.toIso8601String(),
          'timeframe': goal.timeframe.name,
        },
      );
      return response.statusCode == 201;
    } catch (e) {
      return false;
    }
  }

  Future<bool> logFocusSession(FocusSession session) async {
    try {
      final response = await _apiClient.dio.post(
        ApiEndpoints.focus,
        data: {
          'tag_or_goal': session.tagOrGoal,
          'duration_minutes': session.durationMinutes,
          'type': session.type,
        },
      );
      return response.statusCode == 201;
    } catch (e) {
      return false;
    }
  }
}
