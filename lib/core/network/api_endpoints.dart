class ApiEndpoints {
  // Base URL (Android Emulator localhost is 10.0.2.2, standard local is 127.0.0.1 or http://localhost:8080)
  static const String baseUrl = 'http://10.0.2.2:8080/api/v1';

  // Auth
  static const String signup = '/auth/signup';
  static const String login = '/auth/login';

  // Goals
  static const String goals = '/goals';
  static String incrementGoal(String id) => '/goals/$id/increment';

  // Focus Sessions
  static const String focus = '/focus';

  // Attendance
  static const String attendanceCategories = '/attendance/categories';

  // Analytics
  static const String analyticsSummary = '/analytics/summary';
}
