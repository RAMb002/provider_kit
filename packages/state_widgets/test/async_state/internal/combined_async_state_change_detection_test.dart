import 'package:async_state/async_state.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:state_widgets/state_widgets.dart';

import '../../helpers/test_sources.dart';

void main() {
  group('CombinedAsyncState change detection', () {
    testWidgets(
      'does not rebuild or listen when an equal AsyncData is delivered',
      (tester) async {
        final TestAsyncSource<String> source1 = TestAsyncSource(
          const AsyncData('one'),
        );
        final TestAsyncSource<String> source2 = TestAsyncSource(
          const AsyncData('two'),
        );
        final TestAsyncSource<String> source3 = TestAsyncSource(
          const AsyncData('three'),
        );
        final TestAsyncSource<String> source4 = TestAsyncSource(
          const AsyncData('four'),
        );

        int buildCount = 0;
        int listenerCount = 0;

        await tester.pumpWidget(
          _buildConsumer(
            // A record compares by value, unlike a list literal.
            sources: (_) =>
                (source1.watch, source2.watch, source3.watch, source4.watch),
            onBuild: () => buildCount++,
            onListen: () => listenerCount++,
          ),
        );

        expect(buildCount, 1);
        expect(listenerCount, 0);

        // A new AsyncData object with the same value, delivered even though it
        // is equal.
        // ignore: prefer_const_constructors
        source2.emit(AsyncData('two'));
        source2.notify();
        await tester.pump();

        expect(buildCount, 1);
        expect(listenerCount, 0);
      },
    );

    testWidgets('rebuilds and listens when one of four Data sources changes', (
      tester,
    ) async {
      final TestAsyncSource<String> source1 = TestAsyncSource(
        const AsyncData('one'),
      );
      final TestAsyncSource<String> source2 = TestAsyncSource(
        const AsyncData('two'),
      );
      final TestAsyncSource<String> source3 = TestAsyncSource(
        const AsyncData('three'),
      );
      final TestAsyncSource<String> source4 = TestAsyncSource(
        const AsyncData('four'),
      );

      int buildCount = 0;
      int listenerCount = 0;

      await tester.pumpWidget(
        _buildConsumer(
          sources: (_) => [
            source1.watch,
            source2.watch,
            source3.watch,
            source4.watch,
          ],
          onBuild: () => buildCount++,
          onListen: () => listenerCount++,
        ),
      );
      expect(buildCount, 1);
      source3.emit(const AsyncData('three-new'));
      await tester.pump();

      expect(buildCount, 2);
      expect(listenerCount, 1);
    });

    testWidgets(
      'does not react when a later Loading message changes but the aggregate stays the same',
      (tester) async {
        final TestAsyncSource<String> source1 = TestAsyncSource(
          const AsyncLoading('First', 0.2),
        );
        final TestAsyncSource<String> source2 = TestAsyncSource(
          const AsyncLoading('Second', 0.8),
        );
        final TestAsyncSource<String> source3 = TestAsyncSource(
          const AsyncData('three'),
        );
        final TestAsyncSource<String> source4 = TestAsyncSource(
          const AsyncData('four'),
        );

        int buildCount = 0;
        int listenerCount = 0;

        await tester.pumpWidget(
          _buildConsumer(
            sources: (_) => [
              source1.watch,
              source2.watch,
              source3.watch,
              source4.watch,
            ],
            onBuild: () => buildCount++,
            onListen: () => listenerCount++,
          ),
        );

        expect(buildCount, 1);

        // The combined record/list state changes, but the first loading
        // message and average progress remain unchanged.
        source2.emit(const AsyncLoading('Second changed', 0.8));
        await tester.pump();

        expect(buildCount, 1);
        expect(listenerCount, 0);
      },
    );

    testWidgets('reacts when Loading aggregate progress changes', (
      tester,
    ) async {
      final TestAsyncSource<String> source1 = TestAsyncSource(
        const AsyncLoading('First', 0.2),
      );
      final TestAsyncSource<String> source2 = TestAsyncSource(
        const AsyncLoading('Second', 0.8),
      );
      final TestAsyncSource<String> source3 = TestAsyncSource(
        const AsyncData('three'),
      );
      final TestAsyncSource<String> source4 = TestAsyncSource(
        const AsyncData('four'),
      );

      int buildCount = 0;
      int listenerCount = 0;

      await tester.pumpWidget(
        _buildConsumer(
          sources: (_) => [
            source1.watch,
            source2.watch,
            source3.watch,
            source4.watch,
          ],
          onBuild: () => buildCount++,
          onListen: () => listenerCount++,
        ),
      );

      source2.emit(const AsyncLoading('Second', 0.9));
      await tester.pump();

      expect(buildCount, 2);
      expect(listenerCount, 1);
    });

    testWidgets('reacts when the first Loading source message changes', (
      tester,
    ) async {
      final TestAsyncSource<String> source1 = TestAsyncSource(
        const AsyncLoading('First', 0.2),
      );
      final TestAsyncSource<String> source2 = TestAsyncSource(
        const AsyncLoading('Second', 0.8),
      );
      final TestAsyncSource<String> source3 = TestAsyncSource(
        const AsyncData('three'),
      );
      final TestAsyncSource<String> source4 = TestAsyncSource(
        const AsyncData('four'),
      );

      int buildCount = 0;
      int listenerCount = 0;

      await tester.pumpWidget(
        _buildConsumer(
          sources: (_) => [
            source1.watch,
            source2.watch,
            source3.watch,
            source4.watch,
          ],
          onBuild: () => buildCount++,
          onListen: () => listenerCount++,
        ),
      );

      source1.emit(const AsyncLoading('First changed', 0.2));
      await tester.pump();

      expect(buildCount, 2);
      expect(listenerCount, 1);
    });

    testWidgets(
      'does not react when an empty source notifies without a change',
      (tester) async {
        final TestAsyncSource<List<String>> source1 = TestAsyncSource(
          const AsyncData([]),
        );
        final TestAsyncSource<List<String>> source2 = TestAsyncSource(
          const AsyncData(['two']),
        );

        int buildCount = 0;
        int listenerCount = 0;

        await tester.pumpWidget(
          _buildConsumer(
            // A record compares by value, unlike a list literal.
            sources: (_) => (source1.watch, source2.watch),
            onBuild: () => buildCount++,
            onListen: () => listenerCount++,
          ),
        );

        source1.notify();
        await tester.pump();

        expect(buildCount, 1);
        expect(listenerCount, 0);
      },
    );

    testWidgets('reacts when an empty source receives data', (tester) async {
      final TestAsyncSource<List<String>> source1 = TestAsyncSource(
        const AsyncData([]),
      );
      final TestAsyncSource<List<String>> source2 = TestAsyncSource(
        const AsyncData(['two']),
      );

      int buildCount = 0;
      int listenerCount = 0;

      await tester.pumpWidget(
        _buildConsumer(
          sources: (_) => [source1.watch, source2.watch],
          onBuild: () => buildCount++,
          onListen: () => listenerCount++,
        ),
      );

      source1.emit(const AsyncData(['one']));
      await tester.pump();

      expect(buildCount, 2);
      expect(listenerCount, 1);
    });

    testWidgets(
      'reacts when the data becomes empty or not empty while the combined '
      'value stays equal',
      (tester) async {
        final TestAsyncSource<List<String>> source1 = TestAsyncSource(
          const AsyncData(['one']),
        );
        final TestAsyncSource<List<String>> source2 = TestAsyncSource(
          const AsyncData(['two']),
        );

        int buildCount = 0;
        int listenerCount = 0;

        await tester.pumpWidget(
          _buildConsumer(
            sources: (_) {
              source1.watch;
              source2.watch;

              // Keep the combined value equal: only the emptiness changes.
              return 0;
            },
            onBuild: () => buildCount++,
            onListen: () => listenerCount++,
          ),
        );

        source1.emit(const AsyncData([]));
        await tester.pump();

        expect(buildCount, 2);
        expect(listenerCount, 1);

        // Still empty: a second source with empty data changes nothing.
        source2.emit(const AsyncData([]));
        await tester.pump();

        // Still empty, because source2 has empty data.
        source1.emit(const AsyncData(['one']));
        await tester.pump();

        expect(buildCount, 2);
        expect(listenerCount, 1);

        source2.emit(const AsyncData(['two']));
        await tester.pump();

        expect(buildCount, 3);
        expect(listenerCount, 2);
      },
    );

    testWidgets(
      'ignores changes to a later Error when first error details and retry set stay the same',
      (tester) async {
        final StateError firstError = StateError('first');
        final StackTrace firstStackTrace = StackTrace.current;

        final StateError secondError = StateError('second');
        final StackTrace secondStackTrace = StackTrace.current;

        final StateError changedSecondError = StateError('second-changed');
        final StackTrace changedSecondStackTrace = StackTrace.current;

        int firstRetryCalls = 0;
        int secondRetryCalls = 0;

        final TestAsyncSource<String> source1 = TestAsyncSource(
          AsyncError(
            firstError,
            firstStackTrace,
            errorInfo: const ErrorInfo(message: 'First'),
            onRetry: () => firstRetryCalls++,
          ),
        );

        final TestAsyncSource<String> source2 = TestAsyncSource(
          AsyncError(
            secondError,
            secondStackTrace,
            errorInfo: const ErrorInfo(message: 'Second'),
            onRetry: () => secondRetryCalls++,
          ),
        );

        final TestAsyncSource<String> source3 = TestAsyncSource(
          const AsyncData('three'),
        );

        final TestAsyncSource<String> source4 = TestAsyncSource(
          const AsyncData('four'),
        );

        int buildCount = 0;
        int listenerCount = 0;

        ErrorInfo? builtErrorInfo;
        Object? builtError;
        StackTrace? builtStackTrace;

        await tester.pumpWidget(
          _buildConsumer(
            sources: (_) => [
              source1.watch,
              source2.watch,
              source3.watch,
              source4.watch,
            ],
            onBuild: () => buildCount++,
            onListen: () => listenerCount++,
            onErrorBuilder: (_, details) {
              builtErrorInfo = details.errorInfo;
              builtError = details.error;
              builtStackTrace = details.stackTrace;
              return const SizedBox();
            },
          ),
        );

        expect(buildCount, 1);
        expect(listenerCount, 0);

        // The first Error source supplies the aggregate details.
        expect(builtErrorInfo!.message, 'First');
        expect(builtError, same(firstError));
        expect(builtStackTrace, same(firstStackTrace));

        // Change every detail of the later Error source.
        // Its retry callback remains available, so the retryable source set
        // is unchanged.
        source2.emit(
          AsyncError(
            changedSecondError,
            changedSecondStackTrace,
            errorInfo: const ErrorInfo(message: 'Second changed'),
            onRetry: () => secondRetryCalls++,
          ),
        );

        await tester.pump();

        // The aggregate remains unchanged because source1 is still the
        // first Error source and the retryable source set is unchanged.
        expect(buildCount, 1);
        expect(listenerCount, 0);

        expect(builtErrorInfo!.message, 'First');
        expect(builtError, same(firstError));
        expect(builtStackTrace, same(firstStackTrace));

        // Removing the later source's retry callback changes the retryable
        // source set, so the aggregate now meaningfully changes.
        source2.emit(
          AsyncError(
            changedSecondError,
            changedSecondStackTrace,
            errorInfo: const ErrorInfo(message: 'Second changed'),
          ),
        );

        await tester.pump();

        expect(buildCount, 2);
        expect(listenerCount, 1);

        // The first Error source still supplies the aggregate details.
        expect(builtErrorInfo!.message, 'First');
        expect(builtError, same(firstError));
        expect(builtStackTrace, same(firstStackTrace));

        // Changing the first Error source's details changes the aggregate.
        final StateError changedFirstError = StateError('first-changed');

        source1.emit(
          AsyncError(
            changedFirstError,
            firstStackTrace,
            errorInfo: const ErrorInfo(message: 'First changed'),
            onRetry: () => firstRetryCalls++,
          ),
        );

        await tester.pump();

        expect(buildCount, 3);
        expect(listenerCount, 2);

        expect(builtErrorInfo!.message, 'First changed');
        expect(builtError, same(changedFirstError));
        expect(builtStackTrace, same(firstStackTrace));
      },
    );
    testWidgets(
      'reacts when a retryable Error source is removed from the retry set',
      (tester) async {
        int firstRetryCalls = 0;
        int secondRetryCalls = 0;

        final StateError firstError = StateError('first');
        final StateError secondError = StateError('second');

        final StackTrace firstStackTrace = StackTrace.current;
        final StackTrace secondStackTrace = StackTrace.current;

        final TestAsyncSource<String> source1 = TestAsyncSource(
          AsyncError(
            firstError,
            firstStackTrace,
            onRetry: () => firstRetryCalls++,
          ),
        );

        final TestAsyncSource<String> source2 = TestAsyncSource(
          AsyncError(
            secondError,
            secondStackTrace,
            onRetry: () => secondRetryCalls++,
          ),
        );

        final TestAsyncSource<String> source3 = TestAsyncSource(
          const AsyncData('three'),
        );

        int buildCount = 0;
        int listenerCount = 0;

        await tester.pumpWidget(
          _buildConsumer(
            sources: (_) => [source1.watch, source2.watch, source3.watch],
            onBuild: () => buildCount++,
            onListen: () => listenerCount++,
          ),
        );

        expect(buildCount, 1);

        source2.emit(const AsyncData('two'));
        await tester.pump();

        expect(buildCount, 2);
        expect(listenerCount, 1);

        // The first source remains retryable.
        expect(firstRetryCalls, 0);
        expect(secondRetryCalls, 0);
      },
    );

    testWidgets(
      'uses the latest retry callback from a later error source without rebuilding or listening again',
      (tester) async {
        int firstRetryCalls = 0;
        int oldSecondRetryCalls = 0;
        int newSecondRetryCalls = 0;

        final TestAsyncSource<String> source1 = TestAsyncSource(
          AsyncError(
            StateError('first'),
            StackTrace.current,
            errorInfo: const ErrorInfo(message: 'First'),
            onRetry: () => firstRetryCalls++,
          ),
        );

        final StateError secondError = StateError('second');
        final StackTrace secondStackTrace = StackTrace.current;
        const ErrorInfo secondErrorInfo = ErrorInfo(message: 'Second');

        final TestAsyncSource<String> source2 = TestAsyncSource(
          AsyncError(
            secondError,
            secondStackTrace,
            errorInfo: secondErrorInfo,
            onRetry: () => oldSecondRetryCalls++,
          ),
        );

        int buildCount = 0;
        int listenerCount = 0;

        VoidCallback? errorBuilderRetry;
        VoidCallback? errorListenerRetry;

        await tester.pumpWidget(
          _buildConsumer(
            sources: (_) => [source1.watch, source2.watch],
            onBuild: () => buildCount++,
            onListen: () => listenerCount++,
            callListenerOnInit: true,
            onErrorBuilder: (_, details) {
              errorBuilderRetry = details.onRetry;
              return const SizedBox();
            },
            onErrorListener: (_, details) {
              errorListenerRetry = details.onRetry;
            },
          ),
        );

        expect(buildCount, 1);
        expect(listenerCount, 1);
        expect(errorBuilderRetry, isNotNull);
        expect(errorListenerRetry, isNotNull);
        source2.emit(
          AsyncError(
            secondError,
            secondStackTrace,
            errorInfo: secondErrorInfo,
            onRetry: () => newSecondRetryCalls++,
          ),
        );

        await tester.pump();

        expect(buildCount, 1);
        expect(listenerCount, 1);

        errorBuilderRetry!.call();

        expect(firstRetryCalls, 1);
        expect(oldSecondRetryCalls, 0);
        expect(newSecondRetryCalls, 1);

        errorListenerRetry!.call();

        expect(firstRetryCalls, 2);
        expect(oldSecondRetryCalls, 0);
        expect(newSecondRetryCalls, 2);
      },
    );

    testWidgets('reacts when the set of retryable Error sources changes', (
      tester,
    ) async {
      final StateError firstError = StateError('first');
      final StackTrace firstStackTrace = StackTrace.current;

      final StateError secondError = StateError('second');
      final StackTrace secondStackTrace = StackTrace.current;

      int firstRetryCalls = 0;
      int secondRetryCalls = 0;

      final TestAsyncSource<String> source1 = TestAsyncSource(
        AsyncError(
          firstError,
          firstStackTrace,
          errorInfo: const ErrorInfo(message: 'First'),
          onRetry: () => firstRetryCalls++,
        ),
      );

      final TestAsyncSource<String> source2 = TestAsyncSource(
        AsyncError(
          secondError,
          secondStackTrace,
          errorInfo: const ErrorInfo(message: 'Second'),
        ),
      );

      int buildCount = 0;
      int listenerCount = 0;

      await tester.pumpWidget(
        _buildConsumer(
          sources: (_) => [source1.watch, source2.watch],
          onBuild: () => buildCount++,
          onListen: () => listenerCount++,
        ),
      );

      expect(buildCount, 1);
      expect(listenerCount, 0);

      // Add a retry operation to the later Error source.
      source2.emit(
        AsyncError(
          secondError,
          secondStackTrace,
          errorInfo: const ErrorInfo(message: 'Second'),
          onRetry: () => secondRetryCalls++,
        ),
      );

      await tester.pump();

      expect(buildCount, 2);
      expect(listenerCount, 1);

      // Remove the retry operation again.
      source2.emit(
        AsyncError(
          secondError,
          secondStackTrace,
          errorInfo: const ErrorInfo(message: 'Second'),
        ),
      );

      await tester.pump();

      expect(buildCount, 3);
      expect(listenerCount, 2);
    });

    testWidgets(
      'reacts when the aggregate enters AsyncInitial and ignores repeated AsyncInitial',
      (tester) async {
        final TestAsyncSource<String> source1 = TestAsyncSource(
          const AsyncData('one'),
        );
        final TestAsyncSource<String> source2 = TestAsyncSource(
          const AsyncData('two'),
        );
        final TestAsyncSource<String> source3 = TestAsyncSource(
          const AsyncData('three'),
        );
        final TestAsyncSource<String> source4 = TestAsyncSource(
          const AsyncData('four'),
        );

        int buildCount = 0;
        int listenerCount = 0;

        await tester.pumpWidget(
          _buildConsumer(
            sources: (_) => [
              source1.watch,
              source2.watch,
              source3.watch,
              source4.watch,
            ],
            onBuild: () => buildCount++,
            onListen: () => listenerCount++,
          ),
        );

        expect(buildCount, 1);
        expect(listenerCount, 0);

        // Data → Initial changes the aggregate.
        source1.emit(const AsyncInitial());
        await tester.pump();

        expect(buildCount, 2);
        expect(listenerCount, 1);

        // Repeated Initial does not change the aggregate.
        source1.emit(const AsyncInitial());
        await tester.pump();

        expect(buildCount, 2);
        expect(listenerCount, 1);

        // Initial → Loading changes the aggregate again.
        source1.emit(const AsyncLoading('loading', 0.2));
        await tester.pump();

        expect(buildCount, 3);
        expect(listenerCount, 2);
      },
    );

    testWidgets(
      'reacts to an aggregate change even when combined T stays equal',
      (tester) async {
        final TestAsyncSource<String> source1 = TestAsyncSource(
          const AsyncData('one'),
        );
        final TestAsyncSource<String> source2 = TestAsyncSource(
          const AsyncData('two'),
        );
        final TestAsyncSource<String> source3 = TestAsyncSource(
          const AsyncData('three'),
        );
        final TestAsyncSource<String> source4 = TestAsyncSource(
          const AsyncData('four'),
        );

        int buildCount = 0;
        int listenerCount = 0;

        await tester.pumpWidget(
          _buildConsumer<bool>(
            sources: (_) {
              source1.watch;
              source2.watch;
              source3.watch;
              source4.watch;

              return true;
            },
            onBuild: () => buildCount++,
            onListen: () => listenerCount++,
          ),
        );

        expect(buildCount, 1);

        source3.emit(const AsyncLoading('loading', 0.2));
        await tester.pump();

        expect(buildCount, 2);
        expect(listenerCount, 1);

        source3.emit(const AsyncLoading('loading', 0.2));
        await tester.pump();

        expect(buildCount, 2);
        expect(listenerCount, 1);

        source3.emit(const AsyncLoading('loading', 0.4));
        await tester.pump();

        expect(buildCount, 3);
        expect(listenerCount, 2);
      },
    );

    testWidgets(
      'ignores a combined T change while the aggregate remains Loading',
      (tester) async {
        final TestAsyncSource<String> source1 = TestAsyncSource(
          const AsyncLoading('First', 0.2),
        );
        final TestAsyncSource<String> source2 = TestAsyncSource(
          const AsyncLoading('Second', 0.8),
        );

        int buildCount = 0;
        int listenerCount = 0;

        await tester.pumpWidget(
          _buildConsumer(
            sources: (_) => (first: source1.watch, second: source2.watch),
            onBuild: () => buildCount++,
            onListen: () => listenerCount++,
          ),
        );

        expect(buildCount, 1);

        // T changes because the second AsyncState changes.
        // The aggregate does not change because source1 remains the first
        // Loading source and the average progress remains 0.5.
        source2.emit(const AsyncLoading('Second changed', 0.8));
        await tester.pump();

        expect(buildCount, 1);
        expect(listenerCount, 0);
      },
    );

    testWidgets(
      'evaluates listenWhen and buildWhen only after a meaningful change',
      (tester) async {
        final TestAsyncSource<String> source = TestAsyncSource(
          const AsyncLoading('loading', 0.2),
        );

        int buildCount = 0;
        int listenerCount = 0;
        int listenWhenCalls = 0;
        int rebuildWhenCalls = 0;

        await tester.pumpWidget(
          _buildConsumer(
            sources: (_) => source.watch,
            onBuild: () => buildCount++,
            onListen: () => listenerCount++,
            listenWhen: (_, _) {
              listenWhenCalls++;
              return false;
            },
            buildWhen: (_, _) {
              rebuildWhenCalls++;
              return false;
            },
          ),
        );

        expect(buildCount, 1);
        expect(listenerCount, 0);
        expect(listenWhenCalls, 0);
        expect(rebuildWhenCalls, 0);

        // Same aggregate.
        source.emit(const AsyncLoading('loading', 0.2));
        await tester.pump();

        expect(buildCount, 1);
        expect(listenerCount, 0);
        expect(listenWhenCalls, 0);
        expect(rebuildWhenCalls, 0);

        // Aggregate changed, so both user filters are evaluated.
        source.emit(const AsyncLoading('loading', 0.3));
        await tester.pump();

        expect(buildCount, 1);
        expect(listenerCount, 0);
        expect(listenWhenCalls, 1);
        expect(rebuildWhenCalls, 1);
      },
    );

    testWidgets('applies listenWhen and buildWhen independently', (
      tester,
    ) async {
      final TestAsyncSource<String> source = TestAsyncSource(
        const AsyncLoading('loading', 0.2),
      );

      int buildCount = 0;
      int listenerCount = 0;

      bool allowBuild = true;
      bool allowListen = false;

      await tester.pumpWidget(
        _buildConsumer(
          sources: (_) => source.watch,
          onBuild: () => buildCount++,
          onListen: () => listenerCount++,
          listenWhen: (_, _) => allowListen,
          buildWhen: (_, _) => allowBuild,
        ),
      );

      expect(buildCount, 1);
      expect(listenerCount, 0);

      // Rebuild only.
      source.emit(const AsyncLoading('loading', 0.3));
      await tester.pump();

      expect(buildCount, 2);
      expect(listenerCount, 0);

      // Listen only.
      allowBuild = false;
      allowListen = true;

      source.emit(const AsyncLoading('loading', 0.4));
      await tester.pump();

      expect(buildCount, 2);
      expect(listenerCount, 1);
    });

    testWidgets('passes the correct previous and current states to filters', (
      tester,
    ) async {
      final TestAsyncSource<String> source = TestAsyncSource(
        const AsyncLoading('loading', 0.2),
      );

      final List<(double?, double?)> listenTransitions = [];
      final List<(double?, double?)> rebuildTransitions = [];

      int buildCount = 0;
      int listenerCount = 0;

      double? progressOf(Object? state) {
        return state is AsyncLoading<String> ? state.progress : null;
      }

      await tester.pumpWidget(
        _buildConsumer(
          sources: (_) => source.watch,
          onBuild: () => buildCount++,
          onListen: () => listenerCount++,
          listenWhen: (previous, current) {
            listenTransitions.add((progressOf(previous), progressOf(current)));
            return false;
          },
          buildWhen: (previous, current) {
            rebuildTransitions.add((progressOf(previous), progressOf(current)));
            return false;
          },
        ),
      );

      expect(buildCount, 1);
      expect(listenerCount, 0);

      // First update: 0.2 -> 0.3.
      source.emit(const AsyncLoading('loading', 0.3));
      await tester.pump();

      expect(buildCount, 1);
      expect(listenerCount, 0);

      // Second update: 0.3 -> 0.4.
      // The previous state must be the immediately preceding state (0.3),
      // even though both filters rejected the previous update.
      source.emit(const AsyncLoading('loading', 0.4));
      await tester.pump();

      expect(buildCount, 1);
      expect(listenerCount, 0);

      expect(listenTransitions, [(0.2, 0.3), (0.3, 0.4)]);

      expect(rebuildTransitions, [(0.2, 0.3), (0.3, 0.4)]);
    });
  });
}

