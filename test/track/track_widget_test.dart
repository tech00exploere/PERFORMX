import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:performax/core/network/api_client.dart';
import 'package:performax/core/theme/app_theme.dart';
import 'package:performax/features/track/models/track_dashboard_summary.dart';
import 'package:performax/features/track/models/tracker.dart';
import 'package:performax/features/track/models/tracker_entry.dart';
import 'package:performax/features/track/providers/track_provider.dart';
import 'package:performax/features/track/repositories/track_repository.dart';
import 'package:performax/features/track/screens/track_dashboard_screen.dart';
import 'package:performax/features/track/services/track_local_storage_service.dart';
import 'package:performax/features/track/widgets/check_in_out_dialog.dart';
import 'package:shared_preferences/shared_preferences.dart';

class MockTrackRepository extends TrackRepository {
  MockTrackRepository() : super(ApiClient(), TrackLocalStorageService());

  @override
  Future<List<Tracker>> fetchTrackers() async => [
        Tracker(
          id: '1',
          name: 'Morning Gym & Fitness',
          category: 'Health',
          type: TrackerType.habit,
          habitUnit: HabitUnit.minutes,
          targetQuantity: 30,
        ),
        Tracker(
          id: '2',
          name: 'Architecture Class',
          category: 'Education',
          type: TrackerType.attendance,
        ),
      ];

  @override
  Future<List<DailyOccurrence>> fetchTodayActivities() async => [
        DailyOccurrence(
          id: 'occ1',
          trackerId: '1',
          scheduleId: 's1',
          occurrenceDate: '2026-12-07',
          status: TrackAttendanceStatus.present,
          entries: [
            ActivityEntry(
              id: 'e1',
              occurrenceId: 'occ1',
              measuredValue: 10,
            ),
            ActivityEntry(
              id: 'e2',
              occurrenceId: 'occ1',
              measuredValue: 15,
            ),
          ],
        ),
        DailyOccurrence(
          id: 'occ2',
          trackerId: '2',
          scheduleId: 's2',
          occurrenceDate: '2026-12-07',
          status: TrackAttendanceStatus.present,
          entries: [
            ActivityEntry(
              id: 'e3',
              occurrenceId: 'occ2',
              checkInTime: DateTime(2026, 12, 7, 9, 0),
            ),
          ],
        ),
      ];

  @override
  Future<TrackDashboardSummary> fetchSummary() async => TrackDashboardSummary(
        date: '2026-12-07',
        completedCount: 4,
        pendingCount: 1,
        totalTrackedMinutes: 90,
        consistencyStreak: 5,
        attendancePercentage: 90.0,
        habitProgress: 80.0,
      );
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('DailyTimeStat and TrackHistoryResult JSON parsing', () {
    final result = TrackHistoryResult.fromJson({
      'month': '2026-12',
      'occurrences': [],
      'daily_time_stats': {
        '2026-12-07': {
          'total_minutes': 180,
          'categories': {'Health': 60, 'Education': 120}
        }
      },
      'summary': {'total_occurrences': 2}
    });

    expect(result.month, equals('2026-12'));
    expect(result.dailyTimeStats['2026-12-07']?.totalMinutes, equals(180));
    expect(
      result.dailyTimeStats['2026-12-07']?.categories['Health'],
      equals(60),
    );
  });

  testWidgets('TrackDashboardScreen renders summed habit progress and tabs',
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

    expect(find.text('Track & Consistency'), findsOneWidget);
    expect(find.text('Completed'), findsWidgets);
    expect(find.text('Pending'), findsOneWidget);
    expect(find.text('Streak'), findsOneWidget);
    expect(find.text('ALL TODAY'), findsOneWidget);
    expect(find.text('ATTENDANCE'), findsOneWidget);
    expect(find.text('HABITS'), findsOneWidget);

    // Summed entries: 10 + 15 = 25 / 30 minutes (83%)
    expect(find.text('Progress: 25 / 30 minutes'), findsOneWidget);
    expect(find.text('83%'), findsOneWidget);

    // Open check-in shows Check Out / Edit button
    expect(find.text('Check Out / Edit'), findsOneWidget);
  });

  testWidgets(
      'CheckInOutDialog dispatches check_in, check_out, and status actions',
      (WidgetTester tester) async {
    String? savedAction;
    TrackAttendanceStatus? savedStatus;

    final pendingOcc = DailyOccurrence(
      id: 'occ1',
      trackerId: '2',
      scheduleId: 's2',
      occurrenceDate: '2026-12-07',
      status: TrackAttendanceStatus.pending,
    );

    final checkedInOcc = DailyOccurrence(
      id: 'occ2',
      trackerId: '2',
      scheduleId: 's2',
      occurrenceDate: '2026-12-07',
      status: TrackAttendanceStatus.present,
      entries: [
        ActivityEntry(
          id: 'e1',
          occurrenceId: 'occ2',
          checkInTime: DateTime(2026, 12, 7, 9, 0),
        ),
      ],
    );

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.darkTheme,
        home: Scaffold(
          body: Builder(
            builder: (context) => Column(
              children: [
                ElevatedButton(
                  onPressed: () {
                    showDialog(
                      context: context,
                      builder: (_) => CheckInOutDialog(
                        occurrence: pendingOcc,
                        onSave: (action, notes, status) {
                          savedAction = action;
                          savedStatus = status;
                        },
                      ),
                    );
                  },
                  child: const Text('Open Pending'),
                ),
                ElevatedButton(
                  onPressed: () {
                    showDialog(
                      context: context,
                      builder: (_) => CheckInOutDialog(
                        occurrence: checkedInOcc,
                        onSave: (action, notes, status) {
                          savedAction = action;
                          savedStatus = status;
                        },
                      ),
                    );
                  },
                  child: const Text('Open CheckedIn'),
                ),
              ],
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Open Pending'));
    await tester.pumpAndSettle();
    expect(find.text('Check In Now'), findsOneWidget);
    await tester.tap(find.text('Check In Now'));
    await tester.pumpAndSettle();
    expect(savedAction, equals('check_in'));

    await tester.tap(find.text('Open CheckedIn'));
    await tester.pumpAndSettle();
    expect(find.text('Check Out Now'), findsOneWidget);
    await tester.tap(find.text('Check Out Now'));
    await tester.pumpAndSettle();
    expect(savedAction, equals('check_out'));

    await tester.tap(find.text('Open CheckedIn'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('LATE'));
    await tester.tap(find.text('Save Status'));
    await tester.pumpAndSettle();
    expect(savedAction, equals('status'));
    expect(savedStatus, equals(TrackAttendanceStatus.late));
  });
}
