import 'dart:convert';
import 'package:project_echo/core/app_config.dart';
import 'package:http/http.dart' as http;
import 'package:project_echo/features/knowledge_library/knowledge_model.dart';
import 'package:project_echo/features/ask_echo/question_model.dart';
import 'package:project_echo/features/project_memory/timeline_model.dart';

class ApiService {
  final String baseUrl;

  ApiService({String? baseUrl})
      : baseUrl = (baseUrl ?? AppConfig.baseUrl).replaceFirst(RegExp(r'/+$'), '');

  static const _timeout = Duration(seconds: 30);

  Uri _listUri(String route, String? project) => Uri.parse('$baseUrl/$route/')
      .replace(queryParameters: project == null ? null : {'project': project});

  dynamic _decode(http.Response response) => jsonDecode(utf8.decode(response.bodyBytes));

  /// Health check
  Future<bool> checkHealth() async {
    try {
      final response = await http.get(
        Uri.parse('$baseUrl/health'),
      ).timeout(_timeout);
      return response.statusCode == 200;
    } catch (e) {
      return false;
    }
  }

  /// Knowledge Library - List records
  Future<List<KnowledgeRecord>> listRecords({
    String? project,
  }) async {
    final uri = _listUri('records', project);
    final response = await http.get(uri).timeout(_timeout);

    if (response.statusCode == 200) {
      final List<dynamic> jsonList = _decode(response);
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

    if (response.statusCode == 200 || response.statusCode == 201) {
      return KnowledgeRecord.fromJson(_decode(response));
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
      return AnswerResponse.fromJson(_decode(response));
    } else {
      throw Exception('Failed to get answer: ${response.body}');
    }
  }

  /// Project Memory - List timeline
  Future<List<TimelineEntry>> listTimeline({
    String? project,
  }) async {
    final uri = _listUri('timeline', project);
    final response = await http.get(uri).timeout(_timeout);

    if (response.statusCode == 200) {
      final List<dynamic> jsonList = _decode(response);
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

    if (response.statusCode == 200 || response.statusCode == 201) {
      return TimelineEntry.fromJson(_decode(response));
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

    final extension = sourceType == 'pdf' ? 'pdf' : 'txt';
    final request = http.MultipartRequest('POST', uri);
    request.fields['title'] = title;
    if (project != null) request.fields['project'] = project;
    request.files.add(http.MultipartFile.fromBytes(
      'file', bytes, filename: 'source.$extension',
    ));

    final response = await request.send()
        .then(http.Response.fromStream)
        .timeout(_timeout);
    if (response.statusCode == 200 || response.statusCode == 201) {
      return KnowledgeRecord.fromJson(_decode(response));
    }
    throw Exception('Failed to upload file: ${response.body}');
  }
}
