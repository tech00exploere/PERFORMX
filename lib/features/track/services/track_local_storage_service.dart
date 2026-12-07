import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';

class TrackLocalStorageService {
  static const String _keyTrackers = 'performx_trackers';
  static const String _keyTodayOccurrences = 'performx_today_occurrences';
  static const String _keyOfflineQueue = 'performx_offline_queue';

  Future<bool> hasCachedTrackers() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.containsKey(_keyTrackers);
  }

  Future<void> cacheTrackers(List<Map<String, dynamic>> trackers) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keyTrackers, jsonEncode(trackers));
  }

  Future<List<Map<String, dynamic>>> getCachedTrackers() async {
    final prefs = await SharedPreferences.getInstance();
    final str = prefs.getString(_keyTrackers);
    if (str != null) {
      final List decoded = jsonDecode(str);
      final filtered = decoded
          .cast<Map<String, dynamic>>()
          .where((t) =>
              t['id'] != '1' &&
              t['id'] != '2' &&
              t['id'] != '3' &&
              t['name'] != 'Morning Gym & Fitness' &&
              t['name'] != 'Software Architecture Class' &&
              t['name'] != 'Daily DSA Practice')
          .toList();
      if (filtered.length != decoded.length) {
        await cacheTrackers(filtered);
      }
      return filtered;
    }
    return [];
  }

  Future<bool> hasCachedTodayOccurrences() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.containsKey(_keyTodayOccurrences);
  }

  Future<void> cacheTodayOccurrences(
      List<Map<String, dynamic>> occurrences) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keyTodayOccurrences, jsonEncode(occurrences));
  }

  Future<List<Map<String, dynamic>>> getCachedTodayOccurrences() async {
    final prefs = await SharedPreferences.getInstance();
    final str = prefs.getString(_keyTodayOccurrences);
    if (str != null) {
      final List decoded = jsonDecode(str);
      final filtered = decoded
          .cast<Map<String, dynamic>>()
          .where((o) =>
              o['id'] != 'occ1' &&
              o['id'] != 'occ2' &&
              o['id'] != 'occ3' &&
              o['tracker_id'] != '1' &&
              o['tracker_id'] != '2' &&
              o['tracker_id'] != '3')
          .toList();
      if (filtered.length != decoded.length) {
        await cacheTodayOccurrences(filtered);
      }
      return filtered;
    }
    return [];
  }

  Future<void> queueOfflineAction(Map<String, dynamic> action) async {
    final queue = await getOfflineQueue();
    queue.add(action);
    await setOfflineQueue(queue);
  }

  Future<void> setOfflineQueue(List<Map<String, dynamic>> queue) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keyOfflineQueue, jsonEncode(queue));
  }

  Future<List<Map<String, dynamic>>> getOfflineQueue() async {
    final prefs = await SharedPreferences.getInstance();
    final str = prefs.getString(_keyOfflineQueue);
    if (str != null) {
      final List decoded = jsonDecode(str);
      return decoded.cast<Map<String, dynamic>>();
    }
    return [];
  }

  Future<void> clearOfflineQueue() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_keyOfflineQueue);
  }

  Future<void> clearAllTrackCache() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_keyTrackers);
    await prefs.remove(_keyTodayOccurrences);
    await prefs.remove(_keyOfflineQueue);
  }
}
