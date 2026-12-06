enum AttendanceStatus { present, absent, excused, upcoming }

class AttendanceCategory {
  final String id;
  final String name;
  final int attendedDays;
  final int totalScheduledDays;
  final String iconName;

  AttendanceCategory({
    required this.id,
    required this.name,
    required this.attendedDays,
    required this.totalScheduledDays,
    required this.iconName,
  });

  double get percentage => totalScheduledDays == 0
      ? 0.0
      : (attendedDays / totalScheduledDays * 100).clamp(0.0, 100.0);
}

class DailyAttendanceLog {
  final DateTime date;
  final String categoryId;
  final AttendanceStatus status;

  DailyAttendanceLog({
    required this.date,
    required this.categoryId,
    required this.status,
  });
}
