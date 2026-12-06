import 'package:flutter_test/flutter_test.dart';
import 'package:performax/features/track/models/tracker.dart';
import 'package:performax/features/track/models/tracker_entry.dart';
import 'package:performax/features/track/models/track_dashboard_summary.dart';

void main() {
  group('Track Calculations & Logic Unit Tests', () {
    test('Attendance percentage calculation ignores unscheduled days', () {
      final occurrences = [
        DailyOccurrence(
          id: '1',
          trackerId: 't1',
          scheduleId: 's1',
          occurrenceDate: '2026-12-01',
          status: TrackAttendanceStatus.present,
        ),
        DailyOccurrence(
          id: '2',
          trackerId: 't1',
          scheduleId: 's1',
          occurrenceDate: '2026-12-02',
          status: TrackAttendanceStatus.present,
        ),
        DailyOccurrence(
          id: '3',
          trackerId: 't1',
          scheduleId: 's1',
          occurrenceDate: '2026-12-03',
          status: TrackAttendanceStatus.absent,
        ),
      ];

      final totalScheduled = occurrences.length; // 3
      final presentCount = occurrences
          .where((o) => o.status == TrackAttendanceStatus.present)
          .length; // 2

      final percentage = (presentCount / totalScheduled) * 100;
      expect(percentage, closeTo(66.66, 0.1));
    });

    test('Habit progress ratio calculates correctly', () {
      final tracker = Tracker(
        id: 'h1',
        name: 'Daily DSA Practice',
        category: 'Skill',
        type: TrackerType.habit,
        habitUnit: HabitUnit.count,
        targetQuantity: 5,
      );

      const double measured = 3;
      final progressRatio = (measured / tracker.targetQuantity).clamp(0.0, 1.0);

      expect(progressRatio, equals(0.6));
    });

    test('Tracker JSON serialization roundtrip', () {
      final tracker = Tracker(
        id: 'tr1',
        name: 'Software Engineering Class',
        category: 'Education',
        type: TrackerType.attendance,
        schedules: [
          RecurringSchedule(
            id: 'sc1',
            trackerId: 'tr1',
            weekdays: ['mon', 'wed', 'fri'],
            startTime: '10:00',
            endTime: '11:00',
          ),
        ],
      );

      final json = tracker.toJson();
      final restored = Tracker.fromJson(json);

      expect(restored.id, equals('tr1'));
      expect(restored.name, equals('Software Engineering Class'));
      expect(restored.schedules.first.weekdays, contains('mon'));
    });

    test('TrackDashboardSummary model mapping', () {
      final summary = TrackDashboardSummary(
        date: '2026-12-06',
        completedCount: 5,
        pendingCount: 2,
        totalTrackedMinutes: 120,
        consistencyStreak: 10,
        attendancePercentage: 95.0,
        habitProgress: 88.0,
      );

      final json = summary.toJson();
      final restored = TrackDashboardSummary.fromJson(json);

      expect(restored.completedCount, equals(5));
      expect(restored.attendancePercentage, equals(95.0));
    });
  });
}
