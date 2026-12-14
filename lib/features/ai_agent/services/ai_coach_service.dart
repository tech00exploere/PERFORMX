import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/network/api_client.dart';
import '../../../core/network/api_endpoints.dart';
import '../../../shared/providers/performance_provider.dart';

final aiCoachServiceProvider = Provider<AiCoachService>((ref) {
  return AiCoachService(ref, ref.watch(apiClientProvider));
});

class AiCoachService {
  final Ref _ref;
  final ApiClient _apiClient;

  AiCoachService(this._ref, this._apiClient);

  Future<String> queryCoach(String userQuery) async {
    final state = _ref.read(performanceProvider);
    final score = state.todayScore;

    final snapshot = {
      'currentHour': DateTime.now().hour,
      'focusMinutesToday': score.focusMinutesToday,
      'currentStreakDays': score.currentStreakDays,
      'completedGoals': state.goals.where((g) => g.isCompleted).length,
      'totalGoals': state.goals.length,
      'activeTimerTag': state.activeTimerTag,
    };

    try {
      final response = await _apiClient.dio.post(
        ApiEndpoints.aiAgent,
        data: {
          'query': userQuery,
          'snapshot': snapshot,
        },
      );

      if (response.statusCode == 200 && response.data != null) {
        return response.data['reply']?.toString() ??
            _fallbackReply(snapshot);
      }
    } catch (_) {
      // Fall back to local rule when proxy is unreachable.
    }

    return _fallbackReply(snapshot);
  }

  String _fallbackReply(Map<String, dynamic> snapshot) {
    final hour = snapshot['currentHour'] as int;
    final focusMins = snapshot['focusMinutesToday'] as int;
    final streak = snapshot['currentStreakDays'] as int;

    final timeGreeting =
        hour < 12 ? 'morning' : hour < 17 ? 'afternoon' : 'evening';

    if (focusMins < 30) {
      return 'Good $timeGreeting! You\'re at the start of your daily focus block. Lock in 25 minutes now to protect your $streak-day streak.';
    }
    return 'Good $timeGreeting! You\'ve logged ${focusMins ~/ 60}h ${focusMins % 60}m of focus today with a $streak-day momentum streak. Pacing steadily!';
  }
}
