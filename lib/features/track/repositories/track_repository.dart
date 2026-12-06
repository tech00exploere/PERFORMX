import 'package:dio/dio.dart';
import 'package:intl/intl.dart';
import '../../../core/network/api_client.dart';
import '../../../core/network/api_endpoints.dart';
import '../models/tracker.dart';
import '../models/tracker_entry.dart';
import '../models/track_dashboard_summary.dart';
import '../services/track_local_storage_service.dart';

class TrackApiException implements Exception {
  final String message;
  final int? statusCode;

  const TrackApiException(this.message, {this.statusCode});

  @override
  String toString() => message;
}

class TrackRepository {
  final ApiClient _apiClient;
  final TrackLocalStorageService _localStorage;

  TrackRepository(this._apiClient, this._localStorage);

  bool get isRemoteEnabled => _apiClient.hasAuthToken;

  Map<String, dynamic> get _tzQueryParams => {
        'tz_offset_minutes': DateTime.now().timeZoneOffset.inMinutes,
      };

  String _todayDateStr() => DateFormat('yyyy-MM-dd').format(DateTime.now());

  String _todayWeekdayShort() {
    const days = ['mon', 'tue', 'wed', 'thu', 'fri', 'sat', 'sun'];
    return days[DateTime.now().weekday - 1];
  }

  bool _isNetworkError(DioException e) {
    return e.response == null &&
        (e.type == DioExceptionType.connectionTimeout ||
            e.type == DioExceptionType.sendTimeout ||
            e.type == DioExceptionType.receiveTimeout ||
            e.type == DioExceptionType.connectionError ||
            e.type == DioExceptionType.unknown);
  }

  String _extractErrorMessage(DioException e, String fallback) {
    final data = e.response?.data;
    if (data is Map<String, dynamic> && data['error'] != null) {
      return data['error'].toString();
    }
    return fallback;
  }

  Future<void> syncOfflineQueue() async {
    if (!isRemoteEnabled) return;

    final queue = await _localStorage.getOfflineQueue();
    if (queue.isEmpty) return;

    final remaining = <Map<String, dynamic>>[];
    final localToRemoteTrackerId = <String, String>{};
    var stoppedOffline = false;

    for (var i = 0; i < queue.length; i++) {
      final item = queue[i];
      if (stoppedOffline) {
        remaining.add(item);
        continue;
      }

      try {
        final action = item['action']?.toString();
        switch (action) {
          case 'create_tracker':
            final payload = Map<String, dynamic>.from(
              item['payload'] as Map<String, dynamic>,
            );
            final res = await _apiClient.dio.post(
              ApiEndpoints.trackTrackers,
              data: payload,
            );
            if (res.statusCode == 201 && res.data is Map<String, dynamic>) {
              final remoteId = res.data['id']?.toString();
              final localId = item['local_tracker_id']?.toString();
              if (remoteId != null && localId != null) {
                localToRemoteTrackerId[localId] = remoteId;
              }
            }

          case 'log_activity':
            final resolvedOccId = await _resolveOccurrenceIdForSync(
              item,
              localToRemoteTrackerId,
            );
            if (resolvedOccId == null) continue;
            await _apiClient.dio.post(
              ApiEndpoints.trackLog,
              data: {
                'occurrence_id': resolvedOccId,
                'status': item['status'] ?? 'present',
                'measured_value': item['measured_value'] ?? 0.0,
                'notes': item['notes'] ?? '',
              },
            );

          case 'check_in_out':
            final resolvedOccId = await _resolveOccurrenceIdForSync(
              item,
              localToRemoteTrackerId,
            );
            if (resolvedOccId == null) continue;
            await _apiClient.dio.post(
              ApiEndpoints.trackCheckin,
              data: {
                'occurrence_id': resolvedOccId,
                'action': item['checkin_action'],
                'notes': item['notes'] ?? '',
              },
            );

          case 'archive_tracker':
            final rawTrackerId = item['tracker_id']?.toString() ?? '';
            final mappedId =
                localToRemoteTrackerId[rawTrackerId] ?? rawTrackerId;
            if (int.tryParse(mappedId) != null) {
              await _apiClient.dio.delete(ApiEndpoints.archiveTracker(mappedId));
            }
        }
      } on DioException catch (e) {
        if (_isNetworkError(e) || e.response?.statusCode == 401) {
          remaining.add(item);
          stoppedOffline = true;
        }
        // Drop unrecoverable 4xx/5xx queued mutations so the queue does not stall forever.
      }
    }

    if (remaining.isEmpty) {
      await _localStorage.clearOfflineQueue();
    } else {
      await _localStorage.setOfflineQueue(remaining);
    }
  }

