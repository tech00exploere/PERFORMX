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
