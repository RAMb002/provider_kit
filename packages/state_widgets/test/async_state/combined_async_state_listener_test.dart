import 'package:async_state/async_state.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:state_widgets/state_widgets.dart';

import '../helpers/message_resolvers.dart';
import '../helpers/test_sources.dart';

void main() {
  group('AsyncStateListener.combine', () {
    // -------------------------------------------------------------------------
    // Helpers
    // -------------------------------------------------------------------------

    Widget wrap(Widget child) {
      return Directionality(textDirection: TextDirection.ltr, child: child);
    }

    CombinedStateSource<AsyncState<T>> singleSource<T>(
      TestAsyncSource<T> source,
    ) {
      return (_) => source.watch;
    }

    Widget buildListener<T>({
      required CombinedStateSource<T> source,
      InitialStateListener? onInitial,
      LoadingStateListener? onLoading,
      ErrorStateListener? onError,
      DataStateListener<T>? onData,
      ListenWhen<T>? listenWhen,
      bool callListenerOnInit = false,
      Widget? child,
    }) {
      return wrap(
        AsyncStateListener.combine(
          source: source,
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

    // -------------------------------------------------------------------------
    // Rendering & child
    // -------------------------------------------------------------------------

    testWidgets('renders the provided child', (tester) async {
      final TestAsyncSource<String> source = TestAsyncSource(
        const AsyncData('data'),
      );

      await tester.pumpWidget(
        buildListener(
          source: singleSource(source),
          child: const SizedBox(key: Key('child')),
        ),
      );

      expect(find.byKey(const Key('child')), findsOneWidget);
    });

    testWidgets('throws AssertionError when child is not specified', (
      tester,
    ) async {
      final TestAsyncSource<String> source = TestAsyncSource(
        const AsyncData('data'),
      );

      await tester.pumpWidget(
        AsyncStateListener.combine(source: singleSource(source)),
      );

      expect(
        tester.takeException(),
        isA<AssertionError>().having(
          (AssertionError error) => error.message,
          'message',
          contains('child'),
        ),
      );
    });

    // -------------------------------------------------------------------------
    // State-specific callback wiring
    // -------------------------------------------------------------------------

    testWidgets(
      'invokes the corresponding listener when the source enters each state',
      (tester) async {
        final TestAsyncSource<List<String>> source = TestAsyncSource(
          const AsyncData(['initial']),
        );

        int initialCalls = 0;
        int loadingCalls = 0;
        int errorCalls = 0;
        int dataCalls = 0;

        await tester.pumpWidget(
          buildListener(
            source: singleSource(source),
            onInitial: (_) {
              initialCalls++;
            },
            onLoading: (_, _) {
              loadingCalls++;
            },
            onError: (_, _) {
              errorCalls++;
            },
            onData: (_, _) {
              dataCalls++;
            },
          ),
        );

        expect(dataCalls, 0);
        expect(initialCalls, 0);
        expect(loadingCalls, 0);
        expect(errorCalls, 0);

        source.emit(const AsyncInitial());
        await tester.pump();

        expect(initialCalls, 1);
        expect(loadingCalls, 0);
        expect(errorCalls, 0);
        expect(dataCalls, 0);

        source.emit(const AsyncLoading('Loading', 0.4));
        await tester.pump();

        expect(initialCalls, 1);
        expect(loadingCalls, 1);
        expect(errorCalls, 0);
        expect(dataCalls, 0);

        // Empty data notifies onData.
        source.emit(const AsyncData([]));
        await tester.pump();

        expect(initialCalls, 1);
        expect(loadingCalls, 1);
        expect(errorCalls, 0);
        expect(dataCalls, 1);

        source.emit(AsyncError(StateError('error'), StackTrace.current));
        await tester.pump();

        expect(initialCalls, 1);
        expect(loadingCalls, 1);
        expect(errorCalls, 1);
        expect(dataCalls, 1);

        source.emit(const AsyncData(['updated']));
        await tester.pump();

        expect(initialCalls, 1);
        expect(loadingCalls, 1);
        expect(errorCalls, 1);
        expect(dataCalls, 2);
      },
    );

    testWidgets(
      'onError receives AsyncError arguments unchanged and invokes retry callback',
      (tester) async {
        final TestAsyncSource<String> source = TestAsyncSource(
          const AsyncData('data'),
        );

        final Object expectedError = Exception('original error');
        final StackTrace expectedStackTrace = StackTrace.current;

        const ErrorInfo expectedErrorInfo = ErrorInfo(
          message: 'Mapped error',
          code: 'mapped_error',
        );

        bool retryCalled = false;

        ErrorInfo? capturedErrorInfo;
        Object? capturedError;
        StackTrace? capturedStackTrace;
        VoidCallback? capturedOnRetry;

        await tester.pumpWidget(
          buildListener(
            source: singleSource(source),
            onError: (_, details) {
              capturedErrorInfo = details.errorInfo;
              capturedError = details.error;
              capturedStackTrace = details.stackTrace;
              capturedOnRetry = details.onRetry;
            },
          ),
        );

        source.emit(
          AsyncError(
            expectedError,
            expectedStackTrace,
            errorInfo: expectedErrorInfo,
            onRetry: () {
              retryCalled = true;
            },
          ),
        );

        await tester.pump();

        expect(capturedErrorInfo, same(expectedErrorInfo));
        expect(capturedError, same(expectedError));
        expect(capturedStackTrace, same(expectedStackTrace));
        expect(capturedOnRetry, isNotNull);

        capturedOnRetry!();

        expect(retryCalled, isTrue);
      },
    );

    testWidgets(
      'onLoading receives loading message and nullable progress unchanged',
      (tester) async {
        final TestAsyncSource<String> source = TestAsyncSource(
          const AsyncData('data'),
        );

        String? capturedMessage;
        double? capturedProgress;

        await tester.pumpWidget(
          buildListener(
            source: singleSource(source),
            onLoading: (_, details) {
              capturedMessage = details.message;
              capturedProgress = details.progress;
            },
          ),
        );

        source.emit(const AsyncLoading('Loading', 0.4));

        await tester.pump();

        expect(capturedMessage, 'Loading');
        expect(capturedProgress, 0.4);

        source.emit(const AsyncLoading('Loading without progress'));

        await tester.pump();

        expect(capturedMessage, 'Loading without progress');
        expect(capturedProgress, isNull);
      },
    );

    testWidgets(
      'onData receives the combined value when a watched source is empty',
      (tester) async {
        final TestAsyncSource<List<String>> items = TestAsyncSource(
          const AsyncData(['item']),
        );
        final TestAsyncSource<String> title = TestAsyncSource(
          const AsyncData('title'),
        );

        ({AsyncState<List<String>> items, AsyncState<String> title})? captured;

        await tester.pumpWidget(
          buildListener(
            source: (_) => (items: items.watch, title: title.watch),
            onData: (_, value) => captured = value,
          ),
        );

        items.emit(const AsyncData([]));

        await tester.pump();

        expect(captured!.items.data, isEmpty);
        expect(captured!.title.data, 'title');
      },
    );

    testWidgets(
      'uses the latest resolved messages when combined listener callbacks fire after locale changes',
      (tester) async {
        final TestAsyncSource<String> source = TestAsyncSource(
          const AsyncInitial(),
        );
        addTearDown(source.dispose);

        String locale = 'en';
        late StateSetter changeLocale;

        final List<String?> loadingMessages = [];

        String? errorMessage;
        String? errorCode;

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
                    child: AsyncStateListener.combine(
                      source: singleSource(source),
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
                        errorMessage = details.message;
                        errorCode = details.code;
                      },
                      child: const SizedBox(),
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

        expect(loadingMessages, ['en:profile.loading']);

        // Changing locale alone does not trigger another listener callback.
        changeLocale(() {
          locale = 'fr';
        });
        await tester.pump();

        expect(loadingMessages, ['en:profile.loading']);

        // The next loading event uses French.
        source.emit(const AsyncLoading('profile.refreshing'));
        await tester.pump();

        expect(loadingMessages, [
          'en:profile.loading',
          'fr:profile.refreshing',
        ]);

        // The error listener uses the latest locale and preserves the error code.
        changeLocale(() {
          locale = 'de';
        });
        await tester.pump();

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

        expect(errorMessage, 'de:error.network');
        expect(errorCode, 'network_error');

        // Resolving the message must not modify the original stored ErrorInfo.
        final AsyncError<String> storedState =
            source.state as AsyncError<String>;
        expect(storedState.errorInfo.message, 'error.network');
        expect(storedState.errorInfo.code, 'network_error');
      },
    );

    testWidgets('onData receives the AsyncData unchanged', (tester) async {
      final TestAsyncSource<String> source = TestAsyncSource(
        const AsyncData('initial'),
      );

      AsyncState<String>? capturedState;

      await tester.pumpWidget(
        buildListener(
          source: singleSource(source),
          onData: (_, state) {
            capturedState = state;
          },
        ),
      );

      const AsyncData<String> updatedState = AsyncData('updated');

      source.emit(updatedState);

      await tester.pump();

      expect(capturedState, same(updatedState));
    });

    // -------------------------------------------------------------------------
    // Initialization behavior
    // -------------------------------------------------------------------------

    testWidgets(
      'callListenerOnInit invokes the listener with the current state',
      (tester) async {
        final TestAsyncSource<String> source = TestAsyncSource(
          const AsyncLoading('Loading', 0.5),
        );

        String? capturedMessage;
        double? capturedProgress;

        await tester.pumpWidget(
          buildListener(
            source: singleSource(source),
            callListenerOnInit: true,
            onLoading: (_, details) {
              capturedMessage = details.message;
              capturedProgress = details.progress;
            },
          ),
        );

        await tester.pump();

        expect(capturedMessage, 'Loading');
        expect(capturedProgress, 0.5);
      },
    );

    testWidgets('listenWhen filters state-specific listener callbacks', (
      tester,
    ) async {
      final TestAsyncSource<String> source = TestAsyncSource(
        const AsyncData('initial'),
      );

      final List<String> receivedStates = [];

      await tester.pumpWidget(
        buildListener(
          source: singleSource(source),
          listenWhen: (_, current) =>
              current is AsyncData<String> && current.data == 'accepted',
          onData: (_, state) {
            receivedStates.add(state.data);
          },
        ),
      );

      source.emit(const AsyncData('ignored'));
      await tester.pump();

      expect(receivedStates, isEmpty);

      source.emit(const AsyncData('accepted'));
      await tester.pump();

      expect(receivedStates, ['accepted']);
    });

    // -------------------------------------------------------------------------
    // Source changes
    // -------------------------------------------------------------------------

    testWidgets('switches to new sources when the source callback changes', (
      tester,
    ) async {
      final TestAsyncSource<String> first = TestAsyncSource(
        const AsyncData('one'),
      );
      final TestAsyncSource<String> second = TestAsyncSource(
        const AsyncData('two'),
      );
      final List<String> receivedData = [];

      Widget buildFrame(TestAsyncSource<String> source) {
        return buildListener(
          source: singleSource(source),
          onData: (_, state) => receivedData.add(state.data),
        );
      }

      await tester.pumpWidget(buildFrame(first));
      await tester.pumpWidget(buildFrame(second));
      expect(first.hasSubscribers, isFalse);

      first.emit(const AsyncData('three'));
      await tester.pump();
      expect(receivedData, isEmpty);

      second.emit(const AsyncData('four'));
      await tester.pump();
      expect(receivedData, ['four']);
    });

    // -------------------------------------------------------------------------
    // Diagnostics
    // -------------------------------------------------------------------------

    testWidgets(
      'debugFillProperties exposes the AsyncStateListener.combine properties',
      (tester) async {
        final DiagnosticPropertiesBuilder diagnostics =
            DiagnosticPropertiesBuilder();

        final TestAsyncSource<String> source = TestAsyncSource(
          const AsyncData('data'),
        );

        AsyncStateListener.combine(
          source: singleSource(source),
          onInitial: (_) {},
          onLoading: (_, _) {},
          onEmpty: (_, _) {},
          onError: (_, _) {},
          onData: (_, _) {},
          listenWhen: (_, _) => true,
          callListenerOnInit: true,
          child: const SizedBox(),
        ).debugFillProperties(diagnostics);

        final List<String> description = diagnostics.properties
            .where((node) => !node.isFiltered(DiagnosticLevel.info))
            .map((node) => node.toString())
            .toList();

        expect(description, contains('has source'));

        expect(
          description.any((value) => value.contains('listenWhen')),
          isTrue,
        );

        expect(
          description.any(
            (value) =>
                value.contains('callListenerOnInit') && value.contains('true'),
          ),
          isTrue,
        );

        expect(description.any((value) => value.contains('onInitial')), isTrue);

        expect(description.any((value) => value.contains('onLoading')), isTrue);

        expect(description.any((value) => value.contains('onError')), isTrue);
        expect(description.any((value) => value.contains('onEmpty')), isTrue);

        expect(description.any((value) => value.contains('onData')), isTrue);
      },
    );
  });
}
