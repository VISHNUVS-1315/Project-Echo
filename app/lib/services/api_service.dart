import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';
import 'package:http/http.dart' as http;
import 'package:project_echo/core/app_config.dart';
import 'package:project_echo/features/ask_echo/question_model.dart';
import 'package:project_echo/features/knowledge_library/knowledge_model.dart';
import 'package:project_echo/features/project_memory/timeline_model.dart';

class HealthStatus {
  final bool healthy;
  final bool aiConfigured;
  final String aiProvider;
  final String? aiModel;
  final int recordsCount;

  HealthStatus({
    required this.healthy,
    required this.aiConfigured,
    required this.aiProvider,
    this.aiModel,
    required this.recordsCount,
  });

  factory HealthStatus.offline() => HealthStatus(
        healthy: false,
        aiConfigured: false,
        aiProvider: 'offline',
        recordsCount: 0,
      );
}

class ApiException implements Exception {
  final String message;
  final int? statusCode;

  ApiException(this.message, {this.statusCode});

  @override
  String toString() => message;
}

class ApiService {
  final String? _customBaseUrl;
  final http.Client _client;
  final Duration timeout;

  String get baseUrl =>
      (_customBaseUrl ?? AppConfig.baseUrl).replaceAll(RegExp(r'/+$'), '');

  ApiService({
    String? baseUrl,
    http.Client? client,
    this.timeout = const Duration(seconds: 25),
  })  : _customBaseUrl = baseUrl,
        _client = client ?? http.Client();

  String _extractError(http.Response response, String fallback) {
    try {
      final decoded = jsonDecode(response.body);
      if (decoded is Map && decoded['detail'] != null) {
        return decoded['detail'].toString();
      }
    } catch (_) {}
    return '$fallback (HTTP ${response.statusCode})';
  }

  Future<HealthStatus> checkHealthStatus() async {
    try {
      final response = await _client
          .get(Uri.parse('$baseUrl/health'))
          .timeout(const Duration(seconds: 8));
      if (response.statusCode == 200) {
        final data = jsonDecode(response.body) as Map<String, dynamic>;
        return HealthStatus(
          healthy: data['status'] == 'healthy',
          aiConfigured: (data['ai_configured'] as bool?) ?? false,
          aiProvider: (data['ai_provider'] as String?) ?? 'search_only',
          aiModel: data['ai_model'] as String?,
          recordsCount: (data['records_count'] as num?)?.toInt() ?? 0,
        );
      }
      return HealthStatus.offline();
    } catch (_) {
      return HealthStatus.offline();
    }
  }

  Future<bool> checkHealth() async {
    final status = await checkHealthStatus();
    return status.healthy;
  }

  Future<List<ProjectSummary>> listProjects() async {
    try {
      final response =
          await _client.get(Uri.parse('$baseUrl/projects/')).timeout(timeout);
      if (response.statusCode == 200) {
        final list = jsonDecode(response.body) as List<dynamic>;
        return list
            .map((j) => ProjectSummary.fromJson(j as Map<String, dynamic>))
            .toList();
      }
      throw ApiException(_extractError(response, 'Failed to load projects'),
          statusCode: response.statusCode);
    } on TimeoutException {
      throw ApiException('Request timed out while connecting to $baseUrl');
    } on ApiException {
      rethrow;
    } catch (e) {
      throw ApiException('Cannot reach Recall backend at $baseUrl: $e');
    }
  }

  Future<List<KnowledgeRecord>> listRecords({
    String? project,
    String? query,
    String? sourceType,
  }) async {
    final params = <String, String>{};
    if (project != null && project.trim().isNotEmpty) {
      params['project'] = project.trim();
    }
    if (query != null && query.trim().isNotEmpty) {
      params['q'] = query.trim();
    }
    if (sourceType != null && sourceType.trim().isNotEmpty) {
      params['source_type'] = sourceType.trim();
    }
    final uri = Uri.parse('$baseUrl/records/')
        .replace(queryParameters: params.isEmpty ? null : params);

    try {
      final response = await _client.get(uri).timeout(timeout);
      if (response.statusCode == 200) {
        final List<dynamic> jsonList = jsonDecode(response.body);
        return jsonList
            .map((json) =>
                KnowledgeRecord.fromJson(json as Map<String, dynamic>))
            .toList();
      }
      throw ApiException(_extractError(response, 'Failed to load records'),
          statusCode: response.statusCode);
    } on TimeoutException {
      throw ApiException('Request timed out while loading records');
    } on ApiException {
      rethrow;
    } catch (e) {
      throw ApiException('Cannot reach Recall backend at $baseUrl: $e');
    }
  }

  Future<KnowledgeRecord> getRecord(String recordId) async {
    try {
      final response = await _client
          .get(Uri.parse('$baseUrl/records/$recordId'))
          .timeout(timeout);
      if (response.statusCode == 200) {
        return KnowledgeRecord.fromJson(
            jsonDecode(response.body) as Map<String, dynamic>);
      }
      throw ApiException(_extractError(response, 'Record not found'),
          statusCode: response.statusCode);
    } on TimeoutException {
      throw ApiException('Request timed out while loading record');
    } on ApiException {
      rethrow;
    } catch (e) {
      throw ApiException('Cannot reach Recall backend at $baseUrl: $e');
    }
  }

