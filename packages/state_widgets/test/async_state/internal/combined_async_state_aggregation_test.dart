import 'package:async_state/async_state.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:state_widgets/state_widgets.dart';

import '../../helpers/test_sources.dart';

void main() {
  group('CombinedAsyncState aggregation', () {
    testWidgets('uses Error > Initial > Loading > Data priority', (
      tester,
    ) async {
      final TestAsyncSource<List<String>> source1 = TestAsyncSource(
        const AsyncData(['one']),
      );
      final TestAsyncSource<List<String>> source2 = TestAsyncSource(
        const AsyncData(['two']),
      );
      final TestAsyncSource<List<String>> source3 = TestAsyncSource(
        const AsyncData(['three']),
      );
      final TestAsyncSource<List<String>> source4 = TestAsyncSource(
        const AsyncData(['four']),
      );

      final List<String> builtStates = [];
      final List<String> listenedStates = [];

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
          onInitialBuilder: (_) {
            builtStates.add('initial');
            return const SizedBox();
          },
          onLoadingBuilder: (context, details) {
            builtStates.add('loading:${details.message}:${details.progress}');
            return const SizedBox();
          },
          onEmptyBuilder: (context, onReload) {
            builtStates.add('empty');
            return const SizedBox();
          },
          onErrorBuilder: (context, details) {
            builtStates.add('error:${details.errorInfo.message}');
            return const SizedBox();
          },
          onDataBuilder: (context, data, _) {
            builtStates.add('data');
            return const SizedBox();
          },
          onInitialListener: (_) {
            listenedStates.add('initial');
          },
          onLoadingListener: (_, details) {
            listenedStates.add(
              'loading:${details.message}:${details.progress}',
            );
          },
          onErrorListener: (_, details) {
            listenedStates.add('error:${details.errorInfo.message}');
          },
          onDataListener: (_, data) {
            listenedStates.add('data');
          },
        ),
      );

      expect(buildCount, 1);
      expect(listenerCount, 0);
      expect(builtStates.last, 'data');
      expect(listenedStates, isEmpty);

      // Data + Data + Data + empty Data -> Data, shown as empty.
      source1.emit(const AsyncData([]));
      await tester.pump();

      expect(buildCount, 2);
      expect(listenerCount, 1);
      expect(builtStates.last, 'empty');
      expect(listenedStates.last, 'data');

      // Data + Loading + Data + empty Data -> Loading.
      source2.emit(const AsyncLoading('loading', 0.5));
      await tester.pump();

      expect(buildCount, 3);
      expect(listenerCount, 2);
      expect(builtStates.last, 'loading:loading:0.5');
      expect(listenedStates.last, 'loading:loading:0.5');

      // Data + Loading + Initial + empty Data -> Initial.
      source3.emit(const AsyncInitial());
      await tester.pump();

      expect(buildCount, 4);
      expect(listenerCount, 3);
      expect(builtStates.last, 'initial');
      expect(listenedStates.last, 'initial');

      // Data + Loading + Initial + Error -> Error.
      // Error is on the last watched source, proving priority is not based
      // on source position.
      source4.emit(
        AsyncError(
          StateError('error'),
          StackTrace.current,
          errorInfo: const ErrorInfo(message: 'error'),
        ),
      );
      await tester.pump();

      expect(buildCount, 5);
      expect(listenerCount, 4);
      expect(builtStates.last, 'error:error');
      expect(listenedStates.last, 'error:error');

      // Remove Error -> Initial still wins.
      source4.emit(const AsyncData(['four']));
      await tester.pump();

      expect(buildCount, 6);
      expect(listenerCount, 5);
      expect(builtStates.last, 'initial');
      expect(listenedStates.last, 'initial');

      // Remove Initial -> Loading still wins.
      source3.emit(const AsyncData(['three']));
      await tester.pump();

      expect(buildCount, 7);
      expect(listenerCount, 6);
      expect(builtStates.last, 'loading:loading:0.5');
      expect(listenedStates.last, 'loading:loading:0.5');

      // Remove Loading -> Data, still shown as empty.
      source2.emit(const AsyncData(['two']));
      await tester.pump();

      expect(buildCount, 8);
      expect(listenerCount, 7);
      expect(builtStates.last, 'empty');
      expect(listenedStates.last, 'data');

      // Remove the empty data -> Data.
      source1.emit(const AsyncData(['one']));
      await tester.pump();

      expect(buildCount, 9);
      expect(listenerCount, 8);
      expect(builtStates.last, 'data');
      expect(listenedStates.last, 'data');
    });

    testWidgets(
      'uses the first Loading source message and averages Loading progress',
      (tester) async {
        final TestAsyncSource<String> source1 = TestAsyncSource(
          const AsyncData('one'),
        );
        final TestAsyncSource<String> source2 = TestAsyncSource(
          const AsyncLoading('Load B', 0.8),
        );
        final TestAsyncSource<String> source3 = TestAsyncSource(
          const AsyncLoading('Load C', 0.4),
        );
        final TestAsyncSource<String> source4 = TestAsyncSource(
          const AsyncData('four'),
        );

        String? builtMessage;
        double? builtProgress;

        String? listenedMessage;
        double? listenedProgress;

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
            onLoadingBuilder: (context, details) {
              builtMessage = details.message;
              builtProgress = details.progress;
              return const SizedBox();
            },
            onLoadingListener: (context, details) {
              listenedMessage = details.message;
              listenedProgress = details.progress;
            },
          ),
        );

        expect(buildCount, 1);
        expect(listenerCount, 0);
        expect(builtMessage, 'Load B');
        expect(builtProgress, closeTo(0.6, 0.000001));

        // source2 remains the first Loading source.
        // source3 changes the aggregate progress from 0.6 to 0.7.
        source3.emit(const AsyncLoading('Load C changed', 0.6));
        await tester.pump();

        expect(buildCount, 2);
        expect(listenerCount, 1);
        expect(builtMessage, 'Load B');
        expect(builtProgress, closeTo(0.7, 0.000001));
        expect(listenedMessage, 'Load B');
        expect(listenedProgress, closeTo(0.7, 0.000001));

        // The previous first Loading source becomes Data.
        // source3 becomes the first Loading source.
        source2.emit(const AsyncData('two'));
        await tester.pump();

        expect(buildCount, 3);
        expect(listenerCount, 2);
        expect(builtMessage, 'Load C changed');
        expect(builtProgress, closeTo(0.6, 0.000001));
        expect(listenedMessage, 'Load C changed');
        expect(listenedProgress, closeTo(0.6, 0.000001));
      },
    );

    testWidgets('shows the empty builder while any source has empty data', (
      tester,
    ) async {
      final TestAsyncSource<List<String>> source1 = TestAsyncSource(
        const AsyncData(['one']),
      );
      final TestAsyncSource<List<String>> source2 = TestAsyncSource(
        const AsyncData([]),
      );
      final TestAsyncSource<Map<String, int>> source3 = TestAsyncSource(
        const AsyncData({}),
      );

      final List<String> builtStates = [];

      await tester.pumpWidget(
        _buildConsumer(
          sources: (_) => (source1.watch, source2.watch, source3.watch),
          onBuild: () {},
          onListen: () {},
          onEmptyBuilder: (_, _) {
            builtStates.add('empty');
            return const SizedBox();
          },
          onDataBuilder: (_, _, _) {
            builtStates.add('data');
            return const SizedBox();
          },
        ),
      );

      expect(builtStates, ['empty']);

      // source3 still has empty data.
      source2.emit(const AsyncData(['two']));
      await tester.pump();

      expect(builtStates, ['empty', 'empty']);

      source3.emit(const AsyncData({'three': 3}));
      await tester.pump();

      expect(builtStates, ['empty', 'empty', 'data']);
    });

    testWidgets('reports refresh errors and continues retrying other sources', (
      tester,
    ) async {
      final List<FlutterErrorDetails> reportedErrors = [];
      final FlutterExceptionHandler? previousOnError = FlutterError.onError;

      FlutterError.onError = reportedErrors.add;
      addTearDown(() => FlutterError.onError = previousOnError);

      final _ThrowingSource throwingSource = _ThrowingSource();
      final ReloadableAsyncSource<List<String>> secondSource =
          ReloadableAsyncSource(
            AsyncError(StateError('second'), StackTrace.empty),
          );

      VoidCallback? onRetry;

      await tester.pumpWidget(
        _buildConsumer(
          sources: (_) => [throwingSource.watch, secondSource.watch],
          onBuild: () {},
          onListen: () {},
          onErrorBuilder: (_, details) {
            onRetry = details.onRetry;
            return const SizedBox();
          },
        ),
      );

      onRetry!();

      expect(reportedErrors, hasLength(1));
      expect(
        reportedErrors.single.exception,
        isA<StateError>().having(
          (error) => error.message,
          'message',
          'Refresh failed',
        ),
      );
      expect(reportedErrors.single.library, 'state_widgets');

      final String context = reportedErrors.single.context.toString();

      expect(context, contains('AsyncOperations.refresh'));
      expect(context, contains(describeIdentity(throwingSource)));

      // The second refresh runs despite the first one failing.
      expect(secondSource.refreshCount, 1);
      expect(secondSource.rebuildCount, 0);
    });

    testWidgets(
      'uses the first Error source details and retries every retryable Error source',
      (tester) async {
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
            errorInfo: const ErrorInfo(message: 'First error'),
            onRetry: () => firstRetryCalls++,
          ),
        );

        final TestAsyncSource<String> source2 = TestAsyncSource(
          AsyncError(
            secondError,
            secondStackTrace,
            errorInfo: const ErrorInfo(message: 'Second error'),
            onRetry: () => secondRetryCalls++,
          ),
        );

        final TestAsyncSource<String> source3 = TestAsyncSource(
          const AsyncData('three'),
        );

        final TestAsyncSource<String> source4 = TestAsyncSource(
          const AsyncData('four'),
        );

        ErrorInfo? builtErrorInfo;
        Object? builtError;
        StackTrace? builtStackTrace;
        VoidCallback? builtOnRetry;

        ErrorInfo? listenedErrorInfo;
        Object? listenedError;
        StackTrace? listenedStackTrace;
        VoidCallback? listenedOnRetry;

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
            callListenerOnInit: true,
            onBuild: () => buildCount++,
            onListen: () => listenerCount++,
            onErrorBuilder: (_, details) {
              builtErrorInfo = details.errorInfo;
              builtError = details.error;
              builtStackTrace = details.stackTrace;
              builtOnRetry = details.onRetry;
              return const SizedBox();
            },
            onErrorListener: (context, details) {
              listenedErrorInfo = details.errorInfo;
              listenedError = details.error;
              listenedStackTrace = details.stackTrace;
              listenedOnRetry = details.onRetry;
            },
          ),
        );

        await tester.pump();

        expect(buildCount, 1);
        expect(listenerCount, 1);

        expect(builtErrorInfo!.message, 'First error');
        expect(builtError, same(firstError));
        expect(builtStackTrace, same(firstStackTrace));
        expect(builtOnRetry, isNotNull);

        expect(listenedErrorInfo!.message, 'First error');
        expect(listenedError, same(firstError));
        expect(listenedStackTrace, same(firstStackTrace));
        expect(listenedOnRetry, isNotNull);

        builtOnRetry!();

        expect(firstRetryCalls, 1);
        expect(secondRetryCalls, 1);

        listenedOnRetry!();

        expect(firstRetryCalls, 2);
        expect(secondRetryCalls, 2);
      },
    );

    testWidgets(
      'uses the next Error source details when the first Error source is removed',
      (tester) async {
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
            errorInfo: const ErrorInfo(message: 'First error'),
            onRetry: () => firstRetryCalls++,
          ),
        );

        final TestAsyncSource<String> source2 = TestAsyncSource(
          AsyncError(
            secondError,
            secondStackTrace,
            errorInfo: const ErrorInfo(message: 'Second error'),
            onRetry: () => secondRetryCalls++,
          ),
        );

        ErrorInfo? builtErrorInfo;
        Object? builtError;
        StackTrace? builtStackTrace;
        VoidCallback? builtOnRetry;

        ErrorInfo? listenedErrorInfo;
        Object? listenedError;
        StackTrace? listenedStackTrace;
        VoidCallback? listenedOnRetry;

        int buildCount = 0;
        int listenerCount = 0;

        await tester.pumpWidget(
          _buildConsumer(
            sources: (_) => [source1.watch, source2.watch],
            callListenerOnInit: true,
            onBuild: () => buildCount++,
            onListen: () => listenerCount++,
            onErrorBuilder: (_, details) {
              builtErrorInfo = details.errorInfo;
              builtError = details.error;
              builtStackTrace = details.stackTrace;
              builtOnRetry = details.onRetry;
              return const SizedBox();
            },
            onErrorListener: (_, details) {
              listenedErrorInfo = details.errorInfo;
              listenedError = details.error;
              listenedStackTrace = details.stackTrace;
              listenedOnRetry = details.onRetry;
            },
          ),
        );

        await tester.pump();

        expect(buildCount, 1);
        expect(listenerCount, 1);
        expect(builtErrorInfo!.message, 'First error');
        expect(builtError, same(firstError));
        expect(builtStackTrace, same(firstStackTrace));
        expect(builtOnRetry, isNotNull);

        expect(listenedErrorInfo!.message, 'First error');
        expect(listenedError, same(firstError));
        expect(listenedStackTrace, same(firstStackTrace));
        expect(listenedOnRetry, isNotNull);

        // The first Error source becomes Data, so the second Error source
        // becomes the source of the aggregate Error details.
        source1.emit(const AsyncData('one'));
        await tester.pump();

        expect(buildCount, 2);
        expect(listenerCount, 2);
        expect(builtErrorInfo!.message, 'Second error');
        expect(builtError, same(secondError));
        expect(builtStackTrace, same(secondStackTrace));
        expect(builtOnRetry, isNotNull);

        expect(listenedErrorInfo!.message, 'Second error');
        expect(listenedError, same(secondError));
        expect(listenedStackTrace, same(secondStackTrace));
        expect(listenedOnRetry, isNotNull);

        builtOnRetry!();
        expect(firstRetryCalls, 0);
        expect(secondRetryCalls, 1);

        listenedOnRetry!();
        expect(firstRetryCalls, 0);
        expect(secondRetryCalls, 2);
      },
    );

    testWidgets(
      'reports custom retry callback errors and continues retrying other sources',
      (tester) async {
        final List<FlutterErrorDetails> reportedErrors = [];
        final void Function(FlutterErrorDetails)? previousOnError =
            FlutterError.onError;

        FlutterError.onError = reportedErrors.add;
        addTearDown(() => FlutterError.onError = previousOnError);

        int secondRetryCalls = 0;

        final TestAsyncSource<String> throwingSource = TestAsyncSource(
          AsyncError(
            StateError('Custom retry failed'),
            StackTrace.current,
            onRetry: () {
              throw StateError('Custom retry failed');
            },
          ),
        );

        final TestAsyncSource<String> secondSource = TestAsyncSource(
          AsyncError(
            StateError('Second error'),
            StackTrace.current,
            onRetry: () => secondRetryCalls++,
          ),
        );

        VoidCallback? onRetry;

        await tester.pumpWidget(
          _buildConsumer(
            sources: (_) => [throwingSource.watch, secondSource.watch],
            onBuild: () {},
            onListen: () {},
            onErrorBuilder: (_, details) {
              onRetry = details.onRetry;
              return const SizedBox();
            },
          ),
        );

        expect(onRetry, isNotNull);

        onRetry!();

        expect(reportedErrors, hasLength(1));
        expect(
          reportedErrors.single.exception,
          isA<StateError>().having(
            (error) => error.message,
            'message',
            'Custom retry failed',
          ),
        );

        expect(reportedErrors.single.library, 'state_widgets');

        final String context = reportedErrors.single.context.toString();

        expect(context, contains('AsyncError.onRetry'));
        expect(context, contains(describeIdentity(throwingSource)));

        // The first callback throws, but the second retry still runs.
        expect(secondRetryCalls, 1);
      },
    );

    testWidgets(
      'averages available Loading progress and returns null when no progress is available',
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

        double? builtProgress;
        double? listenedProgress;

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
            onLoadingBuilder: (_, details) {
              builtProgress = details.progress;
              return const SizedBox();
            },
            onLoadingListener: (_, details) {
              listenedProgress = details.progress;
            },
          ),
        );

        expect(buildCount, 1);
        expect(listenerCount, 0);

        source1.emit(const AsyncLoading('A', 0.2));
        await tester.pump();

        expect(buildCount, 2);
        expect(listenerCount, 1);
        expect(builtProgress, closeTo(0.2, 0.000001));
        expect(listenedProgress, closeTo(0.2, 0.000001));

        source3.emit(const AsyncLoading('C', 0.8));
        await tester.pump();

        expect(buildCount, 3);
        expect(listenerCount, 2);
        expect(builtProgress, closeTo(0.5, 0.000001));
        expect(listenedProgress, closeTo(0.5, 0.000001));

        // A Loading source without progress does not affect the aggregate.
        source2.emit(const AsyncLoading('B'));
        await tester.pump();

        expect(buildCount, 3);
        expect(listenerCount, 2);

        // Removing the only progress value leaves source3 as the
        // only Loading source with available progress.
        source1.emit(const AsyncLoading('A'));
        await tester.pump();

        expect(buildCount, 4);
        expect(listenerCount, 3);
        expect(builtProgress, closeTo(0.8, 0.000001));
        expect(listenedProgress, closeTo(0.8, 0.000001));

        // No Loading source has a progress value.
        source3.emit(const AsyncLoading('C'));
        await tester.pump();

        expect(buildCount, 5);
        expect(listenerCount, 4);
        expect(builtProgress, isNull);
        expect(listenedProgress, isNull);
      },
    );
    testWidgets(
      'passes the combined source value unchanged to the data builder and listener',
      (tester) async {
        final TestAsyncSource<String> source1 = TestAsyncSource(
          const AsyncData('first'),
        );

        final TestAsyncSource<int> source2 = TestAsyncSource(
          const AsyncData(42),
        );

        ({AsyncState<String> first, AsyncState<int> second})? builtState;
        ({AsyncState<String> first, AsyncState<int> second})? listenedState;

        int buildCount = 0;
        int listenerCount = 0;

        await tester.pumpWidget(
          _buildConsumer<({AsyncState<String> first, AsyncState<int> second})>(
            sources: (_) => (first: source1.watch, second: source2.watch),
            callListenerOnInit: true,
            onBuild: () => buildCount++,
            onListen: () => listenerCount++,
            onDataBuilder: (_, state, _) {
              builtState = state;
              return const SizedBox();
            },
            onDataListener: (_, state) {
              listenedState = state;
            },
          ),
        );

        await tester.pump();

        const ({AsyncData<String> first, AsyncData<int> second}) expected = (
          first: AsyncData('first'),
          second: AsyncData(42),
        );

        expect(buildCount, 1);
        expect(listenerCount, 1);

        expect(builtState, expected);
        expect(listenedState, expected);
      },
    );

    testWidgets(
      'refreshes a source in error that can refresh when the error has no onRetry',
      (tester) async {
        final ReloadableAsyncSource<String> source = ReloadableAsyncSource(
          AsyncError(
            StateError('async error'),
            StackTrace.current,
            errorInfo: const ErrorInfo(message: 'Async error'),
          ),
        );

        VoidCallback? builderRetry;
        VoidCallback? listenerRetry;

        int buildCount = 0;
        int listenerCount = 0;

        await tester.pumpWidget(
          _buildConsumer(
            sources: (_) => source.watch,
            callListenerOnInit: true,
            onBuild: () => buildCount++,
            onListen: () => listenerCount++,
            onErrorBuilder: (_, details) {
              builderRetry = details.onRetry;
              return const SizedBox();
            },
            onErrorListener: (_, details) {
              listenerRetry = details.onRetry;
            },
          ),
        );

        await tester.pump();

        expect(buildCount, 1);
        expect(listenerCount, 1);
        expect(builderRetry, isNotNull);
        expect(listenerRetry, isNotNull);

        builderRetry!();

        expect(source.refreshCount, 1);

        listenerRetry!();

        expect(source.refreshCount, 2);
        expect(source.rebuildCount, 0);
      },
    );

    testWidgets('prefers the onRetry of AsyncError over a refresh', (
      tester,
    ) async {
      int customRetryCalls = 0;

      final ReloadableAsyncSource<String> source = ReloadableAsyncSource(
        AsyncError(
          StateError('async error'),
          StackTrace.current,
          errorInfo: const ErrorInfo(message: 'Async error'),
          onRetry: () => customRetryCalls++,
        ),
      );

      VoidCallback? builderRetry;
      VoidCallback? listenerRetry;

      await tester.pumpWidget(
        _buildConsumer(
          sources: (_) => source.watch,
          callListenerOnInit: true,
          onBuild: () {},
          onListen: () {},
          onErrorBuilder: (_, details) {
            builderRetry = details.onRetry;
            return const SizedBox();
          },
          onErrorListener: (_, details) {
            listenerRetry = details.onRetry;
          },
        ),
      );

      await tester.pump();

      builderRetry!();

      expect(customRetryCalls, 1);
      expect(source.rebuildCount, 0);

      listenerRetry!();

      expect(customRetryCalls, 2);
      expect(source.refreshCount, 0);
      expect(source.rebuildCount, 0);
    });

    testWidgets('a retry obtained earlier refreshes only the sources still in '
        'error', (tester) async {
      final ReloadableAsyncSource<String> recovered = ReloadableAsyncSource(
        AsyncError(StateError('first'), StackTrace.empty),
      );
      final ReloadableAsyncSource<String> failed = ReloadableAsyncSource(
        AsyncError(StateError('second'), StackTrace.empty),
      );
      VoidCallback? onRetry;

      await tester.pumpWidget(
        _buildConsumer(
          sources: (_) => [recovered.watch, failed.watch],
          onBuild: () {},
          onListen: () {},
          onErrorBuilder: (_, details) {
            onRetry = details.onRetry;
            return const SizedBox();
          },
        ),
      );

      // Retrying reads the states again: the first source has data by then.
      recovered.state = const AsyncData('data');
      onRetry!();

      expect(recovered.refreshCount, 0);
      expect(failed.refreshCount, 1);
    });

    testWidgets('a retry obtained earlier retries only the sources still in '
        'error', (tester) async {
      int firstRetryCalls = 0;
      int secondRetryCalls = 0;

      final TestAsyncSource<String> source1 = TestAsyncSource(
        AsyncError(
          StateError('first'),
          StackTrace.empty,
          onRetry: () => firstRetryCalls++,
        ),
      );
      final TestAsyncSource<String> source2 = TestAsyncSource(
        AsyncError(
          StateError('second'),
          StackTrace.empty,
          onRetry: () => secondRetryCalls++,
        ),
      );

      VoidCallback? firstRetry;

      await tester.pumpWidget(
        _buildConsumer(
          sources: (_) => [source1.watch, source2.watch],
          onBuild: () {},
          onListen: () {},
          onErrorBuilder: (_, details) {
            firstRetry ??= details.onRetry;
            return const SizedBox();
          },
        ),
      );

      source1.emit(const AsyncData('one'));
      await tester.pump();

      firstRetry!();

      expect(firstRetryCalls, 0);
      expect(secondRetryCalls, 1);
    });

    testWidgets(
      'provides no retry callback when no watched Error source is retryable',
      (tester) async {
        final TestAsyncSource<String> source = TestAsyncSource(
          AsyncError(
            StateError('error'),
            StackTrace.current,
            errorInfo: const ErrorInfo(message: 'Error'),
          ),
        );

        VoidCallback? builderRetry;
        VoidCallback? listenerRetry;

        int buildCount = 0;
        int listenerCount = 0;

        await tester.pumpWidget(
          _buildConsumer(
            sources: (_) => source.watch,
            callListenerOnInit: true,
            onBuild: () => buildCount++,
            onListen: () => listenerCount++,
            onErrorBuilder: (_, details) {
              builderRetry = details.onRetry;
              return const SizedBox();
            },
            onErrorListener: (_, details) {
              listenerRetry = details.onRetry;
            },
          ),
        );

        await tester.pump();

        expect(buildCount, 1);
        expect(listenerCount, 1);
        expect(builderRetry, isNull);
        expect(listenerRetry, isNull);
      },
    );
  });
}

