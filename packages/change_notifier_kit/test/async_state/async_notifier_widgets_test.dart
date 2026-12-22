import 'dart:async';

import 'package:change_notifier_kit/change_notifier_kit.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers/test_async_notifiers.dart';

Widget _app(TestFutureNotifier<List<String>> notifier) {
  return MaterialApp(
    home: Scaffold(
      body: AsyncStateBuilder(
        source: (_) => notifier,
        dataBuilder: (context, items, child) => Text(items.join(', ')),
      ),
    ),
  );
}

void main() {
  setUp(ChangeNotifierKit.resetForTesting);

  testWidgets('shows loading, then the data', (tester) async {
    final Completer<List<String>> result = Completer<List<String>>();
    final TestFutureNotifier<List<String>> notifier =
        TestFutureNotifier<List<String>>(() => result.future);
    addTearDown(notifier.dispose);

    await tester.pumpWidget(_app(notifier));

    expect(find.byType(CircularProgressIndicator), findsOneWidget);

    result.complete(<String>['a', 'b']);
    await tester.pump();

    expect(find.text('a, b'), findsOneWidget);
  });

  testWidgets('the retry button of an error refreshes the notifier', (
    tester,
  ) async {
    final TestFutureNotifier<List<String>> notifier =
        TestFutureNotifier<List<String>>(() async => throw 'Offline');
    addTearDown(notifier.dispose);
    await tester.pumpWidget(_app(notifier));
    await tester.pump();

    expect(find.text('Offline'), findsOneWidget);

    notifier.load = () async => <String>['a'];
    await tester.tap(find.text('Retry'));
    await tester.pump();
    await tester.pump();

    expect(notifier.builds, 2);
    expect(find.text('a'), findsOneWidget);
  });

  testWidgets('the reload button of empty data reloads the notifier', (
    tester,
  ) async {
    final TestFutureNotifier<List<String>> notifier =
        TestFutureNotifier<List<String>>(() async => <String>[]);
    addTearDown(notifier.dispose);
    await tester.pumpWidget(_app(notifier));
    await tester.pump();

    expect(find.text('No data found'), findsOneWidget);

    final List<AsyncState<List<String>>> states = [];
    notifier.addListener(() => states.add(notifier.state));

    notifier.load = () async => <String>['a'];
    await tester.tap(find.text('Reload'));
    await tester.pump();
    await tester.pump();

    expect(states.first.isLoading, isTrue);

    expect(notifier.builds, 2);
    expect(find.text('a'), findsOneWidget);
  });

  testWidgets('StateBuilder rebuilds from a StateField', (tester) async {
    final StateField<int> counter = StateField<int>(0);
    addTearDown(counter.dispose);

    await tester.pumpWidget(
      MaterialApp(
        home: StateBuilder(
          source: (_) => counter,
          builder: (context, count, child) => Text('$count'),
        ),
      ),
    );
    counter.state = 1;
    await tester.pump();

    expect(find.text('1'), findsOneWidget);
  });
}
