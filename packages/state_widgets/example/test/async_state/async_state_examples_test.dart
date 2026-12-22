import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers.dart';

void main() {
  group('AsyncStateBuilder', () {
    testWidgets('shows the initial, loading, and data states', (tester) async {
      await openExample(tester, 'AsyncStateBuilder');
      expect(find.text('Tap Load'), findsOneWidget);
      expect(find.text('AsyncInitial'), findsOneWidget);

      await tester.tap(find.text('Load'));
      await tester.pump();
      expect(find.byType(CircularProgressIndicator), findsOneWidget);

      await finishLoading(tester);
      expect(find.text('Apple'), findsOneWidget);
    });

    testWidgets('shows the empty state', (tester) async {
      await openExample(tester, 'AsyncStateBuilder');

      await tester.tap(find.text('Empty'));
      await finishLoading(tester);

      expect(find.text('No data found'), findsOneWidget);
    });

    testWidgets('shows the error, and retries', (tester) async {
      await openExample(tester, 'AsyncStateBuilder');

      await tester.tap(find.text('Fail'));
      await finishLoading(tester);
      expect(find.text('Could not load the items.'), findsOneWidget);

      await tester.tap(find.text('Retry'));
      await tester.pump();
      expect(find.byType(CircularProgressIndicator), findsOneWidget);

      await finishLoading(tester);
      expect(find.text('Apple'), findsOneWidget);
    });
  });

  testWidgets('AsyncStateListener shows a message for each state', (
    tester,
  ) async {
    await openExample(tester, 'AsyncStateListener');

    await tester.tap(find.text('Load'));
    await tester.pump();
    expect(find.text('Loading...'), findsOneWidget);

    await finishLoading(tester);
    expect(find.text('Loaded 4 fruits'), findsOneWidget);

    await tester.tap(find.text('Empty'));
    await finishLoading(tester);
    expect(find.text('No fruit today'), findsOneWidget);

    await tester.tap(find.text('Fail'));
    await finishLoading(tester);
    expect(find.text('Could not load the items.'), findsOneWidget);
  });

  testWidgets('AsyncStateConsumer builds the data and shows a message', (
    tester,
  ) async {
    await openExample(tester, 'AsyncStateConsumer');

    await tester.tap(find.text('Load'));
    await finishLoading(tester);

    expect(find.text('Apple'), findsOneWidget);
    expect(find.text('Loaded 4 fruits'), findsOneWidget);
  });

  testWidgets('AsyncStateView shows a state it is given, and retries', (
    tester,
  ) async {
    await openExample(tester, 'AsyncStateView');

    await tester.tap(find.text('Fail'));
    await finishLoading(tester);
    expect(find.text('Could not load the items.'), findsOneWidget);

    await tester.tap(find.text('Retry'));
    await finishLoading(tester);
    expect(find.text('Apple'), findsOneWidget);
  });

  group('AsyncStateBuilder.combine', () {
    testWidgets('loads both notifiers when it opens', (tester) async {
      // Opening the example waits until both have loaded.
      await openExample(tester, 'AsyncStateBuilder.combine');

      expect(find.text('AsyncData'), findsNWidgets(2));
      expect(find.text('Apple'), findsOneWidget);
      expect(find.text('Carrot'), findsOneWidget);
    });

    testWidgets('shows the loading state of either notifier', (tester) async {
      await openExample(tester, 'AsyncStateBuilder.combine');

      await tester.tap(find.text('Load').first);
      await tester.pump();
      expect(find.byType(CircularProgressIndicator), findsOneWidget);

      await finishLoading(tester);
      expect(find.text('Apple'), findsOneWidget);
    });

    testWidgets('shows an error in either, and retries it', (tester) async {
      await openExample(tester, 'AsyncStateBuilder.combine');

      await tester.tap(find.text('Fail').last);
      await tester.pump();
      expect(find.text('AsyncLoading'), findsOneWidget);

      await finishLoading(tester);
      expect(find.text('Could not load the items.'), findsOneWidget);
      // Each row shows the state of its own notifier.
      expect(find.text('AsyncData'), findsOneWidget);
      expect(find.text('AsyncError'), findsOneWidget);

      await tester.tap(find.text('Retry'));
      await finishLoading(tester);
      expect(find.text('Apple'), findsOneWidget);
      expect(find.text('Carrot'), findsOneWidget);
    });

    testWidgets('shows the empty state when either is empty', (tester) async {
      await openExample(tester, 'AsyncStateBuilder.combine');

      await tester.tap(find.text('Empty').first);
      await finishLoading(tester);

      expect(find.text('No data found'), findsOneWidget);
      expect(find.text('AsyncData, empty'), findsOneWidget);
    });
  });

  testWidgets('AsyncStateWidgetDefaults.override changes this screen only', (
    tester,
  ) async {
    await openExample(tester, 'AsyncStateWidgetDefaults.override');

    await tester.tap(find.text('Load'));
    await tester.pump();
    expect(find.text('Picking fresh fruit...'), findsOneWidget);
    expect(find.byType(LinearProgressIndicator), findsOneWidget);

    await finishLoading(tester);
    expect(find.text('Apple'), findsOneWidget);

    await tester.tap(find.text('Empty'));
    await finishLoading(tester);
    expect(find.text('No fruit today'), findsOneWidget);

    await tester.tap(find.text('Fail'));
    await finishLoading(tester);
    expect(find.text('Could not load the items.'), findsOneWidget);
  });
}
