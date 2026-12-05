class ForgottenKnowledgeSuggestion {
  final String recordId;
  final String title;
  final String? project;
  final String? dateRecorded;
  final String sourceType;
  final String snippet;
  final String relevanceReason;

  ForgottenKnowledgeSuggestion({
    required this.recordId,
    required this.title,
    this.project,
    this.dateRecorded,
    required this.sourceType,
    required this.snippet,
    required this.relevanceReason,
  });

  factory ForgottenKnowledgeSuggestion.fromJson(Map<String, dynamic> json) {
    return ForgottenKnowledgeSuggestion(
      recordId: json['record_id'] as String,
      title: json['title'] as String,
      project: json['project'] as String?,
      dateRecorded: json['date_recorded'] as String?,
      sourceType: (json['source_type'] as String?) ?? 'note',
      snippet: (json['snippet'] as String?) ?? '',
      relevanceReason: (json['relevance_reason'] as String?) ?? '',
    );
  }
}

class KnowledgeRecord {
  final String id;
  final String title;
  final String content;
  final String sourceType;
  final String? sourcePath;
  final String? filename;
  final String status;
  final String? errorMessage;
  final String? project;
  final String dateAdded;
  final String? dateRecorded;
  final Map<String, dynamic> metadata;
  final List<ForgottenKnowledgeSuggestion> forgottenKnowledge;

  KnowledgeRecord({
    required this.id,
    required this.title,
    required this.content,
    required this.sourceType,
    this.sourcePath,
    this.filename,
    this.status = 'ready',
    this.errorMessage,
    this.project,
    required this.dateAdded,
    this.dateRecorded,
    required this.metadata,
    this.forgottenKnowledge = const [],
  });

  factory KnowledgeRecord.fromJson(Map<String, dynamic> json) {
    final fkRaw = json['forgotten_knowledge'] as List<dynamic>? ?? const [];
    return KnowledgeRecord(
      id: json['id'] as String,
      title: json['title'] as String,
      content: json['content'] as String,
      sourceType: json['source_type'] as String,
      sourcePath: json['source_path'] as String?,
      filename: json['filename'] as String?,
      status: (json['status'] as String?) ?? 'ready',
      errorMessage: json['error_message'] as String?,
      project: json['project'] as String?,
      dateAdded: json['date_added'] as String,
      dateRecorded: json['date_recorded'] as String?,
      metadata: (json['metadata'] as Map<String, dynamic>?) ?? {},
      forgottenKnowledge: fkRaw
          .map((e) => ForgottenKnowledgeSuggestion.fromJson(
              Map<String, dynamic>.from(e as Map)))
          .toList(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'title': title,
      'content': content,
      'source_type': sourceType,
      'source_path': sourcePath,
      'project': project,
      'date_recorded': dateRecorded,
      'metadata': metadata,
    };
  }
}

class ProjectSummary {
  final String name;
  final int recordCount;

  ProjectSummary({required this.name, required this.recordCount});

  factory ProjectSummary.fromJson(Map<String, dynamic> json) {
    return ProjectSummary(
      name: json['name'] as String,
      recordCount: (json['record_count'] as num).toInt(),
    );
  }
}
