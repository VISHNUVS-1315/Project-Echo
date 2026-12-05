class ChatMessage {
  final String role; // 'user' | 'assistant'
  final String content;

  ChatMessage({required this.role, required this.content});

  Map<String, dynamic> toJson() => {
        'role': role,
        'content': content,
      };
}

class QuestionRequest {
  final String question;
  final String? project;
  final List<ChatMessage> history;
  final String? aiProvider;
  final String? sourceType;

  QuestionRequest({
    required this.question,
    this.project,
    this.history = const [],
    this.aiProvider,
    this.sourceType,
  });

  Map<String, dynamic> toJson() {
    return {
      'question': question,
      'project': project,
      if (sourceType != null) 'source_type': sourceType,
      'history': history.map((m) => m.toJson()).toList(),
      if (aiProvider != null && aiProvider != 'auto') 'ai_provider': aiProvider,
    };
  }
}

class AnswerResponse {
  final String answer;
  final List<Map<String, dynamic>> references;
  final bool searchOnly;
  final bool insufficientEvidence;
  final String provider;

  AnswerResponse({
    required this.answer,
    required this.references,
    required this.searchOnly,
    required this.insufficientEvidence,
    this.provider = 'search_only',
  });

  factory AnswerResponse.fromJson(Map<String, dynamic> json) {
    final rawRefs = json['references'] as List<dynamic>? ?? const [];
    return AnswerResponse(
      answer: json['answer'] as String,
      references: rawRefs
          .map((item) => Map<String, dynamic>.from(item as Map))
          .toList(),
      searchOnly: (json['search_only'] as bool?) ?? false,
      insufficientEvidence: (json['insufficient_evidence'] as bool?) ?? false,
      provider: (json['provider'] as String?) ?? 'search_only',
    );
  }
}
