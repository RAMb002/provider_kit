import 'package:async_state/async_state.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:state_widgets/state_widgets.dart';

import '../helpers/test_sources.dart';

typedef _Items = List<String>;

typedef _WidgetFactory = Widget Function(
  TestAsyncSource<_Items> source,
  void Function(VoidCallback? onReload) capture,
);

/// A widget under test, and whether it reads the source it reloads.
class _Variant {
  const _Variant(this.name, this.createWidget, {this.hasSource = true});

  final String name;
  final _WidgetFactory createWidget;
  final bool hasSource;
}

final List<_Variant> _variants = [
  _Variant('AsyncStateBuilder', (source, capture) {
    return AsyncStateBuilder<_Items>(
      source: (_) => source,
      emptyBuilder: (_, onReload) {
        capture(onReload);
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
      emptyBuilder: (_, onReload, _) {
        capture(onReload);
        return const SizedBox();
      },
      child: AsyncStateBuilder<_Items>(
        source: (_) => source,
        dataBuilder: (_, _, _) => const SizedBox(),
      ),
    );
  }),
  _Variant('AsyncStateListener', (source, capture) {
    return AsyncStateListener<_Items>(
      source: (_) => source,
      onEmpty: (_, onReload) => capture(onReload),
      child: const SizedBox(),
    );
  }),
  _Variant('AsyncStateConsumer emptyBuilder', (source, capture) {
    return AsyncStateConsumer<_Items>(
      source: (_) => source,
      emptyBuilder: (_, onReload) {
        capture(onReload);
        return const SizedBox();
      },
      dataBuilder: (_, _, _) => const SizedBox(),
    );
  }),
  _Variant('AsyncStateConsumer onEmpty', (source, capture) {
    return AsyncStateConsumer<_Items>(
      source: (_) => source,
      onEmpty: (_, onReload) => capture(onReload),
      dataBuilder: (_, _, _) => const SizedBox(),
    );
  }),
  _Variant('AsyncStateView', (source, capture) {
    return StateBuilder<AsyncState<_Items>>(
      source: (_) => source,
      builder: (_, state, _) => AsyncStateView<_Items>(
        state: state,
        emptyBuilder: (_, onReload) {
          capture(onReload);
          return const SizedBox();
        },
        dataBuilder: (_, _, _) => const SizedBox(),
      ),
    );
  }, hasSource: false),
  _Variant('AsyncStateBuilder.combine', (source, capture) {
    return AsyncStateBuilder.combine(
      source: (_) => source.watch,
      emptyBuilder: (_, onReload) {
        capture(onReload);
        return const SizedBox();
      },
      dataBuilder: (_, _, _) => const SizedBox(),
    );
  }),
  _Variant('AsyncStateListener.combine', (source, capture) {
    return AsyncStateListener.combine(
      source: (_) => source.watch,
      onEmpty: (_, onReload) => capture(onReload),
      child: const SizedBox(),
    );
  }),
  _Variant('AsyncStateConsumer.combine', (source, capture) {
    return AsyncStateConsumer.combine(
      source: (_) => source.watch,
      onEmpty: (_, onReload) => capture(onReload),
      dataBuilder: (_, _, _) => const SizedBox(),
    );
  }),
];

/// Shows [variant] for [source], moves [source] to empty data, and returns
/// the reload callback the widget delivered.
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
      child: variant.createWidget(source, (onReload) {
        isCaptured = true;
        captured = onReload;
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
  group('Async state widgets reload empty data', () {
    for (final _Variant variant in _variants) {
      group(variant.name, () {
        testWidgets('provides no reload when the source cannot reload', (
          tester,
        ) async {
          final TestAsyncSource<_Items> source = TestAsyncSource(
            const AsyncData(['data']),
          );

          expect(await _pumpEmpty(tester, variant, source), isNull);
        });

        if (variant.hasSource) {
          testWidgets('rebuilds a source that implements AsyncOperations', (
            tester,
          ) async {
            final ReloadableAsyncSource<_Items> source = ReloadableAsyncSource(
              const AsyncData(['data']),
            );

            final VoidCallback? onReload = await _pumpEmpty(
              tester,
              variant,
              source,
            );

            onReload!();

            expect(source.rebuildCount, 1);
            expect(source.refreshCount, 0);
          });

          testWidgets('leaves no uncaught error when the rebuild fails', (
            tester,
          ) async {
            final VoidCallback? onReload = await _pumpEmpty(
              tester,
              variant,
              FailingAsyncSource(const AsyncData(['data'])),
            );

            onReload!();
            await tester.pump();

            expect(tester.takeException(), isNull);
          });
        } else {
          testWidgets('does not reload a source it does not read', (
            tester,
          ) async {
            final ReloadableAsyncSource<_Items> source = ReloadableAsyncSource(
              const AsyncData(['data']),
            );

            expect(await _pumpEmpty(tester, variant, source), isNull);
          });
        }
      });
    }
  });

  group('Reloading empty data from a task', () {
    testWidgets('shows loading, then the new result', (tester) async {
      List<String> next = [];
      final TaskSource<_Items> source = TaskSource(() async {
        await Future<void>.delayed(const Duration(seconds: 1));
        return next;
      });
      addTearDown(source.dispose);

      await tester.pumpWidget(
        _host(
          AsyncStateBuilder<_Items>(
            source: (_) => source,
            loadingBuilder: (_, _) => const Text('loading'),
            emptyBuilder: (_, onReload) =>
                GestureDetector(onTap: onReload, child: const Text('empty')),
            dataBuilder: (_, items, _) => Text(items.join()),
          ),
        ),
      );
      await tester.pump(const Duration(seconds: 1));
      expect(find.text('empty'), findsOneWidget);

      next = ['apple'];
      await tester.tap(find.text('empty'));
      await tester.pump();
      expect(find.text('loading'), findsOneWidget);

      await tester.pump(const Duration(seconds: 1));
      expect(find.text('apple'), findsOneWidget);
    });

    testWidgets('shows the error when the reload fails', (tester) async {
      bool fails = false;
      final TaskSource<_Items> source = TaskSource(() async {
        await Future<void>.delayed(const Duration(seconds: 1));
        if (fails) throw StateError('failed');
        return <String>[];
      });
      addTearDown(source.dispose);

      await tester.pumpWidget(
        _host(
          AsyncStateBuilder<_Items>(
            source: (_) => source,
            loadingBuilder: (_, _) => const Text('loading'),
            errorBuilder: (_, details) => const Text('error'),
            emptyBuilder: (_, onReload) =>
                GestureDetector(onTap: onReload, child: const Text('empty')),
            dataBuilder: (_, _, _) => const SizedBox(),
          ),
        ),
      );
      await tester.pump(const Duration(seconds: 1));

      fails = true;
      await tester.tap(find.text('empty'));
      await tester.pump(const Duration(seconds: 1));

      expect(find.text('error'), findsOneWidget);
    });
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
            source: (_) => source,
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
            source: (_) => source,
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
            source: (_) => source,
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
          source: (_) => source,
          handleEmpty: false,
          onEmpty: (_, _) {},
          dataBuilder: (_, _, _) => const SizedBox(),
        ),
        throwsHandleEmptyAssertion,
      );
      expect(
        () => AsyncStateConsumer.combine(
          source: (_) => source.watch,
          handleEmpty: false,
          onEmpty: (_, _) {},
          dataBuilder: (_, _, _) => const SizedBox(),
        ),
        throwsHandleEmptyAssertion,
      );
    });
  });

  group('.combine reload', () {
    testWidgets('rebuilds each source that still has empty data', (
      tester,
    ) async {
      final ReloadableAsyncSource<_Items> fruits = ReloadableAsyncSource(
        const AsyncData([]),
      );
      final ReloadableAsyncSource<_Items> vegetables = ReloadableAsyncSource(
        const AsyncData([]),
      );
      final ReloadableAsyncSource<_Items> nuts = ReloadableAsyncSource(
        const AsyncData(['almond']),
      );
      final TestAsyncSource<_Items> grains = TestAsyncSource(
        const AsyncData([]),
      );
      VoidCallback? onReload;

      await tester.pumpWidget(
        _host(
          AsyncStateBuilder.combine(
            source: (_) =>
                (fruits.watch, vegetables.watch, nuts.watch, grains.watch),
            emptyBuilder: (_, reload) {
              onReload = reload;
              return const SizedBox();
            },
            dataBuilder: (_, _, _) => const SizedBox(),
          ),
        ),
      );

      // Reloading reads the states again: vegetables has data by then.
      vegetables.state = const AsyncData(['carrot']);
      onReload!();

      expect(fruits.rebuildCount, 1);
      expect(vegetables.rebuildCount, 0);
      expect(nuts.rebuildCount, 0);
    });

    testWidgets('provides a new reload when another source can reload', (
      tester,
    ) async {
      final ReloadableAsyncSource<_Items> fruits = ReloadableAsyncSource(
        const AsyncData([]),
      );
      final ReloadableAsyncSource<_Items> vegetables = ReloadableAsyncSource(
        const AsyncData(['carrot']),
      );
      final List<VoidCallback?> received = [];

      await tester.pumpWidget(
        _host(
          AsyncStateListener.combine(
            source: (_) => (fruits.watch, vegetables.watch),
            onEmpty: (_, onReload) => received.add(onReload),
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

      expect(fruits.rebuildCount, 1);
      expect(vegetables.rebuildCount, 1);
    });
  });
}