  Future<int?> _resolveOccurrenceIdForSync(
    Map<String, dynamic> item,
    Map<String, String> localToRemoteTrackerId,
  ) async {
    final rawOccId = item['occurrence_id']?.toString() ?? '';
    final parsed = int.tryParse(rawOccId);
    if (parsed != null && parsed > 0) {
      return parsed;
    }

    final rawTrackerId = item['tracker_id']?.toString() ?? '';
    final targetTrackerId =
        localToRemoteTrackerId[rawTrackerId] ?? rawTrackerId;
    if (targetTrackerId.isEmpty) return null;

    final todayRes = await _apiClient.dio.get(
      ApiEndpoints.trackToday,
      queryParameters: _tzQueryParams,
    );
    if (todayRes.statusCode == 200 &&
        todayRes.data is Map<String, dynamic> &&
        todayRes.data['occurrences'] is List) {
      for (final raw in todayRes.data['occurrences'] as List) {
        if (raw is Map<String, dynamic> &&
            raw['tracker_id']?.toString() == targetTrackerId) {
          return int.tryParse(raw['id']?.toString() ?? '');
        }
      }
    }
    return null;
  }

  Future<List<Tracker>> fetchTrackers() async {
    if (isRemoteEnabled) {
      try {
        await syncOfflineQueue();
        final response = await _apiClient.dio.get(ApiEndpoints.trackTrackers);
        if (response.statusCode == 200 && response.data['trackers'] != null) {
          final list = (response.data['trackers'] as List)
              .map((t) => Tracker.fromJson(t as Map<String, dynamic>))
              .toList();
          await _localStorage
              .cacheTrackers(list.map((t) => t.toJson()).toList());
          return list;
        }
      } on DioException catch (e) {
        if (!_isNetworkError(e)) {
          throw TrackApiException(
            _extractErrorMessage(e, 'Failed to fetch trackers'),
            statusCode: e.response?.statusCode,
          );
        }
      }
    }

    if (await _localStorage.hasCachedTrackers()) {
      final cached = await _localStorage.getCachedTrackers();
      return cached.map((c) => Tracker.fromJson(c)).toList();
    }

    final mocks = _getMockTrackers();
    await _localStorage.cacheTrackers(mocks.map((t) => t.toJson()).toList());
    return mocks;
  }

  Future<bool> createTracker(
    Tracker tracker,
    String weekdayListStr,
    String timeStr, {
    String endTimeStr = '',
    String timezone = 'UTC',
  }) async {
    final weekdays = weekdayListStr
        .split(',')
        .map((d) => d.trim().toLowerCase())
        .where((d) => d.isNotEmpty)
        .toList();

    final payload = {
      'name': tracker.name,
      'category': tracker.category,
      'type': tracker.type.name,
      'habit_unit': tracker.habitUnit.name,
      'target_quantity': tracker.targetQuantity,
      'icon_name': tracker.iconName,
      'weekdays': weekdays,
      'start_time': timeStr,
      if (endTimeStr.isNotEmpty) 'end_time': endTimeStr,
      'timezone': timezone,
      'reminder_time': timeStr,
    };

    if (isRemoteEnabled) {
      try {
        final response = await _apiClient.dio.post(
          ApiEndpoints.trackTrackers,
          data: payload,
        );
        if (response.statusCode == 201) {
          return true;
        }
      } on DioException catch (e) {
        if (!_isNetworkError(e)) {
          throw TrackApiException(
            _extractErrorMessage(e, 'Failed to create tracker'),
            statusCode: e.response?.statusCode,
          );
        }
      }
    }

    await _saveLocalTrackerAndOccurrence(
      tracker,
      weekdays,
      timeStr,
      endTimeStr,
      timezone,
    );
    if (isRemoteEnabled) {
      await _localStorage.queueOfflineAction({
        'action': 'create_tracker',
        'local_tracker_id': tracker.id,
        'payload': payload,
      });
    }
    return true;
  }

