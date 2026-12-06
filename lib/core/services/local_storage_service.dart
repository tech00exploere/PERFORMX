import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';

class LocalStorageService {
  static const String _keyDailyScore = 'performx_daily_score';
  static const String _keyGoals = 'performx_goals';
  static const String _keyFocusSessions = 'performx_focus_sessions';
  static const String _keyAttendance = 'performx_attendance';

  Future<void> saveDailyScore(int score) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_keyDailyScore, score);
  }

  Future<int> getDailyScore() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getInt(_keyDailyScore) ?? 82;
  }

  Future<void> saveOfflineData(String key, Map<String, dynamic> data) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(key, jsonEncode(data));
  }

  Future<Map<String, dynamic>?> getOfflineData(String key) async {
    final prefs = await SharedPreferences.getInstance();
    final jsonStr = prefs.getString(key);
    if (jsonStr != null) {
      return jsonDecode(jsonStr) as Map<String, dynamic>;
    }
    return null;
  }
}