Widget _buildConsumer<T>({
  required CombinedStateSource<T> sources,
  required VoidCallback onBuild,
  required VoidCallback onListen,
  ErrorStateBuilder? onErrorBuilder,
  ErrorStateListener? onErrorListener,
  EmptyStateBuilder? onEmptyBuilder,
  ListenWhen<T>? listenWhen,
  BuildWhen<T>? buildWhen,
  bool callListenerOnInit = false,
}) {
  return Directionality(
    textDirection: TextDirection.ltr,
    child: AsyncStateConsumer<T>.combine(
      callListenerOnInit: callListenerOnInit,
      source: sources,
      initialBuilder: (_) {
        onBuild();
        return const SizedBox();
      },
      loadingBuilder: (_, _) {
        onBuild();
        return const SizedBox();
      },
      emptyBuilder: (context, onReload) {
        onBuild();
        return onEmptyBuilder?.call(context, onReload) ?? const SizedBox();
      },
      errorBuilder: (context, details) {
        onBuild();
        return onErrorBuilder?.call(context, details) ?? const SizedBox();
      },
      dataBuilder: (_, _, _) {
        onBuild();
        return const SizedBox();
      },
      onInitial: (_) => onListen(),
      onLoading: (_, _) => onListen(),
      onError: (context, details) {
        onListen();
        onErrorListener?.call(context, details);
      },
      onData: (_, _) => onListen(),
      listenWhen: listenWhen,
      buildWhen: buildWhen,
    ),
  );
}