  Future<void> _saveLocalTrackerAndOccurrence(
    Tracker tracker,
    List<String> weekdays,
    String startTime,
    String endTime,
    String timezone,
  ) async {
    final currentTrackers = await fetchTrackers();
    final schedule = RecurringSchedule(
      id: 'sched_${tracker.id}',
      trackerId: tracker.id,
      weekdays: weekdays,
      startTime: startTime,
      endTime: endTime,
      timezone: timezone,
    );
    final created = Tracker(
      id: tracker.id,
      name: tracker.name,
      category: tracker.category,
      type: tracker.type,
      habitUnit: tracker.habitUnit,
      targetQuantity: tracker.targetQuantity,
      iconName: tracker.iconName,
      schedules: [schedule],
    );

    final updatedTrackers = [...currentTrackers, created];
    await _localStorage
        .cacheTrackers(updatedTrackers.map((t) => t.toJson()).toList());

    if (weekdays.contains(_todayWeekdayShort())) {
      final currentOccurrences = await _getLocalTodayOccurrences();
      final newOcc = DailyOccurrence(
        id: 'occ_${tracker.id}_${_todayDateStr()}',
        trackerId: tracker.id,
        scheduleId: schedule.id,
        occurrenceDate: _todayDateStr(),
        status: TrackAttendanceStatus.pending,
      );
      await _localStorage.cacheTodayOccurrences(
        [...currentOccurrences, newOcc].map((o) => o.toJson()).toList(),
      );
    }
  }

  Future<void> archiveTracker(String trackerId) async {
    if (isRemoteEnabled) {
      if (int.tryParse(trackerId) != null) {
        try {
          final response = await _apiClient.dio.delete(
            ApiEndpoints.archiveTracker(trackerId),
          );
          if (response.statusCode == 200) {
            return;
          }
        } on DioException catch (e) {
          if (!_isNetworkError(e)) {
            throw TrackApiException(
              _extractErrorMessage(e, 'Failed to archive tracker'),
              statusCode: e.response?.statusCode,
            );
          }
          await _localStorage.queueOfflineAction({
            'action': 'archive_tracker',
            'tracker_id': trackerId,
          });
        }
      } else {
        await _localStorage.queueOfflineAction({
          'action': 'archive_tracker',
          'tracker_id': trackerId,
        });
      }
    }

    final trackers = await fetchTrackers();
    final remainingTrackers =
        trackers.where((t) => t.id != trackerId).toList();
    await _localStorage
        .cacheTrackers(remainingTrackers.map((t) => t.toJson()).toList());

    final occurrences = await _getLocalTodayOccurrences();
    final remainingOccurrences =
        occurrences.where((o) => o.trackerId != trackerId).toList();
    await _localStorage.cacheTodayOccurrences(
      remainingOccurrences.map((o) => o.toJson()).toList(),
    );
  }

  Future<List<DailyOccurrence>> fetchTodayActivities() async {
    if (isRemoteEnabled) {
      try {
        await syncOfflineQueue();
        final response = await _apiClient.dio.get(
          ApiEndpoints.trackToday,
          queryParameters: _tzQueryParams,
        );
        if (response.statusCode == 200 && response.data['occurrences'] != null) {
          final list = (response.data['occurrences'] as List)
              .map((o) => DailyOccurrence.fromJson(o as Map<String, dynamic>))
              .toList();
          await _localStorage
              .cacheTodayOccurrences(list.map((o) => o.toJson()).toList());
          return list;
        }
      } on DioException catch (e) {
        if (!_isNetworkError(e)) {
          throw TrackApiException(
            _extractErrorMessage(e, 'Failed to fetch today activities'),
            statusCode: e.response?.statusCode,
          );
        }
      }
    }

    return _getLocalTodayOccurrences();
  }