Widget _buildConsumer<T>({
  required CombinedStateSource<T> sources,
  required VoidCallback onBuild,
  required VoidCallback onListen,
  InitialStateBuilder? onInitialBuilder,
  LoadingStateBuilder? onLoadingBuilder,
  EmptyStateBuilder? onEmptyBuilder,
  ErrorStateBuilder? onErrorBuilder,
  DataStateBuilder<T>? onDataBuilder,
  InitialStateListener? onInitialListener,
  LoadingStateListener? onLoadingListener,
  ErrorStateListener? onErrorListener,
  DataStateListener<T>? onDataListener,
  bool callListenerOnInit = false,
}) {
  return Directionality(
    textDirection: TextDirection.ltr,
    child: AsyncStateConsumer<T>.combine(
      source: sources,
      callListenerOnInit: callListenerOnInit,
      initialBuilder: (context) {
        onBuild();
        return onInitialBuilder?.call(context) ?? const SizedBox();
      },
      loadingBuilder: (context, details) {
        onBuild();
        return onLoadingBuilder?.call(context, details) ?? const SizedBox();
      },
      emptyBuilder: (context, onReload) {
        onBuild();
        return onEmptyBuilder?.call(context, onReload) ?? const SizedBox();
      },
      errorBuilder: (context, details) {
        onBuild();
        return onErrorBuilder?.call(context, details) ?? const SizedBox();
      },
      dataBuilder: (context, state, child) {
        onBuild();
        return onDataBuilder?.call(context, state, child) ?? const SizedBox();
      },
      onInitial: (context) {
        onListen();
        onInitialListener?.call(context);
      },
      onLoading: (context, details) {
        onListen();
        onLoadingListener?.call(context, details);
      },
      onError: (context, details) {
        onListen();
        onErrorListener?.call(context, details);
      },
      onData: (context, details) {
        onListen();
        onDataListener?.call(context, details);
      },
    ),
  );
}

/// A source in error whose rebuild throws.
class _ThrowingSource extends TestAsyncSource<List<String>>
    implements AsyncOperations {
  _ThrowingSource() : super(AsyncError(StateError('first'), StackTrace.empty));

  @override
  Future<void> refresh() => throw StateError('Refresh failed');

  @override
  Future<void> rebuild() async {}

  @override
  Future<void> invalidate() async {}

  @override
  void startBuild() {}

  @override
  void stopBuild() {}
}
