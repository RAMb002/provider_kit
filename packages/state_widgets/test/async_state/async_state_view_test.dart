import 'package:async_state/async_state.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:state_widgets/state_widgets.dart';

import '../helpers/test_sources.dart';

Widget _host(Widget child) {
  return Directionality(textDirection: TextDirection.ltr, child: child);
}

Widget _view(AsyncState<List<String>> state, {Widget? child}) {
  return _host(
    AsyncStateView<List<String>>(
      state: state,
      initialBuilder: (_) => const Text('initial'),
      loadingBuilder: (_, details) => Text('loading:${details.message}'),
      errorBuilder: (_, details) => Text('error:${details.message}'),
      emptyBuilder: (_, _) => const Text('empty'),
      dataBuilder: (_, data, child) =>
          Column(children: [Text('data:${data.join()}'), ?child]),
      child: child,
    ),
  );
}

void main() {
  group('AsyncStateView', () {
    testWidgets('builds each state with its builder', (tester) async {
      await tester.pumpWidget(_view(const AsyncInitial()));
      expect(find.text('initial'), findsOneWidget);

      await tester.pumpWidget(_view(const AsyncLoading('Loading')));
      expect(find.text('loading:Loading'), findsOneWidget);

      await tester.pumpWidget(
        _view(
          AsyncError(
            StateError('failed'),
            StackTrace.empty,
            errorInfo: const ErrorInfo(message: 'Failed'),
          ),
        ),
      );
      expect(find.text('error:Failed'), findsOneWidget);

      await tester.pumpWidget(_view(const AsyncData([])));
      expect(find.text('empty'), findsOneWidget);

      await tester.pumpWidget(_view(const AsyncData(['a', 'b'])));
      expect(find.text('data:ab'), findsOneWidget);
    });

    testWidgets('passes its child to dataBuilder', (tester) async {
      await tester.pumpWidget(
        _view(const AsyncData(['a']), child: const Text('child')),
      );

      expect(find.text('data:a'), findsOneWidget);
      expect(find.text('child'), findsOneWidget);
    });

    testWidgets('falls back to AsyncStateWidgetDefaults', (tester) async {
      Widget build(AsyncState<List<String>> state) {
        return _host(
          AsyncStateWidgetDefaults(
            initialBuilder: (_, _) => const Text('default initial'),
            loadingBuilder: (_, _, _) => const Text('default loading'),
            errorBuilder: (_, _, _) => const Text('default error'),
            emptyBuilder: (_, _, _) => const Text('default empty'),
            child: AsyncStateView<List<String>>(
              state: state,
              dataBuilder: (_, _, _) => const Text('data'),
            ),
          ),
        );
      }

      await tester.pumpWidget(build(const AsyncInitial()));
      expect(find.text('default initial'), findsOneWidget);

      await tester.pumpWidget(build(const AsyncLoading()));
      expect(find.text('default loading'), findsOneWidget);

      await tester.pumpWidget(
        build(AsyncError(StateError('failed'), StackTrace.empty)),
      );
      expect(find.text('default error'), findsOneWidget);

      await tester.pumpWidget(build(const AsyncData([])));
      expect(find.text('default empty'), findsOneWidget);
    });

    testWidgets('builds slivers when isSliver is true', (tester) async {
      bool? defaultIsSliver;

      await tester.pumpWidget(
        _host(
          AsyncStateWidgetDefaults(
            loadingBuilder: (_, _, isSliver) {
              defaultIsSliver = isSliver;
              return const SliverToBoxAdapter(child: Text('loading'));
            },
            child: CustomScrollView(
              slivers: [
                AsyncStateView<String>(
                  state: const AsyncLoading(),
                  isSliver: true,
                  dataBuilder: (_, data, _) =>
                      SliverToBoxAdapter(child: Text(data)),
                ),
              ],
            ),
          ),
        ),
      );

      expect(tester.takeException(), isNull);
      expect(defaultIsSliver, isTrue);
      expect(find.text('loading'), findsOneWidget);
    });

    group('operations', () {
      testWidgets('are rebuilt by the reload callback of empty data', (
        tester,
      ) async {
        final ReloadableAsyncSource<List<String>> operations =
            ReloadableAsyncSource();
        VoidCallback? captured;

        await tester.pumpWidget(
          _host(
            AsyncStateView<List<String>>(
              state: const AsyncData([]),
              operations: operations,
              emptyBuilder: (_, onReload) {
                captured = onReload;
                return const SizedBox();
              },
              dataBuilder: (_, _, _) => const SizedBox(),
            ),
          ),
        );

        captured!();

        expect(operations.rebuildCount, 1);
        expect(operations.refreshCount, 0);
      });

      testWidgets('give empty data no reload callback without them', (
        tester,
      ) async {
        bool isCaptured = false;
        VoidCallback? captured;

        await tester.pumpWidget(
          _host(
            AsyncStateView<List<String>>(
              state: const AsyncData([]),
              emptyBuilder: (_, onReload) {
                isCaptured = true;
                captured = onReload;
                return const SizedBox();
              },
              dataBuilder: (_, _, _) => const SizedBox(),
            ),
          ),
        );

        expect(isCaptured, isTrue);
        expect(captured, isNull);
      });

      testWidgets('retry an error without its own onRetry', (tester) async {
        final ReloadableAsyncSource<List<String>> operations =
            ReloadableAsyncSource();
        ErrorStateDetails? captured;

        await tester.pumpWidget(
          _host(
            AsyncStateView<List<String>>(
              state: AsyncError(StateError('failed'), StackTrace.empty),
              operations: operations,
              errorBuilder: (_, details) {
                captured = details;
                return const SizedBox();
              },
              dataBuilder: (_, _, _) => const SizedBox(),
            ),
          ),
        );

        captured!.onRetry!();

        expect(operations.refreshCount, 1);
        expect(operations.rebuildCount, 0);
      });

      testWidgets('give way to the onRetry of the error', (tester) async {
        final ReloadableAsyncSource<List<String>> operations =
            ReloadableAsyncSource();
        int retryCount = 0;
        ErrorStateDetails? captured;

        await tester.pumpWidget(
          _host(
            AsyncStateView<List<String>>(
              state: AsyncError(
                StateError('failed'),
                StackTrace.empty,
                onRetry: () => retryCount++,
              ),
              operations: operations,
              errorBuilder: (_, details) {
                captured = details;
                return const SizedBox();
              },
              dataBuilder: (_, _, _) => const SizedBox(),
            ),
          ),
        );

        captured!.onRetry!();

        expect(retryCount, 1);
        expect(operations.refreshCount, 0);
        expect(operations.rebuildCount, 0);
      });
    });

    test('asserts when emptyBuilder is given with handleEmpty false', () {
      expect(
        () => AsyncStateView<List<String>>(
          state: const AsyncData([]),
          handleEmpty: false,
          emptyBuilder: (_, _) => const SizedBox(),
          dataBuilder: (_, _, _) => const SizedBox(),
        ),
        throwsA(
          isA<AssertionError>().having(
            (error) => error.message,
            'message',
            'emptyBuilder is never used when handleEmpty is false.',
          ),
        ),
      );
    });

    test('debugFillProperties describes every property', () {
      final DiagnosticPropertiesBuilder builder = DiagnosticPropertiesBuilder();

      AsyncStateView<List<String>>(
        state: const AsyncData(['a']),
        initialBuilder: (_) => const SizedBox(),
        loadingBuilder: (_, _) => const SizedBox(),
        errorBuilder: (_, _) => const SizedBox(),
        emptyBuilder: (_, _) => const SizedBox(),
        operations: _NamedOperations(),
        emptyWhen: (_) => false,
        dataBuilder: (_, _, _) => const SizedBox(),
        isSliver: true,
        child: const SizedBox(),
      ).debugFillProperties(builder);

      final List<String> description = builder.properties
          .where((node) => !node.isFiltered(DiagnosticLevel.info))
          .map((node) => node.toString())
          .toList();

      expect(description, [
        'state: AsyncData { data: [a] }',
        'has dataBuilder',
        'has initialBuilder',
        'has loadingBuilder',
        'has errorBuilder',
        'has emptyBuilder',
        'operations: operations',
        'has emptyWhen',
        'isSliver: true',
        'child: SizedBox',
      ]);
    });

    test('debugFillProperties hides default values', () {
      final DiagnosticPropertiesBuilder builder = DiagnosticPropertiesBuilder();

      AsyncStateView<List<String>>(
        state: const AsyncInitial(),
        handleEmpty: false,
        dataBuilder: (_, _, _) => const SizedBox(),
      ).debugFillProperties(builder);

      final List<String> description = builder.properties
          .where((node) => !node.isFiltered(DiagnosticLevel.info))
          .map((node) => node.toString())
          .toList();

      expect(description, [
        startsWith('state: '),
        'has dataBuilder',
        'handleEmpty: false',
      ]);
    });
  });
}

/// Operations that describe themselves by name, for diagnostics.
class _NamedOperations implements AsyncOperations {
  @override
  Future<void> refresh() async {}

  @override
  Future<void> rebuild() async {}

  @override
  Future<void> invalidate() async {}

  @override
  void startBuild() {}

  @override
  void stopBuild() {}

  @override
  String toString() => 'operations';
}