  Future<List<DailyOccurrence>> _getLocalTodayOccurrences() async {
    final today = _todayDateStr();
    if (await _localStorage.hasCachedTodayOccurrences()) {
      final cached = await _localStorage.getCachedTodayOccurrences();
      final list = cached.map((c) => DailyOccurrence.fromJson(c)).toList();
      final todays = list.where((o) => o.occurrenceDate == today).toList();
      if (todays.isNotEmpty || list.isEmpty) {
        return todays;
      }
    }

    // Generate today's occurrences locally from cached trackers if a new day started.
    if (await _localStorage.hasCachedTrackers()) {
      final trackers = (await _localStorage.getCachedTrackers())
          .map((t) => Tracker.fromJson(t))
          .toList();
      final weekday = _todayWeekdayShort();
      final generated = <DailyOccurrence>[];
      for (final tracker in trackers) {
        for (final sched in tracker.schedules) {
          if (sched.weekdays.contains(weekday)) {
            generated.add(
              DailyOccurrence(
                id: 'occ_${tracker.id}_$today',
                trackerId: tracker.id,
                scheduleId: sched.id,
                occurrenceDate: today,
                status: TrackAttendanceStatus.pending,
              ),
            );
          }
        }
      }
      await _localStorage
          .cacheTodayOccurrences(generated.map((o) => o.toJson()).toList());
      return generated;
    }

    final mocks = _getMockOccurrences();
    await _localStorage
        .cacheTodayOccurrences(mocks.map((o) => o.toJson()).toList());
    return mocks;
  }

  Future<bool> logActivityEntry(
    String occurrenceId,
    TrackAttendanceStatus status,
    double value,
    String notes,
  ) async {
    final parsedId = int.tryParse(occurrenceId);
    if (isRemoteEnabled && parsedId != null) {
      try {
        final response = await _apiClient.dio.post(
          ApiEndpoints.trackLog,
          data: {
            'occurrence_id': parsedId,
            'status': status.name,
            'measured_value': value,
            'notes': notes,
          },
        );
        if (response.statusCode == 200) {
          return true;
        }
      } on DioException catch (e) {
        if (!_isNetworkError(e)) {
          throw TrackApiException(
            _extractErrorMessage(e, 'Failed to log activity'),
            statusCode: e.response?.statusCode,
          );
        }
      }
    }

    final target = await _updateLocalOccurrenceLog(
      occurrenceId,
      status,
      value,
      notes,
    );
    if (isRemoteEnabled) {
      await _localStorage.queueOfflineAction({
        'action': 'log_activity',
        'occurrence_id': occurrenceId,
        'tracker_id': target?.trackerId ?? '',
        'status': status.name,
        'measured_value': value,
        'notes': notes,
      });
    }
    return true;
  }

  Future<DailyOccurrence?> _updateLocalOccurrenceLog(
    String occurrenceId,
    TrackAttendanceStatus status,
    double value,
    String notes,
  ) async {
    final occurrences = await _getLocalTodayOccurrences();
    DailyOccurrence? matched;
    final updated = occurrences.map((occ) {
      if (occ.id != occurrenceId) return occ;
      final newEntry = ActivityEntry(
        id: 'entry_${DateTime.now().microsecondsSinceEpoch}',
        occurrenceId: occ.id,
        measuredValue: value,
        notes: notes,
      );
      matched = occ.copyWith(
        status: status,
        entries: [...occ.entries, newEntry],
      );
      return matched!;
    }).toList();

    await _localStorage
        .cacheTodayOccurrences(updated.map((o) => o.toJson()).toList());
    return matched;
  }

