import 'package:async_state/async_state.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:state_widgets/state_widgets.dart';

import '../helpers/source_scope.dart';
import '../helpers/test_sources.dart';

typedef _Items = List<int>;

/// What the widget under test reports: the data it builds, the data it
/// hears, and the reload and retry callbacks it receives.
final class _Report {
  final List<_Items> built = [];
  final List<_Items> heard = [];
  VoidCallback? onReload;
  VoidCallback? onRetry;
}

typedef _WidgetFactory = Widget Function(
  Key key,
  StateSourceResolver<AsyncState<_Items>> source,
  _Report report,
);

final List<({String name, _WidgetFactory build})> _widgets = [
  (
    name: 'AsyncStateBuilder',
    build: (key, source, report) => AsyncStateBuilder(
      key: key,
      source: source,
      emptyBuilder: (_, onReload) {
        report.onReload = onReload;
        return const SizedBox();
      },
      errorBuilder: (_, details) {
        report.onRetry = details.onRetry;
        return const SizedBox();
      },
      dataBuilder: (_, items, _) {
        report.built.add(items);
        return const SizedBox();
      },
    ),
  ),
  (
    name: 'AsyncStateListener',
    build: (key, source, report) => AsyncStateListener(
      key: key,
      source: source,
      onEmpty: (_, onReload) => report.onReload = onReload,
      onError: (_, details) => report.onRetry = details.onRetry,
      onData: (_, items) => report.heard.add(items),
      child: const SizedBox(),
    ),
  ),
  (
    name: 'AsyncStateConsumer',
    build: (key, source, report) => AsyncStateConsumer(
      key: key,
      source: source,
      emptyBuilder: (_, onReload) {
        report.onReload = onReload;
        return const SizedBox();
      },
      errorBuilder: (_, details) {
        report.onRetry = details.onRetry;
        return const SizedBox();
      },
      dataBuilder: (_, items, _) {
        report.built.add(items);
        return const SizedBox();
      },
      onData: (_, items) => report.heard.add(items),
    ),
  ),
];

void main() {
  for (final (:String name, :_WidgetFactory build) in _widgets) {
    final bool builds = name != 'AsyncStateListener';
    final bool hears = name != 'AsyncStateBuilder';

    group('$name source', () {
      testWidgets('runs with the widget\'s own context on each build', (
        tester,
      ) async {
        const Key key = Key('widget');
        final TestAsyncSource<_Items> source = TestAsyncSource(
          const AsyncData([1]),
        );
        final List<BuildContext> contexts = [];
        late StateSetter rebuildParent;

        await tester.pumpWidget(
          Directionality(
            textDirection: TextDirection.ltr,
            child: StatefulBuilder(
              builder: (context, setState) {
                rebuildParent = setState;

                return build(key, (context) {
                  contexts.add(context);
                  return source;
                }, _Report());
              },
            ),
          ),
        );

        rebuildParent(() {});
        await tester.pump();

        final Element element = tester.element(find.byKey(key));

        expect(contexts, [same(element), same(element)]);
      });

      testWidgets(
        'follows a source swapped above it, without its parent rebuilding',
        (tester) async {
          final GlobalKey<SwappableSourceScopeState<AsyncState<_Items>>> scope =
              GlobalKey();
          final TestAsyncSource<_Items> first = TestAsyncSource(
            const AsyncData([1]),
          );
          final TestAsyncSource<_Items> second = TestAsyncSource(
            const AsyncData([10]),
          );
          final _Report report = _Report();
          int parentBuilds = 0;

          await tester.pumpWidget(
            SwappableSourceScope<AsyncState<_Items>>(
              key: scope,
              initialSource: first,
              child: Builder(
                builder: (context) {
                  parentBuilds++;

                  return build(
                    const Key('widget'),
                    (context) => SourceScope.of<AsyncState<_Items>>(context),
                    report,
                  );
                },
              ),
            ),
          );

          scope.currentState!.swap(second);
          await tester.pump();

          // The widget shows the new source, without a listener call for the
          // swap itself.
          expect(
            report.built,
            builds
                ? [
                    [1],
                    [10],
                  ]
                : isEmpty,
          );
          expect(report.heard, isEmpty);
          expect(parentBuilds, 1);
          expect(first.hasSubscribers, isFalse);
          expect(second.subscriberCount, 1);

          // The previous source no longer reaches the widget.
          first.emit(const AsyncData([2]));
          await tester.pump();

          second.emit(const AsyncData([11]));
          await tester.pump();

          expect(
            report.built,
            builds
                ? [
                    [1],
                    [10],
                    [11],
                  ]
                : isEmpty,
          );
          expect(
            report.heard,
            hears
                ? [
                    [11],
                  ]
                : isEmpty,
          );
          expect(parentBuilds, 1);

          await tester.pumpWidget(const SizedBox());

          expect(second.hasSubscribers, isFalse);
        },
      );

      testWidgets('reloads and retries the source it moved to', (tester) async {
        final GlobalKey<SwappableSourceScopeState<AsyncState<_Items>>> scope =
            GlobalKey();
        final ReloadableAsyncSource<_Items> first = ReloadableAsyncSource(
          const AsyncData([]),
        );
        final ReloadableAsyncSource<_Items> second = ReloadableAsyncSource(
          const AsyncLoading(),
        );
        final _Report report = _Report();

        await tester.pumpWidget(
          SwappableSourceScope<AsyncState<_Items>>(
            key: scope,
            initialSource: first,
            child: Builder(
              builder: (context) => build(
                const Key('widget'),
                (context) => SourceScope.of<AsyncState<_Items>>(context),
                report,
              ),
            ),
          ),
        );

        scope.currentState!.swap(second);
        await tester.pump();

        second.emit(const AsyncData([]));
        await tester.pump();

        report.onReload!();

        second.emit(AsyncError(Exception('failed'), StackTrace.empty));
        await tester.pump();

        report.onRetry!();

        expect(second.rebuildCount, 1);
        expect(second.refreshCount, 1);
        expect(first.rebuildCount, 0);
        expect(first.refreshCount, 0);
      });
    });
  }
}
