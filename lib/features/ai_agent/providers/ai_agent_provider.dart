import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../../core/network/api_client.dart';
import '../../../core/services/local_storage_service.dart';
import '../../../data/repositories/performance_repository.dart';
import '../../../shared/providers/performance_provider.dart';
import '../../../shared/repositories/performx_repository.dart';
import '../models/ai_message.dart';
import '../repositories/ai_agent_repository.dart';

final aiAgentRepositoryProvider = Provider<AIAgentRepository>((ref) {
  final apiClient = ref.watch(apiClientProvider);
  return AIAgentRepository(apiClient);
});

class AIAgentState {
  final bool isLoading;
  final bool? isBackendRagReady;
  final Map<String, dynamic>? ragContext;
  final List<AIMessage> messages;
  final List<String> activeSuggestions;
  final String? errorMessage;

  const AIAgentState({
    this.isLoading = false,
    this.isBackendRagReady,
    this.ragContext,
    this.messages = const [],
    this.activeSuggestions = const [
      'How to boost my streak?',
      'Analyze my focus hours',
      'How can I reach my goals faster?',
    ],
    this.errorMessage,
  });

  AIAgentState copyWith({
    bool? isLoading,
    bool? isBackendRagReady,
    Map<String, dynamic>? ragContext,
    bool clearContext = false,
    List<AIMessage>? messages,
    List<String>? activeSuggestions,
    String? errorMessage,
    bool clearError = false,
  }) {
    return AIAgentState(
      isLoading: isLoading ?? this.isLoading,
      isBackendRagReady:
          clearContext ? null : (isBackendRagReady ?? this.isBackendRagReady),
      ragContext: clearContext ? null : (ragContext ?? this.ragContext),
      messages: messages ?? this.messages,
      activeSuggestions: activeSuggestions ?? this.activeSuggestions,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}

class AIAgentNotifier extends Notifier<AIAgentState> {
  late final AIAgentRepository _repository;
  late final LocalStorageService _storage;

  @override
  AIAgentState build() {
    _repository = ref.watch(aiAgentRepositoryProvider);
    _storage = ref.watch(localStorageServiceProvider);
    Future.microtask(() async {
      await loadContextStatus();
      await _loadSavedConversation();
    });
    return const AIAgentState();
  }

  String get _todayDateKey => DateFormat('yyyy-MM-dd').format(DateTime.now());

  Future<void> _loadSavedConversation() async {
    final rawList = await _storage.getTodayAiConversation(_todayDateKey);
    if (rawList.isNotEmpty) {
      final loadedMessages =
          rawList.map((json) => AIMessage.fromJson(json)).toList();
      state = state.copyWith(messages: loadedMessages);
    }
  }

  Future<void> _persistTodayConversation() async {
    final rawList = state.messages.map((m) => m.toJson()).toList();
    await _storage.saveTodayAiConversation(_todayDateKey, rawList);
  }

  Future<void> loadContextStatus() async {
    final summary = await _repository.fetchRAGContextSummary();
    if (summary != null) {
      final ctx = summary['context'];
      state = state.copyWith(
        isBackendRagReady: true,
        ragContext: ctx is Map<String, dynamic> ? ctx : null,
      );
    } else {
      state = state.copyWith(
        isBackendRagReady: false,
        ragContext: null,
      );
    }
  }

  Future<void> sendQuery(String query) async {
    final trimmed = query.trim();
    if (trimmed.isEmpty || state.isLoading) return;

    final userMsg = AIMessage.user(trimmed);
    final updatedMessages = [...state.messages, userMsg];
    state = state.copyWith(
      isLoading: true,
      clearError: true,
      messages: updatedMessages,
    );
    await _persistTodayConversation();

    final perfState = ref.read(performanceProvider);
    final userProfile = ref.read(userProfileProvider);

    // Rich RAG Context Pipeline Snapshot
    final snapshot = {
      'userName': userProfile.name,
      'targetRole': userProfile.targetRole,
      'userBio': userProfile.bio,
      'currentHour': DateTime.now().hour,
      'focusMinutesToday': perfState.todayScore.focusMinutesToday,
      'currentStreakDays': perfState.todayScore.currentStreakDays,
      'attendancePercentage': perfState.todayScore.attendancePercentage,
      'completedGoals': perfState.goals.where((g) => g.isCompleted).length,
      'totalGoals': perfState.goals.length,
      'activeTimerTag': perfState.activeTimerTag,
      'todayReviewNote': perfState.todayReview?['notes'] ?? '',
    };

    try {
      final responseMsg = await _repository.queryAgent(
        trimmed,
        snapshot: snapshot,
      );

      final finalMessages = [...state.messages, responseMsg];
      state = state.copyWith(
        isLoading: false,
        isBackendRagReady: responseMsg.provider != 'offline_fallback',
        messages: finalMessages,
        activeSuggestions: responseMsg.suggestions.isNotEmpty
            ? responseMsg.suggestions
            : state.activeSuggestions,
      );
      await _persistTodayConversation();
    } catch (e) {
      final errorMsg = AIMessage.agent(
        reply:
            'Sorry, I encountered an issue retrieving growth advice. Please try again.',
        isFallback: true,
        provider: 'offline_fallback',
      );
      state = state.copyWith(
        isLoading: false,
        errorMessage: e.toString(),
        messages: [...state.messages, errorMsg],
      );
      await _persistTodayConversation();
    }
  }

  Future<void> clearConversation() async {
    state = AIAgentState(
      isBackendRagReady: state.isBackendRagReady,
      ragContext: state.ragContext,
    );
    await _storage.clearTodayAiConversation();
  }
}

final aiAgentProvider = NotifierProvider<AIAgentNotifier, AIAgentState>(() {
  return AIAgentNotifier();
});
