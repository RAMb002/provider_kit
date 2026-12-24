import 'package:async_state/async_state.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:state_widgets/state_widgets.dart';

import '../helpers/message_resolvers.dart';
import '../helpers/test_sources.dart';

// -----------------------------------------------------------------------------
// Helper to provide default AsyncStateWidgetDefaults keys once.
// -----------------------------------------------------------------------------
const Key _defaultInitialKey = Key('default_initial');
const Key _defaultLoadingKey = Key('default_loading');
const Key _defaultEmptyKey = Key('default_empty');
const Key _defaultErrorKey = Key('default_error');

Widget _withDefaults(Widget child) {
  return AsyncStateWidgetDefaults(
    initialBuilder: (_, _) => const SizedBox(key: _defaultInitialKey),
    loadingBuilder: (_, _, _) => const SizedBox(key: _defaultLoadingKey),
    emptyBuilder: (_, _, _) => const SizedBox(key: _defaultEmptyKey),
    errorBuilder: (_, _, _) => const SizedBox(key: _defaultErrorKey),
    child: child,
  );
}

void main() {
  group('AsyncStateBuilder', () {
    // -----------------------------------------------------------------------
    // 1. Basic Rendering & Builder Calls
    // -----------------------------------------------------------------------

    // Pumps an AsyncStateBuilder with optional local builders and defaults.
    Widget buildBuilder({
      required TestAsyncSource<String> source,
      InitialStateBuilder? initialBuilder,
      LoadingStateBuilder? loadingBuilder,
      EmptyStateBuilder? emptyBuilder,
      ErrorStateBuilder? errorBuilder,
      required DataStateBuilder<String> dataBuilder,
      BuildWhen<AsyncState<String>>? buildWhen,
      bool isSliver = false,
      bool withDefaults = false,
      Widget? child,
    }) {
      final AsyncStateBuilder<String> builder = AsyncStateBuilder(
        source: (_) => source,
        initialBuilder: initialBuilder,
        loadingBuilder: loadingBuilder,
        emptyBuilder: emptyBuilder,
        errorBuilder: errorBuilder,
        dataBuilder: dataBuilder,
        buildWhen: buildWhen,
        isSliver: isSliver,
        child: child,
      );

      Widget widget = Directionality(
        textDirection: TextDirection.ltr,
        child: builder,
      );

      if (withDefaults) {
        widget = _withDefaults(widget);
      }
      return widget;
    }

    // ----------------------------------------------------------------
    // 1.1 DataBuilder (required)
    // ----------------------------------------------------------------
    testWidgets('dataBuilder is required and called for AsyncData', (
      tester,
    ) async {
      final TestAsyncSource<String> source = TestAsyncSource(
        const AsyncData('Hello'),
      );
      String? capturedData;

      await tester.pumpWidget(
        buildBuilder(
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
          buildBuilder(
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

        // Changing the data rebuilds the data builder.
        source.emit(const AsyncData('second'));
        await tester.pump();

        expect(find.text('first'), findsNothing);
        expect(find.text('second'), findsOneWidget);

        // The original child is reused and its Builder doesn't rebuild.
        expect(dataBuilderCallCount, 2);
        expect(childBuildCount, 1);
        expect(receivedChildren, hasLength(2));
        expect(
          receivedChildren.every((child) => identical(child, staticChild)),
          isTrue,
        );
      },
    );

    // ----------------------------------------------------------------
    // 1.2 InitialBuilder
    // ----------------------------------------------------------------
    testWidgets('calls initialBuilder when state is AsyncInitial', (
      tester,
    ) async {
      final TestAsyncSource<String> source = TestAsyncSource(
        const AsyncInitial(),
      );
      bool initialBuilt = false;

      await tester.pumpWidget(
        buildBuilder(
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

    // ----------------------------------------------------------------
    // 1.3 LoadingBuilder
    // ----------------------------------------------------------------
    testWidgets('calls loadingBuilder with correct parameters', (tester) async {
      final TestAsyncSource<String> source = TestAsyncSource(
        const AsyncLoading('Loading', 0.7),
      );
      String? capturedMessage;
      double? capturedProgress;

      await tester.pumpWidget(
        buildBuilder(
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

    // ----------------------------------------------------------------
    // 1.4 EmptyBuilder
    // ----------------------------------------------------------------
    testWidgets('calls emptyBuilder for empty data', (tester) async {
      final TestAsyncSource<List<String>> source = TestAsyncSource(
        const AsyncData([]),
      );
      int emptyBuilderCalls = 0;
      int dataBuilderCalls = 0;

      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: AsyncStateBuilder<List<String>>(
            source: (_) => source,
            emptyBuilder: (_, _) {
              emptyBuilderCalls++;
              return const SizedBox();
            },
            dataBuilder: (_, _, _) {
              dataBuilderCalls++;
              return const SizedBox();
            },
          ),
        ),
      );

      expect(emptyBuilderCalls, 1);
      expect(dataBuilderCalls, 0);
    });

    // ----------------------------------------------------------------
    // 1.5 ErrorBuilder
    // ----------------------------------------------------------------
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
        buildBuilder(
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
    // 2. Fallback to AsyncStateWidgetDefaults when local builder is null
    // -----------------------------------------------------------------------
    testWidgets('uses default initial widget from AsyncStateWidgetDefaults', (
      tester,
    ) async {
      final TestAsyncSource<String> source = TestAsyncSource(
        const AsyncInitial(),
      );

      await tester.pumpWidget(
        buildBuilder(
          source: source,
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
        const AsyncLoading(),
      );

      await tester.pumpWidget(
        buildBuilder(
          source: source,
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
        _withDefaults(
          Directionality(
            textDirection: TextDirection.ltr,
            child: AsyncStateBuilder<List<String>>(
              source: (_) => source,
              dataBuilder: (_, _, _) => const SizedBox(),
            ),
          ),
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
        buildBuilder(
          source: source,
          dataBuilder: (_, _, _) => const SizedBox(),
          withDefaults: true,
        ),
      );

      expect(find.byKey(_defaultErrorKey), findsOneWidget);
    });

    testWidgets('shows the built-in widgets for a state without a builder or a '
        'default', (tester) async {
      final TestAsyncSource<String> source = TestAsyncSource();

      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: AsyncStateBuilder<String>(
            source: (_) => source,
            dataBuilder: (_, _, _) => const Text('data'),
          ),
        ),
      );

      expect(tester.takeException(), isNull);

      final SizedBox box = tester.widget(find.byType(SizedBox));
      expect(box.width, 0);
      expect(box.height, 0);

      source.emit(const AsyncLoading());
      await tester.pump();
      expect(find.byType(CircularProgressIndicator), findsOneWidget);

      source.emit(AsyncError(StateError('error'), StackTrace.empty));
      await tester.pump();
      expect(find.text('Bad state: error'), findsOneWidget);

      source.emit(const AsyncData('done'));
      await tester.pump();
      expect(find.text('done'), findsNothing);
      expect(find.text('data'), findsOneWidget);
    });

    testWidgets('shows the built-in slivers for a state without a builder or a '
        'default', (tester) async {
      final TestAsyncSource<String> source = TestAsyncSource();

      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: CustomScrollView(
            slivers: [
              AsyncStateBuilder<String>(
                source: (_) => source,
                isSliver: true,
                dataBuilder: (_, data, _) =>
                    SliverToBoxAdapter(child: Text(data)),
              ),
            ],
          ),
        ),
      );

      expect(tester.takeException(), isNull);

      // A sliver without extent counts as offstage.
      final Finder emptySliver = find.byType(
        SliverToBoxAdapter,
        skipOffstage: false,
      );
      expect(emptySliver, findsOneWidget);
      expect(tester.widget<SliverToBoxAdapter>(emptySliver).child, isNull);

      source.emit(const AsyncLoading());
      await tester.pump();
      expect(
        find.descendant(
          of: find.byType(SliverFillRemaining),
          matching: find.byType(CircularProgressIndicator),
        ),
        findsOneWidget,
      );

      source.emit(const AsyncData('done'));
      await tester.pump();
      expect(find.text('done'), findsOneWidget);
    });

    testWidgets(
      'updates the localized message when locale changes without a state change',
      (tester) async {
        final TestAsyncSource<String> source = TestAsyncSource(
          const AsyncLoading('profile.loading'),
        );
        addTearDown(source.dispose);

        String locale = 'en';
        late StateSetter changeLocale;
        int loadingBuilderCallCount = 0;

        final AsyncState<String> originalState = source.state;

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
                    child: AsyncStateBuilder<String>(
                      source: (_) => source,
                      loadingBuilder: (context, details) {
                        loadingBuilderCallCount++;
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
        final int callsBeforeLocaleChange = loadingBuilderCallCount;

        // Change the inherited locale without emitting a new state.
        changeLocale(() {
          locale = 'fr';
        });
        await tester.pump();

        expect(find.text('en:profile.loading'), findsNothing);
        expect(find.text('fr:profile.loading'), findsOneWidget);

        // The builder must react to the inherited locale change.
        expect(loadingBuilderCallCount, greaterThan(callsBeforeLocaleChange));

        // No state transition occurred.
        expect(identical(source.state, originalState), isTrue);
      },
    );

    testWidgets(
      'calls only the matching state builder and provides a usable context',
      (tester) async {
        final TestAsyncSource<List<String>> source = TestAsyncSource();

        final List<String> calledBuilders = [];

        void expectContext(BuildContext context) {
          expect(
            context.findAncestorWidgetOfExactType<TestLocale>()?.locale,
            'en',
          );
        }

        await tester.pumpWidget(
          Directionality(
            textDirection: TextDirection.ltr,
            child: TestLocale(
              locale: 'en',
              child: AsyncStateBuilder<List<String>>(
                source: (_) => source,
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
                dataBuilder: (context, data, child) {
                  expectContext(context);
                  calledBuilders.add('data');
                  return Text(data.join());
                },
              ),
            ),
          ),
        );

        expect(calledBuilders, ['initial']);

        source.emit(const AsyncLoading('loading'));
        await tester.pump();
        expect(calledBuilders, ['initial', 'loading']);

        source.emit(const AsyncData([]));
        await tester.pump();
        expect(calledBuilders, ['initial', 'loading', 'empty']);

        source.emit(
          AsyncError(StateError('Something went wrong'), StackTrace.current),
        );
        await tester.pump();
        expect(calledBuilders, ['initial', 'loading', 'empty', 'error']);

        source.emit(const AsyncData(['loaded']));
        await tester.pump();
        expect(calledBuilders, [
          'initial',
          'loading',
          'empty',
          'error',
          'data',
        ]);

        expect(find.text('loaded'), findsOneWidget);
      },
    );
    // -----------------------------------------------------------------------
    // 3. onRetry resolution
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
            child: AsyncStateBuilder<String>(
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
        int retryCalls = 0;

        VoidCallback? capturedOnRetry;
        void explicitOnRetry() {
          retryCalls++;
        }

        // Emit a new AsyncError with explicit onRetry
        source.emit(
          AsyncError(
            Exception('Error'),
            StackTrace.current,
            onRetry: explicitOnRetry,
          ),
        );

        await tester.pumpWidget(
          Directionality(
            textDirection: TextDirection.ltr,
            child: AsyncStateBuilder<String>(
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
        capturedOnRetry!();

        expect(retryCalls, 1);
        expect(source.refreshCount, 0);
        expect(source.rebuildCount, 0);
      },
    );

    testWidgets(
      'errorBuilder receives null onRetry when the source can\'t reload',
      (tester) async {
        final TestAsyncSource<String> source = TestAsyncSource(
          AsyncError(Exception('Error'), StackTrace.current),
        );

        VoidCallback? capturedOnRetry;

        await tester.pumpWidget(
          Directionality(
            textDirection: TextDirection.ltr,
            child: AsyncStateBuilder<String>(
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

    testWidgets('invokes explicit AsyncError onRetry callback', (tester) async {
      final ReloadableAsyncSource<String> source = ReloadableAsyncSource();

      int retryCalls = 0;

      source.emit(
        AsyncError(
          StateError('Error'),
          StackTrace.current,
          onRetry: () => retryCalls++,
        ),
      );

      VoidCallback? capturedOnRetry;

      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: AsyncStateBuilder<String>(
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

      expect(retryCalls, 1);
      expect(source.refreshCount, 0);
      expect(source.rebuildCount, 0);
    });

    // -----------------------------------------------------------------------
    // 4. buildWhen filtering
    // -----------------------------------------------------------------------
    testWidgets('buildWhen controls whether builder is called', (tester) async {
      final TestAsyncSource<String> source = TestAsyncSource(
        const AsyncData('initial'),
      );
      int buildCount = 0;

      await tester.pumpWidget(
        buildBuilder(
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
          buildBuilder(
            withDefaults: true,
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

        source.emit(AsyncError(StateError('error'), StackTrace.current));
        await tester.pump();

        expect(previousList.length, 3);
        expect(previousList[2], const AsyncData('data'));
        expect(currentList[2], isA<AsyncError<String>>());
      },
    );

    // -----------------------------------------------------------------------
    // 5. isSliver flag propagation
    // -----------------------------------------------------------------------

    testWidgets(
      'default widgets from AsyncStateWidgetDefaults receive isSliver',
      (tester) async {
        final TestAsyncSource<String> source = TestAsyncSource(
          const AsyncLoading(),
        );
        bool? isSliverPassed;

        // Override source's loading builder to capture isSliver.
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
              child: AsyncStateBuilder<String>(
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

    // -----------------------------------------------------------------------
    // 6. Source
    // -----------------------------------------------------------------------
    testWidgets('builds from the given source', (tester) async {
      final TestAsyncSource<String> source = TestAsyncSource(
        const AsyncData('explicit'),
      );
      String? capturedData;

      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: AsyncStateBuilder<String>(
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

    // -----------------------------------------------------------------------
    // 7. Source change at runtime
    // -----------------------------------------------------------------------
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

      Widget buildFrame(TestAsyncSource<String> source) {
        return Directionality(
          textDirection: TextDirection.ltr,
          child: AsyncStateBuilder<String>(
            source: (_) => source,
            dataBuilder: (_, data, _) {
              capturedData = data;
              return const SizedBox();
            },
          ),
        );
      }

      await tester.pumpWidget(buildFrame(source1));
      expect(capturedData, 'one');

      await tester.pumpWidget(buildFrame(source2));
      expect(capturedData, 'two');

      source1.emit(const AsyncData('three'));
      await tester.pump();
      expect(capturedData, 'two'); // unchanged
    });

    // -----------------------------------------------------------------------
    // 8. Cleanup (listener removal)
    // -----------------------------------------------------------------------
    testWidgets('unsubscribes when the widget is removed', (tester) async {
      final TestAsyncSource<String> source = TestAsyncSource(
        const AsyncData('data'),
      );

      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: AsyncStateBuilder<String>(
            source: (_) => source,
            dataBuilder: (_, _, _) => const SizedBox(),
          ),
        ),
      );

      expect(source.hasSubscribers, isTrue);

      await tester.pumpWidget(const SizedBox());

      expect(source.hasSubscribers, isFalse);
    });

    // -----------------------------------------------------------------------
    // 9. Diagnostics
    // -----------------------------------------------------------------------
    testWidgets('debugFillProperties includes all relevant properties', (
      tester,
    ) async {
      final DiagnosticPropertiesBuilder builder = DiagnosticPropertiesBuilder();
      final TestAsyncSource<String> source = TestAsyncSource();

      AsyncStateBuilder<String>(
        source: (_) => source,
        dataBuilder: (_, _, _) => const SizedBox(),
        initialBuilder: (_) => const SizedBox(),
        loadingBuilder: (_, _) => const SizedBox(),
        emptyBuilder: (_, _) => const SizedBox(),
        errorBuilder: (_, _) => const SizedBox(),
        buildWhen: (_, _) => true,
        isSliver: true,
        child: const SizedBox(),
      ).debugFillProperties(builder);

      final List<String> description = builder.properties
          .where((node) => !node.isFiltered(DiagnosticLevel.info))
          .map((node) => node.toString())
          .toList();

      expect(description, contains('has source'));
      expect(description.any((e) => e.contains('buildWhen')), isTrue);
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
    });
  });
}
