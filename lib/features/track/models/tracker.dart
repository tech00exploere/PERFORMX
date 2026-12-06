enum TrackerType { attendance, habit }

enum HabitUnit { minutes, hours, count, quantity }

class RecurringSchedule {
  final String id;
  final String trackerId;
  final List<String> weekdays; // ['mon', 'tue', ...]
  final String startTime; // "09:00"
  final String endTime;   // "10:00"
  final String timezone;

  RecurringSchedule({
    required this.id,
    required this.trackerId,
    required this.weekdays,
    required this.startTime,
    required this.endTime,
    this.timezone = 'UTC',
  });

  factory RecurringSchedule.fromJson(Map<String, dynamic> json) {
    List<String> days = [];
    if (json['weekdays'] is String) {
      days = (json['weekdays'] as String)
          .split(',')
          .map((d) => d.trim().toLowerCase())
          .where((d) => d.isNotEmpty)
          .toList();
    } else if (json['weekdays'] is List) {
      days = List<String>.from(json['weekdays'])
          .map((d) => d.trim().toLowerCase())
          .where((d) => d.isNotEmpty)
          .toList();
    }

    return RecurringSchedule(
      id: json['id']?.toString() ?? '',
      trackerId: json['tracker_id']?.toString() ?? '',
      weekdays: days,
      startTime: json['start_time'] ?? '',
      endTime: json['end_time'] ?? '',
      timezone: json['timezone'] ?? 'UTC',
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'tracker_id': trackerId,
        'weekdays': weekdays.join(','),
        'start_time': startTime,
        'end_time': endTime,
        'timezone': timezone,
      };
}

class Tracker {
  final String id;
  final String name;
  final String category;
  final TrackerType type;
  final HabitUnit habitUnit;
  final double targetQuantity;
  final String iconName;
  final bool isArchived;
  final List<RecurringSchedule> schedules;

  Tracker({
    required this.id,
    required this.name,
    required this.category,
    required this.type,
    this.habitUnit = HabitUnit.count,
    this.targetQuantity = 1.0,
    this.iconName = 'check',
    this.isArchived = false,
    this.schedules = const [],
  });

  factory Tracker.fromJson(Map<String, dynamic> json) {
    final typeStr = json['type']?.toString().toLowerCase() ?? 'attendance';
    final unitStr = json['habit_unit']?.toString().toLowerCase() ?? 'count';

    List<RecurringSchedule> scheds = [];
    if (json['schedules'] is List) {
      scheds = (json['schedules'] as List)
          .map((s) => RecurringSchedule.fromJson(s as Map<String, dynamic>))
          .toList();
    }

    return Tracker(
      id: json['id']?.toString() ?? '',
      name: json['name'] ?? '',
      category: json['category'] ?? 'General',
      type: typeStr == 'habit' ? TrackerType.habit : TrackerType.attendance,
      habitUnit: _parseUnit(unitStr),
      targetQuantity: (json['target_quantity'] as num?)?.toDouble() ?? 1.0,
      iconName: json['icon_name'] ?? 'check',
      isArchived: json['is_archived'] ?? false,
      schedules: scheds,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'category': category,
        'type': type.name,
        'habit_unit': habitUnit.name,
        'target_quantity': targetQuantity,
        'icon_name': iconName,
        'is_archived': isArchived,
        'schedules': schedules.map((s) => s.toJson()).toList(),
      };

  static HabitUnit _parseUnit(String unit) {
    switch (unit) {
      case 'minutes':
        return HabitUnit.minutes;
      case 'hours':
        return HabitUnit.hours;
      case 'quantity':
        return HabitUnit.quantity;
      default:
        return HabitUnit.count;
    }
  }
}
