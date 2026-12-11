import 'package:flutter/foundation.dart';

class ApiEndpoints {
  static const String _envBaseUrl = String.fromEnvironment('API_BASE_URL');
  static const String defaultProductionUrl = 'https://performx-slcj.onrender.com/api/v1';

  // Base URL configurable via --dart-define=API_BASE_URL=...
  static String get baseUrl {
    if (_envBaseUrl.isNotEmpty) {
      return _envBaseUrl;
    }
    if (kReleaseMode) {
      return defaultProductionUrl;
    }
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      return 'http://10.0.2.2:8080/api/v1';
    }
    return 'http://localhost:8080/api/v1';
  }

  // Auth
  static const String signup = '/auth/signup';
  static const String login = '/auth/login';
  static const String googleAuth = '/auth/google';

  // Goals
  static const String goals = '/goals';
  static String incrementGoal(String id) => '/goals/$id/increment';
  static String deleteGoal(String id) => '/goals/$id';

  // Focus Sessions
  static const String focus = '/focus';

  // Attendance (legacy)
  static const String attendanceCategories = '/attendance/categories';

  // Track Module
  static const String trackTrackers = '/track/trackers';
  static String archiveTracker(String id) => '/track/trackers/$id';
  static const String trackToday = '/track/today';
  static const String trackLog = '/track/log';
  static const String trackCheckin = '/track/checkin';
  static const String trackSummary = '/track/summary';
  static const String trackHistory = '/track/history';

  // Analytics
  static const String analyticsSummary = '/analytics/summary';

  // RAG AI Agent
  static const String aiAgent = '/ai/agent';
  static const String aiContext = '/ai/context';
}
