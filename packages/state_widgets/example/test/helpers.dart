import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:state_widgets_example/main.dart';

/// Starts the app, and opens the example named [title].
Future<void> openExample(WidgetTester tester, String title) async {
  tester.view.physicalSize = const Size(800, 1400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);

  await tester.pumpWidget(const ExampleApp());
  await tester.tap(find.text(title));
  await tester.pumpAndSettle();
}

/// Waits for the fake loader to finish.
Future<void> finishLoading(WidgetTester tester) {
  return tester.pump(const Duration(seconds: 1));
}
