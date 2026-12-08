import 'dart:convert';
import 'dart:typed_data';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:performax/core/network/api_client.dart';
import 'package:performax/features/track/models/tracker.dart';
import 'package:performax/features/track/models/tracker_entry.dart';
import 'package:performax/features/track/repositories/track_repository.dart';
import 'package:performax/features/track/services/track_local_storage_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _StubAdapter implements HttpClientAdapter {
  final Future<ResponseBody> Function(RequestOptions options) handler;
  final List<RequestOptions> recordedRequests = [];

  _StubAdapter(this.handler);

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    recordedRequests.add(options);
    return handler(options);
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  String todayWeekday() {
    const days = ['mon', 'tue', 'wed', 'thu', 'fri', 'sat', 'sun'];
    return days[DateTime.now().weekday - 1];
  }

  test('DailyOccurrence sums multiple entries and tracks open check-in', () {
    final occ = DailyOccurrence(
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
          checkInTime: DateTime(2026, 12, 7, 8, 0),
          checkOutTime: DateTime(2026, 12, 7, 8, 30),
        ),
        ActivityEntry(
          id: 'e2',
          occurrenceId: 'occ1',
          measuredValue: 15,
          checkInTime: DateTime(2026, 12, 7, 9, 0),
        ),
      ],
    );

    expect(occ.totalMeasuredValue, equals(25.0));
    expect(occ.hasOpenCheckIn, isTrue);
  });

  test('TrackRepository persists local create, log, check-in/out, and archive',
      () async {
    final storage = TrackLocalStorageService();
    final repo = TrackRepository(ApiClient(), storage);
    final weekday = todayWeekday();

    final newTracker = Tracker(
      id: 'local_100',
      name: 'Evening Walk',
      category: 'Health',
      type: TrackerType.habit,
      habitUnit: HabitUnit.minutes,
      targetQuantity: 30,
    );

    await repo.createTracker(newTracker, weekday, '18:00', endTimeStr: '18:30');
    final trackers = await repo.fetchTrackers();
    expect(trackers.any((t) => t.id == 'local_100'), isTrue);

    final todayOccs = await repo.fetchTodayActivities();
    final walkOcc =
        todayOccs.firstWhere((o) => o.trackerId == 'local_100');

    await repo.logActivityEntry(
      walkOcc.id,
      TrackAttendanceStatus.present,
      10,
      'First 10m',
    );
    await repo.logActivityEntry(
      walkOcc.id,
      TrackAttendanceStatus.present,
      15,
      'Next 15m',
    );

    final updatedOcc = (await repo.fetchTodayActivities())
        .firstWhere((o) => o.trackerId == 'local_100');
    expect(updatedOcc.totalMeasuredValue, equals(25.0));

    final summary = await repo.fetchSummary();
    expect(summary.completedCount, greaterThanOrEqualTo(1));
    expect(summary.totalTrackedMinutes, greaterThanOrEqualTo(25));

    await repo.archiveTracker('local_100');
    final afterArchive = await repo.fetchTrackers();
    expect(afterArchive.any((t) => t.id == 'local_100'), isFalse);
  });

  test('TrackRepository enforces check-in/out rules locally', () async {
    final repo = TrackRepository(ApiClient(), TrackLocalStorageService());
    final weekday = todayWeekday();
    await repo.createTracker(
      Tracker(
        id: 'local_checkin_1',
        name: 'Morning Class',
        category: 'Study',
        type: TrackerType.attendance,
        habitUnit: HabitUnit.minutes,
        targetQuantity: 1,
      ),
      weekday,
      '09:00',
      endTimeStr: '10:00',
    );

    final todayOccs = await repo.fetchTodayActivities();
    final pendingOcc = todayOccs.firstWhere(
      (o) => o.status == TrackAttendanceStatus.pending,
    );

    await expectLater(
      () => repo.checkInCheckOut(pendingOcc.id, 'check_out', ''),
      throwsA(isA<TrackApiException>()),
    );

    await repo.checkInCheckOut(pendingOcc.id, 'check_in', 'Started');
    final afterIn = (await repo.fetchTodayActivities())
        .firstWhere((o) => o.id == pendingOcc.id);
    expect(afterIn.status, TrackAttendanceStatus.present);
    expect(afterIn.hasOpenCheckIn, isTrue);

    await expectLater(
      () => repo.checkInCheckOut(pendingOcc.id, 'check_in', ''),
      throwsA(isA<TrackApiException>()),
    );

    await repo.logActivityEntry(
      pendingOcc.id,
      TrackAttendanceStatus.late,
      0,
      'Marked late',
    );
    await repo.checkInCheckOut(pendingOcc.id, 'check_out', 'Done');
    final afterOut = (await repo.fetchTodayActivities())
        .firstWhere((o) => o.id == pendingOcc.id);
    expect(afterOut.status, TrackAttendanceStatus.late);
    expect(afterOut.hasOpenCheckIn, isFalse);
  });

  test('TrackRepository propagates server HTTP 4xx errors and replays offline queue',
      () async {
    final apiClient = ApiClient();
    apiClient.setAuthToken('jwt-token');
    final storage = TrackLocalStorageService();
    final repo = TrackRepository(apiClient, storage);

    final adapter = _StubAdapter((options) async {
      if (options.path == '/track/log' &&
          (options.data as Map)['occurrence_id'] == 999) {
        return ResponseBody.fromString(
          jsonEncode({'error': 'Occurrence not found'}),
          404,
          headers: {
            Headers.contentTypeHeader: [Headers.jsonContentType],
          },
        );
      }
      if (options.path == '/track/trackers' && options.method == 'POST') {
        return ResponseBody.fromString(
          jsonEncode({'id': 55, 'name': 'Synced Habit', 'type': 'habit'}),
          201,
          headers: {
            Headers.contentTypeHeader: [Headers.jsonContentType],
          },
        );
      }
      if (options.path == '/track/today') {
        return ResponseBody.fromString(
          jsonEncode({
            'date': '2026-12-07',
            'occurrences': [
              {
                'id': 77,
                'tracker_id': 55,
                'schedule_id': 10,
                'occurrence_date': '2026-12-07',
                'status': 'pending',
                'entries': [],
              }
            ],
          }),
          200,
          headers: {
            Headers.contentTypeHeader: [Headers.jsonContentType],
          },
        );
      }
      return ResponseBody.fromString(
        jsonEncode({'message': 'ok'}),
        200,
        headers: {
          Headers.contentTypeHeader: [Headers.jsonContentType],
        },
      );
    });
    apiClient.dio.httpClientAdapter = adapter;

    await expectLater(
      () => repo.logActivityEntry(
        '999',
        TrackAttendanceStatus.present,
        1.0,
        '',
      ),
      throwsA(
        isA<TrackApiException>()
            .having((e) => e.statusCode, 'statusCode', 404),
      ),
    );

    await storage.queueOfflineAction({
      'action': 'create_tracker',
      'local_tracker_id': 'local_99',
      'payload': {'name': 'Synced Habit', 'type': 'habit', 'weekdays': ['mon']},
    });
    await storage.queueOfflineAction({
      'action': 'log_activity',
      'occurrence_id': 'occ_local_99',
      'tracker_id': 'local_99',
      'status': 'present',
      'measured_value': 5.0,
      'notes': 'Offline log',
    });

    await repo.syncOfflineQueue();
    final remaining = await storage.getOfflineQueue();
    expect(remaining, isEmpty);

    final logReq = adapter.recordedRequests.lastWhere(
      (r) => r.path == '/track/log',
    );
    expect((logReq.data as Map)['occurrence_id'], equals(77));
  });
}
