import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers.dart';

void main() {
  configureForTests();

  Future<void> scrollToEnd(WidgetTester tester) async {
    await tester.drag(find.byType(ListView), const Offset(0, -4000));
    await tester.pump();
  }

  testWidgets('infinite scroll loads every page, and retries a failed one', (
    tester,
  ) async {
    await startApp(tester);
    await openExample(tester, 'Infinite scroll');
    await finishRequest(tester);

    await simulate(tester, 'Fail next request');
    await scrollToEnd(tester);
    await finishRequest(tester);
    expect(find.text("Couldn't load more. Retry"), findsOneWidget);

    await tester.tap(find.text("Couldn't load more. Retry"));
    await finishRequest(tester);
    await scrollToEnd(tester);
    await finishRequest(tester);
    await scrollToEnd(tester);

    expect(find.text("You've seen everything"), findsOneWidget);
  });

  testWidgets('a favorite shows at once, and rolls back on failure', (
    tester,
  ) async {
    await startApp(tester);
    await openExample(tester, 'Wishlist');
    await finishRequest(tester);

    await tester.tap(find.byTooltip('Add Studio Headphones to favorites'));
    await tester.pump();
    expect(
      find.byTooltip('Remove Studio Headphones from favorites'),
      findsOneWidget,
    );
    await finishRequest(tester);
    expect(
      find.byTooltip('Remove Studio Headphones from favorites'),
      findsOneWidget,
    );

    await simulate(tester, 'Fail next request');
    await tester.tap(find.byTooltip('Add Linen Throw to favorites'));
    await tester.pump();
    expect(find.byTooltip('Remove Linen Throw from favorites'), findsOneWidget);

    await finishRequest(tester);
    expect(find.byTooltip('Add Linen Throw to favorites'), findsOneWidget);
    expect(
      find.text("Couldn't save your favorite. It was undone."),
      findsOneWidget,
    );
  });
}
