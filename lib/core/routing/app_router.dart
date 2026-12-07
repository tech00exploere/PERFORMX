import 'package:go_router/go_router.dart';
import '../../features/auth/screens/auth_screen.dart';
import '../../features/main_shell.dart';
import '../../features/profile/profile_screen.dart';
import '../../features/track/screens/track_dashboard_screen.dart';
import '../../features/track/screens/attendance_management_screen.dart';
import '../../features/track/screens/habit_management_screen.dart';
import '../../features/track/screens/create_tracker_screen.dart';
import '../../features/track/screens/calendar_history_screen.dart';
import '../../features/track/screens/tracker_details_screen.dart';
import '../../features/ai_agent/screens/ai_coach_screen.dart';

final appRouter = GoRouter(
  initialLocation: '/',
  routes: [
    GoRoute(
      path: '/',
      builder: (context, state) => const MainShell(),
    ),
    GoRoute(
      path: '/auth',
      builder: (context, state) => const AuthScreen(),
    ),
    GoRoute(
      path: '/profile',
      builder: (context, state) => const ProfileScreen(),
    ),
    GoRoute(
      path: '/track',
      builder: (context, state) => const TrackDashboardScreen(),
    ),
    GoRoute(
      path: '/track/attendance',
      builder: (context, state) => const AttendanceManagementScreen(),
    ),
    GoRoute(
      path: '/track/habits',
      builder: (context, state) => const HabitManagementScreen(),
    ),
    GoRoute(
      path: '/track/create',
      builder: (context, state) => const CreateTrackerScreen(),
    ),
    GoRoute(
      path: '/track/calendar',
      builder: (context, state) => const CalendarHistoryScreen(),
    ),
    GoRoute(
      path: '/track/details/:id',
      builder: (context, state) {
        final id = state.pathParameters['id'] ?? '1';
        return TrackerDetailsScreen(trackerId: id);
      },
    ),
    GoRoute(
      path: '/ai-coach',
      builder: (context, state) => const AICoachScreen(),
    ),
  ],
);
