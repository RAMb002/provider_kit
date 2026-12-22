import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:state_widgets/state_widgets.dart';

import '../helpers/source_scope.dart';
import '../helpers/test_sources.dart';

/// Builds the widget under test with [source]. It reports what it builds to
/// [built] and what it hears to [heard].
typedef _WidgetFactory = Widget Function(
  Key key,
  CombinedStateSource<int> source,
  List<int> built,
  List<int> heard,
);

final List<({String name, _WidgetFactory build})> _widgets = [
  (
    name: 'StateBuilder.combine',
    build: (key, source, built, heard) => StateBuilder.combine(
      key: key,
      source: source,
      builder: (_, state, _) {
        built.add(state);
        return Text('$state');
      },
    ),
  ),
  (
    name: 'StateListener.combine',
    build: (key, source, built, heard) => StateListener.combine(
      key: key,
      source: source,
      listener: (_, state) => heard.add(state),
      child: const SizedBox(),
    ),
  ),
  (
    name: 'StateConsumer.combine',
    build: (key, source, built, heard) => StateConsumer.combine(
      key: key,
      source: source,
      builder: (_, state, _) {
        built.add(state);
        return Text('$state');
      },
      listener: (_, state) => heard.add(state),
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
    final bool builds = name != 'StateListener.combine';
    final bool hears = name != 'StateBuilder.combine';

    group('$name source', () {
      testWidgets('runs with the same context of its own on every run', (
        tester,
      ) async {
        const Key key = Key('widget');
        final CounterSource counter = CounterSource();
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
                    return counter.watch;
                  },
                  [],
                  [],
                );
              },
            ),
          ),
        );

        // A watched source changes, then the widget gets a new configuration.
        counter.increment();
        await tester.pump();

        rebuildParent(() {});
        await tester.pump();

        final Element element = _childOf(tester, key);

        expect(contexts, [same(element), same(element), same(element)]);
      });

      testWidgets(
        'looks a source up from an inherited widget on its first run',
        (tester) async {
          final TestSource<int> source = TestSource(7);
          final List<int> built = [];

          await tester.pumpWidget(
            SwappableSourceScope<int>(
              initialSource: source,
              child: build(
                const Key('widget'),
                (context) => SourceScope.of<int>(context).watch,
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
          final GlobalKey<SwappableSourceScopeState<int>> scope = GlobalKey();
          final TestSource<int> first = TestSource(1);
          final TestSource<int> second = TestSource(10);
          final List<int> built = [];
          final List<int> heard = [];
          int parentBuilds = 0;

          await tester.pumpWidget(
            SwappableSourceScope<int>(
              key: scope,
              initialSource: first,
              child: Builder(
                builder: (context) {
                  parentBuilds++;

                  return build(
                    const Key('widget'),
                    (context) => SourceScope.of<int>(context).watch,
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
          first.state = 2;
          await tester.pump();

          second.state = 11;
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
