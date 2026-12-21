import 'package:async_state/async_state.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:state_widgets/state_widgets.dart';

import '../helpers/test_sources.dart';

typedef _Items = List<String>;

typedef _WidgetFactory = Widget Function(
  TestAsyncSource<_Items> source,
  void Function(VoidCallback? onRefresh) capture,
);

/// A widget under test, and whether it reads the source it refreshes.
class _Variant {
  const _Variant(this.name, this.createWidget, {this.hasSource = true});

  final String name;
  final _WidgetFactory createWidget;
  final bool hasSource;
}

final List<_Variant> _variants = [
  _Variant('AsyncStateBuilder', (source, capture) {
    return AsyncStateBuilder<_Items>(
      source: source,
      emptyBuilder: (_, onRefresh) {
        capture(onRefresh);
        return const SizedBox();
      },
      dataBuilder: (_, _, _) => const SizedBox(),
    );
  }),
  _Variant('AsyncStateBuilder with the default emptyBuilder', (
    source,
    capture,
  ) {
    return AsyncStateWidgetDefaults(
      emptyBuilder: (_, onRefresh, _) {
        capture(onRefresh);
        return const SizedBox();
      },
      child: AsyncStateBuilder<_Items>(
        source: source,
        dataBuilder: (_, _, _) => const SizedBox(),
      ),
    );
  }),
  _Variant('AsyncStateListener', (source, capture) {
    return AsyncStateListener<_Items>(
      source: source,
      onEmpty: (_, onRefresh) => capture(onRefresh),
      child: const SizedBox(),
    );
  }),
  _Variant('AsyncStateConsumer emptyBuilder', (source, capture) {
    return AsyncStateConsumer<_Items>(
      source: source,
      emptyBuilder: (_, onRefresh) {
        capture(onRefresh);
        return const SizedBox();
      },
      dataBuilder: (_, _, _) => const SizedBox(),
    );
  }),
  _Variant('AsyncStateConsumer onEmpty', (source, capture) {
    return AsyncStateConsumer<_Items>(
      source: source,
      onEmpty: (_, onRefresh) => capture(onRefresh),
      dataBuilder: (_, _, _) => const SizedBox(),
    );
  }),
  _Variant('AsyncStateView', (source, capture) {
    return StateBuilder<AsyncState<_Items>>(
      source: source,
      builder: (_, state, _) => AsyncStateView<_Items>(
        state: state,
        emptyBuilder: (_, onRefresh) {
          capture(onRefresh);
          return const SizedBox();
        },
        dataBuilder: (_, _, _) => const SizedBox(),
      ),
    );
  }, hasSource: false),
  _Variant('AsyncStateBuilder.multi', (source, capture) {
    return AsyncStateBuilder.multi(
      source: () => source.watch,
      emptyBuilder: (_, onRefresh) {
        capture(onRefresh);
        return const SizedBox();
      },
      dataBuilder: (_, _, _) => const SizedBox(),
    );
  }),
  _Variant('AsyncStateListener.multi', (source, capture) {
    return AsyncStateListener.multi(
      source: () => source.watch,
      onEmpty: (_, onRefresh) => capture(onRefresh),
      child: const SizedBox(),
    );
  }),
  _Variant('AsyncStateConsumer.multi', (source, capture) {
    return AsyncStateConsumer.multi(
      source: () => source.watch,
      onEmpty: (_, onRefresh) => capture(onRefresh),
      dataBuilder: (_, _, _) => const SizedBox(),
    );
  }),
];

/// Shows [variant] for [source], moves [source] to empty data, and returns
/// the refresh callback the widget delivered.
Future<VoidCallback?> _pumpEmpty(
  WidgetTester tester,
  _Variant variant,
  TestAsyncSource<_Items> source,
) async {
  bool isCaptured = false;
  VoidCallback? captured;

  await tester.pumpWidget(
    Directionality(
      textDirection: TextDirection.ltr,
      child: variant.createWidget(source, (onRefresh) {
        isCaptured = true;
        captured = onRefresh;
      }),
    ),
  );

  source.emit(const AsyncData([]));
  await tester.pump();

  expect(isCaptured, isTrue);

  return captured;
}

Widget _host(Widget child) {
  return Directionality(textDirection: TextDirection.ltr, child: child);
}

