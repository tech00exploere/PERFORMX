import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/network/api_client.dart';
import '../../../shared/providers/performance_provider.dart';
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

  @override
  AIAgentState build() {
    _repository = ref.watch(aiAgentRepositoryProvider);
    Future.microtask(loadContextStatus);
    return const AIAgentState();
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
    state = state.copyWith(
      isLoading: true,
      clearError: true,
      messages: [...state.messages, userMsg],
    );

    final perfState = ref.read(performanceProvider);
    final snapshot = {
      'currentHour': DateTime.now().hour,
      'focusMinutesToday': perfState.todayScore.focusMinutesToday,
      'currentStreakDays': perfState.todayScore.currentStreakDays,
      'completedGoals': perfState.goals.where((g) => g.isCompleted).length,
      'totalGoals': perfState.goals.length,
      'activeTimerTag': perfState.activeTimerTag,
    };

    try {
      final responseMsg = await _repository.queryAgent(
        trimmed,
        snapshot: snapshot,
      );
      state = state.copyWith(
        isLoading: false,
        isBackendRagReady: responseMsg.provider != 'offline_fallback',
        messages: [...state.messages, responseMsg],
        activeSuggestions: responseMsg.suggestions.isNotEmpty
            ? responseMsg.suggestions
            : state.activeSuggestions,
      );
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
    }
  }

  void clearConversation() {
    state = AIAgentState(
      isBackendRagReady: state.isBackendRagReady,
      ragContext: state.ragContext,
    );
  }
}

final aiAgentProvider = NotifierProvider<AIAgentNotifier, AIAgentState>(() {
  return AIAgentNotifier();
});
