import 'package:cubit_kit_example/main.dart' as app;
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers.dart';

void main() {
  testWidgets('the app prints changes and errors', (tester) async {
    final List<String> lines = [];
    final DebugPrintCallback originalPrint = debugPrint;
    debugPrint = (message, {wrapWidth}) => lines.add(message!);

    app.main();
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('Write a review'), 200);
    await openExample(tester, 'Write a review');
    await simulate(tester, 'Fail next request');
    await tester.tap(find.byTooltip('4 stars'));
    await tester.pump();
    await tester.tap(find.text('Post review'));
    await finishRequest(tester);
    // Flutter checks this before the tear-downs run.
    debugPrint = originalPrint;

    expect(lines, contains('NetworkCubit: {NetworkCondition.failNextRequest}'));
    expect(lines, contains('ReviewFormCubit: (comment: , rating: 4)'));
    expect(lines, contains('Mutation<void>: MutationLoading'));
    expect(
      lines,
      contains(
        allOf(startsWith('Mutation<void>: MutationError'), contains('server')),
      ),
    );
  });
}
