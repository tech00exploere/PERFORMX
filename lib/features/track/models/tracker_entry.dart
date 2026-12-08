enum TrackAttendanceStatus { pending, present, late, absent, excused }

class ActivityEntry {
  final String id;
  final String occurrenceId;
  final double measuredValue;
  final DateTime? checkInTime;
  final DateTime? checkOutTime;
  final String notes;

  ActivityEntry({
    required this.id,
    required this.occurrenceId,
    this.measuredValue = 0.0,
    this.checkInTime,
    this.checkOutTime,
    this.notes = '',
  });

  factory ActivityEntry.fromJson(Map<String, dynamic> json) {
    return ActivityEntry(
      id: json['id']?.toString() ?? '',
      occurrenceId: json['occurrence_id']?.toString() ?? '',
      measuredValue: (json['measured_value'] as num?)?.toDouble() ?? 0.0,
      checkInTime: json['check_in_time'] != null
          ? DateTime.tryParse(json['check_in_time'])
          : null,
      checkOutTime: json['check_out_time'] != null
          ? DateTime.tryParse(json['check_out_time'])
          : null,
      notes: json['notes'] ?? '',
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'occurrence_id': occurrenceId,
        'measured_value': measuredValue,
        'check_in_time': checkInTime?.toIso8601String(),
        'check_out_time': checkOutTime?.toIso8601String(),
        'notes': notes,
      };

  ActivityEntry copyWith({
    String? id,
    String? occurrenceId,
    double? measuredValue,
    DateTime? checkInTime,
    DateTime? checkOutTime,
    String? notes,
  }) {
    return ActivityEntry(
      id: id ?? this.id,
      occurrenceId: occurrenceId ?? this.occurrenceId,
      measuredValue: measuredValue ?? this.measuredValue,
      checkInTime: checkInTime ?? this.checkInTime,
      checkOutTime: checkOutTime ?? this.checkOutTime,
      notes: notes ?? this.notes,
    );
  }
}

class DailyOccurrence {
  final String id;
  final String trackerId;
  final String scheduleId;
  final String occurrenceDate; // YYYY-MM-DD
  final TrackAttendanceStatus status;
  final List<ActivityEntry> entries;

  DailyOccurrence({
    required this.id,
    required this.trackerId,
    required this.scheduleId,
    required this.occurrenceDate,
    required this.status,
    this.entries = const [],
  });

  double get totalMeasuredValue =>
      entries.fold(0.0, (sum, entry) => sum + entry.measuredValue);

  bool get hasOpenCheckIn =>
      entries.any((e) => e.checkInTime != null && e.checkOutTime == null);

  DailyOccurrence copyWith({
    String? id,
    String? trackerId,
    String? scheduleId,
    String? occurrenceDate,
    TrackAttendanceStatus? status,
    List<ActivityEntry>? entries,
  }) {
    return DailyOccurrence(
      id: id ?? this.id,
      trackerId: trackerId ?? this.trackerId,
      scheduleId: scheduleId ?? this.scheduleId,
      occurrenceDate: occurrenceDate ?? this.occurrenceDate,
      status: status ?? this.status,
      entries: entries ?? this.entries,
    );
  }

  factory DailyOccurrence.fromJson(Map<String, dynamic> json) {
    List<ActivityEntry> logs = [];
    if (json['entries'] is List) {
      logs = (json['entries'] as List)
          .map((e) => ActivityEntry.fromJson(e as Map<String, dynamic>))
          .toList();
    }

    return DailyOccurrence(
      id: json['id']?.toString() ?? '',
      trackerId: json['tracker_id']?.toString() ?? '',
      scheduleId: json['schedule_id']?.toString() ?? '',
      occurrenceDate: json['occurrence_date'] ?? '',
      status: _parseStatus(json['status']?.toString()),
      entries: logs,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'tracker_id': trackerId,
        'schedule_id': scheduleId,
        'occurrence_date': occurrenceDate,
        'status': status.name,
        'entries': entries.map((e) => e.toJson()).toList(),
      };

  static TrackAttendanceStatus _parseStatus(String? status) {
    switch (status?.toLowerCase()) {
      case 'present':
        return TrackAttendanceStatus.present;
      case 'late':
        return TrackAttendanceStatus.late;
      case 'absent':
        return TrackAttendanceStatus.absent;
      case 'excused':
        return TrackAttendanceStatus.excused;
      default:
        return TrackAttendanceStatus.pending;
    }
  }
}

class DailyTimeStat {
  final int totalMinutes;
  final Map<String, int> categories;

