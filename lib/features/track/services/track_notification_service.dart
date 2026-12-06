import 'package:flutter/foundation.dart';

class TrackNotificationService {
  static final TrackNotificationService _instance =
      TrackNotificationService._internal();

  factory TrackNotificationService() => _instance;

  TrackNotificationService._internal();

  Future<void> initialize() async {
    debugPrint('Track Notification Service initialized.');
  }

  Future<void> scheduleActivityReminder({
    required int id,
    required String title,
    required String body,
    required String timeStr, // "08:30"
  }) async {
    debugPrint('Scheduled reminder #$id for $title at $timeStr: $body');
  }

  Future<void> cancelReminder(int id) async {
    debugPrint('Cancelled reminder #$id');
  }
}
