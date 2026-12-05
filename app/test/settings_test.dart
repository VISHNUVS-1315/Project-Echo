import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:project_echo/core/app_config.dart';
import 'package:project_echo/core/app_theme.dart';
import 'package:project_echo/core/user_preferences.dart';
import 'package:project_echo/features/settings/settings_screen.dart';
import 'package:project_echo/services/api_service.dart';

void main() {
  for (final width in [360.0, 1440.0]) {
    testWidgets('Settings saves real preferences at width $width', (tester) async {
      SharedPreferences.setMockInitialValues({});
      UserPreferences.displayName = 'Recall Team';
      UserPreferences.textScale.value = 1;
      AppConfig.setDefaultBrain('auto');
      addTearDown(() { UserPreferences.textScale.value = 1; AppConfig.setDefaultBrain('auto'); });
      tester.view.physicalSize = Size(width, 850);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      var changed = false;
      final api = ApiService(client: MockClient((request) async => http.Response(jsonEncode({
        'status': 'healthy', 'records_count': 3, 'ai_configured': false,
      }), 200)));
      await tester.pumpWidget(MaterialApp(theme: AppTheme.lightTheme(), home: Scaffold(body: SettingsScreen(
        apiService: api, onSettingsChanged: () => changed = true, onOpenAddKnowledge: () {},
      ))));
      await tester.pumpAndSettle();
      expect(find.text('Backend Connection'), findsNothing);
      expect(find.text('Import Sample Dataset'), findsNothing);
      await tester.enterText(find.byType(TextField), 'Vishnu');
      await tester.tap(find.text('Save profile'));
      await tester.pumpAndSettle();
      expect(changed, isTrue);
      final size = find.byType(DropdownButtonFormField<double>);
      await tester.ensureVisible(size);
      await tester.tap(size);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Large').last);
      await tester.pumpAndSettle();
      expect(UserPreferences.textScale.value, 1.15);
      final brain = find.byType(DropdownButtonFormField<String>);
      await tester.ensureVisible(brain);
      await tester.tap(brain);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Gemini').last);
      await tester.pumpAndSettle();
      await UserPreferences.load();
      expect(UserPreferences.displayName, 'Vishnu');
      expect(AppConfig.defaultBrain, 'gemini');
      await tester.ensureVisible(find.text('Help & Support'));
      await tester.tap(find.text('Help & Support'));
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
}