  Future<KnowledgeRecord> createRecord({
    required String title,
    required String content,
    String sourceType = 'note',
    String? project,
    String? dateRecorded,
    String entryType = 'update',
  }) async {
    final uri = Uri.parse('$baseUrl/records/');
    try {
      final response = await _client
          .post(
            uri,
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({
              'title': title,
              'content': content,
              'source_type': sourceType,
              'project': project,
              'date_recorded': dateRecorded,
              'entry_type': entryType,
            }),
          )
          .timeout(timeout);

      if (response.statusCode == 200 || response.statusCode == 201) {
        return KnowledgeRecord.fromJson(
            jsonDecode(response.body) as Map<String, dynamic>);
      }
      throw ApiException(_extractError(response, 'Failed to create record'),
          statusCode: response.statusCode);
    } on TimeoutException {
      throw ApiException('Request timed out while saving record');
    } on ApiException {
      rethrow;
    } catch (e) {
      throw ApiException('Cannot reach Recall backend at $baseUrl: $e');
    }
  }

  Future<KnowledgeRecord> uploadFile({
    required String title,
    required Uint8List bytes,
    required String filename,
    String? project,
    String? dateRecorded,
    String entryType = 'update',
    bool asyncProcess = false,
  }) async {
    final uri = Uri.parse('$baseUrl/upload/');
    final request = http.MultipartRequest('POST', uri);
    request.fields['title'] = title;
    if (project != null && project.trim().isNotEmpty) {
      request.fields['project'] = project.trim();
    }
    if (dateRecorded != null && dateRecorded.trim().isNotEmpty) {
      request.fields['date_recorded'] = dateRecorded.trim();
    }
    request.fields['entry_type'] = entryType;
    if (asyncProcess) {
      request.fields['async_process'] = 'true';
    }
    request.files.add(
      http.MultipartFile.fromBytes('file', bytes, filename: filename),
    );

    try {
      final response = await (() async {
        final streamed = await _client.send(request);
        return http.Response.fromStream(streamed);
      })().timeout(const Duration(minutes: 6));
      if (response.statusCode == 200 ||
          response.statusCode == 201 ||
          response.statusCode == 202) {
        return KnowledgeRecord.fromJson(
            jsonDecode(response.body) as Map<String, dynamic>);
      }
      throw ApiException(_extractError(response, 'Failed to upload file'),
          statusCode: response.statusCode);
    } on TimeoutException {
      throw ApiException('File upload timed out');
    } on ApiException {
      rethrow;
    } catch (e) {
      throw ApiException('Cannot reach Recall backend at $baseUrl: $e');
    }
  }

  Future<AnswerResponse> askQuestion(QuestionRequest request) async {
    final uri = Uri.parse('$baseUrl/questions/');
    try {
      final response = await _client
          .post(
            uri,
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode(request.toJson()),
          )
          .timeout(const Duration(seconds: 35));

      if (response.statusCode == 200) {
        return AnswerResponse.fromJson(
            jsonDecode(response.body) as Map<String, dynamic>);
      }
      throw ApiException(_extractError(response, 'Failed to get answer'),
          statusCode: response.statusCode);
    } on TimeoutException {
      throw ApiException('Question request timed out');
    } on ApiException {
      rethrow;
    } catch (e) {
      throw ApiException('Cannot reach Recall backend at $baseUrl: $e');
    }
  }

  Future<List<TimelineEntry>> listTimeline({String? project}) async {
    final params = <String, String>{};
    if (project != null && project.trim().isNotEmpty) {
      params['project'] = project.trim();
    }
    final uri = Uri.parse('$baseUrl/timeline/')
        .replace(queryParameters: params.isEmpty ? null : params);

    try {
      final response = await _client.get(uri).timeout(timeout);
      if (response.statusCode == 200) {
        final List<dynamic> jsonList = jsonDecode(response.body);
        return jsonList
            .map((json) => TimelineEntry.fromJson(json as Map<String, dynamic>))
            .toList();
      }
      throw ApiException(_extractError(response, 'Failed to load timeline'),
          statusCode: response.statusCode);
    } on TimeoutException {
      throw ApiException('Request timed out while loading timeline');
    } on ApiException {
      rethrow;
    } catch (e) {
      throw ApiException('Cannot reach Recall backend at $baseUrl: $e');
    }
  }

  Future<TimelineEntry> addTimelineEntry(TimelineEntry entry) async {
    final uri = Uri.parse('$baseUrl/timeline/');
    try {
      final response = await _client
          .post(
            uri,
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode(entry.toJson()),
          )
          .timeout(timeout);

      if (response.statusCode == 200 || response.statusCode == 201) {
        return TimelineEntry.fromJson(
            jsonDecode(response.body) as Map<String, dynamic>);
      }
      throw ApiException(
          _extractError(response, 'Failed to add timeline entry'),
          statusCode: response.statusCode);
    } on TimeoutException {
      throw ApiException('Request timed out while saving timeline entry');
    } on ApiException {
      rethrow;
    } catch (e) {
      throw ApiException('Cannot reach Recall backend at $baseUrl: $e');
    }
  }

  Future<int> importDemoDataset() async {
    try {
      final response = await _client
          .post(Uri.parse('$baseUrl/demo/import'))
          .timeout(timeout);
      if (response.statusCode == 200) {
        final data = jsonDecode(response.body) as Map<String, dynamic>;
        return (data['imported'] as num?)?.toInt() ?? 0;
      }
      throw ApiException(_extractError(response, 'Failed to import demo data'),
          statusCode: response.statusCode);
    } on TimeoutException {
      throw ApiException('Demo import timed out');
    } on ApiException {
      rethrow;
    } catch (e) {
      throw ApiException('Cannot reach Recall backend at $baseUrl: $e');
    }
  }
}
