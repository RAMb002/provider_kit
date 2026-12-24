import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers.dart';

void main() {
  configureForTests();

  /// Submits [text] in the page's text field.
  Future<void> submit(WidgetTester tester, String text) async {
    await tester.enterText(find.byType(TextField), text);
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump();
  }

  /// The names on the shopping list, from top to bottom.
  List<String> shoppingList(WidgetTester tester) {
    return [
      for (final ListTile tile in tester.widgetList<ListTile>(
        find.descendant(
          of: find.byType(ListView),
          matching: find.byType(ListTile),
        ),
      ))
        (tile.title! as Text).data!,
    ];
  }

  group('The shopping list', () {
    testWidgets('loads again after an item is added', (tester) async {
      await startApp(tester);
      await openExample(tester, 'Shopping list');
      await finishRequest(tester);
      expect(shoppingList(tester), ['Oat milk', 'Coffee beans', 'Batteries']);

      await submit(tester, 'Apples');
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(find.widgetWithText(TextField, 'Apples'), findsNothing);

      // Adds the item, then loads the list.
      await finishRequest(tester);
      expect(shoppingList(tester), hasLength(3));
      await finishRequest(tester);
      expect(shoppingList(tester).last, 'Apples');
    });

    testWidgets('shows loading while it is sorted', (tester) async {
      await startApp(tester);
      await openExample(tester, 'Shopping list');
      await finishRequest(tester);

      await tester.tap(find.text('Sort by name'));
      await tester.pump();
      await tester.pump();
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(
        tester.widget<SwitchListTile>(find.byType(SwitchListTile)).value,
        isTrue,
      );

      await finishRequest(tester);
      expect(shoppingList(tester), ['Batteries', 'Coffee beans', 'Oat milk']);
    });

    testWidgets('shows progress on the item that is removed', (tester) async {
      await startApp(tester);
      await openExample(tester, 'Shopping list');
      await finishRequest(tester);

      await tester.tap(find.byTooltip('Remove Coffee beans'));
      await tester.pump();
      expect(
        find.descendant(
          of: find.byTooltip('Remove Coffee beans'),
          matching: find.byType(CircularProgressIndicator),
        ),
        findsOneWidget,
      );
      expect(find.byType(CircularProgressIndicator), findsOneWidget);

      await finishRequest(tester);
      expect(shoppingList(tester), ['Oat milk', 'Batteries']);
      expect(find.byType(CircularProgressIndicator), findsNothing);
    });

    testWidgets('stays as it is when an item cannot be added', (tester) async {
      await startApp(tester);
      await openExample(tester, 'Shopping list');
      await finishRequest(tester);
      await simulate(tester, 'Fail next request');

      await submit(tester, 'Apples');
      await finishRequest(tester);

      expect(
        find.text('Our servers had a problem. Please try again.'),
        findsOneWidget,
      );
      expect(shoppingList(tester), hasLength(3));
    });

    testWidgets('stays as it is when an item cannot be removed', (
      tester,
    ) async {
      await startApp(tester);
      await openExample(tester, 'Shopping list');
      await finishRequest(tester);
      await simulate(tester, 'Fail next request');

      await tester.tap(find.byTooltip('Remove Oat milk'));
      await finishRequest(tester);

      expect(
        find.text('Our servers had a problem. Please try again.'),
        findsOneWidget,
      );
      expect(shoppingList(tester), hasLength(3));
    });

    testWidgets('retries through its event', (tester) async {
      await startApp(tester);
      await openExample(tester, 'Shopping list');
      await simulate(tester, 'Fail next request');
      await simulate(tester, 'Reopen page');
      await finishRequest(tester);
      expect(find.text('Something went wrong'), findsOneWidget);

      await tester.tap(find.text('Try again'));
      await finishRequest(tester);

      expect(shoppingList(tester), hasLength(3));
    });
  });

  group('The support chat', () {
    testWidgets('sends a message while the chat stays open', (tester) async {
      await startApp(tester);
      await openExample(tester, 'Support chat');
      await finishRequest(tester);
      expect(find.text('Hi! How can we help?'), findsOneWidget);

      await submit(tester, 'Where is my order?');
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      await finishRequest(tester);
      expect(find.text('Where is my order?'), findsOneWidget);

      await tester.pump(const Duration(seconds: 1));
      await tester.pump();
      expect(find.text('Thanks! We are looking into it.'), findsOneWidget);
    });

    testWidgets('opens again after it failed to open', (tester) async {
      await startApp(tester);
      await openExample(tester, 'Support chat');
      await simulate(tester, 'Offline');
      await simulate(tester, 'Reopen page');
      await finishRequest(tester);
      expect(find.text("You're offline"), findsOneWidget);

      await simulate(tester, 'Offline');
      await tester.tap(find.text('Try again'));
      await finishRequest(tester);

      expect(find.text('Hi! How can we help?'), findsOneWidget);
    });

    testWidgets('keeps its messages when sending fails', (tester) async {
      await startApp(tester);
      await openExample(tester, 'Support chat');
      await finishRequest(tester);

      await simulate(tester, 'Offline');
      await submit(tester, 'Hello?');
      await finishRequest(tester);

      expect(find.text('Check your connection and try again.'), findsOneWidget);
      expect(find.text('Hello?'), findsNothing);
      expect(find.text('Hi! How can we help?'), findsOneWidget);
    });

    testWidgets('can be left before the shop answers', (tester) async {
      await startApp(tester);
      await openExample(tester, 'Support chat');
      await finishRequest(tester);
      await submit(tester, 'Hello?');
      await finishRequest(tester);

      await tester.pageBack();
      await tester.pumpAndSettle();
      await tester.pump(const Duration(seconds: 1));

      expect(find.text('cubit_kit'), findsOneWidget);
    });
  });
}
