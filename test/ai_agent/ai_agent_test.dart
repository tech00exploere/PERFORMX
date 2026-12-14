import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:performax/core/network/api_client.dart';
import 'package:performax/core/network/api_endpoints.dart';
import 'package:performax/core/theme/app_theme.dart';
import 'package:performax/features/ai_agent/models/ai_message.dart';
import 'package:performax/features/ai_agent/repositories/ai_agent_repository.dart';
import 'package:performax/features/ai_agent/screens/ai_coach_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _StubAdapter implements HttpClientAdapter {
  final Future<ResponseBody> Function(RequestOptions options) handler;
  final List<RequestOptions> recordedRequests = [];

  _StubAdapter(this.handler);

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    recordedRequests.add(options);
    return handler(options);
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('AI Agent RAG Unit Tests', () {
    test('AIMessage constructors set correct attributes', () {
      final userMsg = AIMessage.user('How to improve my focus?');
      expect(userMsg.isUser, isTrue);
      expect(userMsg.text, equals('How to improve my focus?'));

      final agentMsg = AIMessage.agent(
        reply: 'Use Pomodoro technique.',
        contextSources: ['Focus Analytics'],
        suggestions: ['Start a 25-min session'],
        isFallback: false,
        provider: 'gemini-2.5-flash',
        notice: 'Live AI response generated via Google Gemini',
      );
      expect(agentMsg.isUser, isFalse);
      expect(agentMsg.text, contains('Pomodoro'));
      expect(agentMsg.contextSources, contains('Focus Analytics'));
      expect(agentMsg.isFallback, isFalse);
      expect(agentMsg.provider, equals('gemini-2.5-flash'));
    });

    test('Local RAG Fallback handles streak queries when backend is unreachable', () async {
      final apiClient = ApiClient();
      apiClient.dio.httpClientAdapter = _StubAdapter((options) async {
        throw DioException.connectionError(
          requestOptions: options,
          reason: 'Connection refused',
        );
      });
      final repo = AIAgentRepository(apiClient);
      final msg = await repo.queryAgent(
        'How can I boost my streak?',
        snapshot: {'currentStreakDays': 4},
      );

      expect(msg.isUser, isFalse);
      expect(msg.text, contains('Consistency'));
      expect(msg.text, contains('4-day streak'));
      expect(msg.contextSources, isNotEmpty);
      expect(msg.suggestions, isNotEmpty);
      expect(msg.isFallback, isTrue);
      expect(msg.notice, contains('coaching rules'));
    });

    test('Local RAG Fallback handles focus queries', () async {
      final apiClient = ApiClient();
      apiClient.dio.httpClientAdapter = _StubAdapter((options) async {
        throw DioException.connectionError(
          requestOptions: options,
          reason: 'Connection refused',
        );
      });
      final repo = AIAgentRepository(apiClient);
      final msg = await repo.queryAgent('Analyze my focus hours');

      expect(msg.isUser, isFalse);
      expect(msg.text, contains('Focus'));
      expect(msg.suggestions, contains('How to increase my streak?'));
      expect(msg.isFallback, isTrue);
    });

    test('Online RAG queries backend /ai/agent and /ai/context without auth',
        () async {
      final apiClient = ApiClient();
      final adapter = _StubAdapter((options) async {
        expect(options.queryParameters.containsKey('tz_offset_minutes'), isTrue);
        if (options.path == ApiEndpoints.aiAgent) {
          final body = options.data as Map<String, dynamic>;
          expect(body['query'], equals('How am I doing?'));
          return ResponseBody.fromString(
            jsonEncode({
              'reply': 'You have 2 active goals and a 4-day streak!',
              'context_sources': ['Active Goals', 'Track Consistency'],
              'suggestions': ['Keep going'],
              'is_fallback': false,
              'provider': 'gemini-2.5-flash',
              'notice': 'Live AI response generated via Google Gemini',
            }),
            200,
            headers: {
              Headers.contentTypeHeader: [Headers.jsonContentType],
            },
          );
        }
        return ResponseBody.fromString(
          jsonEncode({
            'context': {
              'active_goals_count': 2,
              'consistency_streak': 4,
            },
            'sources': ['Active Goals'],
          }),
          200,
          headers: {
            Headers.contentTypeHeader: [Headers.jsonContentType],
          },
        );
      });
      apiClient.dio.httpClientAdapter = adapter;

      final repo = AIAgentRepository(apiClient);
      final msg = await repo.queryAgent('How am I doing?');
      expect(msg.isFallback, isFalse);
      expect(msg.provider, equals('gemini-2.5-flash'));
      expect(msg.text, contains('4-day streak'));

      final ctx = await repo.fetchRAGContextSummary();
      expect(ctx?['context']['consistency_streak'], equals(4));
    });

    test('Unreachable backend falls back locally with descriptive notice',
        () async {
      final apiClient = ApiClient();
      apiClient.setAuthToken('jwt-token');
      apiClient.dio.httpClientAdapter = _StubAdapter((options) async {
        throw DioException.connectionError(
          requestOptions: options,
          reason: 'Connection refused',
        );
      });

      final repo = AIAgentRepository(apiClient);
      final msg = await repo.queryAgent('Analyze my goals');
      expect(msg.isFallback, isTrue);
      expect(msg.provider, equals('offline_fallback'));
      expect(msg.notice, contains('Cannot reach PERFORMX backend'));
    });
  });

  group('AICoachScreen Widget Tests', () {
    testWidgets('Shows OFFLINE status when backend is unreachable and sends query',
        (WidgetTester tester) async {
      final apiClient = ApiClient();
      apiClient.dio.httpClientAdapter = _StubAdapter((options) async {
        throw DioException.connectionError(
          requestOptions: options,
          reason: 'Connection refused',
        );
      });

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            apiClientProvider.overrideWithValue(apiClient),
          ],
          child: MaterialApp(
            theme: AppTheme.darkTheme,
            home: const AICoachScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('OFFLINE'), findsOneWidget);
      expect(find.text('LIVE AI'), findsNothing);

      await tester.enterText(
        find.byType(TextField),
        'How to boost my streak?',
      );
      await tester.tap(find.byIcon(Icons.send_rounded));
      await tester.pumpAndSettle();

      expect(find.text('How to boost my streak?'), findsOneWidget);
      expect(
        find.textContaining('Consistency & Streak Plan'),
        findsOneWidget,
      );
      expect(find.text('Track Consistency'), findsOneWidget);
    });
  });
}
