import 'package:async_state/async_state.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:state_widgets/state_widgets.dart';

import '../helpers/source_scope.dart';
import '../helpers/test_sources.dart';

/// Builds the widget under test with [source]. It reports the data it builds
/// to [built] and the data it hears to [heard].
typedef _WidgetFactory = Widget Function(
  Key key,
  CombinedStateSource<AsyncState<int>> source,
  List<int> built,
  List<int> heard,
);

final List<({String name, _WidgetFactory build})> _widgets = [
  (
    name: 'AsyncStateBuilder.combine',
    build: (key, source, built, heard) => AsyncStateBuilder.combine(
      key: key,
      source: source,
      dataBuilder: (_, state, _) {
        built.add(state.data);
        return const SizedBox();
      },
    ),
  ),
  (
    name: 'AsyncStateListener.combine',
    build: (key, source, built, heard) => AsyncStateListener.combine(
      key: key,
      source: source,
      onData: (_, state) => heard.add(state.data),
      child: const SizedBox(),
    ),
  ),
  (
    name: 'AsyncStateConsumer.combine',
    build: (key, source, built, heard) => AsyncStateConsumer.combine(
      key: key,
      source: source,
      dataBuilder: (_, state, _) {
        built.add(state.data);
        return const SizedBox();
      },
      onData: (_, state) => heard.add(state.data),
    ),
  ),
];

/// The only child of the element of the widget with [key]: the element that
/// runs its callback.
Element _childOf(WidgetTester tester, Key key) {
  final List<Element> children = [];

  tester.element(find.byKey(key)).visitChildren(children.add);

  return children.single;
}

void main() {
  for (final (:String name, :_WidgetFactory build) in _widgets) {
    final bool builds = name != 'AsyncStateListener.combine';
    final bool hears = name != 'AsyncStateBuilder.combine';

    group('$name source', () {
      testWidgets('runs with the same context of its own on every run', (
        tester,
      ) async {
        const Key key = Key('widget');
        final TestAsyncSource<int> source = TestAsyncSource(const AsyncData(1));
        final List<BuildContext> contexts = [];
        late StateSetter rebuildParent;

        await tester.pumpWidget(
          Directionality(
            textDirection: TextDirection.ltr,
            child: StatefulBuilder(
              builder: (context, setState) {
                rebuildParent = setState;

                return build(
                  key,
                  (context) {
                    contexts.add(context);
                    return source.watch;
                  },
                  [],
                  [],
                );
              },
            ),
          ),
        );

        // A watched source changes, then the widget gets a new configuration.
        source.emit(const AsyncData(2));
        await tester.pump();

        rebuildParent(() {});
        await tester.pump();

        final Element element = _childOf(tester, key);

        expect(contexts, [same(element), same(element), same(element)]);
      });

      testWidgets(
        'looks a source up from an inherited widget on its first run',
        (tester) async {
          final TestAsyncSource<int> source = TestAsyncSource(
            const AsyncData(7),
          );
          final List<int> built = [];

          await tester.pumpWidget(
            SwappableSourceScope<AsyncState<int>>(
              initialSource: source,
              child: build(
                const Key('widget'),
                (context) => SourceScope.of<AsyncState<int>>(context).watch,
                built,
                [],
              ),
            ),
          );

          expect(tester.takeException(), isNull);
          expect(built, builds ? [7] : isEmpty);
          expect(source.subscriberCount, 1);
        },
      );

      testWidgets(
        'follows a source swapped above it, without its parent rebuilding',
        (tester) async {
          final GlobalKey<SwappableSourceScopeState<AsyncState<int>>> scope =
              GlobalKey();
          final TestAsyncSource<int> first = TestAsyncSource(
            const AsyncData(1),
          );
          final TestAsyncSource<int> second = TestAsyncSource(
            const AsyncData(10),
          );
          final List<int> built = [];
          final List<int> heard = [];
          int parentBuilds = 0;

          await tester.pumpWidget(
            SwappableSourceScope<AsyncState<int>>(
              key: scope,
              initialSource: first,
              child: Builder(
                builder: (context) {
                  parentBuilds++;

                  return build(
                    const Key('widget'),
                    (context) => SourceScope.of<AsyncState<int>>(context).watch,
                    built,
                    heard,
                  );
                },
              ),
            ),
          );

          scope.currentState!.swap(second);
          await tester.pump();

          // The widget shows the new source, without a listener call for the
          // swap itself.
          expect(built, builds ? [1, 10] : isEmpty);
          expect(heard, isEmpty);
          expect(parentBuilds, 1);
          expect(first.hasSubscribers, isFalse);
          expect(second.subscriberCount, 1);

          // The previous source no longer reaches the widget.
          first.emit(const AsyncData(2));
          await tester.pump();

          second.emit(const AsyncData(11));
          await tester.pump();

          expect(built, builds ? [1, 10, 11] : isEmpty);
          expect(heard, hears ? [11] : isEmpty);
          expect(parentBuilds, 1);

          await tester.pumpWidget(const SizedBox());

          expect(second.hasSubscribers, isFalse);
        },
      );
    });
  }
}
