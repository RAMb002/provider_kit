import 'package:flutter_test/flutter_test.dart';

import 'helpers.dart';

void main() {
  testWidgets('NestedStateListener runs a state and an async state listener', (
    tester,
  ) async {
    await openExample(tester, 'NestedStateListener');

    await tester.tap(find.text('Add apple'));
    await tester.pump();
    expect(find.text('1 apples'), findsOneWidget);

    await tester.tap(find.text('Load'));
    await finishLoading(tester);
    expect(find.text('Loaded 4 fruits'), findsOneWidget);

    await tester.tap(find.text('Fail'));
    await finishLoading(tester);
    expect(find.text('Could not load the items.'), findsOneWidget);
  });
}
