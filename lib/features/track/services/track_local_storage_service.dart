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
      return decoded.cast<Map<String, dynamic>>();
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
      return decoded.cast<Map<String, dynamic>>();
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
