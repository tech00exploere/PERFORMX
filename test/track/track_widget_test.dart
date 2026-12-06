import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:performax/core/theme/app_theme.dart';
import 'package:performax/features/track/models/tracker.dart';
import 'package:performax/features/track/models/tracker_entry.dart';
import 'package:performax/features/track/models/track_dashboard_summary.dart';
import 'package:performax/features/track/providers/track_provider.dart';
import 'package:performax/features/track/repositories/track_repository.dart';
import 'package:performax/features/track/screens/track_dashboard_screen.dart';
import 'package:performax/core/network/api_client.dart';
import 'package:performax/features/track/services/track_local_storage_service.dart';

class MockTrackRepository extends TrackRepository {
  MockTrackRepository() : super(ApiClient(), TrackLocalStorageService());

  @override
  Future<List<Tracker>> fetchTrackers() async => [
        Tracker(
          id: '1',
          name: 'Morning Gym & Fitness',
          category: 'Health',
          type: TrackerType.habit,
        ),
      ];

  @override
  Future<List<DailyOccurrence>> fetchTodayActivities() async => [
        DailyOccurrence(
          id: 'occ1',
          trackerId: '1',
          scheduleId: 's1',
          occurrenceDate: '2026-12-06',
          status: TrackAttendanceStatus.present,
        ),
      ];

  @override
  Future<TrackDashboardSummary> fetchSummary() async => TrackDashboardSummary(
        date: '2026-12-06',
        completedCount: 4,
        pendingCount: 1,
        totalTrackedMinutes: 90,
        consistencyStreak: 5,
        attendancePercentage: 90.0,
        habitProgress: 80.0,
      );
}

void main() {
  testWidgets('TrackDashboardScreen renders metrics and tabs',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          trackRepositoryProvider.overrideWithValue(MockTrackRepository()),
        ],
        child: MaterialApp(
          theme: AppTheme.darkTheme,
          home: const TrackDashboardScreen(),
        ),
      ),
    );

    await tester.pumpAndSettle();

    // Verify title and header metrics
    expect(find.text('Track & Consistency'), findsOneWidget);
    expect(find.text('Completed'), findsWidgets);
    expect(find.text('Pending'), findsOneWidget);
    expect(find.text('Streak'), findsOneWidget);

    // Verify filter tabs
    expect(find.text('ALL TODAY'), findsOneWidget);
    expect(find.text('ATTENDANCE'), findsOneWidget);
    expect(find.text('HABITS'), findsOneWidget);
  });
}
