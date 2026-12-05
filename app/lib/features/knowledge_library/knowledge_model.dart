class KnowledgeRecord {
  final String id;
  final String title;
  final String content;
  final String sourceType;
  final String? sourcePath;
  final String? project;
  final String dateAdded;
  final String? dateRecorded;
  final Map<String, dynamic> metadata;

  KnowledgeRecord({
    required this.id,
    required this.title,
    required this.content,
    required this.sourceType,
    this.sourcePath,
    this.project,
    required this.dateAdded,
    this.dateRecorded,
    required this.metadata,
  });

  factory KnowledgeRecord.fromJson(Map<String, dynamic> json) {
    return KnowledgeRecord(
      id: json['id'] as String,
      title: json['title'] as String,
      content: json['content'] as String,
      sourceType: json['source_type'] as String,
      sourcePath: json['source_path'] as String?,
      project: json['project'] as String?,
      dateAdded: json['date_added'] as String,
      dateRecorded: json['date_recorded'] as String?,
      metadata: (json['metadata'] as Map<String, dynamic>?) ?? {},
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'title': title,
      'content': content,
      'source_type': sourceType,
      'source_path': sourcePath,
      'project': project,
      'date_added': dateAdded,
      'date_recorded': dateRecorded,
      'metadata': metadata,
    };
  }

  KnowledgeRecord copyWith({
    String? id,
    String? title,
    String? content,
    String? sourceType,
    String? sourcePath,
    String? project,
    String? dateAdded,
    String? dateRecorded,
    Map<String, dynamic>? metadata,
  }) {
    return KnowledgeRecord(
      id: id ?? this.id,
      title: title ?? this.title,
      content: content ?? this.content,
      sourceType: sourceType ?? this.sourceType,
      sourcePath: sourcePath ?? this.sourcePath,
      project: project ?? this.project,
      dateAdded: dateAdded ?? this.dateAdded,
      dateRecorded: dateRecorded ?? this.dateRecorded,
      metadata: metadata ?? this.metadata,
    );
  }
}