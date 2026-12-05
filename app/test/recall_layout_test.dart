import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:project_echo/main.dart';

void main() {
  for (final size in [const Size(390, 844), const Size(360, 800), const Size(1440, 900)]) {
    testWidgets('Recall overview renders at $size without layout exceptions', (tester) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(const ProjectEchoApp());
      await tester.pump(const Duration(seconds: 1));
      expect(find.text('Collections'), findsOneWidget);
      expect(find.text('Recently updated'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(seconds: 31));
    });
  }
}
