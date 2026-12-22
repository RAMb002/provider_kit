import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:state_widgets/state_widgets.dart';

import '../helpers/source_scope.dart';
import '../helpers/test_sources.dart';

/// Builds the widget under test with [source]. It reports what it builds to
/// [built] and what it hears to [heard].
typedef _WidgetFactory = Widget Function(
  Key key,
  StateSourceResolver<int> source,
  List<int> built,
  List<int> heard,
);

/// The value the widget under test shows or hears for a state.
typedef _ValueOf = int Function(int state);

/// The value the `.select` widgets select from a state.
int _selected(int state) => state + 100;

final List<({String name, _WidgetFactory build, _ValueOf value})> _widgets = [
  (
    name: 'StateBuilder',
    value: (state) => state,
    build: (key, source, built, heard) => StateBuilder(
      key: key,
      source: source,
      builder: (_, state, _) {
        built.add(state);
        return Text('$state');
      },
    ),
  ),
  (
    name: 'StateBuilder.select',
    value: _selected,
    build: (key, source, built, heard) => StateBuilder.select(
      key: key,
      source: source,
      selector: _selected,
      builder: (_, value, _) {
        built.add(value);
        return Text('$value');
      },
    ),
  ),
  (
    name: 'StateListener',
    value: (state) => state,
    build: (key, source, built, heard) => StateListener(
      key: key,
      source: source,
      listener: (_, state) => heard.add(state),
      child: const SizedBox(),
    ),
  ),
  (
    name: 'StateListener.select',
    value: _selected,
    build: (key, source, built, heard) => StateListener.select(
      key: key,
      source: source,
      selector: _selected,
      listener: (_, value) => heard.add(value),
      child: const SizedBox(),
    ),
  ),
  (
    name: 'StateConsumer',
    value: (state) => state,
    build: (key, source, built, heard) => StateConsumer(
      key: key,
      source: source,
      builder: (_, state, _) {
        built.add(state);
        return Text('$state');
      },
      listener: (_, state) => heard.add(state),
    ),
  ),
  (
    name: 'StateConsumer.select',
    value: _selected,
    build: (key, source, built, heard) => StateConsumer.select(
      key: key,
      source: source,
      selector: _selected,
      builder: (_, value, _) {
        built.add(value);
        return Text('$value');
      },
      listener: (_, value) => heard.add(value),
    ),
  ),
];

void main() {
  for (final (:String name, :_WidgetFactory build, :_ValueOf value)
      in _widgets) {
    final bool isListener = name.startsWith('StateListener');
    final bool isBuilder = !isListener;
    final bool hears = isListener || name.startsWith('StateConsumer');

    group('$name source', () {
      testWidgets('runs with the widget\'s own context on each build', (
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
                    return counter;
                  },
                  [],
                  [],
                );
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
                    (context) => SourceScope.of<int>(context),
                    built,
                    heard,
                  );
                },
              ),
            ),
          );

          expect(built, isBuilder ? [value(1)] : isEmpty);
          expect(first.subscriberCount, 1);

          scope.currentState!.swap(second);
          await tester.pump();

          // The widget shows the new source, without a listener call for the
          // swap itself.
          expect(built, isBuilder ? [value(1), value(10)] : isEmpty);
          expect(heard, isEmpty);
          expect(parentBuilds, 1);
          expect(first.hasSubscribers, isFalse);
          expect(second.subscriberCount, 1);

          // The previous source no longer reaches the widget.
          first.state = 2;
          await tester.pump();

          expect(built, isBuilder ? [value(1), value(10)] : isEmpty);
          expect(heard, isEmpty);

          second.state = 11;
          await tester.pump();

          expect(built, isBuilder ? [value(1), value(10), value(11)] : isEmpty);
          expect(heard, hears ? [value(11)] : isEmpty);
          expect(parentBuilds, 1);

          await tester.pumpWidget(const SizedBox());

          expect(second.hasSubscribers, isFalse);
        },
      );
    });
  }
}
