import 'package:state_widgets/state_widgets.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/test_sources.dart';

void main() {
  group('StateBuilder.combine', () {
    testWidgets('builds from combined state and passes child', (tester) async {
      const Key childKey = Key('combined_builder_child');
      const Key outputKey = Key('combined_builder_output');

      final CounterSource source = CounterSource(5);
      final List<({int count, bool loading})> buildStates = [];

      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: StateBuilder.combine(
            source: (_) => (count: source.watch, loading: false),
            builder: (_, state, child) {
              buildStates.add(state);

              return Column(
                children: [
                  child!,
                  Text('${state.count}-${state.loading}', key: outputKey),
                ],
              );
            },
            child: const SizedBox(key: childKey),
          ),
        ),
      );

      expect(buildStates, [(count: 5, loading: false)]);
      expect(find.byKey(childKey), findsOneWidget);
      expect(find.byKey(outputKey), findsOneWidget);
      expect(find.text('5-false'), findsOneWidget);

      source.increment();
      await tester.pump();

      expect(buildStates, [
        (count: 5, loading: false),
        (count: 6, loading: false),
      ]);
      expect(find.text('6-false'), findsOneWidget);

      await tester.pumpWidget(const SizedBox());
      source.dispose();
    });

    testWidgets('rebuilds only when the selected part of a source changes', (
      tester,
    ) async {
      final TestSource<CombinedData> source = TestSource(const CombinedData());
      final List<String> buildStates = [];

      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: StateBuilder.combine(
            source: (_) => source.watch.query,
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

      source.state = source.state.copyWith(query: 'app');
      await tester.pump();

      expect(buildStates, ['', 'app']);
      expect(find.text('app'), findsOneWidget);

      await tester.pumpWidget(const SizedBox());
      source.dispose();
    });

    testWidgets('forwards buildWhen to the engine', (tester) async {
      final CounterSource source = CounterSource(0);

      final List<int> buildStates = [];
      final List<(int, int)> transitions = [];

      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: StateBuilder.combine(
            source: (_) => source.watch,
            buildWhen: (previous, current) {
              transitions.add((previous, current));
              return current.isEven;
            },
            builder: (_, state, _) {
              buildStates.add(state);
              return Text('$state');
            },
          ),
        ),
      );

      expect(buildStates, [0]);
      expect(transitions, isEmpty);

      // The filter rejects odd values.
      source.increment();
      await tester.pump();

      expect(transitions, [(0, 1)]);
      expect(buildStates, [0]);

      // The filter accepts even values.
      source.increment();
      await tester.pump();

      expect(transitions, [(0, 1), (1, 2)]);
      expect(buildStates, [0, 2]);
      expect(find.text('2'), findsOneWidget);

      await tester.pumpWidget(const SizedBox());
      source.dispose();
    });

    testWidgets('passes null to builder when child is not specified', (
      tester,
    ) async {
      final CounterSource source = CounterSource(5);
      final List<Widget?> receivedChildren = [];

      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: StateBuilder.combine(
            source: (_) => source.watch,
            builder: (_, state, child) {
              receivedChildren.add(child);
              return Text('$state');
            },
          ),
        ),
      );

      expect(receivedChildren, [isNull]);
      expect(find.text('5'), findsOneWidget);

      source.increment();
      await tester.pump();

      expect(receivedChildren, [isNull, isNull]);
      expect(find.text('6'), findsOneWidget);

      await tester.pumpWidget(const SizedBox());
      source.dispose();
    });

    testWidgets('switches to new sources when the source callback changes', (
      tester,
    ) async {
      final CounterSource first = CounterSource();
      final CounterSource second = CounterSource(10);

      Widget buildFrame(CounterSource source) {
        return Directionality(
          textDirection: TextDirection.ltr,
          child: StateBuilder.combine(
            source: (_) => source.watch,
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

      second.increment();
      await tester.pump();
      expect(find.text('State: 11'), findsOneWidget);
    });

    testWidgets('overrides debugFillProperties correctly', (tester) async {
      final CounterSource source = CounterSource();

      final StateBuilder<int> widget = StateBuilder.combine(
        source: (_) => source.watch,
        buildWhen: (previous, current) => previous != current,
        child: const SizedBox(),
        builder: (_, _, _) => const SizedBox(),
      );

      final DiagnosticPropertiesBuilder builder = DiagnosticPropertiesBuilder();
      widget.debugFillProperties(builder);

      final List<String> description = builder.properties
          .where((node) => !node.isFiltered(DiagnosticLevel.info))
          .map((node) => node.toString())
          .toList();

      expect(description, contains('has source'));
      expect(description.any((value) => value.contains('buildWhen')), isTrue);
      expect(description.any((value) => value.contains('child')), isTrue);
      expect(description.any((value) => value.contains('builder')), isTrue);

      source.dispose();
    });
  });
}
