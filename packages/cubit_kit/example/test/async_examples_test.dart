import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers.dart';

void main() {
  configureForTests();

  testWidgets('the catalog shows an error, and retries', (tester) async {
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

  testWidgets('the catalog shows when there are no products', (tester) async {
    await startApp(tester);
    await openExample(tester, 'Catalog');
    await simulate(tester, 'Return no results');
    await simulate(tester, 'Reopen page');
    await finishRequest(tester);
    expect(find.text('Nothing here'), findsOneWidget);

    // Reloading from the empty view shows loading, then the result.
    await tester.tap(find.text('Reload'));
    await tester.pump();
    await tester.pump();
    expect(find.byType(CircularProgressIndicator), findsOneWidget);

    await finishRequest(tester);
    expect(find.text('Nothing here'), findsOneWidget);
  });

  testWidgets('a failed pull to refresh keeps the catalog', (tester) async {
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

  testWidgets('search runs after a pause, keeping the last results', (
    tester,
  ) async {
    await startApp(tester);
    await openExample(tester, 'Search');
    await finishRequest(tester);

    await tester.enterText(find.byType(TextField), 'lamp');
    await tester.pump(const Duration(milliseconds: 400));
    expect(findRow('Studio Headphones'), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsNothing);

    await finishRequest(tester);
    expect(findRow('Studio Headphones'), findsNothing);
    expect(findRow('Desk Lamp'), findsOneWidget);
    expect(findRow('Headlamp'), findsOneWidget);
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

  testWidgets('top picks refresh when back online', (tester) async {
    await startApp(tester);
    await openExample(tester, 'Top picks');
    await simulate(tester, 'Offline');
    await simulate(tester, 'Reopen page');
    await finishRequest(tester);
    expect(find.text("You're offline"), findsOneWidget);

    await simulate(tester, 'Offline');
    await finishRequest(tester);

    expect(find.text("You're offline"), findsNothing);
    expect(find.byType(ListTile), findsNWidgets(8));
  });
}
