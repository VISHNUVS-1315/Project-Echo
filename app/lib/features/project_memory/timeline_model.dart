import 'dart:convert';

class TimelineEntry {
  final String id;
  final String recordId;
  final String title;
  final String date;
  final String type; // decision, meeting, update
  final String? content;
  final String? project;

  TimelineEntry({
    required this.id,
    required this.recordId,
    required this.title,
    required this.date,
    required this.type,
    required this.content,
    this.project,
  });

  factory TimelineEntry.fromJson(Map<String, dynamic> json) {
    return TimelineEntry(
      id: json['id'] as String,
      recordId: json['record_id'] as String,
      title: json['title'] as String,
      date: json['date'] as String,
      type: json['type'] as String,
      content: json['content'] as String?,
      project: json['project'] as String?,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'record_id': recordId,
      'title': title,
      'date': date,
      'type': type,
      'content': content,
      'project': project,
    };
  }

  TimelineEntry copyWith({
    String? id,
    String? recordId,
    String? title,
    String? date,
    String? type,
    String? content,
    String? project,
  }) {
    return TimelineEntry(
      id: id ?? this.id,
      recordId: recordId ?? this.recordId,
      title: title ?? this.title,
      date: date ?? this.date,
      type: type ?? this.type,
      content: content ?? this.content,
      project: project ?? this.project,
    );
  }
}