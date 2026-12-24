import 'package:async_state/async_state.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:state_widgets/state_widgets.dart';

import '../helpers/test_sources.dart';

typedef _Items = List<String>;

typedef _WidgetFactory = Widget Function(
  TestAsyncSource<_Items> source,
  void Function(ErrorStateDetails details) capture,
);

/// A widget under test, and whether it reads the source it retries.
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
      errorBuilder: (_, details) {
        capture(details);
        return const SizedBox();
      },
      dataBuilder: (_, _, _) => const SizedBox(),
    );
  }),
  _Variant('AsyncStateListener', (source, capture) {
    return AsyncStateListener<_Items>(
      source: (_) => source,
      onError: (_, details) => capture(details),
      child: const SizedBox(),
    );
  }),
  _Variant('AsyncStateConsumer', (source, capture) {
    return AsyncStateConsumer<_Items>(
      source: (_) => source,
      onError: (_, details) => capture(details),
      dataBuilder: (_, _, _) => const SizedBox(),
    );
  }),
  _Variant('AsyncStateView', (source, capture) {
    return StateBuilder<AsyncState<_Items>>(
      source: (_) => source,
      builder: (_, state, _) => AsyncStateView<_Items>(
        state: state,
        errorBuilder: (_, details) {
          capture(details);
          return const SizedBox();
        },
        dataBuilder: (_, _, _) => const SizedBox(),
      ),
    );
  }, hasSource: false),
  _Variant('AsyncStateBuilder.combine', (source, capture) {
    return AsyncStateBuilder.combine(
      source: (_) => source.watch,
      errorBuilder: (_, details) {
        capture(details);
        return const SizedBox();
      },
      dataBuilder: (_, _, _) => const SizedBox(),
    );
  }),
  _Variant('AsyncStateListener.combine', (source, capture) {
    return AsyncStateListener.combine(
      source: (_) => source.watch,
      onError: (_, details) => capture(details),
      child: const SizedBox(),
    );
  }),
  _Variant('AsyncStateConsumer.combine', (source, capture) {
    return AsyncStateConsumer.combine(
      source: (_) => source.watch,
      onError: (_, details) => capture(details),
      dataBuilder: (_, _, _) => const SizedBox(),
    );
  }),
];

/// Shows [variant] for [source], moves [source] to an error with [onRetry],
/// and returns the retry callback the widget delivered.
Future<VoidCallback?> _pumpError(
  WidgetTester tester,
  _Variant variant,
  TestAsyncSource<_Items> source, {
  RetryCallback? onRetry,
}) async {
  ErrorStateDetails? captured;

  await tester.pumpWidget(
    Directionality(
      textDirection: TextDirection.ltr,
      child: variant.createWidget(source, (details) => captured = details),
    ),
  );

  source.emit(
    AsyncError(Exception('Test'), StackTrace.empty, onRetry: onRetry),
  );
  await tester.pump();

  expect(captured, isNotNull);

  return captured!.onRetry;
}

void main() {
  testWidgets(
    'retrying an error without onRetry shows loading, then the data',
    (tester) async {
      final TaskSource<_Items> source = TaskSource(() async {
        await Future<void>.delayed(const Duration(seconds: 1));
        return ['apple'];
      });
      addTearDown(source.dispose);
      await tester.pump(const Duration(seconds: 1));
      source.emit(AsyncError(Exception('failed'), StackTrace.empty));

      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: AsyncStateBuilder<_Items>(
            source: (_) => source,
            loadingBuilder: (_, _) => const Text('loading'),
            errorBuilder: (_, details) => GestureDetector(
              onTap: details.onRetry,
              child: const Text('error'),
            ),
            dataBuilder: (_, items, _) => Text(items.join()),
          ),
        ),
      );

      await tester.tap(find.text('error'));
      await tester.pump();
      expect(find.text('loading'), findsOneWidget);

      await tester.pump(const Duration(seconds: 1));
      expect(find.text('apple'), findsOneWidget);
    },
  );

  group('Async state widgets retry', () {
    for (final _Variant variant in _variants) {
      group(variant.name, () {
        testWidgets('calls the onRetry of AsyncError', (tester) async {
          final TestAsyncSource<_Items> source = TestAsyncSource(
            const AsyncData(['data']),
          );
          int retries = 0;

          final VoidCallback? onRetry = await _pumpError(
            tester,
            variant,
            source,
            onRetry: () => retries++,
          );

          onRetry!();

          expect(retries, 1);
        });

        testWidgets('provides no retry when nothing can retry', (tester) async {
          final TestAsyncSource<_Items> source = TestAsyncSource(
            const AsyncData(['data']),
          );

          expect(await _pumpError(tester, variant, source), isNull);
        });

        if (variant.hasSource) {
          testWidgets('refreshes a source that implements AsyncOperations '
              'when the error has no onRetry', (tester) async {
            final ReloadableAsyncSource<_Items> source = ReloadableAsyncSource(
              const AsyncData(['data']),
            );

            final VoidCallback? onRetry = await _pumpError(
              tester,
              variant,
              source,
            );

            onRetry!();

            expect(source.refreshCount, 1);
            expect(source.rebuildCount, 0);
          });

          testWidgets('leaves no uncaught error when the refresh fails', (
            tester,
          ) async {
            final VoidCallback? onRetry = await _pumpError(
              tester,
              variant,
              FailingAsyncSource(const AsyncData(['data'])),
            );

            onRetry!();
            await tester.pump();

            expect(tester.takeException(), isNull);
          });

          testWidgets('loads the data of a task again', (tester) async {
            int loads = 0;
            final TaskSource<_Items> source = TaskSource(
              () async => ['data${++loads}'],
            );
            addTearDown(source.dispose);
            await tester.pumpAndSettle();

            final VoidCallback? onRetry = await _pumpError(
              tester,
              variant,
              source,
            );

            onRetry!();
            await tester.pumpAndSettle();

            expect(loads, 2);
            expect(source.state.dataOrNull, ['data2']);
          });

          testWidgets('prefers the onRetry of AsyncError over refreshing the '
              'source', (tester) async {
            final ReloadableAsyncSource<_Items> source = ReloadableAsyncSource(
              const AsyncData(['data']),
            );
            int retries = 0;

            final VoidCallback? onRetry = await _pumpError(
              tester,
              variant,
              source,
              onRetry: () => retries++,
            );

            onRetry!();

            expect(retries, 1);
            expect(source.refreshCount, 0);
            expect(source.rebuildCount, 0);
          });
        } else {
          testWidgets('does not refresh a source it does not read', (
            tester,
          ) async {
            final ReloadableAsyncSource<_Items> source = ReloadableAsyncSource(
              const AsyncData(['data']),
            );

            expect(await _pumpError(tester, variant, source), isNull);
          });
        }
      });
    }
  });
}
