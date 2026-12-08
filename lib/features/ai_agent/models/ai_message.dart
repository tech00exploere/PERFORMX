class AIMessage {
  final String id;
  final String text;
  final bool isUser;
  final DateTime timestamp;
  final List<String> contextSources;
  final List<String> suggestions;
  final bool isFallback;
  final String provider;
  final String notice;

  AIMessage({
    required this.id,
    required this.text,
    required this.isUser,
    required this.timestamp,
    this.contextSources = const [],
    this.suggestions = const [],
    this.isFallback = false,
    this.provider = 'gemini',
    this.notice = '',
  });

  factory AIMessage.user(String query) => AIMessage(
        id: DateTime.now().microsecondsSinceEpoch.toString(),
        text: query,
        isUser: true,
        timestamp: DateTime.now(),
      );

  factory AIMessage.agent({
    required String reply,
    List<String> contextSources = const [],
    List<String> suggestions = const [],
    bool isFallback = false,
    String provider = 'gemini',
    String notice = '',
  }) =>
      AIMessage(
        id: DateTime.now().microsecondsSinceEpoch.toString(),
        text: reply,
        isUser: false,
        timestamp: DateTime.now(),
        contextSources: contextSources,
        suggestions: suggestions,
        isFallback: isFallback,
        provider: provider,
        notice: notice,
      );
}
