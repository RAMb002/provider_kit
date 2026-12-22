import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers.dart';

void main() {
  configureForTests();

  testWidgets('a review posts, and shows a failure', (tester) async {
    await startApp(tester);
    await openExample(tester, 'Write a review');

    final Finder post = find.widgetWithText(FilledButton, 'Post review');
    expect(tester.widget<FilledButton>(post).onPressed, isNull);

    await tester.tap(find.byTooltip('4 stars'));
    await tester.enterText(find.byType(TextField), 'Great sound.');
    await tester.pump();
    await tester.tap(post);
    await tester.pump();
    expect(find.byType(CircularProgressIndicator), findsOneWidget);

    await finishRequest(tester);
    expect(find.text('Thanks for your review!'), findsOneWidget);

    await simulate(tester, 'Fail next request');
    await tester.tap(post);
    await finishRequest(tester);
    // The new message shows once the previous one has left.
    await tester.pumpAndSettle();
    expect(
      find.text('Our servers had a problem. Please try again.'),
      findsOneWidget,
    );
  });

  testWidgets('the selected category stays while its products load', (
    tester,
  ) async {
    await startApp(tester);
    await openExample(tester, 'Browse by category');
    await finishRequest(tester);

    await tester.tap(find.text('Kitchen'));
    await tester.pump();
    expect(
      tester
          .widget<ChoiceChip>(find.widgetWithText(ChoiceChip, 'Kitchen'))
          .selected,
      isTrue,
    );
    expect(find.byType(CircularProgressIndicator), findsOneWidget);

    await finishRequest(tester);
    expect(findProduct('Chef Knife'), findsOneWidget);
    expect(findProduct('Studio Headphones'), findsNothing);
  });

  testWidgets('the store finder searches again when back online', (
    tester,
  ) async {
    await startApp(tester);
    await openExample(tester, 'Store finder');
    await finishRequest(tester);
    expect(find.text('12 Market Street, EC1A 1BB'), findsOneWidget);

    await simulate(tester, 'Offline');
    await tester.enterText(find.byType(TextField), 'N1 9GU');
    await tester.pump(const Duration(milliseconds: 300));
    await finishRequest(tester);
    expect(find.text("You're offline"), findsOneWidget);

    await simulate(tester, 'Offline');
    await finishRequest(tester);
    expect(find.text('12 Market Street, N1 9GU'), findsOneWidget);

    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('change_notifier_kit'), findsOneWidget);
  });
}
