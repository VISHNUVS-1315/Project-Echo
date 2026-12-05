import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:project_echo/main.dart';
import 'package:project_echo/services/api_service.dart';

ApiService _makeMockApi({
  bool healthy = true,
  bool failRequests = false,
  List<Map<String, dynamic>>? records,
}) {
  final stored = records ?? [];
  final client = MockClient((request) async {
    if (request.url.path == '/health') {
      if (!healthy) return http.Response('error', 503);
      return http.Response(
        jsonEncode({
          'status': 'healthy',
          'ai_configured': true,
          'ai_provider': 'gemini',
          'ai_model': 'gemini-3.5-flash-lite',
          'records_count': stored.length,
        }),
        200,
      );
    }
    if (failRequests) {
      return http.Response(jsonEncode({'detail': 'Backend unavailable'}), 503);
    }
    if (request.url.path == '/projects/') {
      final counts = <String, int>{};
      for (final r in stored) {
        final p = (r['project'] as String?) ?? 'Uncategorized';
        counts[p] = (counts[p] ?? 0) + 1;
      }
      return http.Response(
        jsonEncode(counts.entries
            .map((e) => {'name': e.key, 'record_count': e.value})
            .toList()),
        200,
      );
    }
    if (request.url.path == '/records/' && request.method == 'GET') {
      return http.Response(jsonEncode(stored), 200);
    }
    if (request.url.path.startsWith('/records/') && request.method == 'GET') {
      final id = request.url.path.split('/').last;
      final match = stored.firstWhere((r) => r['id'] == id, orElse: () => {});
      if (match.isEmpty) {
        return http.Response(jsonEncode({'detail': 'Not found'}), 404);
      }
      return http.Response(jsonEncode(match), 200);
    }
    if (request.url.path == '/timeline/' && request.method == 'GET') {
      final tl = stored
          .map((r) => {
                'id': 'tl-${r['id']}',
                'record_id': r['id'],
                'title': r['title'],
                'date': r['date_recorded'] ?? '2024-02-15',
                'type': 'decision',
                'content': r['content'],
                'project': r['project'],
              })
          .toList();
      return http.Response(jsonEncode(tl), 200);
    }
    if (request.url.path == '/questions/' && request.method == 'POST') {
      return http.Response(
        jsonEncode({
          'answer':
              'The streaming ETL pipeline was adopted for 5-second latency [Meeting Decision].',
          'references': stored
              .map((r) => {
                    'record_id': r['id'],
                    'title': r['title'],
                    'source_type': r['source_type'],
                    'project': r['project'],
                    'snippet': r['content'],
                  })
              .toList(),
          'search_only': false,
          'insufficient_evidence': false,
          'provider': 'gemini:gemini-3.5-flash-lite',
        }),
        200,
      );
    }
    return http.Response('{}', 200);
  });

  return ApiService(baseUrl: 'http://localhost:8000', client: client);
}

void main() {
  final sampleRecords = [
    {
      'id': 'rec-1',
      'title': 'Meeting Decision - Q1 ETL Pipeline',
      'content':
          'Adopted streaming ETL pipeline with sub-5-second latency for IoT sensors.',
      'source_type': 'note',
      'project': 'Project Mercury',
      'date_added': '2024-02-15 10:00:00',
      'date_recorded': '2024-02-15',
      'metadata': {},
    },
  ];

  testWidgets('Empty workspace renders cleanly at 360px mobile width',
      (tester) async {
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(RecallApp(apiService: _makeMockApi()));
    await tester.pumpAndSettle();

    expect(find.text('Your workspace is empty'), findsOneWidget);
    expect(find.text('Import Sample Dataset'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Populated workspace, navigation, Q&A, and source dialog at 390px',
      (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(
      RecallApp(apiService: _makeMockApi(records: sampleRecords)),
    );
    await tester.pumpAndSettle();

    expect(find.text('Project Mercury'), findsWidgets);
    expect(find.text('Meeting Decision - Q1 ETL Pipeline'), findsOneWidget);

    // Navigate to Ask Recall
    await tester.tap(find.text('Ask Recall').last);
    await tester.pumpAndSettle();

    await tester.enterText(
        find.byType(TextField), 'Why was the ETL pipeline adopted?');
    await tester.tap(find.byTooltip('Send message'));
    await tester.pumpAndSettle();

    expect(find.textContaining('sub-5-second latency'), findsNothing);
    expect(find.textContaining('5-second latency'), findsOneWidget);

    // Tap source citation chip to open Original Source Viewer dialog
    await tester.tap(find.text('Meeting Decision - Q1 ETL Pipeline'));
    await tester.pumpAndSettle();
    expect(find.text('Done'), findsOneWidget);
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();

    // Navigate to Memory and Add tabs
    await tester.tap(find.text('Memory'));
    await tester.pumpAndSettle();
    expect(find.text('Project Memory'), findsWidgets);

    await tester.tap(find.text('Settings'));
    await tester.pumpAndSettle();
    expect(find.text('PREFERENCES'), findsOneWidget);
    expect(find.text('Backend Connection'), findsNothing);
    expect(find.text('Display name'), findsOneWidget);

    expect(tester.takeException(), isNull);
  });

  testWidgets('Desktop 1440px layout renders sidebar and handles backend error',
      (tester) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(
      RecallApp(apiService: _makeMockApi(healthy: false, failRequests: true)),
    );
    await tester.pumpAndSettle();

    expect(find.text('Backend Unavailable'), findsOneWidget);
    expect(find.text('Retry Connection'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
