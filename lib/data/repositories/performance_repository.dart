import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/services/local_storage_service.dart';
import '../../shared/models/focus_session.dart';
import '../../shared/models/goal.dart';
import '../../shared/models/user_profile.dart';
import '../../shared/repositories/performx_repository.dart';

final performanceRepositoryProvider = Provider<PerformanceRepository>((ref) {
  final storage = ref.watch(localStorageServiceProvider);
  final repo = PerformanceRepository(storage);
  ref.onDispose(repo.dispose);
  return repo;
});

final goalsStreamProvider = StreamProvider<List<Goal>>((ref) {
  final repo = ref.watch(performanceRepositoryProvider);
  return repo.watchGoals();
});

final focusSessionsStreamProvider = StreamProvider<List<FocusSession>>((ref) {
  final repo = ref.watch(performanceRepositoryProvider);
  return repo.watchFocusSessions();
});

final userProfileProvider =
    NotifierProvider<UserProfileNotifier, UserProfile>(UserProfileNotifier.new);

class UserProfileNotifier extends Notifier<UserProfile> {
  late final LocalStorageService _storage;

  @override
  UserProfile build() {
    _storage = ref.watch(localStorageServiceProvider);
    _load();
    return UserProfile.defaultProfile();
  }

  Future<void> _load() async {
    final profile = await _storage.getUserProfile();
    state = profile;
  }

  Future<void> updateProfile({
    String? name,
    String? email,
    String? bio,
    String? avatarUrl,
    String? targetRole,
  }) async {
    final updated = state.copyWith(
      name: name,
      email: email,
      bio: bio,
      avatarUrl: avatarUrl,
      targetRole: targetRole,
    );
    state = updated;
    await _storage.saveUserProfile(updated);
  }
}

class PerformanceRepository {
  final LocalStorageService _storage;
  final _goalsController = StreamController<List<Goal>>.broadcast();
  final _sessionsController =
      StreamController<List<FocusSession>>.broadcast();

  PerformanceRepository(this._storage);

  void dispose() {
    _goalsController.close();
    _sessionsController.close();
  }

  Stream<List<Goal>> watchGoals() {
    return Stream.multi((controller) async {
      controller.add(await getAllGoals());
      final sub = _goalsController.stream.listen(
        controller.add,
        onError: controller.addError,
      );
      controller.onCancel = sub.cancel;
    });
  }

  Stream<List<FocusSession>> watchFocusSessions() {
    return Stream.multi((controller) async {
      controller.add(await getAllFocusSessions());
      final sub = _sessionsController.stream.listen(
        controller.add,
        onError: controller.addError,
      );
      controller.onCancel = sub.cancel;
    });
  }

  Future<List<Goal>> getAllGoals() async {
    return await _storage.getCachedGoals();
  }

  Future<List<FocusSession>> getAllFocusSessions() async {
    final list = await _storage.getCachedFocusSessions();
    list.sort((a, b) => b.completedAt.compareTo(a.completedAt));
    return list;
  }

  Future<int> createGoal({
    required String title,
    required String category,
    required int totalUnits,
    required String unitLabel,
    DateTime? dueDate,
    GoalTimeframe timeframe = GoalTimeframe.monthly,
  }) async {
    final id = DateTime.now().millisecondsSinceEpoch;
    final current = await _storage.getCachedGoals();
    final created = Goal(
      id: id.toString(),
      title: title,
      category: category,
      completedUnits: 0,
      totalUnits: totalUnits,
      unitLabel: unitLabel,
      deadline: dueDate ?? DateTime.now().add(const Duration(days: 30)),
      timeframe: timeframe,
    );
    final updated = [...current, created];
    await _storage.cacheGoals(updated);
    _goalsController.add(updated);
    return id;
  }

  Future<void> incrementGoal(String id, {int incrementBy = 1}) async {
    final current = await _storage.getCachedGoals();
    final updated = current.map((g) {
      if (g.id != id) return g;
      final nextUnits =
          (g.completedUnits + incrementBy).clamp(0, g.totalUnits);
      return g.copyWith(
        completedUnits: nextUnits,
        isCompleted: nextUnits >= g.totalUnits,
      );
    }).toList();
    await _storage.cacheGoals(updated);
    _goalsController.add(updated);
  }

  Future<void> deleteGoal(String id) async {
    final current = await _storage.getCachedGoals();
    final updated = current.where((g) => g.id != id).toList();
    await _storage.cacheGoals(updated);
    _goalsController.add(updated);
  }

  Future<void> logFocusSession({
    required String tag,
    required int durationMinutes,
    String type = 'Pomodoro',
  }) async {
    await _insertFocusSession(
      tag: tag,
      durationMinutes: durationMinutes,
      type: type,
      completedAt: DateTime.now(),
    );
  }

  Future<void> _insertFocusSession({
    required String tag,
    required int durationMinutes,
    required String type,
    required DateTime completedAt,
  }) async {
    final current = await _storage.getCachedFocusSessions();
    final session = FocusSession(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      tagOrGoal: tag,
      durationMinutes: durationMinutes,
      completedAt: completedAt,
      type: type,
    );
    final updated = [session, ...current];
    await _storage.cacheFocusSessions(updated);
    _sessionsController.add(updated);
  }

  Future<void> seedSampleData() async {
    final existingGoals = await getAllGoals();
    if (existingGoals.isNotEmpty) return;

    await createGoal(
      title: 'Complete 50 DSA problems',
      category: 'Coding',
      totalUnits: 50,
      unitLabel: 'problems',
      dueDate: DateTime.now().add(const Duration(days: 18)),
    );
    await createGoal(
      title: 'Learn Flutter & Riverpod',
      category: 'Skill',
      totalUnits: 20,
      unitLabel: 'topics',
      dueDate: DateTime.now().add(const Duration(days: 10)),
    );
    await createGoal(
      title: 'Daily Gym & Fitness',
      category: 'Health',
      totalUnits: 20,
      unitLabel: 'days',
      dueDate: DateTime.now().add(const Duration(days: 5)),
    );

    final now = DateTime.now();
    await _insertFocusSession(
      tag: 'Learning Flutter',
      durationMinutes: 45,
      type: 'Pomodoro',
      completedAt: now.subtract(const Duration(hours: 4)),
    );
    await _insertFocusSession(
      tag: 'DSA Array & Strings',
      durationMinutes: 60,
      type: 'Deep Work',
      completedAt: now.subtract(const Duration(hours: 2)),
    );
    await _insertFocusSession(
      tag: 'REST API Architecture',
      durationMinutes: 50,
      type: 'Deep Work',
      completedAt: now.subtract(const Duration(minutes: 40)),
    );
  }
}
