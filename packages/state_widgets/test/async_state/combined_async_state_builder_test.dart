import 'package:async_state/async_state.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:state_widgets/state_widgets.dart';

import '../helpers/message_resolvers.dart';
import '../helpers/test_sources.dart';

typedef TwoStates = ({AsyncState<String> first, AsyncState<String> second});
// -----------------------------------------------------------------------------
// Default AsyncStateWidgetDefaults keys.
// -----------------------------------------------------------------------------

const Key _defaultInitialKey = Key('default_initial');

const Key _defaultLoadingKey = Key('default_loading');

const Key _defaultEmptyKey = Key('default_empty');

const Key _defaultErrorKey = Key('default_error');

void main() {
  group('AsyncStateBuilder.combine', () {
    Widget withDefaultBuilders(Widget child) {
      return AsyncStateWidgetDefaults(
        initialBuilder: (_, _) => const SizedBox(key: _defaultInitialKey),
        loadingBuilder: (_, _, _) => const SizedBox(key: _defaultLoadingKey),
        emptyBuilder: (_, _, _) => const SizedBox(key: _defaultEmptyKey),
        errorBuilder: (_, _, _) => const SizedBox(key: _defaultErrorKey),
        child: child,
      );
    }

    Widget buildBuilder<T>({
      required CombinedStateSource<T> source,
      InitialStateBuilder? initialBuilder,
      LoadingStateBuilder? loadingBuilder,
      EmptyStateBuilder? emptyBuilder,
      ErrorStateBuilder? errorBuilder,
      required DataStateBuilder<T> dataBuilder,
      BuildWhen<T>? buildWhen,
      bool isSliver = false,
      bool withDefaults = false,
      Widget? child,
    }) {
      Widget widget = Directionality(
        textDirection: TextDirection.ltr,
        child: AsyncStateBuilder.combine(
          source: source,
          initialBuilder: initialBuilder,
          loadingBuilder: loadingBuilder,
          emptyBuilder: emptyBuilder,
          errorBuilder: errorBuilder,
          dataBuilder: dataBuilder,
          buildWhen: buildWhen,
          isSliver: isSliver,
          child: child,
        ),
      );

      if (withDefaults) {
        widget = withDefaultBuilders(widget);
      }

      return widget;
    }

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
          buildBuilder<TwoStates>(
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

        // The same child widget is passed again, without rebuilding its subtree.
        expect(childBuildCount, 1);
        expect(receivedChildren, hasLength(2));
        expect(
          receivedChildren.every((child) => identical(child, staticChild)),
          isTrue,
        );
      },
    );

    // =========================================================================
    // DATA BUILDING
    // =========================================================================

    testWidgets('renders dataBuilder with the exact combined state', (
      tester,
    ) async {
      final TestAsyncSource<int> source1 = TestAsyncSource(const AsyncData(10));

      final TestAsyncSource<String> source2 = TestAsyncSource(
        const AsyncData('hello'),
      );

      ({AsyncState<int> count, AsyncState<String> name})? capturedState;

      await tester.pumpWidget(
        buildBuilder(
          source: (_) => (count: source1.watch, name: source2.watch),
          dataBuilder: (_, state, _) {
            capturedState = state;

            return Text('${state.count.data}-${state.name.data}');
          },
        ),
      );

      expect(capturedState, isNotNull);
      expect(capturedState!.count, same(source1.state));
      expect(capturedState!.name, same(source2.state));
      expect(find.text('10-hello'), findsOneWidget);
    });

    testWidgets('supports a list as the combined state', (tester) async {
      final TestAsyncSource<String> source1 = TestAsyncSource(
        const AsyncData('one'),
      );

      final TestAsyncSource<String> source2 = TestAsyncSource(
        const AsyncData('two'),
      );

      List<AsyncState<String>>? capturedState;

      await tester.pumpWidget(
        buildBuilder(
          source: (_) => [source1.watch, source2.watch],
          dataBuilder: (_, state, _) {
            capturedState = state;

            return Text('${state[0].data}-${state[1].data}');
          },
        ),
      );

      expect(capturedState, isNotNull);
      expect(capturedState, hasLength(2));
      expect(capturedState![0], same(source1.state));
      expect(capturedState![1], same(source2.state));
      expect(find.text('one-two'), findsOneWidget);
    });

    // =========================================================================
    // STATE BUILDER DISPATCH
    // =========================================================================

    testWidgets(
      'invokes only the corresponding builder and provides a usable context',
      (tester) async {
        final TestAsyncSource<List<String>> source = TestAsyncSource(
          const AsyncData(['data']),
        );
        addTearDown(source.dispose);

        final List<String> renderedStates = [];

        void expectContext(BuildContext context) {
          expect(
            context.findAncestorWidgetOfExactType<TestLocale>()?.locale,
            'en',
          );
        }

        await tester.pumpWidget(
          TestLocale(
            locale: 'en',
            child: buildBuilder(
              source: (_) => source.watch,
              initialBuilder: (context) {
                expectContext(context);
                renderedStates.add('initial');
                return const SizedBox();
              },
              loadingBuilder: (context, details) {
                expectContext(context);
                renderedStates.add(
                  'loading:${details.message}:${details.progress}',
                );
                return const SizedBox();
              },
              emptyBuilder: (context, onReload) {
                expectContext(context);
                renderedStates.add('empty');
                return const SizedBox();
              },
              errorBuilder: (context, details) {
                expectContext(context);
                renderedStates.add('error:${details.message}');
                return const SizedBox();
              },
              dataBuilder: (context, state, child) {
                expectContext(context);
                renderedStates.add('data:${state.data.join()}');
                return const SizedBox();
              },
            ),
          ),
        );

        expect(renderedStates, ['data:data']);

        source.emit(const AsyncInitial());
        await tester.pump();
        expect(renderedStates, ['data:data', 'initial']);

        source.emit(const AsyncLoading('Loading', 0.5));
        await tester.pump();
        expect(renderedStates, ['data:data', 'initial', 'loading:Loading:0.5']);

        source.emit(const AsyncData([]));
        await tester.pump();
        expect(renderedStates, [
          'data:data',
          'initial',
          'loading:Loading:0.5',
          'empty',
        ]);

        source.emit(
          AsyncError(
            StateError('error'),
            StackTrace.current,
            errorInfo: const ErrorInfo(message: 'Error'),
          ),
        );
        await tester.pump();
        expect(renderedStates, [
          'data:data',
          'initial',
          'loading:Loading:0.5',
          'empty',
          'error:Error',
        ]);

        source.emit(const AsyncData(['updated']));
        await tester.pump();
        expect(renderedStates, [
          'data:data',
          'initial',
          'loading:Loading:0.5',
          'empty',
          'error:Error',
          'data:updated',
        ]);
      },
    );
    // =========================================================================
    // BUILDER PARAMETERS
    // =========================================================================

    testWidgets(
      'errorBuilder receives error details retry callback unchanged',
      (tester) async {
        final TestAsyncSource<String> source = TestAsyncSource(
          const AsyncData('data'),
        );

        final StateError expectedError = StateError('original error');

        final StackTrace expectedStackTrace = StackTrace.current;

        const ErrorInfo expectedErrorInfo = ErrorInfo(
          message: 'Mapped error',
          code: 'mapped_error',
        );

        int retryCalls = 0;

        ErrorInfo? capturedErrorInfo;
        Object? capturedError;
        StackTrace? capturedStackTrace;
        VoidCallback? capturedOnRetry;
        String? captureErrorMessage;
        String? capturedErrorCode;

        await tester.pumpWidget(
          buildBuilder(
            source: (_) => source.watch,
            errorBuilder: (_, details) {
              capturedErrorInfo = details.errorInfo;
              capturedError = details.error;
              capturedStackTrace = details.stackTrace;
              capturedOnRetry = details.onRetry;
              captureErrorMessage = details.message;
              capturedErrorCode = details.code;
              return const SizedBox();
            },
            dataBuilder: (_, _, _) => const SizedBox(),
          ),
        );

        source.emit(
          AsyncError(
            expectedError,
            expectedStackTrace,
            errorInfo: expectedErrorInfo,
            onRetry: () {
              retryCalls++;
            },
          ),
        );

        await tester.pump();

        expect(capturedErrorInfo, same(expectedErrorInfo));
        expect(capturedError, same(expectedError));
        expect(capturedStackTrace, same(expectedStackTrace));
        expect(capturedOnRetry, isNotNull);
        expect(captureErrorMessage, expectedErrorInfo.message);
        expect(capturedErrorCode, expectedErrorInfo.code);

        capturedOnRetry!();

        expect(retryCalls, 1);
      },
    );

    testWidgets('loadingBuilder receives message and progress unchanged', (
      tester,
    ) async {
      final TestAsyncSource<String> source = TestAsyncSource(
        const AsyncData('data'),
      );

      String? capturedMessage;
      double? capturedProgress;

      await tester.pumpWidget(
        buildBuilder(
          source: (_) => source.watch,
          loadingBuilder: (_, details) {
            capturedMessage = details.message;
            capturedProgress = details.progress;

            return const SizedBox();
          },
          dataBuilder: (_, _, _) => const SizedBox(),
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
    });

    testWidgets('builds emptyBuilder when a source gets empty data', (
      tester,
    ) async {
      final TestAsyncSource<List<String>> source = TestAsyncSource(
        const AsyncData(['data']),
      );

      int emptyBuilderCalls = 0;

      await tester.pumpWidget(
        buildBuilder(
          source: (_) => source.watch,
          emptyBuilder: (_, _) {
            emptyBuilderCalls++;

            return const SizedBox();
          },
          dataBuilder: (_, _, _) => const SizedBox(),
        ),
      );

      expect(emptyBuilderCalls, 0);

      source.emit(const AsyncData([]));

      await tester.pump();

      expect(emptyBuilderCalls, 1);
    });

    // =========================================================================
    // DEFAULT WIDGET FALLBACKS
    // =========================================================================

    testWidgets('uses default initial widget from AsyncStateWidgetDefaults', (
      tester,
    ) async {
      final TestAsyncSource<String> source = TestAsyncSource(
        const AsyncInitial(),
      );

      await tester.pumpWidget(
        buildBuilder(
          source: (_) => source.watch,
          dataBuilder: (_, _, _) => const SizedBox(),
          withDefaults: true,
        ),
      );

      expect(find.byKey(_defaultInitialKey), findsOneWidget);
    });

    testWidgets('uses default loading widget from AsyncStateWidgetDefaults', (
      tester,
    ) async {
      final TestAsyncSource<String> source = TestAsyncSource(
        const AsyncLoading('loading'),
      );

      await tester.pumpWidget(
        buildBuilder(
          source: (_) => source.watch,
          dataBuilder: (_, _, _) => const SizedBox(),
          withDefaults: true,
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
        buildBuilder(
          source: (_) => source.watch,
          dataBuilder: (_, _, _) => const SizedBox(),
          withDefaults: true,
        ),
      );

      expect(find.byKey(_defaultEmptyKey), findsOneWidget);
    });

    testWidgets('uses default error widget from AsyncStateWidgetDefaults', (
      tester,
    ) async {
      final TestAsyncSource<String> source = TestAsyncSource(
        AsyncError(StateError('error'), StackTrace.current),
      );

      await tester.pumpWidget(
        buildBuilder(
          source: (_) => source.watch,
          dataBuilder: (_, _, _) => const SizedBox(),
          withDefaults: true,
        ),
      );

      expect(find.byKey(_defaultErrorKey), findsOneWidget);
    });

    testWidgets(
      'uses explicit state builders instead of AsyncStateWidgetDefaults',
      (tester) async {
        final TestAsyncSource<List<String>> source = TestAsyncSource();

        final List<String> renderedStates = [];

        await tester.pumpWidget(
          buildBuilder(
            source: (_) => source.watch,
            initialBuilder: (_) {
              renderedStates.add('initial');
              return const SizedBox(key: Key('custom_initial'));
            },
            loadingBuilder: (_, _) {
              renderedStates.add('loading');
              return const SizedBox(key: Key('custom_loading'));
            },
            emptyBuilder: (_, _) {
              renderedStates.add('empty');
              return const SizedBox(key: Key('custom_empty'));
            },
            errorBuilder: (_, _) {
              renderedStates.add('error');
              return const SizedBox(key: Key('custom_error'));
            },
            dataBuilder: (_, _, _) {
              renderedStates.add('data');
              return const SizedBox(key: Key('custom_data'));
            },
            withDefaults: true,
          ),
        );

        expect(renderedStates.last, 'initial');
        expect(find.byKey(const Key('custom_initial')), findsOneWidget);
        expect(find.byKey(_defaultInitialKey), findsNothing);
        source.emit(const AsyncLoading('loading'));

        await tester.pump();

        expect(renderedStates.last, 'loading');
        expect(find.byKey(const Key('custom_loading')), findsOneWidget);
        expect(find.byKey(_defaultLoadingKey), findsNothing);
        source.emit(const AsyncData([]));

        await tester.pump();

        expect(renderedStates.last, 'empty');
        expect(find.byKey(const Key('custom_empty')), findsOneWidget);
        expect(find.byKey(_defaultEmptyKey), findsNothing);
        source.emit(AsyncError(StateError('error'), StackTrace.current));

        await tester.pump();

        expect(renderedStates.last, 'error');
        expect(find.byKey(const Key('custom_error')), findsOneWidget);
        expect(find.byKey(_defaultErrorKey), findsNothing);
        source.emit(const AsyncData(['data']));

        await tester.pump();

        expect(renderedStates.last, 'data');
        expect(find.byKey(const Key('custom_data')), findsOneWidget);
      },
    );

    testWidgets('default AsyncStateWidgetDefaults builders receive isSliver', (
      tester,
    ) async {
      final TestAsyncSource<String> source = TestAsyncSource(
        const AsyncLoading('loading'),
      );
      bool? capturedIsSliver;

      await tester.pumpWidget(
        AsyncStateWidgetDefaults(
          initialBuilder: testDefaultInitialBuilder,
          loadingBuilder: (_, _, isSliver) {
            capturedIsSliver = isSliver;
            return const SizedBox();
          },
          emptyBuilder: testDefaultEmptyBuilder,
          errorBuilder: testDefaultErrorBuilder,
          child: Directionality(
            textDirection: TextDirection.ltr,
            child: AsyncStateBuilder.combine(
              source: (_) => source.watch,
              isSliver: true,
              dataBuilder: (_, _, _) => const SizedBox(),
            ),
          ),
        ),
      );

      expect(capturedIsSliver, isTrue);
    });

    testWidgets(
      'updates the localized message when locale changes without a state change',
      (tester) async {
        final TestAsyncSource<String> source = TestAsyncSource(
          const AsyncLoading('profile.loading'),
        );
        addTearDown(source.dispose);

        final AsyncState<String> originalState = source.state;
        String locale = 'en';
        late StateSetter changeLocale;
        final List<String?> renderedMessages = [];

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
                    child: AsyncStateBuilder.combine(
                      source: (_) => source.watch,
                      loadingBuilder: (context, details) {
                        renderedMessages.add(details.message);
                        return Text(details.message ?? '');
                      },
                      dataBuilder: (_, _, _) => const SizedBox(),
                    ),
                  ),
                );
              },
            ),
          ),
        );

        expect(find.text('en:profile.loading'), findsOneWidget);
        expect(renderedMessages, ['en:profile.loading']);

        changeLocale(() {
          locale = 'fr';
        });
        await tester.pump();

        expect(find.text('en:profile.loading'), findsNothing);
        expect(find.text('fr:profile.loading'), findsOneWidget);
        expect(renderedMessages, ['en:profile.loading', 'fr:profile.loading']);

        // A locale change updates the presentation, not the source state.
        expect(identical(source.state, originalState), isTrue);
      },
    );

    testWidgets('buildWhen filters builder updates', (tester) async {
      final TestAsyncSource<String> source = TestAsyncSource(
        const AsyncData('initial'),
      );

      final List<String> renderedValues = [];

      await tester.pumpWidget(
        buildBuilder(
          source: (_) => source.watch,
          buildWhen: (_, current) =>
              current is AsyncData<String> && current.data == 'accepted',
          dataBuilder: (_, state, _) {
            renderedValues.add(state.data);
            return Text(state.data);
          },
        ),
      );

      expect(renderedValues, ['initial']);
      expect(find.text('initial'), findsOneWidget);

      source.emit(const AsyncData('ignored'));
      await tester.pump();

      expect(renderedValues, ['initial']);
      expect(find.text('initial'), findsOneWidget);

      source.emit(const AsyncData('accepted'));
      await tester.pump();

      expect(renderedValues, ['initial', 'accepted']);
      expect(find.text('accepted'), findsOneWidget);
    });

    // =========================================================================
    // SOURCE CHANGES
    // =========================================================================

    testWidgets('switches to new sources when the source callback changes', (
      tester,
    ) async {
      final TestAsyncSource<String> first = TestAsyncSource(
        const AsyncData('one'),
      );
      final TestAsyncSource<String> second = TestAsyncSource(
        const AsyncData('two'),
      );

      Widget buildFrame(TestAsyncSource<String> source) {
        return buildBuilder(
          source: (_) => source.watch,
          dataBuilder: (_, state, _) => Text(state.data),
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

      second.emit(const AsyncData('four'));
      await tester.pump();
      expect(find.text('four'), findsOneWidget);
    });

    // =========================================================================
    // DIAGNOSTICS
    // =========================================================================

    testWidgets(
      'debugFillProperties exposes the AsyncStateBuilder.combine properties',
      (tester) async {
        final DiagnosticPropertiesBuilder diagnostics =
            DiagnosticPropertiesBuilder();

        final TestAsyncSource<int> source = TestAsyncSource(const AsyncData(1));

        AsyncStateBuilder.combine(
          source: (_) => (value: source.watch),
          initialBuilder: (_) => const SizedBox(),
          loadingBuilder: (_, _) => const SizedBox(),
          emptyBuilder: (_, _) => const SizedBox(),
          errorBuilder: (_, _) => const SizedBox(),
          dataBuilder: (_, _, _) => const SizedBox(),
          isSliver: true,
          child: const SizedBox(),
          buildWhen: (_, _) => true,
        ).debugFillProperties(diagnostics);

        final List<String> description = diagnostics.properties
            .where((node) => !node.isFiltered(DiagnosticLevel.info))
            .map((node) => node.toString())
            .toList();

        expect(description, contains('has source'));

        expect(description.any((value) => value.contains('buildWhen')), isTrue);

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
      },
    );
  });
}
