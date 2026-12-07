import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/network/api_client.dart';
import '../models/ai_message.dart';
import '../repositories/ai_agent_repository.dart';

final aiAgentRepositoryProvider = Provider<AIAgentRepository>((ref) {
  final apiClient = ref.watch(apiClientProvider);
  return AIAgentRepository(apiClient);
});

class AIAgentState {
  final bool isLoading;
  final List<AIMessage> messages;
  final List<String> activeSuggestions;
  final String? errorMessage;

  AIAgentState({
    this.isLoading = false,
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
    List<AIMessage>? messages,
    List<String>? activeSuggestions,
    String? errorMessage,
  }) {
    return AIAgentState(
      isLoading: isLoading ?? this.isLoading,
      messages: messages ?? this.messages,
      activeSuggestions: activeSuggestions ?? this.activeSuggestions,
      errorMessage: errorMessage,
    );
  }
}

class AIAgentNotifier extends Notifier<AIAgentState> {
  late final AIAgentRepository _repository;

  @override
  AIAgentState build() {
    _repository = ref.watch(aiAgentRepositoryProvider);
    return AIAgentState(
      messages: [
        AIMessage.agent(
          reply:
              '👋 Hi! I am your **PERFORMX RAG AI Growth Agent**.\nI analyze your real-time goals, focus sessions, attendance, and daily reflections to help you optimize work, stay consistent, and achieve personal growth.\n\nWhat would you like assistance with today?',
          contextSources: ['Goals', 'Focus Analytics', 'Track Records'],
          suggestions: [
            'How to boost my streak?',
            'Analyze my focus hours',
            'How can I reach my goals faster?',
          ],
        ),
      ],
    );
  }

  Future<void> sendQuery(String query) async {
    final trimmed = query.trim();
    if (trimmed.isEmpty) return;

    final userMsg = AIMessage.user(trimmed);
    state = state.copyWith(
      isLoading: true,
      messages: [...state.messages, userMsg],
    );

    try {
      final responseMsg = await _repository.queryAgent(trimmed);
      state = state.copyWith(
        isLoading: false,
        messages: [...state.messages, responseMsg],
        activeSuggestions: responseMsg.suggestions.isNotEmpty
            ? responseMsg.suggestions
            : state.activeSuggestions,
      );
    } catch (e) {
      final errorMsg = AIMessage.agent(
        reply: '⚠️ Sorry, I encountered an issue retrieving growth advice. Please try again.',
      );
      state = state.copyWith(
        isLoading: false,
        messages: [...state.messages, errorMsg],
      );
    }
  }

  void clearConversation() {
    state = build();
  }
}

final aiAgentProvider = NotifierProvider<AIAgentNotifier, AIAgentState>(() {
  return AIAgentNotifier();
});
