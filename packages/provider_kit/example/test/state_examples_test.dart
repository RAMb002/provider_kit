import 'package:flutter_test/flutter_test.dart';

import 'helpers.dart';

void main() {
  configureForTests();

  testWidgets('the cart summary follows the items', (tester) async {
    await startApp(tester);
    await openExample(tester, 'Cart');

    await tester.tap(find.byTooltip('Add Studio Headphones'));
    await tester.tap(find.byTooltip('Add Studio Headphones'));
    await tester.tap(find.byTooltip('Add Desk Lamp'));
    await tester.pumpAndSettle();
    expect(find.text('3 items'), findsOneWidget);
    expect(find.text(r'$126.00'), findsOneWidget);

    await tester.tap(find.byTooltip('Remove Studio Headphones'));
    await tester.pumpAndSettle();
    expect(find.text('2 items'), findsOneWidget);
    expect(find.text(r'$114.00'), findsOneWidget);

    await tester.tap(find.text('Checkout'));
    await tester.pumpAndSettle();
    expect(find.text(r'Order placed for $114.00.'), findsOneWidget);
    expect(find.text('0 items'), findsOneWidget);
  });

  testWidgets('the checkout total follows the cart and the delivery option', (
    tester,
  ) async {
    await startApp(tester);
    await openExample(tester, 'Checkout');
    // The product's price, the subtotal, and the total.
    expect(find.text(r'$12.00'), findsNWidgets(3));

    await tester.tap(find.text('Express'));
    await tester.pumpAndSettle();
    expect(find.text(r'$21.99'), findsOneWidget);

    await tester.tap(find.byTooltip('Add Studio Headphones'));
    await tester.pumpAndSettle();
    expect(find.text(r'$24.00'), findsOneWidget);
    expect(find.text(r'$33.99'), findsOneWidget);

    await tester.tap(find.text('Store pickup'));
    await tester.pumpAndSettle();
    expect(find.text(r'$24.00'), findsNWidgets(2));
  });

  testWidgets('pages without network conditions have no Simulate menu', (
    tester,
  ) async {
    await startApp(tester);
    expect(find.byTooltip('Simulate'), findsNothing);

    await openExample(tester, 'Cart');
    expect(find.byTooltip('Simulate'), findsNothing);
  });

  testWidgets('the Simulate menu offers only what the page needs', (
    tester,
  ) async {
    await startApp(tester);
    await openExample(tester, 'Write a review');

    await tester.tap(find.byTooltip('Simulate'));
    await tester.pumpAndSettle();

    expect(find.text('Fail next request'), findsOneWidget);
    expect(find.text('Slow network'), findsOneWidget);
    expect(find.text('Offline'), findsNothing);
    expect(find.text('Return no results'), findsNothing);
  });

  testWidgets('a condition set on one page never reaches another', (
    tester,
  ) async {
    await startApp(tester);
    await openExample(tester, 'Browse by category');
    await simulate(tester, 'Return no results');
    await tester.pageBack();
    await tester.pumpAndSettle();

    await openExample(tester, 'Catalog');
    await finishRequest(tester);

    expect(findRow('Studio Headphones'), findsOneWidget);
  });
}
