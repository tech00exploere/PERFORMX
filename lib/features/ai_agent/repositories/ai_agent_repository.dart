import '../../../core/network/api_client.dart';
import '../../../core/network/api_endpoints.dart';
import '../models/ai_message.dart';

class AIAgentRepository {
  final ApiClient _apiClient;

  AIAgentRepository(this._apiClient);

  Future<AIMessage> queryAgent(String query) async {
    if (_apiClient.hasAuthToken) {
      try {
        final response = await _apiClient.dio.post(
          ApiEndpoints.aiAgent,
          queryParameters: {
            'tz_offset_minutes': DateTime.now().timeZoneOffset.inMinutes,
          },
          data: {
            'query': query,
            'user_timezone': DateTime.now().timeZoneName,
          },
        );

        if (response.statusCode == 200 && response.data != null) {
          final data = response.data as Map<String, dynamic>;
          final reply = data['reply']?.toString() ?? 'Growth recommendation ready.';
          final sources = (data['context_sources'] as List?)
                  ?.map((e) => e.toString())
                  .toList() ??
              [];
          final suggestions = (data['suggestions'] as List?)
                  ?.map((e) => e.toString())
                  .toList() ??
              [];
          final isFallback = data['is_fallback'] == true;
          final provider = data['provider']?.toString() ?? 'gemini';
          final notice = data['notice']?.toString() ?? '';

          return AIMessage.agent(
            reply: reply,
            contextSources: sources,
            suggestions: suggestions,
            isFallback: isFallback,
            provider: provider,
            notice: notice,
          );
        }
      } catch (e) {
        // Fallback to local RAG logic
      }
    }

    return _generateLocalRAGResponse(query);
  }

  Future<Map<String, dynamic>?> fetchRAGContextSummary() async {
    if (_apiClient.hasAuthToken) {
      try {
        final response = await _apiClient.dio.get(
          ApiEndpoints.aiContext,
          queryParameters: {
            'tz_offset_minutes': DateTime.now().timeZoneOffset.inMinutes,
          },
        );
        if (response.statusCode == 200 && response.data != null) {
          return response.data as Map<String, dynamic>;
        }
      } catch (e) {
        // Fallback
      }
    }
    return null;
  }

  AIMessage _generateLocalRAGResponse(String query) {
    final q = query.toLowerCase();
    List<String> sources = ['Active Goals', 'Focus Analytics', 'Track Consistency'];

    if (q.contains('streak') || q.contains('consistency')) {
      return AIMessage.agent(
        reply:
            '🔥 **Consistency & Streak Growth Plan**:\nMaintaining an uninterrupted streak is the fastest path to long-term habit formation.\n\n📌 **Actionable Advice**:\n- Complete today\'s pending track activities before 8:00 PM.\n- If pressed for time, log even 10 minutes of focus to protect your streak.\n- Complete your evening reflection review.',
        contextSources: sources,
        suggestions: [
          'How can I improve my focus time?',
          'What goals should I prioritize?',
          'How to build better morning habits?',
        ],
        isFallback: true,
        provider: 'offline_fallback',
        notice: 'Using basic coaching suggestions (Offline Mode).',
      );
    }

    if (q.contains('focus') || q.contains('time') || q.contains('hours')) {
      return AIMessage.agent(
        reply:
            '⏱️ **Focus Optimization Strategy**:\nTo maximize your daily output:\n\n1. **Deep Work**: Block two 45-minute focus intervals with zero notifications.\n2. **Tag Alignment**: Match your focus timer tag directly with your primary goal.\n3. **Recovery**: Rest 5-10 minutes between focus sessions.',
        contextSources: sources,
        suggestions: [
          'How to increase my streak?',
          'What goals should I prioritize?',
          'How to avoid daily distractions?',
        ],
        isFallback: true,
        provider: 'offline_fallback',
        notice: 'Using basic coaching suggestions (Offline Mode).',
      );
    }

    if (q.contains('goal') || q.contains('target') || q.contains('priority')) {
      return AIMessage.agent(
        reply:
            '🎯 **Goal Execution & Prioritization**:\nBreak large objectives into immediate daily actions.\n\n📌 **Recommended Workflow**:\n- Focus on 1 primary goal each morning.\n- Log progress incrementally after each session.\n- Review completed units every evening.',
        contextSources: sources,
        suggestions: [
          'How to boost my streak?',
          'Analyze my focus hours',
          'How to maintain work-life balance?',
        ],
        isFallback: true,
        provider: 'offline_fallback',
        notice: 'Using basic coaching suggestions (Offline Mode).',
      );
    }

    return AIMessage.agent(
      reply:
          '🚀 **PERFORMX Personal Growth Coach**:\nI am your AI agent for daily productivity, performance analytics, and personal growth.\n\n📌 **How I can help you**:\n- **Goal Alignment**: Prioritize daily tasks to hit monthly targets.\n- **Focus Optimization**: Insights from your focus timer sessions.\n- **Streak Protection**: Actionable tips to keep your consistency high.',
      contextSources: sources,
      suggestions: [
        'How to boost my streak?',
        'Analyze my focus hours',
        'How can I reach my goals faster?',
      ],
      isFallback: true,
      provider: 'offline_fallback',
      notice: 'Using basic coaching suggestions (Offline Mode).',
    );
  }
}
