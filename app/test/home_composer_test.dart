import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:project_echo/core/app_config.dart';
import 'package:project_echo/features/ask_echo/question_model.dart';
import 'package:project_echo/features/overview/overview_screen.dart';
import 'package:project_echo/services/api_service.dart';

void main() {
  testWidgets(
    'Home forwards file scope and AI choice and defines upload types',
    (tester) async {
      AppConfig.setDefaultBrain('auto');
      addTearDown(() => AppConfig.setDefaultBrain('auto'));
      tester.view.physicalSize = const Size(390, 1000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      String? question;
      String? scope;
      String? uploadExtension;
      final api = ApiService(
        client: MockClient(
          (request) async => http.Response(jsonEncode([]), 200),
        ),
      );
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: OverviewScreen(
              apiService: api,
              onOpenDocuments: (query, {project}) {},
              onOpenAskRecall: (q, {sourceType}) {
                question = q;
                scope = sourceType;
              },
              onOpenAddKnowledge: ({fileExtension}) =>
                  uploadExtension = fileExtension,
              onDataChanged: () {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Search Docs'), findsNothing);
      await tester.enterText(find.byType(TextField), 'Why lithium batteries?');
      await tester.tap(find.byKey(const ValueKey('home-file-type')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('PDF').last);
    await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('home-ai-provider')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Gemini').last);
      await tester.pumpAndSettle();
      await tester.tap(find.byIcon(Icons.arrow_forward));
      expect(question, 'Why lithium batteries?');
      expect(scope, 'pdf');
      expect(AppConfig.defaultBrain, 'gemini');
      expect(
        QuestionRequest(
          question: question!,
          sourceType: scope,
          aiProvider: AppConfig.defaultBrain,
        ).toJson(),
        containsPair('source_type', 'pdf'),
      );
      await tester.tap(find.byTooltip('Attach a file'));
      await tester.pumpAndSettle();
      expect(find.text('PDF'), findsWidgets);
      expect(find.widgetWithText(PopupMenuItem<String>, 'Text / Code'), findsOneWidget);
      await tester.tap(find.widgetWithText(PopupMenuItem<String>, 'Text / Code'));
      await tester.pumpAndSettle();
      expect(uploadExtension, 'txt');
      expect(tester.takeException(), isNull);
    },
  );
}
