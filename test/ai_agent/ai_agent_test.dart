import 'package:flutter_test/flutter_test.dart';
import 'package:performax/features/ai_agent/models/ai_message.dart';
import 'package:performax/features/ai_agent/repositories/ai_agent_repository.dart';
import 'package:performax/core/network/api_client.dart';

void main() {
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
        provider: 'gemini-3.8-flash',
        notice: 'Live AI response generated via Google Gemini',
      );
      expect(agentMsg.isUser, isFalse);
      expect(agentMsg.text, contains('Pomodoro'));
      expect(agentMsg.contextSources, contains('Focus Analytics'));
      expect(agentMsg.isFallback, isFalse);
      expect(agentMsg.provider, equals('gemini-3.8-flash'));
    });

    test('Local RAG Fallback handles streak queries', () async {
      final repo = AIAgentRepository(ApiClient());
      final msg = await repo.queryAgent('How can I boost my streak?');

      expect(msg.isUser, isFalse);
      expect(msg.text, contains('Consistency'));
      expect(msg.contextSources, isNotEmpty);
      expect(msg.suggestions, isNotEmpty);
      expect(msg.isFallback, isTrue);
    });

    test('Local RAG Fallback handles focus queries', () async {
      final repo = AIAgentRepository(ApiClient());
      final msg = await repo.queryAgent('Analyze my focus hours');

      expect(msg.isUser, isFalse);
      expect(msg.text, contains('Focus'));
      expect(msg.suggestions, contains('How to increase my streak?'));
      expect(msg.isFallback, isTrue);
    });
  });
}
