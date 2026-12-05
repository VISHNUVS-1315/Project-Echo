class QuestionRequest {
  final String question;
  final String? project;

  QuestionRequest({
    required this.question,
    this.project,
  });

  Map<String, dynamic> toJson() {
    return {
      'question': question,
      'project': project,
    };
  }
}

class AnswerResponse {
  final String answer;
  final List<dynamic> references;
  final bool searchOnly;
  final bool insufficientEvidence;

  AnswerResponse({
    required this.answer,
    required this.references,
    required this.searchOnly,
    required this.insufficientEvidence,
  });

  factory AnswerResponse.fromJson(Map<String, dynamic> json) {
    return AnswerResponse(
      answer: json['answer'] as String,
      references: json['references'] as List<dynamic>,
      searchOnly: json['search_only'] as bool,
      insufficientEvidence: json['insufficient_evidence'] as bool,
    );
  }
}