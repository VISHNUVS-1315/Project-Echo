import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:project_echo/core/file_formats.dart';
import 'package:project_echo/main.dart';
import 'package:project_echo/services/api_service.dart';

void main() {
  testWidgets('Old Home format renders Attach files, Search Docs, and submits to Ask Recall',
      (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    String? askedQuestion;
    final client = MockClient((req) async {
      if (req.url.path == '/health') {
        return http.Response(
            jsonEncode({'status': 'healthy', 'ai_configured': true}), 200);
      }
      if (req.url.path == '/projects/' ||
          req.url.path == '/records/' ||
          req.url.path == '/timeline/') {
        return http.Response('[]', 200);
      }
      if (req.url.path == '/questions/' && req.method == 'POST') {
        final body = jsonDecode(req.body) as Map<String, dynamic>;
        askedQuestion = body['question'] as String?;
        return http.Response(
          jsonEncode({
            'answer': 'Grounded answer',
            'references': [],
            'search_only': false,
            'insufficient_evidence': false,
            'provider': 'gemini',
          }),
          200,
        );
      }
      return http.Response('{}', 200);
    });

    await tester.pumpWidget(RecallApp(apiService: ApiService(client: client)));
    await tester.pumpAndSettle();

    expect(find.text('Attach files'), findsOneWidget);
    expect(find.text('Search Docs'), findsOneWidget);
    expect(find.byKey(const ValueKey('home-file-type')), findsNothing);
    expect(find.byKey(const ValueKey('home-ai-provider')), findsNothing);

    await tester.enterText(find.byType(TextField), 'What is the latency?');
    await tester.tap(find.byIcon(Icons.arrow_forward));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Send message'));
    await tester.pumpAndSettle();

    expect(askedQuestion, 'What is the latency?');
    expect(FileFormats.forGroup('pdf'), ['pdf']);
  });
}
