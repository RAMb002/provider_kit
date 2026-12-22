import 'package:async_state/async_state.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:state_widgets/state_widgets.dart';

import '../helpers/message_resolvers.dart';
import '../helpers/test_sources.dart';

// -----------------------------------------------------------------------------
// Default AsyncStateWidgetDefaults keys.
// -----------------------------------------------------------------------------

const Key _defaultInitialKey = Key('default_initial');

const Key _defaultLoadingKey = Key('default_loading');

const Key _defaultEmptyKey = Key('default_empty');

const Key _defaultErrorKey = Key('default_error');

void main() {
  group('AsyncStateConsumer.combine', () {
    // -------------------------------------------------------------------------
    // Helpers
    // -------------------------------------------------------------------------

    Widget wrap(Widget child) {
      return Directionality(textDirection: TextDirection.ltr, child: child);
    }

    Widget withDefaultBuilders(Widget child) {
      return AsyncStateWidgetDefaults(
        initialBuilder: (_, _) => const SizedBox(key: _defaultInitialKey),
        loadingBuilder: (_, _, _) => const SizedBox(key: _defaultLoadingKey),
        emptyBuilder: (_, _, _) => const SizedBox(key: _defaultEmptyKey),
        errorBuilder: (_, _, _) => const SizedBox(key: _defaultErrorKey),
        child: child,
      );
    }

    Widget buildConsumer<T>({
      required CombinedStateSource<T> source,
      InitialStateBuilder? initialBuilder,
      LoadingStateBuilder? loadingBuilder,
      EmptyStateBuilder? emptyBuilder,
      ErrorStateBuilder? errorBuilder,
      required DataStateBuilder<T> dataBuilder,
      InitialStateListener? onInitial,
      LoadingStateListener? onLoading,
      ErrorStateListener? onError,
      DataStateListener<T>? onData,
      BuildWhen<T>? buildWhen,
      ListenWhen<T>? listenWhen,
      bool callListenerOnInit = false,
      bool isSliver = false,
      bool withDefaults = false,
      Widget? child,
    }) {
      Widget widget = wrap(
        AsyncStateConsumer<T>.combine(
          source: source,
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
        ),
      );

      if (withDefaults) {
        widget = withDefaultBuilders(widget);
      }

      return widget;
    }

    // -------------------------------------------------------------------------
    // Basic Rendering
    // -------------------------------------------------------------------------

    testWidgets('renders dataBuilder output', (tester) async {
      final TestAsyncSource<String> source = TestAsyncSource(
        const AsyncData('data'),
      );

      bool builderCalled = false;

      await tester.pumpWidget(
        buildConsumer(
          source: (_) => source.watch,
          dataBuilder: (_, state, _) {
            builderCalled = true;

            expect(state, same(source.state));
            expect(state.data, 'data');

            return Text(state.data, key: const Key('data_output'));
          },
        ),
      );

      expect(builderCalled, isTrue);
      expect(find.byKey(const Key('data_output')), findsOneWidget);
      expect(find.text('data'), findsOneWidget);
    });

    testWidgets(
      'reuses the same child without rebuilding it when combined data changes',
      (tester) async {
        final TestAsyncSource<String> source1 = TestAsyncSource(
          const AsyncData('first'),
        );
        final TestAsyncSource<String> source2 = TestAsyncSource(
          const AsyncData('peer'),
        );
        addTearDown(source1.dispose);
        addTearDown(source2.dispose);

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
          buildConsumer<
            ({AsyncState<String> first, AsyncState<String> second})
          >(
            source: (_) => (first: source1.watch, second: source2.watch),
            child: staticChild,
            dataBuilder: (_, state, child) {
              dataBuilderCallCount++;
              receivedChildren.add(child);

              return Column(
                children: [
                  Text('${state.first.data}-${state.second.data}'),
                  ?child,
                ],
              );
            },
          ),
        );

        expect(find.text('first-peer'), findsOneWidget);
        expect(find.text('static child'), findsOneWidget);
        expect(dataBuilderCallCount, 1);
        expect(childBuildCount, 1);
        expect(identical(receivedChildren.first, staticChild), isTrue);

        source1.emit(const AsyncData('second'));
        await tester.pump();

        expect(find.text('first-peer'), findsNothing);
        expect(find.text('second-peer'), findsOneWidget);
        expect(dataBuilderCallCount, 2);

        // The same child is passed again without rebuilding its subtree.
        expect(childBuildCount, 1);
        expect(receivedChildren, hasLength(2));
        expect(
          receivedChildren.every((child) => identical(child, staticChild)),
          isTrue,
        );
      },
    );

    testWidgets('supports a list as the combined state', (tester) async {
      final TestAsyncSource<String> source1 = TestAsyncSource(
        const AsyncData('one'),
      );

      final TestAsyncSource<String> source2 = TestAsyncSource(
        const AsyncData('two'),
      );

      await tester.pumpWidget(
        buildConsumer<List<AsyncState<String>>>(
          source: (_) => [source1.watch, source2.watch],
          dataBuilder: (_, state, _) {
            expect(state, hasLength(2));
            expect(state[0], same(source1.state));
            expect(state[1], same(source2.state));

            return Text('${state[0].data}-${state[1].data}');
          },
        ),
      );

      expect(find.text('one-two'), findsOneWidget);
    });

    // -------------------------------------------------------------------------
    // Builder + Listener Integration
    // -------------------------------------------------------------------------

    testWidgets(
      'invokes only the matching builder and listener with usable contexts',
      (tester) async {
        final TestAsyncSource<List<String>> source = TestAsyncSource(
          const AsyncData(['data']),
        );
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
              source: (_) => source.watch,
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
              dataBuilder: (context, state, child) {
                expectContext(context);
                calledBuilders.add('data');
                return const SizedBox();
              },
              onInitial: (context) {
                expectContext(context);
                calledListeners.add('initial');
              },
              onLoading: (context, details) {
                expectContext(context);
                calledListeners.add('loading');
              },
              onError: (context, details) {
                expectContext(context);
                calledListeners.add('error');
              },
              onData: (context, data) {
                expectContext(context);
                calledListeners.add('data');
              },
              callListenerOnInit: false,
            ),
          ),
        );

        // Initial data state: builder runs, listener does not.
        expect(calledBuilders, ['data']);
        expect(calledListeners, isEmpty);

        source.emit(const AsyncInitial());
        await tester.pump();

        expect(calledBuilders, ['data', 'initial']);
        expect(calledListeners, ['initial']);

        source.emit(const AsyncLoading('loading', 0.4));
        await tester.pump();

        expect(calledBuilders, ['data', 'initial', 'loading']);
        expect(calledListeners, ['initial', 'loading']);

        // Empty data builds emptyBuilder and notifies onData.
        source.emit(const AsyncData([]));
        await tester.pump();

        expect(calledBuilders, ['data', 'initial', 'loading', 'empty']);
        expect(calledListeners, ['initial', 'loading', 'data']);

        source.emit(AsyncError(StateError('error'), StackTrace.current));
        await tester.pump();

        expect(calledBuilders, [
          'data',
          'initial',
          'loading',
          'empty',
          'error',
        ]);
        expect(calledListeners, ['initial', 'loading', 'data', 'error']);

        source.emit(const AsyncData(['updated']));
        await tester.pump();

        expect(calledBuilders, [
          'data',
          'initial',
          'loading',
          'empty',
          'error',
          'data',
        ]);
        expect(calledListeners, [
          'initial',
          'loading',
          'data',
          'error',
          'data',
        ]);
      },
    );

    testWidgets(
      'uses the latest resolved messages in builders and listeners after locale changes',
      (tester) async {
        final TestAsyncSource<String> source = TestAsyncSource(
          const AsyncInitial(),
        );
        addTearDown(source.dispose);

        String locale = 'en';
        late StateSetter changeLocale;

        final List<String?> builderMessages = [];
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
                    child: AsyncStateConsumer.combine(
                      source: (_) => source.watch,
                      loadingBuilder: (context, details) {
                        builderMessages.add(details.message);
                        return Text(details.message ?? '');
                      },
                      errorBuilder: (context, details) {
                        return Text(details.message);
                      },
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
                      dataBuilder: (_, _, _) => const SizedBox(),
                    ),
                  ),
                );
              },
            ),
          ),
        );

        // First loading event uses English.
        source.emit(const AsyncLoading('profile.loading'));
        await tester.pump();

        expect(find.text('en:profile.loading'), findsOneWidget);
        expect(builderMessages, ['en:profile.loading']);
        expect(loadingMessages, ['en:profile.loading']);

        // Locale change updates the builder, but does not replay the listener.
        changeLocale(() {
          locale = 'fr';
        });
        await tester.pump();

        expect(find.text('en:profile.loading'), findsNothing);
        expect(find.text('fr:profile.loading'), findsOneWidget);
        expect(builderMessages, ['en:profile.loading', 'fr:profile.loading']);
        expect(loadingMessages, ['en:profile.loading']);

        // The next loading event uses French in both callbacks.
        source.emit(const AsyncLoading('profile.refreshing'));
        await tester.pump();

        expect(find.text('fr:profile.refreshing'), findsOneWidget);
        expect(builderMessages, [
          'en:profile.loading',
          'fr:profile.loading',
          'fr:profile.refreshing',
        ]);
        expect(loadingMessages, [
          'en:profile.loading',
          'fr:profile.refreshing',
        ]);

        // The error-state builder and listener use German.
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

        expect(find.text('de:error.network'), findsOneWidget);
        expect(errorMessage, 'de:error.network');
        expect(errorCode, 'network_error');

        // Localization must not mutate the original stored error information.
        final AsyncError<String> storedState =
            source.state as AsyncError<String>;
        expect(storedState.errorInfo.message, 'error.network');
        expect(storedState.errorInfo.code, 'network_error');
      },
    );
    // -------------------------------------------------------------------------
    // Builder Parameters
    // -------------------------------------------------------------------------

    testWidgets('errorBuilder and onError receive error details unchanged', (
      tester,
    ) async {
      final TestAsyncSource<String> source = TestAsyncSource(
        const AsyncData('data'),
      );

      final StateError expectedError = StateError('original error');

      final StackTrace expectedStackTrace = StackTrace.current;

      const ErrorInfo expectedErrorInfo = ErrorInfo(
        message: 'Mapped error',
        code: 'mapped_error',
      );

      bool retryCalled = false;

      ErrorInfo? capturedBuilderErrorInfo;
      Object? capturedBuilderError;
      StackTrace? capturedBuilderStackTrace;
      VoidCallback? capturedBuilderRetry;

      ErrorInfo? capturedListenerErrorInfo;
      Object? capturedListenerError;
      StackTrace? capturedListenerStackTrace;
      VoidCallback? capturedListenerRetry;

      String? capturedBuilderMessage;
      String? capturedBuilderCode;
      String? capturedListenerMessage;
      String? capturedListenerCode;

      await tester.pumpWidget(
        buildConsumer(
          source: (_) => source.watch,
          errorBuilder: (_, details) {
            capturedBuilderErrorInfo = details.errorInfo;
            capturedBuilderError = details.error;
            capturedBuilderStackTrace = details.stackTrace;
            capturedBuilderRetry = details.onRetry;
            capturedBuilderMessage = details.message;
            capturedBuilderCode = details.code;

            return const SizedBox();
          },
          onError: (_, details) {
            capturedListenerErrorInfo = details.errorInfo;
            capturedListenerError = details.error;
            capturedListenerStackTrace = details.stackTrace;
            capturedListenerRetry = details.onRetry;
            capturedListenerMessage = details.message;
            capturedListenerCode = details.code;
          },
          dataBuilder: (_, _, _) => const SizedBox(),
          isSliver: true,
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

      expect(capturedBuilderErrorInfo, same(expectedErrorInfo));
      expect(capturedBuilderError, same(expectedError));
      expect(capturedBuilderStackTrace, same(expectedStackTrace));
      expect(capturedBuilderRetry, isNotNull);

      expect(capturedListenerErrorInfo, same(expectedErrorInfo));
      expect(capturedListenerError, same(expectedError));
      expect(capturedListenerStackTrace, same(expectedStackTrace));
      expect(capturedListenerRetry, isNotNull);

      expect(capturedBuilderMessage, expectedErrorInfo.message);
      expect(capturedBuilderCode, expectedErrorInfo.code);
      expect(capturedListenerMessage, expectedErrorInfo.message);
      expect(capturedListenerCode, expectedErrorInfo.code);

      capturedBuilderRetry!();

      expect(retryCalled, isTrue);
    });

    testWidgets(
      'loadingBuilder and onLoading receive nullable progress unchanged',
      (tester) async {
        final TestAsyncSource<String> source = TestAsyncSource(
          const AsyncData('data'),
        );

        String? capturedBuilderMessage;
        double? capturedBuilderProgress;

        String? capturedListenerMessage;
        double? capturedListenerProgress;

        await tester.pumpWidget(
          buildConsumer(
            source: (_) => source.watch,
            loadingBuilder: (_, details) {
              capturedBuilderMessage = details.message;
              capturedBuilderProgress = details.progress;

              return const SizedBox();
            },
            onLoading: (_, details) {
              capturedListenerMessage = details.message;
              capturedListenerProgress = details.progress;
            },
            dataBuilder: (_, _, _) => const SizedBox(),
            isSliver: true,
          ),
        );

        source.emit(const AsyncLoading('Loading', 0.4));

        await tester.pump();

        expect(capturedBuilderMessage, 'Loading');
        expect(capturedBuilderProgress, 0.4);

        expect(capturedListenerMessage, 'Loading');
        expect(capturedListenerProgress, 0.4);

        source.emit(const AsyncLoading('Loading without progress'));

        await tester.pump();

        expect(capturedBuilderMessage, 'Loading without progress');
        expect(capturedBuilderProgress, isNull);
        expect(capturedListenerMessage, 'Loading without progress');
        expect(capturedListenerProgress, isNull);
      },
    );

    testWidgets('builds emptyBuilder while onData receives the empty data', (
      tester,
    ) async {
      final TestAsyncSource<List<String>> source = TestAsyncSource(
        const AsyncData(['data']),
      );

      int emptyBuilderCalls = 0;

      AsyncState<List<String>>? capturedData;

      await tester.pumpWidget(
        buildConsumer(
          source: (_) => source.watch,
          emptyBuilder: (_, _) {
            emptyBuilderCalls++;
            return const SizedBox();
          },
          onData: (_, data) {
            capturedData = data;
          },
          dataBuilder: (_, _, _) => const SizedBox(),
        ),
      );

      source.emit(const AsyncData([]));

      await tester.pump();

      expect(capturedData!.data, isEmpty);
      expect(emptyBuilderCalls, 1);
    });

    // -------------------------------------------------------------------------
    // Initialization
    // -------------------------------------------------------------------------

    testWidgets(
      'callListenerOnInit invokes the listener with the current combined state',
      (tester) async {
        final TestAsyncSource<String> source = TestAsyncSource(
          const AsyncLoading('Initial loading', 0.5),
        );

        String? capturedMessage;
        double? capturedProgress;

        await tester.pumpWidget(
          buildConsumer(
            source: (_) => source.watch,
            loadingBuilder: (_, _) => const SizedBox(),
            dataBuilder: (_, _, _) => const SizedBox(),
            onLoading: (_, details) {
              capturedMessage = details.message;
              capturedProgress = details.progress;
            },
            callListenerOnInit: true,
          ),
        );

        await tester.pump();

        expect(capturedMessage, 'Initial loading');
        expect(capturedProgress, 0.5);
      },
    );

    // -------------------------------------------------------------------------
    // Default AsyncStateWidgetDefaults
    // -------------------------------------------------------------------------

    testWidgets('uses default state widgets from AsyncStateWidgetDefaults', (
      tester,
    ) async {
      final TestAsyncSource<List<String>> source = TestAsyncSource();

      await tester.pumpWidget(
        buildConsumer(
          source: (_) => source.watch,
          dataBuilder: (_, _, _) => const SizedBox(),
          withDefaults: true,
        ),
      );

      expect(find.byKey(_defaultInitialKey), findsOneWidget);
      source.emit(const AsyncLoading('loading'));

      await tester.pump();
      expect(find.byKey(_defaultLoadingKey), findsOneWidget);
      source.emit(const AsyncData([]));

      await tester.pump();
      expect(find.byKey(_defaultEmptyKey), findsOneWidget);
      source.emit(AsyncError(StateError('error'), StackTrace.current));

      await tester.pump();
      expect(find.byKey(_defaultErrorKey), findsOneWidget);
      source.emit(const AsyncData(['data']));

      await tester.pump();
      expect(find.byKey(_defaultInitialKey), findsNothing);
      expect(find.byKey(_defaultLoadingKey), findsNothing);
      expect(find.byKey(_defaultEmptyKey), findsNothing);
      expect(find.byKey(_defaultErrorKey), findsNothing);
    });

    testWidgets(
      'default state widgets receive isSliver when used by the consumer',
      (tester) async {
        final TestAsyncSource<String> source = TestAsyncSource(
          const AsyncLoading('loading'),
        );

        bool? capturedIsSliver;

        await tester.pumpWidget(
          AsyncStateWidgetDefaults(
            initialBuilder: (_, _) => const SizedBox(),
            loadingBuilder: (_, _, isSliver) {
              capturedIsSliver = isSliver;
              return const SizedBox();
            },
            emptyBuilder: (_, _, _) => const SizedBox(),
            errorBuilder: (_, _, _) => const SizedBox(),
            child: wrap(
              AsyncStateConsumer.combine(
                source: (_) => source.watch,
                dataBuilder: (_, _, _) => const SizedBox(),
                isSliver: true,
              ),
            ),
          ),
        );

        expect(capturedIsSliver, isTrue);
      },
    );

    testWidgets('forwards buildWhen and listenWhen independently', (
      tester,
    ) async {
      final TestAsyncSource<String> source = TestAsyncSource(
        const AsyncData('initial'),
      );

      final List<String> builderValues = [];
      final List<String> listenerValues = [];

      await tester.pumpWidget(
        buildConsumer(
          source: (_) => source.watch,
          buildWhen: (_, current) =>
              current is AsyncData<String> && current.data == 'builder-only',
          listenWhen: (_, current) =>
              current is AsyncData<String> && current.data == 'listener-only',
          dataBuilder: (_, state, _) {
            builderValues.add(state.data);
            return Text(state.data);
          },
          onData: (_, state) {
            listenerValues.add(state.data);
          },
        ),
      );

      expect(builderValues, ['initial']);
      expect(listenerValues, isEmpty);

      source.emit(const AsyncData('builder-only'));
      await tester.pump();

      expect(builderValues, ['initial', 'builder-only']);
      expect(listenerValues, isEmpty);

      source.emit(const AsyncData('listener-only'));
      await tester.pump();

      expect(builderValues, ['initial', 'builder-only']);
      expect(listenerValues, ['listener-only']);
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
        return buildConsumer(
          source: (_) => source.watch,
          dataBuilder: (_, state, _) => Text(state.data),
          onData: (_, state) => receivedData.add(state.data),
        );
      }

      await tester.pumpWidget(buildFrame(first));
      expect(find.text('one'), findsOneWidget);

      await tester.pumpWidget(buildFrame(second));
      expect(find.text('two'), findsOneWidget);
      expect(first.hasSubscribers, isFalse);

      first.emit(const AsyncData('three'));
      await tester.pump();
      expect(find.text('two'), findsOneWidget);
      expect(receivedData, isEmpty);

      second.emit(const AsyncData('four'));
      await tester.pump();
      expect(find.text('four'), findsOneWidget);
      expect(receivedData, ['four']);
    });

    // -------------------------------------------------------------------------
    // Diagnostics
    // -------------------------------------------------------------------------

    testWidgets(
      'debugFillProperties exposes all AsyncStateConsumer.combine properties',
      (tester) async {
        final DiagnosticPropertiesBuilder diagnostics =
            DiagnosticPropertiesBuilder();

        final TestAsyncSource<int> source = TestAsyncSource(const AsyncData(1));

        AsyncStateConsumer.combine(
          source: (_) => (value: source.watch),
          initialBuilder: (_) => const SizedBox(),
          loadingBuilder: (_, _) => const SizedBox(),
          emptyBuilder: (_, _) => const SizedBox(),
          errorBuilder: (_, _) => const SizedBox(),
          dataBuilder: (_, _, _) => const SizedBox(),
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
        ).debugFillProperties(diagnostics);

        final List<String> description = diagnostics.properties
            .where((node) => !node.isFiltered(DiagnosticLevel.info))
            .map((node) => node.toString())
            .toList();

        expect(description, contains('has source'));

        expect(description.any((value) => value.contains('buildWhen')), isTrue);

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

        expect(
          description.any((value) => value.contains('initialBuilder')),
          isTrue,
        );

        expect(
          description.any((value) => value.contains('loadingBuilder')),
          isTrue,
        );

        expect(
          description.any((value) => value.contains('emptyBuilder')),
          isTrue,
        );

        expect(
          description.any((value) => value.contains('errorBuilder')),
          isTrue,
        );

        expect(
          description.any((value) => value.contains('dataBuilder')),
          isTrue,
        );

        expect(
          description.any(
            (value) => value.contains('isSliver') && value.contains('true'),
          ),
          isTrue,
        );

        expect(description.any((e) => e.contains('child')), isTrue);

        expect(description.any((value) => value.contains('onInitial')), isTrue);

        expect(description.any((value) => value.contains('onLoading')), isTrue);

        expect(description.any((value) => value.contains('onError')), isTrue);
        expect(description.any((value) => value.contains('onEmpty')), isTrue);

        expect(description.any((value) => value.contains('onData')), isTrue);
      },
    );
  });
}