void main() {
  group('Async state widgets refresh empty data', () {
    for (final _Variant variant in _variants) {
      group(variant.name, () {
        testWidgets('provides no refresh when the source cannot refresh', (
          tester,
        ) async {
          final TestAsyncSource<_Items> source = TestAsyncSource(
            const AsyncData(['data']),
          );

          expect(await _pumpEmpty(tester, variant, source), isNull);
        });

        if (variant.hasSource) {
          testWidgets('refreshes a source that implements AsyncOperations', (
            tester,
          ) async {
            final RefreshableAsyncSource<_Items> source =
                RefreshableAsyncSource(const AsyncData(['data']));

            final VoidCallback? onRefresh = await _pumpEmpty(
              tester,
              variant,
              source,
            );

            onRefresh!();

            expect(source.refreshCount, 1);
          });
        } else {
          testWidgets('does not refresh a source it does not read', (
            tester,
          ) async {
            final RefreshableAsyncSource<_Items> source =
                RefreshableAsyncSource(const AsyncData(['data']));

            expect(await _pumpEmpty(tester, variant, source), isNull);
          });
        }
      });
    }
  });

  group('onEmpty', () {
    testWidgets('takes empty data instead of onData', (tester) async {
      final TestAsyncSource<_Items> source = TestAsyncSource(
        const AsyncData(['data']),
      );
      final List<String> calls = [];

      await tester.pumpWidget(
        _host(
          AsyncStateListener<_Items>(
            source: source,
            onData: (_, data) => calls.add('data $data'),
            onEmpty: (_, _) => calls.add('empty'),
            child: const SizedBox(),
          ),
        ),
      );

      source.emit(const AsyncData([]));
      await tester.pump();
      source.emit(const AsyncData(['more']));
      await tester.pump();

      expect(calls, ['empty', 'data [more]']);
    });

    testWidgets('leaves empty data to onData without it', (tester) async {
      final TestAsyncSource<_Items> source = TestAsyncSource(
        const AsyncData(['data']),
      );
      final List<_Items> received = [];

      await tester.pumpWidget(
        _host(
          AsyncStateListener<_Items>(
            source: source,
            onData: (_, data) => received.add(data),
            child: const SizedBox(),
          ),
        ),
      );

      source.emit(const AsyncData([]));
      await tester.pump();

      expect(received, [<String>[]]);
    });

    testWidgets('AsyncStateConsumer with handleEmpty false leaves empty data '
        'to onData', (tester) async {
      final TestAsyncSource<_Items> source = TestAsyncSource(
        const AsyncData(['data']),
      );
      final List<_Items> received = [];

      await tester.pumpWidget(
        _host(
          AsyncStateConsumer<_Items>(
            source: source,
            handleEmpty: false,
            onData: (_, data) => received.add(data),
            dataBuilder: (_, _, _) => const SizedBox(),
          ),
        ),
      );

      source.emit(const AsyncData([]));
      await tester.pump();

      expect(received, [<String>[]]);
    });

    test('AsyncStateConsumer asserts when onEmpty is given with handleEmpty '
        'false', () {
      final TestAsyncSource<_Items> source = TestAsyncSource();
      final Matcher throwsHandleEmptyAssertion = throwsA(
        isA<AssertionError>().having(
          (error) => error.message,
          'message',
          'emptyBuilder and onEmpty are never used when handleEmpty is false.',
        ),
      );

      expect(
        () => AsyncStateConsumer<_Items>(
          source: source,
          handleEmpty: false,
          onEmpty: (_, _) {},
          dataBuilder: (_, _, _) => const SizedBox(),
        ),
        throwsHandleEmptyAssertion,
      );
      expect(
        () => AsyncStateConsumer.multi(
          source: () => source.watch,
          handleEmpty: false,
          onEmpty: (_, _) {},
          dataBuilder: (_, _, _) => const SizedBox(),
        ),
        throwsHandleEmptyAssertion,
      );
    });
  });

  group('.multi refresh', () {
    testWidgets('refreshes each source that still has empty data', (
      tester,
    ) async {
      final RefreshableAsyncSource<_Items> fruits = RefreshableAsyncSource(
        const AsyncData([]),
      );
      final RefreshableAsyncSource<_Items> vegetables = RefreshableAsyncSource(
        const AsyncData([]),
      );
      final RefreshableAsyncSource<_Items> nuts = RefreshableAsyncSource(
        const AsyncData(['almond']),
      );
      final TestAsyncSource<_Items> grains = TestAsyncSource(
        const AsyncData([]),
      );
      VoidCallback? onRefresh;

      await tester.pumpWidget(
        _host(
          AsyncStateBuilder.multi(
            source: () =>
                (fruits.watch, vegetables.watch, nuts.watch, grains.watch),
            emptyBuilder: (_, refresh) {
              onRefresh = refresh;
              return const SizedBox();
            },
            dataBuilder: (_, _, _) => const SizedBox(),
          ),
        ),
      );

      // Refreshing reads the states again: vegetables has data by then.
      vegetables.state = const AsyncData(['carrot']);
      onRefresh!();

      expect(fruits.refreshCount, 1);
      expect(vegetables.refreshCount, 0);
      expect(nuts.refreshCount, 0);
    });

    testWidgets('provides a new refresh when another source can refresh', (
      tester,
    ) async {
      final RefreshableAsyncSource<_Items> fruits = RefreshableAsyncSource(
        const AsyncData([]),
      );
      final RefreshableAsyncSource<_Items> vegetables = RefreshableAsyncSource(
        const AsyncData(['carrot']),
      );
      final List<VoidCallback?> received = [];

      await tester.pumpWidget(
        _host(
          AsyncStateListener.multi(
            source: () => (fruits.watch, vegetables.watch),
            onEmpty: (_, onRefresh) => received.add(onRefresh),
            callListenerOnInit: true,
            child: const SizedBox(),
          ),
        ),
      );
      await tester.pump();

      vegetables.emit(const AsyncData([]));
      await tester.pump();

      expect(received, hasLength(2));

      received.last!();

      expect(fruits.refreshCount, 1);
      expect(vegetables.refreshCount, 1);
    });
  });
}
