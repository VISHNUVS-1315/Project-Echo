import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:project_echo/features/knowledge_library/knowledge_model.dart';
import 'package:project_echo/features/ask_echo/question_model.dart';
import 'package:project_echo/features/project_memory/timeline_model.dart';

class ApiService {
  final String baseUrl;

  ApiService({String baseUrl = 'http://10.0.2.2:8000'})
      : baseUrl = baseUrl;

  /// Health check
  Future<bool> checkHealth() async {
    try {
      final response = await http.get(
        Uri.parse('$baseUrl/health'),
      );
      return response.statusCode == 200;
    } catch (e) {
      return false;
    }
  }

  /// Knowledge Library - List records
  Future<List<KnowledgeRecord>> listRecords({
    String? project,
  }) async {
    final uri = Uri.parse('$baseUrl/records/');
    final response = await http.get(uri);

    if (response.statusCode == 200) {
      final List<dynamic> jsonList = jsonDecode(response.body);
      return jsonList.map((json) => KnowledgeRecord.fromJson(json)).toList();
    } else {
      throw Exception('Failed to load records: ${response.statusCode}');
    }
  }

  /// Knowledge Library - Create record
  Future<KnowledgeRecord> createRecord(KnowledgeRecord record) async {
    final uri = Uri.parse('$baseUrl/records/');
    final response = await http.post(
      uri,
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode(record.toJson()),
    );

    if (response.statusCode == 201) {
      return KnowledgeRecord.fromJson(jsonDecode(response.body));
    } else {
      throw Exception('Failed to create record: ${response.body}');
    }
  }

  /// Ask Echo - Ask a question
  Future<AnswerResponse> askQuestion(QuestionRequest request) async {
    final uri = Uri.parse('$baseUrl/questions/');
    final response = await http.post(
      uri,
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode(request.toJson()),
    );

    if (response.statusCode == 200) {
      return AnswerResponse.fromJson(jsonDecode(response.body));
    } else {
      throw Exception('Failed to get answer: ${response.body}');
    }
  }

  /// Project Memory - List timeline
  Future<List<TimelineEntry>> listTimeline({
    String? project,
  }) async {
    final uri = Uri.parse('$baseUrl/timeline/');
    final response = await http.get(uri);

    if (response.statusCode == 200) {
      final List<dynamic> jsonList = jsonDecode(response.body);
      return jsonList.map((json) => TimelineEntry.fromJson(json)).toList();
    } else {
      throw Exception('Failed to load timeline: ${response.statusCode}');
    }
  }

  /// Project Memory - Add timeline entry
  Future<TimelineEntry> addTimelineEntry(TimelineEntry entry) async {
    final uri = Uri.parse('$baseUrl/timeline/');
    final response = await http.post(
      uri,
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode(entry.toJson()),
    );

    if (response.statusCode == 201) {
      return TimelineEntry.fromJson(jsonDecode(response.body));
    } else {
      throw Exception('Failed to add timeline entry: ${response.body}');
    }
  }

  /// Upload file
  Future<KnowledgeRecord> uploadFile({
    required String title,
    required List<int> bytes,
    required String sourceType,
    String? project,
  }) async {
    final uri = Uri.parse('$baseUrl/upload/');

    final String fileString = String.fromCharCodes(bytes);

    final request = http.MultipartRequest('POST', uri);
    request.fields['title'] = title;
    if (project != null) {
      request.fields['project'] = project;
    }
    request.fields['source_type'] = sourceType;

    request.fields['file_content'] = fileString;
    request.fields['filename'] = 'upload${DateTime.now().millisecond}.${sourceType == 'pdf' ? 'pdf' : 'txt'}';

    final response = await request.send();
    final responseStream = await http.Response.fromStream(response);

    if (response.statusCode == 201) {
      return KnowledgeRecord.fromJson(jsonDecode(responseStream.body));
    } else {
      throw Exception('Failed to upload file: ${responseStream.body}');
    }
  }
}