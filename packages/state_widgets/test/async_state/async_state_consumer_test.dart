import 'package:async_state/async_state.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:state_widgets/state_widgets.dart';

import '../helpers/message_resolvers.dart';
import '../helpers/test_sources.dart';
import '../helpers/test_widgets.dart';

// -----------------------------------------------------------------------------
// Helper to provide default AsyncStateWidgetDefaults keys once.
// -----------------------------------------------------------------------------
const Key _defaultInitialKey = Key('default_initial');
const Key _defaultLoadingKey = Key('default_loading');
const Key _defaultEmptyKey = Key('default_empty');
const Key _defaultErrorKey = Key('default_error');

Widget _withWidgetDefaults(Widget child) {
  return AsyncStateWidgetDefaults(
    initialBuilder: (_, _) => const SizedBox(key: _defaultInitialKey),
    loadingBuilder: (_, _, _) => const SizedBox(key: _defaultLoadingKey),
    emptyBuilder: (_, _, _) => const SizedBox(key: _defaultEmptyKey),
    errorBuilder: (_, _, _) => const SizedBox(key: _defaultErrorKey),
    child: child,
  );
}

void main() {
  group('AsyncStateConsumer', () {
    // -----------------------------------------------------------------------
    // Helper to pump a AsyncStateConsumer with optional parameters.
    // -----------------------------------------------------------------------
    Widget buildConsumer<T>({
      required TestAsyncSource<T> source,
      InitialStateBuilder? initialBuilder,
      LoadingStateBuilder? loadingBuilder,
      EmptyStateBuilder? emptyBuilder,
      ErrorStateBuilder? errorBuilder,
      required DataStateBuilder<T> dataBuilder,
      InitialStateListener? onInitial,
      LoadingStateListener? onLoading,
      ErrorStateListener? onError,
      DataStateListener<T>? onData,
      BuildWhen<AsyncState<T>>? buildWhen,
      ListenWhen<AsyncState<T>>? listenWhen,
      bool callListenerOnInit = false,
      bool isSliver = false,
      bool withWidgetDefaults = true,
      Widget? child,
    }) {
      final AsyncStateConsumer<T> consumer = AsyncStateConsumer(
        source: (_) => source,
        initialBuilder: initialBuilder,
        loadingBuilder: loadingBuilder,
        emptyBuilder: emptyBuilder,
        errorBuilder: errorBuilder,
        dataBuilder: dataBuilder,
        onInitial: onInitial,
        onLoading: onLoading,
        onError: onError,
        onData: onData,
        buildWhen: buildWhen,
        listenWhen: listenWhen,
        callListenerOnInit: callListenerOnInit,
        isSliver: isSliver,
        child: child,
      );

      Widget widget = Directionality(
        textDirection: TextDirection.ltr,
        child: consumer,
      );

      if (withWidgetDefaults) {
        widget = _withWidgetDefaults(widget);
      }
      return widget;
    }

    // =======================================================================
    // SECTION 1: BUILDER TESTS (mirror AsyncStateBuilder)
    // =======================================================================

    testWidgets('dataBuilder is required and called for AsyncData', (
      tester,
    ) async {
      final TestAsyncSource<String> source = TestAsyncSource(
        const AsyncData('Hello'),
      );
      String? capturedData;

      await tester.pumpWidget(
        buildConsumer(
          source: source,
          dataBuilder: (_, data, _) {
            capturedData = data;
            return const SizedBox();
          },
        ),
      );

      expect(capturedData, 'Hello');
    });

    testWidgets(
      'reuses the same child without rebuilding it when data changes',
      (tester) async {
        final TestAsyncSource<String> source = TestAsyncSource(
          const AsyncData('first'),
        );
        addTearDown(source.dispose);

        int childBuildCount = 0;
        int dataBuilderCallCount = 0;
        final List<Widget?> receivedChildren = [];

        final Builder staticChild = Builder(
          builder: (context) {
            childBuildCount++;
            return const Text('static child');
          },
        );

        await tester.pumpWidget(
          buildConsumer(
            source: source,
            child: staticChild,
            dataBuilder: (_, data, child) {
              dataBuilderCallCount++;
              receivedChildren.add(child);

              return Column(children: [Text(data), ?child]);
            },
          ),
        );

        expect(find.text('first'), findsOneWidget);
        expect(find.text('static child'), findsOneWidget);
        expect(dataBuilderCallCount, 1);
        expect(childBuildCount, 1);
        expect(identical(receivedChildren.first, staticChild), isTrue);

        source.emit(const AsyncData('second'));
        await tester.pump();

        expect(find.text('first'), findsNothing);
        expect(find.text('second'), findsOneWidget);

        // The data builder runs again, but the child instance is reused.
        expect(dataBuilderCallCount, 2);
        expect(childBuildCount, 1);
        expect(receivedChildren, hasLength(2));
        expect(
          receivedChildren.every((child) => identical(child, staticChild)),
          isTrue,
        );
      },
    );

    testWidgets('calls initialBuilder when state is AsyncInitial', (
      tester,
    ) async {
      final TestAsyncSource<String> source = TestAsyncSource(
        const AsyncInitial(),
      );
      bool initialBuilt = false;

      await tester.pumpWidget(
        buildConsumer(
          source: source,
          initialBuilder: (_) {
            initialBuilt = true;
            return const SizedBox();
          },
          dataBuilder: (_, _, _) => const SizedBox(),
        ),
      );

      expect(initialBuilt, true);
    });

    testWidgets('calls loadingBuilder with correct parameters', (tester) async {
      final TestAsyncSource<String> source = TestAsyncSource(
        const AsyncLoading('Loading', 0.7),
      );
      String? capturedMessage;
      double? capturedProgress;

      await tester.pumpWidget(
        buildConsumer(
          source: source,
          loadingBuilder: (_, details) {
            capturedMessage = details.message;
            capturedProgress = details.progress;
            return const SizedBox();
          },
          dataBuilder: (_, _, _) => const SizedBox(),
        ),
      );

      expect(capturedMessage, 'Loading');
      expect(capturedProgress, 0.7);
    });

    testWidgets('calls emptyBuilder for empty data', (tester) async {
      final TestAsyncSource<List<String>> source = TestAsyncSource(
        const AsyncData([]),
      );
      int emptyBuilderCalls = 0;
      int dataBuilderCalls = 0;

      await tester.pumpWidget(
        buildConsumer(
          source: source,
          emptyBuilder: (_, _) {
            emptyBuilderCalls++;
            return const SizedBox();
          },
          dataBuilder: (_, _, _) {
            dataBuilderCalls++;
            return const SizedBox();
          },
        ),
      );

      expect(emptyBuilderCalls, 1);
      expect(dataBuilderCalls, 0);
    });

    testWidgets('calls errorBuilder with correct parameters', (tester) async {
      final Exception error = Exception('boom');
      final StackTrace stackTrace = StackTrace.current;

      const ErrorInfo errorInfo = ErrorInfo(message: 'Error', code: 'boom');

      final TestAsyncSource<String> source = TestAsyncSource(
        AsyncError(error, stackTrace, errorInfo: errorInfo, onRetry: () {}),
      );

      ErrorInfo? capturedErrorInfo;
      VoidCallback? capturedOnRetry;
      Object? capturedError;
      StackTrace? capturedStackTrace;
      String? capturedMessage;
      String? capturedCode;

      await tester.pumpWidget(
        buildConsumer(
          source: source,
          errorBuilder: (_, details) {
            capturedErrorInfo = details.errorInfo;
            capturedOnRetry = details.onRetry;
            capturedError = details.error;
            capturedStackTrace = details.stackTrace;
            capturedMessage = details.message;
            capturedCode = details.code;
            return const SizedBox();
          },
          dataBuilder: (_, _, _) => const SizedBox(),
        ),
      );

      expect(capturedErrorInfo, same(errorInfo));
      expect(capturedError, same(error));
      expect(capturedStackTrace, same(stackTrace));
      expect(capturedOnRetry, isA<VoidCallback>());
      expect(capturedMessage, 'Error');
      expect(capturedCode, 'boom');
    });

    // -----------------------------------------------------------------------
    // Fallback to AsyncStateWidgetDefaults (builder)
    // -----------------------------------------------------------------------
    testWidgets('uses default initial widget from AsyncStateWidgetDefaults', (
      tester,
    ) async {
      final TestAsyncSource<String> source = TestAsyncSource(
        const AsyncInitial(),
      );

      await tester.pumpWidget(
        buildConsumer(
          source: source,
          dataBuilder: (_, _, _) => const SizedBox(),
          withWidgetDefaults: true,
        ),
      );

      expect(find.byKey(_defaultInitialKey), findsOneWidget);
    });

    testWidgets('uses default loading widget from AsyncStateWidgetDefaults', (
      tester,
    ) async {
      final TestAsyncSource<String> source = TestAsyncSource(
        const AsyncLoading(),
      );

      await tester.pumpWidget(
        buildConsumer(
          source: source,
          dataBuilder: (_, _, _) => const SizedBox(),
          withWidgetDefaults: true,
        ),
      );

      expect(find.byKey(_defaultLoadingKey), findsOneWidget);
    });

    testWidgets('uses default empty widget from AsyncStateWidgetDefaults', (
      tester,
    ) async {
      final TestAsyncSource<List<String>> source = TestAsyncSource(
        const AsyncData([]),
      );

      await tester.pumpWidget(
        buildConsumer(
          source: source,
          dataBuilder: (_, _, _) => const SizedBox(),
          withWidgetDefaults: true,
        ),
      );

      expect(find.byKey(_defaultEmptyKey), findsOneWidget);
    });

    testWidgets('uses default error widget from AsyncStateWidgetDefaults', (
      tester,
    ) async {
      final TestAsyncSource<String> source = TestAsyncSource(
        AsyncError(Exception('Error'), StackTrace.current),
      );

      await tester.pumpWidget(
        buildConsumer(
          source: source,
          dataBuilder: (_, _, _) => const SizedBox(),
          withWidgetDefaults: true,
        ),
      );

      expect(find.byKey(_defaultErrorKey), findsOneWidget);
    });

    testWidgets(
      'shows an empty box for a state without a builder or a default',
      (tester) async {
        final TestAsyncSource<String> source = TestAsyncSource();

        await tester.pumpWidget(
          Directionality(
            textDirection: TextDirection.ltr,
            child: AsyncStateConsumer<String>(
              source: (_) => source,
              dataBuilder: (_, data, _) => Text(data),
            ),
          ),
        );

        expect(tester.takeException(), isNull);

        final SizedBox box = tester.widget(find.byType(SizedBox));
        expect(box.width, 0);
        expect(box.height, 0);
      },
    );

    // -----------------------------------------------------------------------
    // onRetry resolution (for builder)
    // -----------------------------------------------------------------------
    testWidgets(
      'errorBuilder receives an onRetry that refreshes a source implementing AsyncOperations',
      (tester) async {
        final ReloadableAsyncSource<String> source = ReloadableAsyncSource(
          AsyncError(Exception('Test'), StackTrace.empty),
        );

        VoidCallback? capturedOnRetry;

        await tester.pumpWidget(
          Directionality(
            textDirection: TextDirection.ltr,
            child: AsyncStateConsumer<String>(
              source: (_) => source,
              errorBuilder: (_, details) {
                capturedOnRetry = details.onRetry;
                return const SizedBox();
              },
              dataBuilder: (_, _, _) => const SizedBox(),
            ),
          ),
        );

        expect(capturedOnRetry, isNotNull);
        capturedOnRetry!();
        expect(source.refreshCount, 1);
        expect(source.rebuildCount, 0);
      },
    );

    testWidgets(
      'errorBuilder receives the explicit onRetry of AsyncError, over the source refresh',
      (tester) async {
        final ReloadableAsyncSource<String> source = ReloadableAsyncSource();

        VoidCallback? capturedOnRetry;
        void explicitOnRetry() {}

        source.emit(
          AsyncError(
            StateError('Error'),
            StackTrace.current,
            onRetry: explicitOnRetry,
          ),
        );

        await tester.pumpWidget(
          Directionality(
            textDirection: TextDirection.ltr,
            child: AsyncStateConsumer<String>(
              source: (_) => source,
              errorBuilder: (_, details) {
                capturedOnRetry = details.onRetry;
                return const SizedBox();
              },
              dataBuilder: (_, _, _) => const SizedBox(),
            ),
          ),
        );

        expect(capturedOnRetry, explicitOnRetry);
      },
    );

    testWidgets(
      'errorBuilder receives null onRetry when the source can\'t reload',
      (tester) async {
        final TestAsyncSource<String> source = TestAsyncSource(
          AsyncError(StateError('Error'), StackTrace.current),
        );
        VoidCallback? capturedOnRetry;

        await tester.pumpWidget(
          Directionality(
            textDirection: TextDirection.ltr,
            child: AsyncStateConsumer<String>(
              source: (_) => source,
              errorBuilder: (_, details) {
                capturedOnRetry = details.onRetry;
                return const SizedBox();
              },
              dataBuilder: (_, _, _) => const SizedBox(),
            ),
          ),
        );

        expect(capturedOnRetry, isNull);
      },
    );

    // -----------------------------------------------------------------------
    // buildWhen (builder filtering)
    // -----------------------------------------------------------------------
    testWidgets('buildWhen controls whether builder is called', (tester) async {
      final TestAsyncSource<String> source = TestAsyncSource(
        const AsyncData('initial'),
      );
      int buildCount = 0;

      await tester.pumpWidget(
        buildConsumer(
          source: source,
          dataBuilder: (_, data, _) {
            buildCount++;
            return const SizedBox();
          },
          buildWhen: (previous, current) {
            if (current is AsyncData<String>) {
              return current.data.length > 3;
            }
            return true;
          },
        ),
      );

      expect(buildCount, 1);

      source.emit(const AsyncData('abc'));
      await tester.pump();
      expect(buildCount, 1);

      source.emit(const AsyncData('abcd'));
      await tester.pump();
      expect(buildCount, 2);

      source.emit(const AsyncData('xy'));
      await tester.pump();
      expect(buildCount, 2);
    });

    testWidgets(
      'buildWhen receives correct previous and current states across transitions',
      (tester) async {
        final TestAsyncSource<String> source = TestAsyncSource(
          const AsyncInitial(),
        );
        List<AsyncState<String>> previousList = [];
        List<AsyncState<String>> currentList = [];

        await tester.pumpWidget(
          buildConsumer(
            withWidgetDefaults: true,
            source: source,
            dataBuilder: (_, _, _) => const SizedBox(),
            buildWhen: (previous, current) {
              previousList.add(previous);
              currentList.add(current);
              return true;
            },
          ),
        );

        source.emit(const AsyncLoading());
        await tester.pump();

        expect(previousList.length, 1);
        expect(previousList[0], const AsyncInitial<String>());
        expect(currentList[0], const AsyncLoading<String>());

        source.emit(const AsyncData('data'));
        await tester.pump();

        expect(previousList.length, 2);
        expect(previousList[1], const AsyncLoading<String>());
        expect(currentList[1], const AsyncData('data'));

        source.emit(AsyncError(StateError('Error'), StackTrace.current));
        await tester.pump();

        expect(previousList.length, 3);
        expect(previousList[2], const AsyncData('data'));
        expect(currentList[2], isA<AsyncError<String>>());
      },
    );

    testWidgets(
      'default widgets from AsyncStateWidgetDefaults receive isSliver',
      (tester) async {
        final TestAsyncSource<String> source = TestAsyncSource(
          const AsyncLoading(),
        );
        bool? isSliverPassed;

        await tester.pumpWidget(
          AsyncStateWidgetDefaults(
            initialBuilder: (_, _) => const SizedBox(),
            loadingBuilder: (_, _, isSliver) {
              isSliverPassed = isSliver;
              return const SizedBox();
            },
            emptyBuilder: (_, _, _) => const SizedBox(),
            errorBuilder: (_, _, _) => const SizedBox(),
            child: Directionality(
              textDirection: TextDirection.ltr,
              child: AsyncStateConsumer<String>(
                source: (_) => source,
                isSliver: true,
                dataBuilder: (_, _, _) => const SizedBox(),
              ),
            ),
          ),
        );

        expect(isSliverPassed, true);
      },
    );

    // =======================================================================
    // SECTION 2: LISTENER TESTS (mirror AsyncStateListener)
    // =======================================================================

    testWidgets('calls onInitial when state is AsyncInitial', (tester) async {
      final TestAsyncSource<String> source = TestAsyncSource(
        const AsyncInitial(),
      );
      bool initialCalled = false;

      await tester.pumpWidget(
        buildConsumer(
          source: source,
          dataBuilder: (_, _, _) => const SizedBox(),
          onInitial: (_) => initialCalled = true,
          callListenerOnInit: true,
        ),
      );

      expect(initialCalled, true);

      initialCalled = false;
      source.emit(const AsyncData('data'));
      await tester.pump();
      expect(initialCalled, false);

      source.emit(const AsyncInitial());
      await tester.pump();
      expect(initialCalled, true);
    });

    testWidgets(
      'does not call listener on init when callListenerOnInit is false, but calls on state change',
      (tester) async {
        final TestAsyncSource<String> source = TestAsyncSource(
          const AsyncData('initial'),
        );
        bool initialCalled = false;

        await tester.pumpWidget(
          buildConsumer(
            source: source,
            dataBuilder: (_, _, _) => const SizedBox(),
            onInitial: (_) => initialCalled = true,
            callListenerOnInit: false,
          ),
        );

        expect(initialCalled, false);

        source.emit(const AsyncLoading());
        await tester.pump();
        expect(initialCalled, false);

        source.emit(const AsyncInitial());
        await tester.pump();
        expect(initialCalled, true);
      },
    );

    testWidgets('calls onLoading with correct parameters', (tester) async {
      final TestAsyncSource<String> source = TestAsyncSource(
        const AsyncInitial(),
      );
      String? capturedMessage;
      double? capturedProgress;

      await tester.pumpWidget(
        buildConsumer(
          source: source,
          dataBuilder: (_, _, _) => const SizedBox(),
          onLoading: (_, details) {
            capturedMessage = details.message;
            capturedProgress = details.progress;
          },
        ),
      );

      source.emit(const AsyncLoading('Loading...', 0.5));
      await tester.pump();

      expect(capturedMessage, 'Loading...');
      expect(capturedProgress, 0.5);
    });

    testWidgets('calls onData with data', (tester) async {
      final TestAsyncSource<String> source = TestAsyncSource(
        const AsyncInitial(),
      );
      String? capturedData;

      await tester.pumpWidget(
        buildConsumer(
          source: source,
          dataBuilder: (_, _, _) => const SizedBox(),
          onData: (_, data) => capturedData = data,
        ),
      );

      source.emit(const AsyncData('Hello World'));
      await tester.pump();

      expect(capturedData, 'Hello World');
    });

    testWidgets('calls onData for empty data while emptyBuilder builds', (
      tester,
    ) async {
      final TestAsyncSource<List<String>> source = TestAsyncSource();
      List<String>? capturedData;

      await tester.pumpWidget(
        buildConsumer(
          source: source,
          emptyBuilder: (_, _) => const Text('empty'),
          dataBuilder: (_, _, _) => const Text('data'),
          onData: (_, data) => capturedData = data,
        ),
      );

      source.emit(const AsyncData([]));
      await tester.pump();

      expect(capturedData, isEmpty);
      expect(find.text('empty'), findsOneWidget);
      expect(find.text('data'), findsNothing);
    });

    testWidgets('calls onError with correct parameters', (tester) async {
      final TestAsyncSource<String> source = TestAsyncSource(
        const AsyncInitial(),
      );
      ErrorInfo? capturedErrorInfo;
      VoidCallback? capturedOnRetry;
      Object? capturedError;
      StackTrace? capturedStackTrace;
      String? capturedMessage;
      String? capturedCode;
      void onRetry() {}
      final Exception error = Exception('Test error');
      final StackTrace stackTrace = StackTrace.current;

      const ErrorInfo errorInfo = ErrorInfo(
        message: 'Something went wrong',
        code: 'test_error',
      );

      await tester.pumpWidget(
        buildConsumer(
          source: source,
          dataBuilder: (_, _, _) => const SizedBox(),
          onError: (_, details) {
            capturedErrorInfo = details.errorInfo;
            capturedOnRetry = details.onRetry;
            capturedError = details.error;
            capturedStackTrace = details.stackTrace;
            capturedMessage = details.message;
            capturedCode = details.code;
          },
        ),
      );

      source.emit(
        AsyncError(error, stackTrace, errorInfo: errorInfo, onRetry: onRetry),
      );
      await tester.pump();

      expect(capturedErrorInfo, same(errorInfo));
      expect(capturedOnRetry, same(onRetry));
      expect(capturedError, same(error));
      expect(capturedStackTrace, same(stackTrace));
      expect(capturedMessage, 'Something went wrong');
      expect(capturedCode, 'test_error');
    });

    testWidgets('onError receives onRetry callback from AsyncError', (
      tester,
    ) async {
      final TestAsyncSource<String> source = TestAsyncSource(
        const AsyncInitial(),
      );
      VoidCallback? capturedOnRetry;
      void expectedOnRetry() {}

      await tester.pumpWidget(
        buildConsumer(
          source: source,
          dataBuilder: (_, _, _) => const SizedBox(),
          onError: (_, details) {
            capturedOnRetry = details.onRetry;
          },
        ),
      );

      source.emit(
        AsyncError(
          StateError('error'),
          StackTrace.current,
          onRetry: expectedOnRetry,
        ),
      );
      await tester.pump();
      expect(capturedOnRetry, expectedOnRetry);
    });

    testWidgets(
      'onError receives the error details and a refresh as onRetry for a task',
      (tester) async {
        final Exception exception = Exception('Test error');
        int loads = 0;
        final TaskSource<String> source = TaskSource(() async {
          loads++;
          throw exception;
        });
        addTearDown(source.dispose);
        await tester.pumpAndSettle();

        expect(source.state, isA<AsyncError<String>>());

        ErrorInfo? capturedErrorInfo;
        VoidCallback? capturedOnRetry;
        Object? capturedError;
        StackTrace? capturedStackTrace;

        await tester.pumpWidget(
          Directionality(
            textDirection: TextDirection.ltr,
            child: _withWidgetDefaults(
              AsyncStateConsumer<String>(
                source: (_) => source,
                dataBuilder: (_, _, _) => const SizedBox(),
                onError: (_, details) {
                  capturedErrorInfo = details.errorInfo;
                  capturedOnRetry = details.onRetry;
                  capturedError = details.error;
                  capturedStackTrace = details.stackTrace;
                },
                callListenerOnInit: true,
              ),
            ),
          ),
        );

        expect(capturedErrorInfo, isNotNull);
        expect(capturedErrorInfo!.message, exception.toString());
        expect(capturedError, same(exception));
        expect(capturedStackTrace, isNotNull);
        expect(capturedOnRetry, isA<VoidCallback>());

        expect(loads, 1);

        capturedOnRetry!();
        await tester.pumpAndSettle();

        expect(loads, 2);
        expect(source.state, isA<AsyncError<String>>());
      },
    );

    testWidgets('does not call listener when emitting the same state twice', (
      tester,
    ) async {
      final TestAsyncSource<String> source = TestAsyncSource(
        const AsyncData('initial'),
      );
      int dataListenerCount = 0;
      int builderCallCount = 0;

      await tester.pumpWidget(
        buildConsumer(
          source: source,
          dataBuilder: (_, _, _) {
            builderCallCount++;
            return const SizedBox();
          },
          onData: (_, _) => dataListenerCount++,
          callListenerOnInit: false,
        ),
      );

      expect(builderCallCount, 1);

      source.emit(const AsyncData('same'));
      await tester.pump();
      expect(dataListenerCount, 1);
      expect(builderCallCount, 2);

      source.emit(const AsyncData('same'));
      await tester.pump();

      expect(dataListenerCount, 1);
      expect(builderCallCount, 2);
    });

    testWidgets(
      'only the matching listener and builder callbacks are invoked for each state',
      (tester) async {
        final TestAsyncSource<List<String>> source = TestAsyncSource();
        addTearDown(source.dispose);

        final List<String> calledBuilders = [];
        final List<String> calledListeners = [];

        void expectContext(BuildContext context) {
          expect(
            context.findAncestorWidgetOfExactType<TestLocale>()?.locale,
            'en',
          );
        }

        await tester.pumpWidget(
          TestLocale(
            locale: 'en',
            child: buildConsumer(
              source: source,

              // State builders.
              initialBuilder: (context) {
                expectContext(context);
                calledBuilders.add('initial');
                return const SizedBox();
              },
              loadingBuilder: (context, details) {
                expectContext(context);
                calledBuilders.add('loading');
                return const SizedBox();
              },
              dataBuilder: (context, data, child) {
                expectContext(context);
                calledBuilders.add('data');
                return const SizedBox();
              },
              emptyBuilder: (context, onReload) {
                expectContext(context);
                calledBuilders.add('empty');
                return const SizedBox();
              },
              errorBuilder: (context, details) {
                expectContext(context);
                calledBuilders.add('error');
                return const SizedBox();
              },

              // State listeners.
              onInitial: (context) {
                expectContext(context);
                calledListeners.add('initial');
              },
              onLoading: (context, details) {
                expectContext(context);
                calledListeners.add('loading');
              },
              onData: (context, data) {
                expectContext(context);
                calledListeners.add('data');
              },
              onError: (context, details) {
                expectContext(context);
                calledListeners.add('error');
              },

              callListenerOnInit: false,
            ),
          ),
        );

        // Initial state: initial builder runs, but the listener does not.
        expect(calledBuilders, ['initial']);
        expect(calledListeners, isEmpty);

        // Initial -> Loading.
        source.emit(const AsyncLoading());
        await tester.pump();

        expect(calledBuilders, ['initial', 'loading']);
        expect(calledListeners, ['loading']);

        // Loading -> Data.
        source.emit(const AsyncData(['data']));
        await tester.pump();

        expect(calledBuilders, ['initial', 'loading', 'data']);
        expect(calledListeners, ['loading', 'data']);

        // Data -> Empty data, which notifies onData.
        source.emit(const AsyncData([]));
        await tester.pump();

        expect(calledBuilders, ['initial', 'loading', 'data', 'empty']);
        expect(calledListeners, ['loading', 'data', 'data']);

        // Empty data -> Error.
        source.emit(AsyncError(StateError('error'), StackTrace.current));
        await tester.pump();

        expect(calledBuilders, [
          'initial',
          'loading',
          'data',
          'empty',
          'error',
        ]);
        expect(calledListeners, ['loading', 'data', 'data', 'error']);

        // Error -> Initial.
        source.emit(const AsyncInitial());
        await tester.pump();

        expect(calledBuilders, [
          'initial',
          'loading',
          'data',
          'empty',
          'error',
          'initial',
        ]);
        expect(calledListeners, [
          'loading',
          'data',
          'data',
          'error',
          'initial',
        ]);
      },
    );
    testWidgets('callListenerOnInit calls matching listener on init', (
      tester,
    ) async {
      final TestAsyncSource<String> source = TestAsyncSource(
        const AsyncData('initial'),
      );
      int dataCount = 0;

      await tester.pumpWidget(
        buildConsumer(
          source: source,
          dataBuilder: (_, _, _) => const SizedBox(),
          onData: (_, _) => dataCount++,
          callListenerOnInit: true,
        ),
      );

      expect(dataCount, 1);

      source.emit(const AsyncData('new data'));
      await tester.pump();
      expect(dataCount, 2);
    });

    testWidgets('callListenerOnInit false does not call on init', (
      tester,
    ) async {
      final TestAsyncSource<String> source = TestAsyncSource(
        const AsyncData('initial'),
      );
      int dataCount = 0;

      await tester.pumpWidget(
        buildConsumer(
          source: source,
          dataBuilder: (_, _, _) => const SizedBox(),
          onData: (_, _) => dataCount++,
          callListenerOnInit: false,
        ),
      );

      expect(dataCount, 0);

      source.emit(const AsyncData('new'));
      await tester.pump();
      expect(dataCount, 1);
    });

    testWidgets(
      'listenWhen controls whether listener callbacks are triggered',
      (tester) async {
        final TestAsyncSource<String> source = TestAsyncSource(
          const AsyncInitial(),
        );
        int dataCount = 0;

        bool listenWhen(
          AsyncState<String> previous,
          AsyncState<String> current,
        ) {
          if (current is AsyncData<String>) {
            return current.data.length > 3;
          }
          return true;
        }

        await tester.pumpWidget(
          buildConsumer(
            source: source,
            dataBuilder: (_, _, _) => const SizedBox(),
            onData: (_, _) => dataCount++,
            listenWhen: listenWhen,
            callListenerOnInit: false,
          ),
        );

        source.emit(const AsyncData('abc'));
        await tester.pump();
        expect(dataCount, 0);

        source.emit(const AsyncData('abcd'));
        await tester.pump();
        expect(dataCount, 1);

        source.emit(const AsyncData('xy'));
        await tester.pump();
        expect(dataCount, 1);
      },
    );

    testWidgets(
      'listenWhen receives correct previous and current AsyncState objects',
      (tester) async {
        final TestAsyncSource<String> source = TestAsyncSource(
          const AsyncInitial(),
        );
        List<AsyncState<String>> previousList = [];
        List<AsyncState<String>> currentList = [];

        await tester.pumpWidget(
          buildConsumer(
            source: source,
            dataBuilder: (_, _, _) => const SizedBox(),
            onData: (_, _) {},
            listenWhen: (previous, current) {
              previousList.add(previous);
              currentList.add(current);
              return true;
            },
          ),
        );

        source.emit(const AsyncLoading());
        await tester.pump();

        expect(previousList.length, 1);
        expect(previousList[0], const AsyncInitial<String>());
        expect(currentList[0], const AsyncLoading<String>());

        source.emit(const AsyncData('data'));
        await tester.pump();

        expect(previousList.length, 2);
        expect(previousList[1], const AsyncLoading<String>());
        expect(currentList[1], const AsyncData('data'));
      },
    );

    testWidgets(
      'updates localized builder messages and uses the latest locale for listener callbacks',
      (tester) async {
        final TestAsyncSource<String> source = TestAsyncSource(
          const AsyncInitial(),
        );
        addTearDown(source.dispose);

        String locale = 'en';
        late StateSetter changeLocale;

        final List<String?> builderMessages = [];
        final List<String?> listenerMessages = [];

        await tester.pumpWidget(
          Directionality(
            textDirection: TextDirection.ltr,
            child: StatefulBuilder(
              builder: (context, setState) {
                changeLocale = setState;

                return TestLocale(
                  locale: locale,
                  child: AsyncStateWidgetDefaults(
                    initialBuilder: testDefaultInitialBuilder,
                    loadingBuilder: testDefaultLoadingBuilder,
                    emptyBuilder: testDefaultEmptyBuilder,
                    errorBuilder: testDefaultErrorBuilder,
                    messageResolver: testLocaleMessageResolver,
                    child: AsyncStateConsumer<String>(
                      source: (_) => source,
                      loadingBuilder: (context, details) {
                        builderMessages.add(details.message);
                        return Text(details.message ?? '');
                      },
                      onLoading: (context, details) {
                        expect(
                          context
                              .findAncestorWidgetOfExactType<TestLocale>()
                              ?.locale,
                          locale,
                        );
                        listenerMessages.add(details.message);
                      },
                      dataBuilder: (_, _, _) => const SizedBox(),
                    ),
                  ),
                );
              },
            ),
          ),
        );

        // The first loading event uses English.
        source.emit(const AsyncLoading('profile.loading'));
        await tester.pump();

        expect(find.text('en:profile.loading'), findsOneWidget);
        expect(builderMessages, ['en:profile.loading']);
        expect(listenerMessages, ['en:profile.loading']);

        // Changing locale rebuilds the presentation, not the state listener.
        changeLocale(() {
          locale = 'fr';
        });
        await tester.pump();

        expect(find.text('en:profile.loading'), findsNothing);
        expect(find.text('fr:profile.loading'), findsOneWidget);
        expect(builderMessages, ['en:profile.loading', 'fr:profile.loading']);
        expect(listenerMessages, ['en:profile.loading']);

        // The next state event uses the new locale in both callbacks.
        source.emit(const AsyncLoading('profile.refreshing'));
        await tester.pump();

        expect(find.text('fr:profile.refreshing'), findsOneWidget);
        expect(builderMessages, [
          'en:profile.loading',
          'fr:profile.loading',
          'fr:profile.refreshing',
        ]);
        expect(listenerMessages, [
          'en:profile.loading',
          'fr:profile.refreshing',
        ]);
      },
    );

    // -----------------------------------------------------------------------
    // Safe to trigger side effects (deferred execution)
    // -----------------------------------------------------------------------
    testWidgets('safe to trigger dialogs inside listener (deferred)', (
      tester,
    ) async {
      final TestAsyncSource<String> source = TestAsyncSource(
        const AsyncInitial(),
      );
      await tester.pumpWidget(
        TestApp(
          home: Builder(
            builder: (context) {
              return _withWidgetDefaults(
                AsyncStateConsumer<String>(
                  source: (_) => source,
                  dataBuilder: (_, _, _) => const SizedBox(),
                  onData: (_, data) {
                    showGeneralDialog<void>(
                      context: context,
                      pageBuilder: (_, _, _) => Text('Loaded $data'),
                    );
                  },
                ),
              );
            },
          ),
        ),
      );

      source.emit(const AsyncData('hello'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text('Loaded hello'), findsOneWidget);
    });

    testWidgets('does not crash when state occurs without matching callback', (
      tester,
    ) async {
      final TestAsyncSource<String> source = TestAsyncSource(
        const AsyncInitial(),
      );
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: _withWidgetDefaults(
            AsyncStateConsumer<String>(
              source: (_) => source,
              dataBuilder: (_, _, _) => const SizedBox(),
              onData: (_, _) {},
            ),
          ),
        ),
      );

      source.emit(const AsyncLoading());
      await tester.pump();

      // Ensure the default loading widget is rendered, confirming the builder worked.
      expect(find.byKey(_defaultLoadingKey), findsOneWidget);
      // No assertion needed for listener; the test passes if no exception is thrown.
    });

    testWidgets('builds from the given source', (tester) async {
      final TestAsyncSource<String> source = TestAsyncSource(
        const AsyncData('explicit'),
      );
      String? capturedData;

      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: AsyncStateConsumer<String>(
            source: (_) => source,
            dataBuilder: (_, data, _) {
              capturedData = data;
              return const SizedBox();
            },
          ),
        ),
      );

      expect(capturedData, 'explicit');
    });

    testWidgets('switches to a new source when the source parameter changes', (
      tester,
    ) async {
      final TestAsyncSource<String> source1 = TestAsyncSource(
        const AsyncData('one'),
      );
      final TestAsyncSource<String> source2 = TestAsyncSource(
        const AsyncData('two'),
      );
      String? capturedData;
      int listenerCount1 = 0;
      int listenerCount2 = 0;

      Widget buildFrame(TestAsyncSource<String> source) {
        return Directionality(
          textDirection: TextDirection.ltr,
          child: AsyncStateConsumer<String>(
            source: (_) => source,
            dataBuilder: (_, data, _) {
              capturedData = data;
              return const SizedBox();
            },
            onData: (_, data) {
              if (source == source1) {
                listenerCount1++;
              } else if (source == source2) {
                listenerCount2++;
              }
            },
          ),
        );
      }

      await tester.pumpWidget(buildFrame(source1));
      expect(capturedData, 'one');

      // Trigger listener for source1
      source1.emit(const AsyncData('one-new'));
      await tester.pump();
      expect(listenerCount1, 1);

      // Switch to source2
      await tester.pumpWidget(buildFrame(source2));
      expect(capturedData, 'two');

      // Listener for source2 not called yet
      expect(listenerCount2, 0);

      // Emit from source2
      source2.emit(const AsyncData('two-new'));
      await tester.pump();
      expect(listenerCount2, 1);

      // Emit from source1 should no longer trigger
      source1.emit(const AsyncData('three'));
      await tester.pump();
      expect(listenerCount1, 1); // unchanged
    });

    // =======================================================================
    // SECTION 4: CLEANUP
    // =======================================================================

    testWidgets('detaches listener when widget is removed', (tester) async {
      final TestAsyncSource<String> source = TestAsyncSource(
        const AsyncData('data'),
      );

      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: AsyncStateConsumer<String>(
            source: (_) => source,
            dataBuilder: (_, _, _) => const SizedBox(),
          ),
        ),
      );

      expect(source.hasSubscribers, isTrue);

      await tester.pumpWidget(const SizedBox());

      expect(source.hasSubscribers, isFalse);
    });

    // =======================================================================
    // SECTION 5: DIAGNOSTICS
    // =======================================================================

    testWidgets('debugFillProperties includes all relevant properties', (
      tester,
    ) async {
      final DiagnosticPropertiesBuilder builder = DiagnosticPropertiesBuilder();
      final TestAsyncSource<String> source = TestAsyncSource();

      AsyncStateConsumer<String>(
        source: (_) => source,
        dataBuilder: (_, _, _) => const SizedBox(),
        initialBuilder: (_) => const SizedBox(),
        loadingBuilder: (_, _) => const SizedBox(),
        emptyBuilder: (_, _) => const SizedBox(),
        errorBuilder: (_, _) => const SizedBox(),
        onInitial: (_) {},
        onLoading: (_, _) {},
        onEmpty: (_, _) {},
        onError: (_, _) {},
        onData: (_, _) {},
        buildWhen: (_, _) => true,
        listenWhen: (_, _) => true,
        callListenerOnInit: true,
        isSliver: true,
        child: const SizedBox(),
      ).debugFillProperties(builder);

      final List<String> description = builder.properties
          .where((node) => !node.isFiltered(DiagnosticLevel.info))
          .map((node) => node.toString())
          .toList();

      expect(description, contains('has source'));
      expect(description.any((e) => e.contains('buildWhen')), isTrue);
      expect(description.any((e) => e.contains('listenWhen')), isTrue);
      expect(
        description.any(
          (e) => e.contains('callListenerOnInit') && e.contains('true'),
        ),
        isTrue,
      );

      // Builder fields
      expect(description.any((e) => e.contains('initialBuilder')), isTrue);
      expect(description.any((e) => e.contains('loadingBuilder')), isTrue);
      expect(description.any((e) => e.contains('emptyBuilder')), isTrue);
      expect(description.any((e) => e.contains('errorBuilder')), isTrue);
      expect(description.any((e) => e.contains('dataBuilder')), isTrue);
      expect(
        description.any((e) => e.contains('isSliver') && e.contains('true')),
        isTrue,
      );
      expect(description.any((e) => e.contains('child')), isTrue);

      // Listener fields
      expect(description.any((e) => e.contains('onInitial')), isTrue);
      expect(description.any((e) => e.contains('onLoading')), isTrue);
      expect(description.any((e) => e.contains('onError')), isTrue);
      expect(description.any((e) => e.contains('onEmpty')), isTrue);
      expect(description.any((e) => e.contains('onData')), isTrue);
    });
  });
}
