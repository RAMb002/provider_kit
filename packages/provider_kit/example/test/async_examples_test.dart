import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers.dart';

void main() {
  configureForTests();

  group('The catalog', () {
    testWidgets('shows an error, and retries', (tester) async {
      await startApp(tester);
      await openExample(tester, 'Catalog');
      await finishRequest(tester);

      await simulate(tester, 'Fail next request');
      await simulate(tester, 'Reopen page');
      await finishRequest(tester);
      expect(find.text('Something went wrong'), findsOneWidget);

      await tester.tap(find.text('Try again'));
      await finishRequest(tester);

      expect(findRow('Studio Headphones'), findsOneWidget);
    });

    testWidgets('shows when there are no products', (tester) async {
      await startApp(tester);
      await openExample(tester, 'Catalog');
      await simulate(tester, 'Return no results');
      await simulate(tester, 'Reopen page');
      await finishRequest(tester);
      expect(find.text('Nothing here'), findsOneWidget);

      // Reloading from the empty view shows loading, then the result.
      await tester.tap(find.text('Reload'));
      await tester.pump();
      expect(find.byType(CircularProgressIndicator), findsOneWidget);

      await finishRequest(tester);
      expect(find.text('Nothing here'), findsOneWidget);
    });

    testWidgets('stays after a failed pull to refresh', (tester) async {
      await startApp(tester);
      await openExample(tester, 'Catalog');
      await finishRequest(tester);
      await simulate(tester, 'Fail next request');

      await tester.fling(find.byType(ListView), const Offset(0, 800), 1000);
      await tester.pumpAndSettle();

      expect(
        find.text("Couldn't refresh. Showing the last results."),
        findsOneWidget,
      );
      expect(findRow('Studio Headphones'), findsOneWidget);
    });
  });

  group('Search', () {
    testWidgets('runs after a pause, keeping the last results', (tester) async {
      await startApp(tester);
      await openExample(tester, 'Search');
      await finishRequest(tester);

      await tester.enterText(find.byType(TextField), 'lamp');
      await tester.pump(const Duration(milliseconds: 200));
      expect(findRow('Studio Headphones'), findsOneWidget);

      await tester.pump(const Duration(milliseconds: 200));
      expect(findRow('Studio Headphones'), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsNothing);

      await finishRequest(tester);
      expect(findRow('Studio Headphones'), findsNothing);
      expect(findRow('Desk Lamp'), findsOneWidget);
      expect(findRow('Headlamp'), findsOneWidget);
    });

    testWidgets('never shows the results of an older search', (tester) async {
      await startApp(tester);
      await openExample(tester, 'Search');
      await finishRequest(tester);

      // This search takes three seconds.
      await simulate(tester, 'Slow network');
      await tester.enterText(find.byType(TextField), 'lamp');
      await tester.pump(const Duration(milliseconds: 400));
      await simulate(tester, 'Slow network');

      await tester.enterText(find.byType(TextField), 'knife');
      await tester.pump(const Duration(milliseconds: 400));
      await finishRequest(tester);
      expect(findRow('Chef Knife'), findsOneWidget);

      await tester.pump(const Duration(seconds: 3));
      await tester.pump();
      expect(findRow('Chef Knife'), findsOneWidget);
      expect(findRow('Desk Lamp'), findsNothing);
    });
  });

  testWidgets('order tracking follows the stream', (tester) async {
    await startApp(tester);
    await openExample(tester, 'Order tracking');
    await finishRequest(tester);
    expect(find.text('On its way'), findsOneWidget);

    await tester.pump(const Duration(seconds: 8));
    await tester.pump();

    expect(find.text('Delivered'), findsNWidgets(2));
  });

  group('The order history', () {
    /// Taps [account], and shows the change.
    Future<void> switchTo(WidgetTester tester, String account) async {
      await tester.tap(find.text(account));
      // The provider updates the notifier while this frame builds, so the
      // widgets show it in the next one.
      await tester.pump();
      await tester.pump();
    }

    testWidgets('loads the orders of the selected account', (tester) async {
      await startApp(tester);
      await openExample(tester, 'Order history');
      await finishRequest(tester);
      expect(findRow('Order #4821'), findsOneWidget);

      await switchTo(tester, 'Work');
      // The orders of the previous account don't stay.
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(findRow('Order #4821'), findsNothing);

      await finishRequest(tester);
      expect(findRow('Order #4815'), findsOneWidget);
      expect(findRow('Order #4821'), findsNothing);
    });

    testWidgets('never shows the orders of the previous account', (
      tester,
    ) async {
      await startApp(tester);
      await openExample(tester, 'Order history');
      await finishRequest(tester);

      // The work orders take three seconds, the personal ones less.
      await simulate(tester, 'Slow network');
      await switchTo(tester, 'Work');
      await simulate(tester, 'Slow network');
      await switchTo(tester, 'Personal');
      await finishRequest(tester);
      expect(findRow('Order #4821'), findsOneWidget);

      await tester.pump(const Duration(seconds: 3));
      await tester.pump();
      expect(findRow('Order #4821'), findsOneWidget);
      expect(findRow('Order #4815'), findsNothing);
    });

    testWidgets('retries for the selected account', (tester) async {
      await startApp(tester);
      await openExample(tester, 'Order history');
      await finishRequest(tester);

      await simulate(tester, 'Fail next request');
      await switchTo(tester, 'Work');
      await finishRequest(tester);
      expect(find.text('Something went wrong'), findsOneWidget);

      await tester.tap(find.text('Try again'));
      await finishRequest(tester);
      expect(findRow('Order #4815'), findsOneWidget);
    });
  });
}
