import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import '../../shared/models/focus_session.dart';
import '../../shared/models/goal.dart';
import '../../shared/models/user_profile.dart';

class LocalStorageService {
  static const String _keyDailyScore = 'performx_daily_score';
  static const String _keyGoals = 'performx_goals';
  static const String _keyFocusSessions = 'performx_focus_sessions';
  static const String _keyGoalTimeframes = 'performx_goal_timeframes';
  static const String _keyDailyReviewPrefix = 'performx_daily_review_';
  static const String _keyOfflineQueue = 'performx_perf_offline_queue';
  static const String _keyUserProfile = 'performx_user_profile';
  static const String _keyAiConversationDate = 'performx_ai_chat_date';
  static const String _keyAiConversationCompressed = 'performx_ai_chat_compressed';

  // User Profile
  Future<void> saveUserProfile(UserProfile profile) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keyUserProfile, profile.toRawJson());
  }

  Future<UserProfile> getUserProfile() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_keyUserProfile);
    if (raw == null || raw.isEmpty) {
      return UserProfile.defaultProfile();
    }
    try {
      return UserProfile.fromRawJson(raw);
    } catch (_) {
      return UserProfile.defaultProfile();
    }
  }

  // AI Conversation Compressed Storage & Daily Auto-Clear
  Future<void> saveTodayAiConversation(
      String todayDateKey, List<Map<String, dynamic>> messages) async {
    final prefs = await SharedPreferences.getInstance();

    final storedDate = prefs.getString(_keyAiConversationDate);
    // Auto-clear yesterday's conversation when date changes!
    if (storedDate != null && storedDate != todayDateKey) {
      await prefs.remove(_keyAiConversationCompressed);
    }

    await prefs.setString(_keyAiConversationDate, todayDateKey);

    if (messages.isEmpty) {
      await prefs.remove(_keyAiConversationCompressed);
      return;
    }

    // Compressed Base64 UTF8 JSON String encoding
    final jsonStr = jsonEncode(messages);
    final bytes = utf8.encode(jsonStr);
    final compressedBase64 = base64Encode(bytes);

    await prefs.setString(_keyAiConversationCompressed, compressedBase64);
  }

  Future<List<Map<String, dynamic>>> getTodayAiConversation(
      String todayDateKey) async {
    final prefs = await SharedPreferences.getInstance();
    final storedDate = prefs.getString(_keyAiConversationDate);

    // Auto-clear if stored date is from yesterday
    if (storedDate == null || storedDate != todayDateKey) {
      await prefs.remove(_keyAiConversationDate);
      await prefs.remove(_keyAiConversationCompressed);
      return [];
    }

    final compressedBase64 = prefs.getString(_keyAiConversationCompressed);
    if (compressedBase64 == null || compressedBase64.isEmpty) return [];

    try {
      final bytes = base64Decode(compressedBase64);
      final jsonStr = utf8.decode(bytes);
      final decoded = jsonDecode(jsonStr) as List;
      return decoded.cast<Map<String, dynamic>>();
    } catch (_) {
      return [];
    }
  }

  Future<void> clearTodayAiConversation() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_keyAiConversationDate);
    await prefs.remove(_keyAiConversationCompressed);
  }

  Future<void> saveDailyScore(int score) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_keyDailyScore, score);
  }

  Future<int> getDailyScore() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getInt(_keyDailyScore) ?? 0;
  }

  Future<void> setGoalTimeframe(String goalId, GoalTimeframe timeframe) async {
    final map = await getGoalTimeframes();
    map[goalId] = timeframe.name;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keyGoalTimeframes, jsonEncode(map));
  }

  Future<Map<String, String>> getGoalTimeframes() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_keyGoalTimeframes);
    if (raw == null || raw.isEmpty) return {};
    final decoded = jsonDecode(raw);
    if (decoded is Map<String, dynamic>) {
      return decoded.map((k, v) => MapEntry(k, v.toString()));
    }
    return {};
  }

  Future<bool> hasCachedGoals() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.containsKey(_keyGoals);
  }

  Future<void> cacheGoals(List<Goal> goals) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _keyGoals,
      jsonEncode(goals.map((g) => g.toJson()).toList()),
    );
  }

  Future<List<Goal>> getCachedGoals() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_keyGoals);
    if (raw == null || raw.isEmpty) return [];
    final decoded = jsonDecode(raw) as List;
    return decoded
        .map((e) => Goal.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<bool> hasCachedFocusSessions() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.containsKey(_keyFocusSessions);
  }

  Future<void> cacheFocusSessions(List<FocusSession> sessions) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _keyFocusSessions,
      jsonEncode(sessions.map((s) => s.toJson()).toList()),
    );
  }

  Future<List<FocusSession>> getCachedFocusSessions() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_keyFocusSessions);
    if (raw == null || raw.isEmpty) return [];
    final decoded = jsonDecode(raw) as List;
    return decoded
        .map((e) => FocusSession.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<void> saveDailyReview(
      String dateKey, Map<String, dynamic> data) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('$_keyDailyReviewPrefix$dateKey', jsonEncode(data));
  }

  Future<Map<String, dynamic>?> getDailyReview(String dateKey) async {
    final prefs = await SharedPreferences.getInstance();
    final jsonStr = prefs.getString('$_keyDailyReviewPrefix$dateKey');
    if (jsonStr != null) {
      return jsonDecode(jsonStr) as Map<String, dynamic>;
    }
    return null;
  }

  Future<void> queueOfflineAction(Map<String, dynamic> action) async {
    final queue = await getOfflineQueue();
    queue.add(action);
    await setOfflineQueue(queue);
  }

  Future<void> setOfflineQueue(List<Map<String, dynamic>> queue) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keyOfflineQueue, jsonEncode(queue));
  }

  Future<List<Map<String, dynamic>>> getOfflineQueue() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_keyOfflineQueue);
    if (raw == null || raw.isEmpty) return [];
    final decoded = jsonDecode(raw) as List;
    return decoded.cast<Map<String, dynamic>>();
  }

  Future<void> clearOfflineQueue() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_keyOfflineQueue);
  }

  Future<void> clearPerformanceCache() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_keyGoals);
    await prefs.remove(_keyFocusSessions);
    await prefs.remove(_keyDailyScore);
    await prefs.remove(_keyOfflineQueue);
    await prefs.remove(_keyAiConversationDate);
    await prefs.remove(_keyAiConversationCompressed);
  }
}
