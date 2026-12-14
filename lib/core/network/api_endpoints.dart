import 'package:flutter/foundation.dart';

class ApiEndpoints {
  static const String _envBaseUrl = String.fromEnvironment('API_BASE_URL');
  static const String defaultProductionUrl = 'https://performx-slcj.onrender.com/api/v1';
  static const String localBackendUrl = 'http://localhost:8080/api/v1';

  // Smart Base URL: Auto-detects local host vs. production deployment
  static String get baseUrl {
    if (_envBaseUrl.isNotEmpty) {
      return _envBaseUrl;
    }
    if (kIsWeb) {
      try {
        final uri = Uri.base;
        if (uri.host == 'localhost' || uri.host == '127.0.0.1') {
          return localBackendUrl;
        }
      } catch (_) {}
    }
    return defaultProductionUrl;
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
