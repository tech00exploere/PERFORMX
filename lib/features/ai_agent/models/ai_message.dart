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

  Map<String, dynamic> toJson() => {
        'id': id,
        'text': text,
        'isUser': isUser,
        'timestamp': timestamp.toIso8601String(),
        'contextSources': contextSources,
        'suggestions': suggestions,
        'isFallback': isFallback,
        'provider': provider,
        'notice': notice,
      };

  factory AIMessage.fromJson(Map<String, dynamic> json) => AIMessage(
        id: json['id']?.toString() ?? '',
        text: json['text']?.toString() ?? '',
        isUser: json['isUser'] == true,
        timestamp: DateTime.tryParse(json['timestamp']?.toString() ?? '') ??
            DateTime.now(),
        contextSources: (json['contextSources'] as List?)
                ?.map((e) => e.toString())
                .toList() ??
            const [],
        suggestions: (json['suggestions'] as List?)
                ?.map((e) => e.toString())
                .toList() ??
            const [],
        isFallback: json['isFallback'] == true,
        provider: json['provider']?.toString() ?? 'gemini',
        notice: json['notice']?.toString() ?? '',
      );
}
