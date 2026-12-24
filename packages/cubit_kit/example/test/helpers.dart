import 'package:cubit_kit/cubit_kit.dart';
import 'package:cubit_kit_example/app/shop_app.dart';
import 'package:cubit_kit_example/data/shop_exceptions.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// Configures CubitKit like `main`, without the debug logs.
void configureForTests() {
  setUpAll(() => CubitKit.configure(errorInfoMapper: shopErrorInfo));
}

/// Starts the app on its home screen.
Future<void> startApp(WidgetTester tester) async {
  tester.view.physicalSize = const Size(800, 2400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);

  await tester.pumpWidget(const ShopApp());
}

/// Opens the example titled [title] from the home screen.
Future<void> openExample(WidgetTester tester, String title) async {
  await tester.tap(find.text(title));
  await tester.pumpAndSettle();
}

/// Toggles the Simulate menu option [label].
Future<void> simulate(WidgetTester tester, String label) async {
  await tester.tap(find.byTooltip('Simulate'));
  await tester.pumpAndSettle();
  await tester.tap(
    find.ancestor(
      of: find.text(label),
      matching: find.bySubtype<PopupMenuItem<VoidCallback>>(),
    ),
  );
  await tester.pumpAndSettle();
}

/// Waits for the fake API to answer.
Future<void> finishRequest(WidgetTester tester) async {
  await tester.pump(const Duration(milliseconds: 700));
  await tester.pump();
}

/// Finds the text [text] of a list row, such as a product's name.
Finder findRow(String text) {
  return find.descendant(of: find.byType(ListTile), matching: find.text(text));
}
