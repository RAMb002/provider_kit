import 'package:state_widgets/state_widgets.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/test_sources.dart';

void main() {
  group('StateConsumer.combine', () {
    testWidgets(
      'builds from combined state, passes child, and listens to updates',
      (tester) async {
        const Key childKey = Key('combined_consumer_child');
        const Key outputKey = Key('combined_consumer_output');

        final CounterSource counter = CounterSource(5);
        final CounterSource rating = CounterSource(10);

        final List<({int count, int rating})> buildStates = [];
        final List<({int count, int rating})> listenerStates = [];

        await tester.pumpWidget(
          Directionality(
            textDirection: TextDirection.ltr,
            child: StateConsumer.combine(
              source: (_) => (count: counter.watch, rating: rating.watch),
              builder: (_, state, child) {
                buildStates.add(state);

                return Column(
                  children: [
                    child!,
                    Text('${state.count}-${state.rating}', key: outputKey),
                  ],
                );
              },
              listener: (_, state) {
                listenerStates.add(state);
              },
              child: const SizedBox(key: childKey),
            ),
          ),
        );

        // Initial combined state.
        expect(buildStates, [(count: 5, rating: 10)]);
        expect(listenerStates, isEmpty);

        // The child parameter is forwarded and rendered.
        expect(find.byKey(childKey), findsOneWidget);
        expect(find.byKey(outputKey), findsOneWidget);
        expect(find.text('5-10'), findsOneWidget);

        counter.increment();
        await tester.pump();

        // Builder and listener receive the same updated combined state.
        expect(buildStates, [(count: 5, rating: 10), (count: 6, rating: 10)]);
        expect(listenerStates, [(count: 6, rating: 10)]);
        expect(find.text('6-10'), findsOneWidget);

        await tester.pumpWidget(const SizedBox());

        counter.dispose();
        rating.dispose();
      },
    );

    testWidgets('passes null to builder when child is not specified', (
      tester,
    ) async {
      final CounterSource source = CounterSource(5);

      final List<Widget?> receivedChildren = [];
      final List<int> buildStates = [];
      final List<int> listenerStates = [];

      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: StateConsumer.combine(
            source: (_) => source.watch,
            builder: (_, state, child) {
              receivedChildren.add(child);
              buildStates.add(state);
              return Text('$state');
            },
            listener: (_, state) {
              listenerStates.add(state);
            },
          ),
        ),
      );

      expect(receivedChildren, [isNull]);
      expect(buildStates, [5]);
      expect(listenerStates, isEmpty);
      expect(find.text('5'), findsOneWidget);

      source.increment();
      await tester.pump();

      expect(receivedChildren, [isNull, isNull]);
      expect(buildStates, [5, 6]);
      expect(listenerStates, [6]);
      expect(find.text('6'), findsOneWidget);

      await tester.pumpWidget(const SizedBox());
      source.dispose();
    });

    testWidgets('builds and listens only when the selected part of a source '
        'changes', (tester) async {
      final TestSource<CombinedData> source = TestSource(const CombinedData());
      final List<String> buildStates = [];
      final List<String> listenerStates = [];

      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: StateConsumer.combine(
            source: (_) => source.watch.query,
            listener: (_, query) => listenerStates.add(query),
            builder: (_, query, _) {
              buildStates.add(query);
              return Text(query);
            },
          ),
        ),
      );

      source.state = source.state.copyWith(filter: 'fruit', data: ['apple']);
      await tester.pump();

      expect(buildStates, ['']);
      expect(listenerStates, isEmpty);

      source.state = source.state.copyWith(query: 'app');
      await tester.pump();

      expect(buildStates, ['', 'app']);
      expect(listenerStates, ['app']);

      await tester.pumpWidget(const SizedBox());
      source.dispose();
    });

    testWidgets('forwards listenWhen and buildWhen independently', (
      tester,
    ) async {
      final CounterSource source = CounterSource(0);

      final List<int> buildStates = [];
      final List<int> listenerStates = [];

      final List<(int, int)> listenTransitions = [];
      final List<(int, int)> rebuildTransitions = [];

      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: StateConsumer.combine(
            source: (_) => source.watch,
            listenWhen: (previous, current) {
              listenTransitions.add((previous, current));
              return current.isEven;
            },
            buildWhen: (previous, current) {
              rebuildTransitions.add((previous, current));
              return current.isOdd;
            },
            builder: (_, state, _) {
              buildStates.add(state);
              return Text('$state');
            },
            listener: (_, state) {
              listenerStates.add(state);
            },
          ),
        ),
      );

      expect(buildStates, [0]);
      expect(listenerStates, isEmpty);
      expect(listenTransitions, isEmpty);
      expect(rebuildTransitions, isEmpty);

      // Odd state: builder rebuilds, listener is filtered.
      source.increment();
      await tester.pump();

      expect(buildStates, [0, 1]);
      expect(listenerStates, isEmpty);

      // Even state: listener is called, builder is filtered.
      source.increment();
      await tester.pump();

      expect(buildStates, [0, 1]);
      expect(listenerStates, [2]);

      // Another odd state: builder rebuilds, listener is filtered.
      source.increment();
      await tester.pump();

      expect(buildStates, [0, 1, 3]);
      expect(listenerStates, [2]);
      expect(find.text('3'), findsOneWidget);

      // Both filters receive the correct transitions.
      expect(listenTransitions, [(0, 1), (1, 2), (2, 3)]);
      expect(rebuildTransitions, [(0, 1), (1, 2), (2, 3)]);

      await tester.pumpWidget(const SizedBox());
      source.dispose();
    });

    testWidgets('forwards callListenerOnInit to the engine', (tester) async {
      // Initial listener is disabled by default.
      final CounterSource defaultSource = CounterSource(5);
      final List<int> defaultListenerStates = [];

      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: StateConsumer.combine(
            source: (_) => defaultSource.watch,
            builder: (_, state, _) => Text('$state'),
            listener: (_, state) {
              defaultListenerStates.add(state);
            },
          ),
        ),
      );

      await tester.pump();

      expect(defaultListenerStates, isEmpty);

      // Normal notifications must still be delivered.
      defaultSource.increment();
      await tester.pump();

      expect(defaultListenerStates, [6]);

      await tester.pumpWidget(const SizedBox());
      defaultSource.dispose();

      // Enabling callListenerOnInit delivers the initial state.
      final CounterSource initialSource = CounterSource(9);
      final List<int> initialListenerStates = [];

      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: StateConsumer.combine(
            source: (_) => initialSource.watch,
            callListenerOnInit: true,
            builder: (_, state, _) => Text('$state'),
            listener: (_, state) {
              initialListenerStates.add(state);
            },
          ),
        ),
      );

      await tester.pump();

      expect(initialListenerStates, [9]);

      // Normal notifications continue after the initial callback.
      initialSource.increment();
      await tester.pump();

      expect(initialListenerStates, [9, 10]);

      await tester.pumpWidget(const SizedBox());
      initialSource.dispose();
    });

    testWidgets('switches to new sources when the source callback changes', (
      tester,
    ) async {
      final CounterSource first = CounterSource();
      final CounterSource second = CounterSource(10);
      final List<int> listenerStates = [];

      Widget buildFrame(CounterSource source) {
        return Directionality(
          textDirection: TextDirection.ltr,
          child: StateConsumer.combine(
            source: (_) => source.watch,
            listener: (_, state) => listenerStates.add(state),
            builder: (_, state, _) => Text('State: $state'),
          ),
        );
      }

      await tester.pumpWidget(buildFrame(first));
      expect(find.text('State: 0'), findsOneWidget);

      await tester.pumpWidget(buildFrame(second));
      expect(find.text('State: 10'), findsOneWidget);
      expect(first.hasSubscribers, isFalse);

      first.increment();
      await tester.pump();
      expect(find.text('State: 10'), findsOneWidget);
      expect(listenerStates, isEmpty);

      second.increment();
      await tester.pump();
      expect(find.text('State: 11'), findsOneWidget);
      expect(listenerStates, [11]);
    });

    testWidgets('overrides debugFillProperties correctly', (tester) async {
      final CounterSource source = CounterSource();

      final StateConsumer<int> widget = StateConsumer.combine(
        source: (_) => source.watch,
        builder: (_, _, _) => const SizedBox(),
        listener: (_, _) {},
        listenWhen: (previous, current) => previous != current,
        buildWhen: (previous, current) => previous != current,
        callListenerOnInit: true,
        child: const SizedBox.shrink(),
      );

      final DiagnosticPropertiesBuilder builder = DiagnosticPropertiesBuilder();
      widget.debugFillProperties(builder);

      final List<String> description = builder.properties
          .where((node) => !node.isFiltered(DiagnosticLevel.info))
          .map((node) => node.toString())
          .toList();

      expect(description, contains('has source'));
      expect(description.any((value) => value.contains('builder')), isTrue);
      expect(description.any((value) => value.contains('listener')), isTrue);
      expect(description.any((value) => value.contains('listenWhen')), isTrue);
      expect(description.any((value) => value.contains('buildWhen')), isTrue);
      expect(description.any((value) => value.contains('child')), isTrue);
      expect(
        description.any(
          (value) =>
              value.contains('callListenerOnInit') && value.contains('true'),
        ),
        isTrue,
      );

      source.dispose();
    });
  });
}