  Future<bool> checkInCheckOut(
    String occurrenceId,
    String action,
    String notes,
  ) async {
    final parsedId = int.tryParse(occurrenceId);
    if (isRemoteEnabled && parsedId != null) {
      try {
        final response = await _apiClient.dio.post(
          ApiEndpoints.trackCheckin,
          data: {
            'occurrence_id': parsedId,
            'action': action,
            'notes': notes,
          },
        );
        if (response.statusCode == 200) {
          return true;
        }
      } on DioException catch (e) {
        if (!_isNetworkError(e)) {
          throw TrackApiException(
            _extractErrorMessage(e, 'Check-in/out failed'),
            statusCode: e.response?.statusCode,
          );
        }
      }
    }

    final target = await _updateLocalOccurrenceCheckInOut(
      occurrenceId,
      action,
      notes,
    );
    if (isRemoteEnabled) {
      await _localStorage.queueOfflineAction({
        'action': 'check_in_out',
        'occurrence_id': occurrenceId,
        'tracker_id': target?.trackerId ?? '',
        'checkin_action': action,
        'notes': notes,
      });
    }
    return true;
  }

  Future<DailyOccurrence?> _updateLocalOccurrenceCheckInOut(
    String occurrenceId,
    String action,
    String notes,
  ) async {
    if (action != 'check_in' && action != 'check_out') {
      throw const TrackApiException('Invalid action');
    }

    final occurrences = await _getLocalTodayOccurrences();
    final now = DateTime.now();
    DailyOccurrence? matched;

    final updated = occurrences.map((occ) {
      if (occ.id != occurrenceId) return occ;

      if (action == 'check_in') {
        if (occ.hasOpenCheckIn) {
          throw const TrackApiException(
            'Already checked in; please check out first',
            statusCode: 409,
          );
        }
        final entry = ActivityEntry(
          id: 'entry_${now.microsecondsSinceEpoch}',
          occurrenceId: occ.id,
          checkInTime: now,
          notes: notes,
        );
        matched = occ.copyWith(
          status: occ.status == TrackAttendanceStatus.pending
              ? TrackAttendanceStatus.present
              : occ.status,
          entries: [...occ.entries, entry],
        );
        return matched!;
      } else {
        if (!occ.hasOpenCheckIn) {
          throw const TrackApiException(
            'No open check-in found for this activity',
            statusCode: 409,
          );
        }
        final entries = List<ActivityEntry>.from(occ.entries);
        for (var i = entries.length - 1; i >= 0; i--) {
          final e = entries[i];
          if (e.checkInTime != null && e.checkOutTime == null) {
            entries[i] = e.copyWith(
              checkOutTime: now,
              notes: notes.isNotEmpty ? notes : e.notes,
            );
            break;
          }
        }
        matched = occ.copyWith(entries: entries);
        return matched!;
      }
    }).toList();

    await _localStorage
        .cacheTodayOccurrences(updated.map((o) => o.toJson()).toList());
    return matched;
  }

  Future<TrackDashboardSummary> fetchSummary() async {
    if (isRemoteEnabled) {
      try {
        final response = await _apiClient.dio.get(
          ApiEndpoints.trackSummary,
          queryParameters: _tzQueryParams,
        );
        if (response.statusCode == 200 && response.data != null) {
          return TrackDashboardSummary.fromJson(
            response.data as Map<String, dynamic>,
          );
        }
      } on DioException catch (e) {
        if (!_isNetworkError(e)) {
          throw TrackApiException(
            _extractErrorMessage(e, 'Failed to fetch summary'),
            statusCode: e.response?.statusCode,
          );
        }
      }
    }

    return _computeLocalSummary();
  }

