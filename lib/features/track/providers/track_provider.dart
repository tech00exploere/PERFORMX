import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/network/api_client.dart';
import '../models/tracker.dart';
import '../models/tracker_entry.dart';
import '../models/track_dashboard_summary.dart';
import '../repositories/track_repository.dart';
import '../services/track_local_storage_service.dart';

final trackLocalStorageProvider = Provider<TrackLocalStorageService>((ref) {
  return TrackLocalStorageService();
});

final trackRepositoryProvider = Provider<TrackRepository>((ref) {
  final apiClient = ApiClient();
  final storage = ref.watch(trackLocalStorageProvider);
  return TrackRepository(apiClient, storage);
});

class TrackState {
  final bool isLoading;
  final List<Tracker> trackers;
  final List<DailyOccurrence> todayOccurrences;
  final TrackDashboardSummary? summary;
  final DateTime selectedDate;

  TrackState({
    this.isLoading = false,
    this.trackers = const [],
    this.todayOccurrences = const [],
    this.summary,
    DateTime? selectedDate,
  }) : selectedDate = selectedDate ?? DateTime.now();

  TrackState copyWith({
    bool? isLoading,
    List<Tracker>? trackers,
    List<DailyOccurrence>? todayOccurrences,
    TrackDashboardSummary? summary,
    DateTime? selectedDate,
  }) {
    return TrackState(
      isLoading: isLoading ?? this.isLoading,
      trackers: trackers ?? this.trackers,
      todayOccurrences: todayOccurrences ?? this.todayOccurrences,
      summary: summary ?? this.summary,
      selectedDate: selectedDate ?? this.selectedDate,
    );
  }
}

class TrackNotifier extends Notifier<TrackState> {
  late final TrackRepository _repository;

  @override
  TrackState build() {
    _repository = ref.watch(trackRepositoryProvider);
    Future.microtask(() => _loadData());
    return TrackState(isLoading: true);
  }

  Future<void> _loadData() async {
    state = state.copyWith(isLoading: true);
    final trackers = await _repository.fetchTrackers();
    final todayOccs = await _repository.fetchTodayActivities();
    final summary = await _repository.fetchSummary();

    state = state.copyWith(
      isLoading: false,
      trackers: trackers,
      todayOccurrences: todayOccs,
      summary: summary,
    );
  }

  Future<void> refresh() async {
    await _loadData();
  }

  Future<void> createTracker(
      Tracker tracker, String weekdaysStr, String timeStr) async {
    await _repository.createTracker(tracker, weekdaysStr, timeStr);
    await refresh();
  }

  Future<void> logOccurrence(String occurrenceId, TrackAttendanceStatus status,
      double value, String notes) async {
    await _repository.logActivityEntry(occurrenceId, status, value, notes);
    await refresh();
  }

  Future<void> checkInOrOut(String occurrenceId, String action, String notes) async {
    await _repository.checkInCheckOut(occurrenceId, action, notes);
    await refresh();
  }

  void updateSelectedDate(DateTime date) {
    state = state.copyWith(selectedDate: date);
  }
}

final trackProvider = NotifierProvider<TrackNotifier, TrackState>(() {
  return TrackNotifier();
});
