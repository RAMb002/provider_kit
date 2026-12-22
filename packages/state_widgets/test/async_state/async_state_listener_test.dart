import 'package:async_state/async_state.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:state_widgets/state_widgets.dart';

import '../helpers/message_resolvers.dart';
import '../helpers/test_sources.dart';
import '../helpers/test_widgets.dart';

void main() {
  group('AsyncStateListener', () {
    testWidgets('renders child', (tester) async {
      const Key childKey = Key('child');
      final TestAsyncSource<String> source = TestAsyncSource();
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: AsyncStateListener<String>(
            source: (_) => source,
            child: const SizedBox(key: childKey),
          ),
        ),
      );
      expect(find.byKey(childKey), findsOneWidget);
    });

    testWidgets('throws AssertionError when child is not specified', (
      tester,
    ) async {
      final TestAsyncSource<String> source = TestAsyncSource();

      await tester.pumpWidget(
        AsyncStateListener<String>(source: (_) => source),
      );
      expect(
        tester.takeException(),
        isA<AssertionError>().having(
          (e) => e.message,
          'message',
          contains('child'),
        ),
      );
    });

    Widget buildListener({
      required TestAsyncSource<String> source,
      InitialStateListener? onInitial,
      LoadingStateListener? onLoading,
      ErrorStateListener? onError,
      DataStateListener<String>? onData,
      ListenWhen<AsyncState<String>>? listenWhen,
      bool callListenerOnInit = false,
      Widget? child,
    }) {
      return Directionality(
        textDirection: TextDirection.ltr,
        child: AsyncStateListener<String>(
          source: (_) => source,
          onInitial: onInitial,
          onLoading: onLoading,
          onError: onError,
          onData: onData,
          listenWhen: listenWhen,
          callListenerOnInit: callListenerOnInit,
          child: child ?? const SizedBox(),
        ),
      );
    }

    testWidgets('calls onInitial when state is AsyncInitial', (tester) async {
      final TestAsyncSource<String> source = TestAsyncSource(
        const AsyncInitial(),
      );
      bool initialCalled = false;

      await tester.pumpWidget(
        buildListener(
          source: source,
          onInitial: (_) => initialCalled = true,
          callListenerOnInit: true,
        ),
      );

      expect(initialCalled, true);

      initialCalled = false;
      source.emit(const AsyncData('data'));
      await tester.pump();
      expect(initialCalled, false);

      // Now change to AsyncInitial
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
          buildListener(
            source: source,
            onInitial: (_) => initialCalled = true,
            callListenerOnInit: false,
          ),
        );

        expect(initialCalled, false);

        source.emit(const AsyncLoading());
        await tester.pump();
        expect(initialCalled, false); // still not called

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
        buildListener(
          source: source,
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
        buildListener(source: source, onData: (_, data) => capturedData = data),
      );

      source.emit(const AsyncData('Hello World'));
      await tester.pump();

      expect(capturedData, 'Hello World');
    });

    testWidgets('calls onData for empty data', (tester) async {
      final TestAsyncSource<List<String>> source = TestAsyncSource();
      List<String>? capturedData;

      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: AsyncStateListener<List<String>>(
            source: (_) => source,
            onData: (_, data) => capturedData = data,
            child: const SizedBox(),
          ),
        ),
      );

      source.emit(const AsyncData([]));
      await tester.pump();

      expect(capturedData, isEmpty);
    });

    testWidgets(
      'resolves loading and error messages before listener callbacks',
      (tester) async {
        final TestAsyncSource<String> source = TestAsyncSource(
          const AsyncInitial(),
        );

        BuildContext? loadingContext;
        BuildContext? errorContext;

        LoadingStateDetails? loadingDetails;
        ErrorStateDetails? errorDetails;

        const ErrorInfo originalErrorInfo = ErrorInfo(
          message: 'error.network',
          code: 'network_error',
        );

        await tester.pumpWidget(
          AsyncStateWidgetDefaults(
            initialBuilder: (_, _) => const SizedBox(),
            loadingBuilder: (_, _, _) => const SizedBox(),
            emptyBuilder: (_, _, _) => const SizedBox(),
            errorBuilder: (_, _, _) => const SizedBox(),
            messageResolver: (context, message) => 'localized:$message',
            child: Directionality(
              textDirection: TextDirection.ltr,
              child: AsyncStateListener<String>(
                source: (_) => source,
                onLoading: (context, details) {
                  loadingContext = context;
                  loadingDetails = details;
                },
                onError: (context, details) {
                  errorContext = context;
                  errorDetails = details;
                },
                child: const SizedBox(),
              ),
            ),
          ),
        );

        // Loading message.
        source.emit(const AsyncLoading('profile.loading'));
        await tester.pump();

        expect(loadingContext, isA<BuildContext>());
        expect(loadingDetails!.message, 'localized:profile.loading');

        // Error message.
        final StateError error = StateError('Request failed');

        source.emit(
          AsyncError(error, StackTrace.current, errorInfo: originalErrorInfo),
        );
        await tester.pump();

        expect(errorContext, isA<BuildContext>());

        // Test the new convenience getters.
        expect(errorDetails!.message, 'localized:error.network');
        expect(errorDetails!.code, 'network_error');

        // Full error information remains accessible.
        expect(errorDetails!.errorInfo.message, 'localized:error.network');
        expect(errorDetails!.errorInfo.code, 'network_error');
        expect(errorDetails!.error, same(error));

        // Resolution must not mutate the stored error information.
        final AsyncError<String> storedState =
            source.state as AsyncError<String>;
        expect(storedState.errorInfo.message, 'error.network');
        expect(storedState.errorInfo.code, 'network_error');
      },
    );

    testWidgets('calls onError with correct parameters', (tester) async {
      final TestAsyncSource<String> source = TestAsyncSource(
        const AsyncInitial(),
      );
      void onRetry() {}

      final Exception error = Exception('Test error');
      final StackTrace stackTrace = StackTrace.current;

      const ErrorInfo errorInfo = ErrorInfo(
        message: 'Something went wrong',
        code: 'test_error',
      );

      ErrorInfo? capturedErrorInfo;
      VoidCallback? capturedOnRetry;
      Object? capturedError;
      StackTrace? capturedStackTrace;

      await tester.pumpWidget(
        buildListener(
          source: source,
          onError: (_, details) {
            capturedErrorInfo = details.errorInfo;
            capturedOnRetry = details.onRetry;
            capturedError = details.error;
            capturedStackTrace = details.stackTrace;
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
    });

    testWidgets('does not call listener when emitting the same state twice', (
      tester,
    ) async {
      final TestAsyncSource<String> source = TestAsyncSource(
        const AsyncInitial(),
      );
      int dataCount = 0;

      await tester.pumpWidget(
        buildListener(
          source: source,
          onData: (_, _) => dataCount++,
          callListenerOnInit: false,
        ),
      );

      source.emit(const AsyncData('same'));
      await tester.pump();
      expect(dataCount, 1);

      source.emit(const AsyncData('same')); // same state
      await tester.pump();
      expect(dataCount, 1); // no second call
    });

    testWidgets('only the matching callback is called for each state', (
      tester,
    ) async {
      final TestAsyncSource<String> source = TestAsyncSource(
        const AsyncInitial(),
      );
      int initialCount = 0;
      int loadingCount = 0;
      int dataCount = 0;
      int errorCount = 0;

      await tester.pumpWidget(
        buildListener(
          source: source,
          onInitial: (_) => initialCount++,
          onLoading: (_, _) => loadingCount++,
          onData: (_, _) => dataCount++,
          onError: (_, _) => errorCount++,
          callListenerOnInit: false,
        ),
      );

      source.emit(const AsyncLoading());
      await tester.pump();
      expect(loadingCount, 1);
      expect(initialCount, 0);
      expect(dataCount, 0);
      expect(errorCount, 0);

      source.emit(const AsyncData('data'));
      await tester.pump();
      expect(dataCount, 1);
      expect(loadingCount, 1);
      // others remain 0

      source.emit(AsyncError(StateError('error'), StackTrace.current));
      await tester.pump();
      expect(errorCount, 1);
      expect(dataCount, 1);
      expect(loadingCount, 1);

      source.emit(const AsyncInitial());
      await tester.pump();
      expect(initialCount, 1);
      expect(errorCount, 1);
      expect(dataCount, 1);
      expect(loadingCount, 1);
    });

    testWidgets('listenWhen controls whether callbacks are triggered', (
      tester,
    ) async {
      final TestAsyncSource<String> source = TestAsyncSource(
        const AsyncInitial(),
      );
      int dataCount = 0;

      bool listenWhen(AsyncState<String> previous, AsyncState<String> current) {
        if (current is AsyncData<String>) {
          return current.data.length > 3;
        }
        return true;
      }

      await tester.pumpWidget(
        buildListener(
          source: source,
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
    });

    testWidgets('callListenerOnInit calls matching callback on init', (
      tester,
    ) async {
      final TestAsyncSource<String> source = TestAsyncSource(
        const AsyncData('initial'),
      );
      int dataCount = 0;

      await tester.pumpWidget(
        buildListener(
          source: source,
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
        buildListener(
          source: source,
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
      'safe to trigger dialogs inside listener (executed after state change)',
      (tester) async {
        final TestAsyncSource<String> source = TestAsyncSource(
          const AsyncInitial(),
        );
        await tester.pumpWidget(
          TestApp(
            home: Builder(
              builder: (context) {
                return AsyncStateListener<String>(
                  source: (_) => source,
                  onData: (_, data) {
                    showGeneralDialog<void>(
                      context: context,
                      pageBuilder: (_, _, _) => Text('Loaded $data'),
                    );
                  },
                  child: const SizedBox(),
                );
              },
            ),
          ),
        );

        source.emit(const AsyncData('hello'));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(find.text('Loaded hello'), findsOneWidget);
      },
    );

    testWidgets('calls onData for the given source', (tester) async {
      final TestAsyncSource<String> source = TestAsyncSource(
        const AsyncInitial(),
      );
      bool dataCalled = false;

      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: AsyncStateListener<String>(
            source: (_) => source,
            onData: (_, _) => dataCalled = true,
            child: const SizedBox(),
          ),
        ),
      );

      source.emit(const AsyncData('test'));
      await tester.pump();
      expect(dataCalled, true);
    });

    testWidgets('detaches listener when widget is removed', (tester) async {
      final TestAsyncSource<String> source = TestAsyncSource(
        const AsyncInitial(),
      );

      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: AsyncStateListener<String>(
            source: (_) => source,
            onData: (_, _) {},
            child: const SizedBox(),
          ),
        ),
      );

      expect(source.hasSubscribers, isTrue);

      await tester.pumpWidget(const SizedBox());

      expect(source.hasSubscribers, isFalse);
    });

    testWidgets('switches to a new source when the source parameter changes', (
      tester,
    ) async {
      final TestAsyncSource<String> source1 = TestAsyncSource(
        const AsyncInitial(),
      );
      final TestAsyncSource<String> source2 = TestAsyncSource(
        const AsyncInitial(),
      );
      int dataCount1 = 0;
      int dataCount2 = 0;

      Widget buildFrame(TestAsyncSource<String> source) {
        return Directionality(
          textDirection: TextDirection.ltr,
          child: AsyncStateListener<String>(
            source: (_) => source,
            onData: (_, data) {
              if (source == source1) {
                dataCount1++;
              } else if (source == source2) {
                dataCount2++;
              }
            },
            child: const SizedBox(),
          ),
        );
      }

      // Start with source1
      await tester.pumpWidget(buildFrame(source1));
      source1.emit(const AsyncData('a'));
      await tester.pump();
      expect(dataCount1, 1);
      expect(dataCount2, 0);

      // Switch to source2
      await tester.pumpWidget(buildFrame(source2));
      // No state change yet, so counts unchanged
      expect(dataCount1, 1);
      expect(dataCount2, 0);

      // Emit from source2
      source2.emit(const AsyncData('b'));
      await tester.pump();
      expect(dataCount1, 1);
      expect(dataCount2, 1);

      // Emit from source1 should no longer trigger (detached)
      source1.emit(const AsyncData('c'));
      await tester.pump();
      expect(dataCount1, 1); // unchanged
      expect(dataCount2, 1);
    });

    testWidgets(
      'listenWhen receives correct previous and current AsyncState objects',
      (tester) async {
        final TestAsyncSource<String> source = TestAsyncSource(
          const AsyncInitial(),
        );
        List<AsyncState<String>> previousList = [];
        List<AsyncState<String>> currentList = [];

        await tester.pumpWidget(
          Directionality(
            textDirection: TextDirection.ltr,
            child: AsyncStateListener<String>(
              source: (_) => source,
              listenWhen: (previous, current) {
                previousList.add(previous);
                currentList.add(current);
                return true;
              },
              onData: (_, _) {},
              child: const SizedBox(),
            ),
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

    testWidgets('onError receives onRetry callback', (tester) async {
      final TestAsyncSource<String> source = TestAsyncSource(
        const AsyncInitial(),
      );
      VoidCallback? capturedOnRetry;
      void expectedOnRetry() {}

      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: AsyncStateListener<String>(
            source: (_) => source,
            onError: (_, details) {
              capturedOnRetry = details.onRetry;
            },
            child: const SizedBox(),
          ),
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
            child: AsyncStateListener<String>(
              source: (_) => source,
              onError: (_, details) {
                capturedErrorInfo = details.errorInfo;
                capturedOnRetry = details.onRetry;
                capturedError = details.error;
                capturedStackTrace = details.stackTrace;
              },
              callListenerOnInit: true,
              child: const SizedBox(),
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

    testWidgets('does not crash when state occurs without matching callback', (
      tester,
    ) async {
      final TestAsyncSource<String> source = TestAsyncSource(
        const AsyncInitial(),
      );
      // Only provide onData, but we will emit AsyncLoading
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: AsyncStateListener<String>(
            source: (_) => source,
            onData: (_, _) {},
            child: const SizedBox(),
          ),
        ),
      );

      source.emit(const AsyncLoading());
      await tester.pump();
    });

    testWidgets(
      'uses the latest resolved message when listeners fire after locale changes',
      (tester) async {
        final TestAsyncSource<String> source = TestAsyncSource(
          const AsyncInitial(),
        );

        addTearDown(source.dispose);

        String locale = 'en';
        late StateSetter changeLocale;

        final List<String?> loadingMessages = [];
        final List<String?> errorMessages = [];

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
                    child: AsyncStateListener<String>(
                      source: (_) => source,
                      onLoading: (context, details) {
                        expect(
                          context
                              .findAncestorWidgetOfExactType<TestLocale>()
                              ?.locale,
                          locale,
                        );
                        loadingMessages.add(details.message);
                      },
                      onError: (context, details) {
                        expect(
                          context
                              .findAncestorWidgetOfExactType<TestLocale>()
                              ?.locale,
                          locale,
                        );
                        errorMessages.add(details.errorInfo.message);
                      },
                      child: const SizedBox(),
                    ),
                  ),
                );
              },
            ),
          ),
        );

        // First event uses English.
        source.emit(const AsyncLoading('profile.loading'));
        await tester.pump();

        expect(loadingMessages, ['en:profile.loading']);

        // Changing locale alone must not invoke the listener again.
        changeLocale(() {
          locale = 'fr';
        });
        await tester.pump();

        expect(loadingMessages, ['en:profile.loading']);

        // The next loading event uses the latest locale.
        source.emit(const AsyncLoading('profile.refreshing'));
        await tester.pump();

        expect(loadingMessages, [
          'en:profile.loading',
          'fr:profile.refreshing',
        ]);

        // The error-state listener uses the latest locale.
        changeLocale(() {
          locale = 'de';
        });
        await tester.pump();

        expect(errorMessages, isEmpty);

        source.emit(
          AsyncError(
            StateError('Request failed'),
            StackTrace.current,
            errorInfo: const ErrorInfo(
              message: 'error.network',
              code: 'network_error',
            ),
          ),
        );
        await tester.pump();

        expect(errorMessages, ['de:error.network']);

        // Resolving a message must not mutate the stored original message.
        final AsyncError<String> storedState =
            source.state as AsyncError<String>;

        expect(storedState.errorInfo.message, 'error.network');
        expect(storedState.errorInfo.code, 'network_error');
      },
    );

    // -----------------------------------------------------------------------
    // 9. Diagnostics
    // -----------------------------------------------------------------------
    testWidgets('debugFillProperties includes all relevant properties', (
      tester,
    ) async {
      final DiagnosticPropertiesBuilder builder = DiagnosticPropertiesBuilder();
      final TestAsyncSource<String> source = TestAsyncSource();

      AsyncStateListener<String>(
        source: (_) => source,
        onData: (_, _) {},
        onLoading: (_, _) {},
        onEmpty: (_, _) {},
        onError: (_, _) {},
        onInitial: (_) {},
        listenWhen: (_, _) => true,
        callListenerOnInit: true,
        child: const SizedBox(),
      ).debugFillProperties(builder);

      final List<String> description = builder.properties
          .where((node) => !node.isFiltered(DiagnosticLevel.info))
          .map((node) => node.toString())
          .toList();

      expect(description, contains('has source'));
      expect(description.any((e) => e.contains('listenWhen')), isTrue);
      expect(
        description.any(
          (e) => e.contains('callListenerOnInit') && e.contains('true'),
        ),
        isTrue,
      );

      expect(description.any((e) => e.contains('onInitial')), isTrue);
      expect(description.any((e) => e.contains('onLoading')), isTrue);
      expect(description.any((e) => e.contains('onError')), isTrue);
      expect(description.any((e) => e.contains('onEmpty')), isTrue);
      expect(description.any((e) => e.contains('onData')), isTrue);
    });
  });
}
