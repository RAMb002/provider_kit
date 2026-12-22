import 'package:change_notifier_kit/change_notifier_kit.dart';
import 'package:change_notifier_kit_example/app/shop_app.dart';
import 'package:change_notifier_kit_example/data/shop_exceptions.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// Configures ChangeNotifierKit like `main`, without the debug logs.
void configureForTests() {
  setUpAll(() => ChangeNotifierKit.configure(errorInfoMapper: shopErrorInfo));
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
  await tester.tap(find.text(label));
  await tester.pumpAndSettle();
}

/// Waits for the fake API to answer.
Future<void> finishRequest(WidgetTester tester) async {
  await tester.pump(const Duration(milliseconds: 700));
  await tester.pump();
}

/// Finds the product named [name] in a list.
Finder findProduct(String name) {
  return find.descendant(of: find.byType(ListTile), matching: find.text(name));
}
