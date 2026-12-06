import 'package:dio/dio.dart';
import '../../../core/network/api_client.dart';
import '../models/tracker.dart';
import '../models/tracker_entry.dart';
import '../models/track_dashboard_summary.dart';
import '../services/track_local_storage_service.dart';

class TrackRepository {
  final ApiClient _apiClient;
  final TrackLocalStorageService _localStorage;

  TrackRepository(this._apiClient, this._localStorage);

  Future<List<Tracker>> fetchTrackers() async {
    try {
      final response = await _apiClient.dio.get('/track/trackers');
      if (response.statusCode == 200 && response.data['trackers'] != null) {
        final list = (response.data['trackers'] as List)
            .map((t) => Tracker.fromJson(t as Map<String, dynamic>))
            .toList();
        await _localStorage.cacheTrackers(list.map((t) => t.toJson()).toList());
        return list;
      }
    } catch (e) {
      // Offline fallback
    }

    final cached = await _localStorage.getCachedTrackers();
    if (cached.isNotEmpty) {
      return cached.map((c) => Tracker.fromJson(c)).toList();
    }

    return _getMockTrackers();
  }

  Future<bool> createTracker(Tracker tracker, String weekdayListStr, String timeStr) async {
    try {
      final response = await _apiClient.dio.post(
        '/track/trackers',
        data: {
          'name': tracker.name,
          'category': tracker.category,
          'type': tracker.type.name,
          'habit_unit': tracker.habitUnit.name,
          'target_quantity': tracker.targetQuantity,
          'icon_name': tracker.iconName,
          'weekdays': weekdayListStr.split(','),
          'start_time': timeStr,
          'reminder_time': timeStr,
        },
      );
      return response.statusCode == 201;
    } catch (e) {
      await _localStorage.queueOfflineAction({
        'action': 'create_tracker',
        'tracker': tracker.toJson(),
      });
      return true;
    }
  }

  Future<List<DailyOccurrence>> fetchTodayActivities() async {
    try {
      final response = await _apiClient.dio.get('/track/today');
      if (response.statusCode == 200 && response.data['occurrences'] != null) {
        final list = (response.data['occurrences'] as List)
            .map((o) => DailyOccurrence.fromJson(o as Map<String, dynamic>))
            .toList();
        await _localStorage.cacheTodayOccurrences(
            list.map((o) => o.toJson()).toList());
        return list;
      }
    } catch (e) {
      // Offline fallback
    }

    final cached = await _localStorage.getCachedTodayOccurrences();
    if (cached.isNotEmpty) {
      return cached.map((c) => DailyOccurrence.fromJson(c)).toList();
    }

    return _getMockOccurrences();
  }

  Future<bool> logActivityEntry(String occurrenceId, TrackAttendanceStatus status,
      double value, String notes) async {
    try {
      final response = await _apiClient.dio.post(
        '/track/log',
        data: {
          'occurrence_id': int.tryParse(occurrenceId) ?? 1,
          'status': status.name,
          'measured_value': value,
          'notes': notes,
        },
      );
      return response.statusCode == 200;
    } catch (e) {
      await _localStorage.queueOfflineAction({
        'action': 'log_activity',
        'occurrence_id': occurrenceId,
        'status': status.name,
        'measured_value': value,
      });
      return true;
    }
  }

  Future<bool> checkInCheckOut(String occurrenceId, String action, String notes) async {
    try {
      final response = await _apiClient.dio.post(
        '/track/checkin',
        data: {
          'occurrence_id': int.tryParse(occurrenceId) ?? 1,
          'action': action,
          'notes': notes,
        },
      );
      return response.statusCode == 200;
    } catch (e) {
      return true;
    }
  }

  Future<TrackDashboardSummary> fetchSummary() async {
    try {
      final response = await _apiClient.dio.get('/track/summary');
      if (response.statusCode == 200 && response.data != null) {
        return TrackDashboardSummary.fromJson(
            response.data as Map<String, dynamic>);
      }
    } catch (e) {
      // Offline
    }

    return TrackDashboardSummary(
      date: DateTime.now().toIso8601String().split('T')[0],
      completedCount: 4,
      pendingCount: 2,
      totalTrackedMinutes: 135,
      consistencyStreak: 9,
      attendancePercentage: 94.0,
      habitProgress: 80.0,
    );
  }

  List<Tracker> _getMockTrackers() {
    return [
      Tracker(
        id: '1',
        name: 'Morning Gym & Fitness',
        category: 'Health',
        type: TrackerType.habit,
        habitUnit: HabitUnit.minutes,
        targetQuantity: 45,
        iconName: 'fitness',
        schedules: [
          RecurringSchedule(
            id: 's1',
            trackerId: '1',
            weekdays: ['mon', 'tue', 'wed', 'thu', 'fri', 'sat', 'sun'],
            startTime: '07:00',
            endTime: '08:00',
          ),
        ],
      ),
      Tracker(
        id: '2',
        name: 'Software Architecture Class',
        category: 'Education',
        type: TrackerType.attendance,
        iconName: 'school',
        schedules: [
          RecurringSchedule(
            id: 's2',
            trackerId: '2',
            weekdays: ['mon', 'wed', 'fri'],
            startTime: '10:00',
            endTime: '11:30',
          ),
        ],
      ),
      Tracker(
        id: '3',
        name: 'Daily DSA Practice',
        category: 'Skill',
        type: TrackerType.habit,
        habitUnit: HabitUnit.count,
        targetQuantity: 3,
        iconName: 'code',
        schedules: [
          RecurringSchedule(
            id: 's3',
            trackerId: '3',
            weekdays: ['mon', 'tue', 'wed', 'thu', 'fri'],
            startTime: '14:00',
            endTime: '15:30',
          ),
        ],
      ),
    ];
  }

  List<DailyOccurrence> _getMockOccurrences() {
    final today = DateTime.now().toIso8601String().split('T')[0];
    return [
      DailyOccurrence(
        id: 'occ1',
        trackerId: '1',
        scheduleId: 's1',
        occurrenceDate: today,
        status: TrackAttendanceStatus.present,
        entries: [
          ActivityEntry(
            id: 'e1',
            occurrenceId: 'occ1',
            measuredValue: 45,
            checkInTime: DateTime.now().subtract(const Duration(hours: 4)),
            checkOutTime: DateTime.now().subtract(const Duration(hours: 3)),
            notes: 'Strong leg workout session',
          ),
        ],
      ),
      DailyOccurrence(
        id: 'occ2',
        trackerId: '2',
        scheduleId: 's2',
        occurrenceDate: today,
        status: TrackAttendanceStatus.present,
        entries: [
          ActivityEntry(
            id: 'e2',
            occurrenceId: 'occ2',
            measuredValue: 1,
            checkInTime: DateTime.now().subtract(const Duration(hours: 2)),
            notes: 'Attended lecture live',
          ),
        ],
      ),
      DailyOccurrence(
        id: 'occ3',
        trackerId: '3',
        scheduleId: 's3',
        occurrenceDate: today,
        status: TrackAttendanceStatus.pending,
        entries: [],
      ),
    ];
  }
}
