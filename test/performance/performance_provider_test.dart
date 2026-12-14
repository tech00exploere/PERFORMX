import 'dart:convert';
import 'dart:typed_data';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:drift/native.dart';
import 'package:performax/core/network/api_client.dart';
import 'package:performax/core/services/local_storage_service.dart';
import 'package:performax/core/theme/app_theme.dart';
import 'package:performax/data/local/app_database.dart';
import 'package:performax/data/repositories/performance_repository.dart';
import 'package:performax/features/focus_timer/focus_timer_screen.dart';
import 'package:performax/shared/models/goal.dart';
import 'package:performax/shared/providers/performance_provider.dart';
import 'package:performax/shared/repositories/performx_repository.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _StubAdapter implements HttpClientAdapter {
  final Future<ResponseBody> Function(RequestOptions options) handler;
  final List<RequestOptions> requests = [];

  _StubAdapter(this.handler);

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options);
    return handler(options);
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('PerformanceNotifier updates score, goals, focus, and daily review live',
      () async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    final container = ProviderContainer(
      overrides: [
        appDatabaseProvider.overrideWithValue(db),
      ],
    );
    addTearDown(container.dispose);

    await container.read(performanceProvider.notifier).refresh();
    final initial = container.read(performanceProvider);
    final initialGoalCount = initial.goals.length;
    final initialFocusMins = initial.todayScore.focusMinutesToday;

    await container.read(performanceProvider.notifier).addGoal(
          Goal(
            id: 'local_g1',
            title: 'Master Integration Tests',
            category: 'Quality',
            completedUnits: 0,
            totalUnits: 1,
            unitLabel: 'suite',
            deadline: DateTime.now().add(const Duration(days: 7)),
            timeframe: GoalTimeframe.weekly,
          ),
        );

    final afterAdd = container.read(performanceProvider);
    final createdGoal =
        afterAdd.goals.firstWhere((g) => g.title == 'Master Integration Tests');

    await container
        .read(performanceProvider.notifier)
        .incrementGoalProgress(createdGoal.id);

    await container.read(performanceProvider.notifier).logFocusSession(
          tagOrGoal: 'Master Integration Tests',
          durationMinutes: 30,
          type: 'Deep Work',
        );

    await container.read(performanceProvider.notifier).saveDailyReview(
          accomplished: 'Wired real-time updates',
          missed: 'Nothing',
          improvement: 'Add more tests',
          rating: 5,
        );

    final updated = container.read(performanceProvider);
    expect(updated.goals.length, equals(initialGoalCount + 1));
    expect(
      updated.goals.firstWhere((g) => g.id == createdGoal.id).isCompleted,
      isTrue,
    );
    expect(
      updated.goals.firstWhere((g) => g.id == createdGoal.id).timeframe,
      equals(GoalTimeframe.weekly),
    );
    expect(
      updated.todayScore.focusMinutesToday,
      equals(initialFocusMins + 30),
    );
    expect(updated.weeklyTrends.length, equals(7));
    expect(updated.todayReview?['rating'], equals(5));
  });

  test('PerformxRepository propagates 4xx errors and replays offline queue',
      () async {
    final apiClient = ApiClient();
    apiClient.setAuthToken('jwt-token');
    final storage = LocalStorageService();
    final repo = PerformxRepository(apiClient, storage);

    final adapter = _StubAdapter((options) async {
      if (options.path == '/goals' && options.method == 'POST') {
        final data = options.data as Map<String, dynamic>;
        if (data['title'] == 'Bad') {
          return ResponseBody.fromString(
            jsonEncode({'error': 'Invalid goal'}),
            400,
            headers: {
              Headers.contentTypeHeader: [Headers.jsonContentType],
            },
          );
        }
        return ResponseBody.fromString(
          jsonEncode({
            'id': 44,
            'title': data['title'],
            'category': data['category'],
            'completed_units': 0,
            'total_units': data['total_units'],
            'unit_label': data['unit_label'],
            'deadline': data['deadline'],
            'timeframe': data['timeframe'],
            'is_completed': false,
          }),
          201,
          headers: {
            Headers.contentTypeHeader: [Headers.jsonContentType],
          },
        );
      }
      return ResponseBody.fromString(
        jsonEncode({'ok': true}),
        200,
        headers: {
          Headers.contentTypeHeader: [Headers.jsonContentType],
        },
      );
    });
    apiClient.dio.httpClientAdapter = adapter;

    await expectLater(
      () => repo.createGoal(
        Goal(
          id: 'bad',
          title: 'Bad',
          category: 'General',
          completedUnits: 0,
          totalUnits: 1,
          unitLabel: 'tasks',
          deadline: DateTime.now(),
          timeframe: GoalTimeframe.daily,
        ),
      ),
      throwsA(isA<PerformxApiException>().having((e) => e.statusCode, 'code', 400)),
    );

    await storage.queueOfflineAction({
      'action': 'create_goal',
      'local_goal_id': 'local_g9',
      'payload': {
        'title': 'Synced Goal',
        'category': 'Skill',
        'total_units': 3,
        'unit_label': 'modules',
        'deadline': DateTime.now().toUtc().toIso8601String(),
        'timeframe': 'weekly',
      },
    });
    await storage.queueOfflineAction({
      'action': 'increment_goal',
      'goal_id': 'local_g9',
      'increment_by': 1,
    });

    await repo.syncOfflineQueue();
    expect(await storage.getOfflineQueue(), isEmpty);
    expect(
      adapter.requests.any((r) => r.path == '/goals/44/increment'),
      isTrue,
    );
  });

  testWidgets('FocusTimerScreen updates mode duration and resets accurately',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: AppTheme.darkTheme,
          home: const FocusTimerScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('25:00'), findsOneWidget);

    await tester.tap(find.text('Deep Work'));
    await tester.pump();
    expect(find.text('50:00'), findsOneWidget);

    // Reset in Deep Work mode must keep 50:00 (not jump back to 25:00)
    await tester.tap(find.byIcon(Icons.refresh_rounded));
    await tester.pump();
    expect(find.text('50:00'), findsOneWidget);

    await tester.tap(find.text('Break'));
    await tester.pump();
    expect(find.text('05:00'), findsOneWidget);
  });
}