  Future<TrackDashboardSummary> _computeLocalSummary() async {
    final trackers = await fetchTrackers();
    final occurrences = await _getLocalTodayOccurrences();
    final trackerById = {for (final t in trackers) t.id: t};

    int completed = 0;
    int pending = 0;
    int totalMinutes = 0;
    int attPresent = 0;
    int attResolved = 0;
    double habitRatioSum = 0.0;
    int habitCount = 0;

    for (final occ in occurrences) {
      if (occ.status == TrackAttendanceStatus.pending) {
        pending++;
      } else if (occ.status != TrackAttendanceStatus.absent) {
        completed++;
      }

      for (final entry in occ.entries) {
        if (entry.checkInTime != null &&
            entry.checkOutTime != null &&
            entry.checkOutTime!.isAfter(entry.checkInTime!)) {
          totalMinutes +=
              entry.checkOutTime!.difference(entry.checkInTime!).inMinutes;
        }
      }

      final tracker = trackerById[occ.trackerId];
      if (tracker == null) continue;

      if (tracker.type == TrackerType.attendance) {
        if (occ.status == TrackAttendanceStatus.present ||
            occ.status == TrackAttendanceStatus.late) {
          attPresent++;
          attResolved++;
        } else if (occ.status == TrackAttendanceStatus.absent) {
          attResolved++;
        }
      } else {
        habitCount++;
        final measured = occ.totalMeasuredValue;
        if (tracker.targetQuantity > 0) {
          habitRatioSum +=
              (measured / tracker.targetQuantity).clamp(0.0, 1.0);
        }
        if (tracker.habitUnit == HabitUnit.minutes) {
          totalMinutes += measured.round();
        } else if (tracker.habitUnit == HabitUnit.hours) {
          totalMinutes += (measured * 60).round();
        }
      }
    }

    return TrackDashboardSummary(
      date: _todayDateStr(),
      completedCount: completed,
      pendingCount: pending,
      totalTrackedMinutes: totalMinutes,
      consistencyStreak: completed > 0 ? 1 : 0,
      attendancePercentage:
          attResolved > 0 ? (attPresent / attResolved) * 100.0 : 0.0,
      habitProgress:
          habitCount > 0 ? (habitRatioSum / habitCount) * 100.0 : 0.0,
    );
  }

  Future<TrackHistoryResult> fetchHistory({
    String? month,
    String? trackerId,
  }) async {
    final targetMonth =
        month ?? DateFormat('yyyy-MM').format(DateTime.now());

    if (isRemoteEnabled) {
      try {
        final query = <String, dynamic>{
          ..._tzQueryParams,
          'month': targetMonth,
        };
        if (trackerId != null && int.tryParse(trackerId) != null) {
          query['tracker_id'] = trackerId;
        }

        final response = await _apiClient.dio.get(
          ApiEndpoints.trackHistory,
          queryParameters: query,
        );
        if (response.statusCode == 200 &&
            response.data is Map<String, dynamic>) {
          return TrackHistoryResult.fromJson(
            response.data as Map<String, dynamic>,
          );
        }
      } on DioException catch (e) {
        if (!_isNetworkError(e)) {
          throw TrackApiException(
            _extractErrorMessage(e, 'Failed to load history'),
            statusCode: e.response?.statusCode,
          );
        }
      }
    }

    final localOccs = await _getLocalTodayOccurrences();
    final filtered = localOccs.where((occ) {
      final matchesMonth = occ.occurrenceDate.startsWith('$targetMonth-');
      final matchesTracker = trackerId == null || occ.trackerId == trackerId;
      return matchesMonth && matchesTracker;
    }).toList();

    return TrackHistoryResult(
      month: targetMonth,
      occurrences: filtered,
      summary: TrackHistorySummary.fromOccurrences(filtered),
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
            weekdays: ['mon', 'tue', 'wed', 'thu', 'fri', 'sat', 'sun'],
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
            weekdays: ['mon', 'tue', 'wed', 'thu', 'fri', 'sat', 'sun'],
            startTime: '14:00',
            endTime: '15:30',
          ),
        ],
      ),
    ];
  }

  List<DailyOccurrence> _getMockOccurrences() {
    final today = _todayDateStr();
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