  const DailyTimeStat({
    this.totalMinutes = 0,
    this.categories = const {},
  });

  factory DailyTimeStat.fromJson(Map<String, dynamic> json) {
    final catMap = <String, int>{};
    if (json['categories'] is Map) {
      (json['categories'] as Map).forEach((key, val) {
        catMap[key.toString()] = (val as num?)?.toInt() ?? 0;
      });
    }
    return DailyTimeStat(
      totalMinutes: (json['total_minutes'] as num?)?.toInt() ?? 0,
      categories: catMap,
    );
  }
}

class TrackHistorySummary {
  final int totalOccurrences;
  final int presentCount;
  final int lateCount;
  final int absentCount;
  final int excusedCount;
  final int pendingCount;

  const TrackHistorySummary({
    this.totalOccurrences = 0,
    this.presentCount = 0,
    this.lateCount = 0,
    this.absentCount = 0,
    this.excusedCount = 0,
    this.pendingCount = 0,
  });

  factory TrackHistorySummary.fromJson(Map<String, dynamic> json) {
    return TrackHistorySummary(
      totalOccurrences: json['total_occurrences'] ?? 0,
      presentCount: json['present_count'] ?? 0,
      lateCount: json['late_count'] ?? 0,
      absentCount: json['absent_count'] ?? 0,
      excusedCount: json['excused_count'] ?? 0,
      pendingCount: json['pending_count'] ?? 0,
    );
  }

  factory TrackHistorySummary.fromOccurrences(List<DailyOccurrence> list) {
    int present = 0;
    int late = 0;
    int absent = 0;
    int excused = 0;
    int pending = 0;
    for (final occ in list) {
      switch (occ.status) {
        case TrackAttendanceStatus.present:
          present++;
        case TrackAttendanceStatus.late:
          late++;
        case TrackAttendanceStatus.absent:
          absent++;
        case TrackAttendanceStatus.excused:
          excused++;
        case TrackAttendanceStatus.pending:
          pending++;
      }
    }
    return TrackHistorySummary(
      totalOccurrences: list.length,
      presentCount: present,
      lateCount: late,
      absentCount: absent,
      excusedCount: excused,
      pendingCount: pending,
    );
  }
}

class TrackHistoryResult {
  final String month;
  final List<DailyOccurrence> occurrences;
  final Map<String, DailyTimeStat> dailyTimeStats;
  final TrackHistorySummary summary;

  const TrackHistoryResult({
    required this.month,
    required this.occurrences,
    this.dailyTimeStats = const {},
    required this.summary,
  });

  factory TrackHistoryResult.fromJson(Map<String, dynamic> json) {
    final rawOccs = json['occurrences'] as List? ?? const [];
    final occurrences = rawOccs
        .map((o) => DailyOccurrence.fromJson(o as Map<String, dynamic>))
        .toList();

    final timeStatsMap = <String, DailyTimeStat>{};
    if (json['daily_time_stats'] is Map) {
      (json['daily_time_stats'] as Map).forEach((key, val) {
        if (val is Map<String, dynamic>) {
          timeStatsMap[key.toString()] = DailyTimeStat.fromJson(val);
        }
      });
    }

    final summaryJson = json['summary'];
    final summary = summaryJson is Map<String, dynamic>
        ? TrackHistorySummary.fromJson(summaryJson)
        : TrackHistorySummary.fromOccurrences(occurrences);

    return TrackHistoryResult(
      month: json['month']?.toString() ?? '',
      occurrences: occurrences,
      dailyTimeStats: timeStatsMap,
      summary: summary,
    );
  }
}
