import 'package:async_state/async_state.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:state_widgets/state_widgets.dart';

import '../helpers/test_sources.dart';

Widget _host(Widget child) {
  return Directionality(textDirection: TextDirection.ltr, child: child);
}

/// Builds [data] with an emptyBuilder, and shows which builder ran.
Widget _builder<T>(T data, {bool handleEmpty = true}) {
  return _host(
    AsyncStateView<T>(
      state: AsyncData(data),
      handleEmpty: handleEmpty,
      emptyBuilder: handleEmpty ? (_, _) => const Text('empty') : null,
      dataBuilder: (_, _, _) => const Text('data'),
    ),
  );
}

Matcher _throwsHandleEmptyAssertion() {
  return throwsA(
    isA<AssertionError>().having(
      (error) => error.message,
      'message',
      endsWith('never used when handleEmpty is false.'),
    ),
  );
}

void main() {
  group('Empty data', () {
    testWidgets('an empty Iterable is empty', (tester) async {
      await tester.pumpWidget(_builder<List<int>>(const []));
      expect(find.text('empty'), findsOneWidget);

      await tester.pumpWidget(_builder<Set<int>>(const {}));
      expect(find.text('empty'), findsOneWidget);

      await tester.pumpWidget(_builder<Iterable<int>>(Iterable.empty()));
      expect(find.text('empty'), findsOneWidget);
    });

    testWidgets('an empty Map is empty', (tester) async {
      await tester.pumpWidget(_builder<Map<String, int>>(const {}));

      expect(find.text('empty'), findsOneWidget);
    });

    testWidgets('a collection with elements is not empty', (tester) async {
      await tester.pumpWidget(_builder<List<int>>(const [1]));
      expect(find.text('data'), findsOneWidget);

      await tester.pumpWidget(_builder<Map<String, int>>(const {'a': 1}));
      expect(find.text('data'), findsOneWidget);
    });

    testWidgets('other data is never empty', (tester) async {
      await tester.pumpWidget(_builder<String>(''));
      expect(find.text('data'), findsOneWidget);

      await tester.pumpWidget(_builder<int>(0));
      expect(find.text('data'), findsOneWidget);

      await tester.pumpWidget(_builder<String?>(null));
      expect(find.text('data'), findsOneWidget);
    });

    testWidgets('shows the built-in empty widget when no emptyBuilder exists', (
      tester,
    ) async {
      bool isDataBuilt = false;

      await tester.pumpWidget(
        _host(
          AsyncStateView<List<int>>(
            state: const AsyncData([]),
            dataBuilder: (_, _, _) {
              isDataBuilt = true;
              return const SizedBox();
            },
          ),
        ),
      );

      expect(find.text('No data found'), findsOneWidget);
      expect(isDataBuilt, isFalse);
    });

    testWidgets('prefers the widget emptyBuilder over the default', (
      tester,
    ) async {
      await tester.pumpWidget(
        _host(
          AsyncStateWidgetDefaults(
            emptyBuilder: (_, _, _) => const Text('default empty'),
            child: AsyncStateView<List<int>>(
              state: const AsyncData([]),
              emptyBuilder: (_, _) => const Text('widget empty'),
              dataBuilder: (_, _, _) => const Text('data'),
            ),
          ),
        ),
      );

      expect(find.text('widget empty'), findsOneWidget);
      expect(find.text('default empty'), findsNothing);
    });

    testWidgets('handleEmpty false builds the data over a default '
        'emptyBuilder', (tester) async {
      final TestAsyncSource<List<int>> source = TestAsyncSource(
        const AsyncData([]),
      );

      await tester.pumpWidget(
        _host(
          AsyncStateWidgetDefaults(
            emptyBuilder: (_, _, _) => const Text('default empty'),
            child: Column(
              children: [
                AsyncStateBuilder<List<int>>(
                  source: (_) => source,
                  handleEmpty: false,
                  dataBuilder: (_, _, _) => const Text('builder data'),
                ),
                AsyncStateConsumer<List<int>>(
                  source: (_) => source,
                  handleEmpty: false,
                  dataBuilder: (_, _, _) => const Text('consumer data'),
                ),
                AsyncStateBuilder.combine(
                  source: (_) => source.watch,
                  handleEmpty: false,
                  dataBuilder: (_, _, _) => const Text('combined builder data'),
                ),
                AsyncStateConsumer.combine(
                  source: (_) => source.watch,
                  handleEmpty: false,
                  dataBuilder: (_, _, _) => const Text('combined consumer data'),
                ),
              ],
            ),
          ),
        ),
      );

      expect(find.text('default empty'), findsNothing);
      expect(find.text('builder data'), findsOneWidget);
      expect(find.text('consumer data'), findsOneWidget);
      expect(find.text('combined builder data'), findsOneWidget);
      expect(find.text('combined consumer data'), findsOneWidget);
    });

    test('every building widget asserts when emptyBuilder is given with '
        'handleEmpty false', () {
      final TestAsyncSource<List<int>> source = TestAsyncSource(
        const AsyncData([]),
      );

      Widget emptyBuilder(BuildContext context, VoidCallback? onReload) {
        return const SizedBox();
      }

      Widget dataBuilder(BuildContext context, Object? data, Widget? child) {
        return const SizedBox();
      }

      expect(
        () => AsyncStateBuilder<List<int>>(
          source: (_) => source,
          handleEmpty: false,
          emptyBuilder: emptyBuilder,
          dataBuilder: dataBuilder,
        ),
        _throwsHandleEmptyAssertion(),
      );
      expect(
        () => AsyncStateConsumer<List<int>>(
          source: (_) => source,
          handleEmpty: false,
          emptyBuilder: emptyBuilder,
          dataBuilder: dataBuilder,
        ),
        _throwsHandleEmptyAssertion(),
      );
      expect(
        () => AsyncStateBuilder.combine(
          source: (_) => source.watch,
          handleEmpty: false,
          emptyBuilder: emptyBuilder,
          dataBuilder: dataBuilder,
        ),
        _throwsHandleEmptyAssertion(),
      );
      expect(
        () => AsyncStateConsumer.combine(
          source: (_) => source.watch,
          handleEmpty: false,
          emptyBuilder: emptyBuilder,
          dataBuilder: dataBuilder,
        ),
        _throwsHandleEmptyAssertion(),
      );
    });
  });
}
