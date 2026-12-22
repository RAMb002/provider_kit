import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers.dart';

void main() {
  Future<void> tapAdd(WidgetTester tester, {int times = 1}) async {
    for (int tap = 0; tap < times; tap++) {
      await tester.tap(find.byIcon(Icons.add));
      await tester.pump();
    }
  }

  testWidgets('StateBuilder rebuilds with the count', (tester) async {
    await openExample(tester, 'StateBuilder');
    expect(find.text('Count: 0'), findsOneWidget);

    await tapAdd(tester);

    expect(find.text('Count: 1'), findsOneWidget);
  });

  testWidgets('StateListener shows a message on every fifth tap', (
    tester,
  ) async {
    await openExample(tester, 'StateListener');

    await tapAdd(tester, times: 4);
    expect(find.byType(SnackBar), findsNothing);

    await tapAdd(tester);
    expect(find.text('Count is 5'), findsOneWidget);
  });

  testWidgets('StateConsumer rebuilds and shows a message', (tester) async {
    await openExample(tester, 'StateConsumer');

    await tapAdd(tester, times: 5);

    expect(find.text('Count: 5'), findsOneWidget);
    expect(find.text('Count is 5'), findsOneWidget);
  });

  testWidgets('StateBuilder.combine rebuilds from both notifiers', (
    tester,
  ) async {
    await openExample(tester, 'StateBuilder.combine');

    await tester.tap(find.text('Add apple'));
    await tester.tap(find.text('Add orange'));
    await tester.tap(find.text('Add orange'));
    await tester.pump();

    expect(find.text('1 apples, 2 oranges'), findsOneWidget);
  });

  testWidgets('WatchBuilder rebuilds from the notifiers it watches', (
    tester,
  ) async {
    await openExample(tester, 'WatchBuilder');

    await tester.tap(find.text('Add apple'));
    await tester.tap(find.text('Add orange'));
    await tester.pump();

    expect(find.text('2 fruits'), findsOneWidget);
  });
}
