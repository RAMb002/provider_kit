import 'package:state_widgets/state_widgets.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/widgets.dart';

import '../helpers/test_sources.dart';
import '../helpers/test_widgets.dart';

const Key incrementSource0ButtonKey = Key('combined_increment_p0');
const Key combinedResetButtonKey = Key('combined_reset_btn');
const Key combinedNoopButtonKey = Key('combined_noop_btn');

void main() {
  group('StateListener.combine', () {
    testWidgets('throws AssertionError when child is not specified', (
      tester,
    ) async {
      const String expectedMessage =
          'StateListener<int>.combine requires a child.';

      final CounterSource source = CounterSource();

      await tester.pumpWidget(
        StateListener.combine(source: (_) => source.watch, listener: (_, _) {}),
      );

      expect(
        tester.takeException(),
        isA<AssertionError>().having(
          (e) => e.message,
          'message',
          expectedMessage,
        ),
      );
    });

    testWidgets('listens only when the selected part of a source changes', (
      tester,
    ) async {
      final TestSource<CombinedData> source = TestSource(const CombinedData());
      final List<String> listenerStates = [];

      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: StateListener.combine(
            source: (_) => source.watch.query,
            listener: (_, query) => listenerStates.add(query),
            child: const SizedBox(),
          ),
        ),
      );

      source.state = source.state.copyWith(filter: 'fruit', data: ['apple']);
      await tester.pump();

      expect(listenerStates, isEmpty);

      source.state = source.state.copyWith(query: 'app');
      await tester.pump();

      expect(listenerStates, ['app']);

      await tester.pumpWidget(const SizedBox());
      source.dispose();
    });

    testWidgets('renders child when specified', (tester) async {
      const Key targetKey = Key('combined_listener_child');
      final CounterSource source = CounterSource();

      await tester.pumpWidget(
        StateListener.combine(
          source: (_) => source.watch,
          listener: (_, _) {},
          child: const SizedBox(key: targetKey),
        ),
      );

      expect(find.byKey(targetKey), findsOneWidget);
    });

    testWidgets('forwards listenWhen to filter listener notifications', (
      tester,
    ) async {
      final CounterSource source = CounterSource(0);

      final List<(int, int)> transitions = [];
      final List<int> listenerStates = [];

      await tester.pumpWidget(
        StateListener.combine(
          source: (_) => source.watch,
          listenWhen: (previous, current) {
            transitions.add((previous, current));
            return current.isEven;
          },
          listener: (_, state) => listenerStates.add(state),
          child: const SizedBox(),
        ),
      );

      // Odd state: filter rejects the listener notification.
      source.increment();
      await tester.pump();

      expect(transitions, [(0, 1)]);
      expect(listenerStates, isEmpty);

      // Even state: filter accepts the listener notification.
      source.increment();
      await tester.pump();

      expect(transitions, [(0, 1), (1, 2)]);
      expect(listenerStates, [2]);

      await tester.pumpWidget(const SizedBox());
      source.dispose();
    });

    testWidgets('is safe to trigger dialogs inside listener', (tester) async {
      final CounterSource source = CounterSource(0);

      await tester.pumpWidget(
        TestApp(
          home: StateListener.combine(
            source: (_) => [source.watch],
            listener: (context, _) {
              showGeneralDialog<void>(
                context: context,
                pageBuilder: (_, _, _) => Text('Alert'),
              );
            },
            child: const SizedBox(),
          ),
        ),
      );

      source.increment();
      await tester.pump();

      expect(find.text('Alert'), findsOneWidget);
    });

    testWidgets(
      'does not call listener again when dependencies change at runtime even when callListenerOnInit is true',
      (tester) async {
        final List<List<int>> states = [];

        final CounterSource sourceA = CounterSource(1);
        final CounterSource sourceB = CounterSource(5);

        List<CounterSource> currentSources = [sourceA];

        await tester.pumpWidget(
          TestApp(
            home: StatefulBuilder(
              builder: (context, setState) {
                return GestureDetector(
                  key: const Key('swap_trigger_tap'),
                  behavior: HitTestBehavior.opaque,
                  onTap: () {
                    setState(() {
                      currentSources = [sourceB];
                    });
                  },
                  child: SizedBox(
                    width: 100,
                    height: 100,
                    child: StateListener.combine(
                      source: (_) => [
                        for (final CounterSource source in currentSources)
                          source.watch,
                      ],
                      callListenerOnInit: true,
                      listener: (_, current) {
                        states.add(current);
                      },
                      child: const SizedBox(),
                    ),
                  ),
                );
              },
            ),
          ),
        );

        await tester.pumpAndSettle();

        expect(states, [
          [1],
        ]);

        await tester.tap(find.byKey(const Key('swap_trigger_tap')));
        await tester.pumpAndSettle();

        expect(states, [
          [1],
        ]);

        sourceB.increment();
        await tester.pumpAndSettle();

        expect(states, [
          [1],
          [6],
        ]);
      },
    );

    testWidgets(
      'does not call initial listener unless callListenerOnInit is enabled',
      (tester) async {
        final CounterSource source = CounterSource();
        final List<int> states = [];

        await tester.pumpWidget(
          StateListener.combine(
            source: (_) => source.watch,
            listener: (_, state) => states.add(state),
            child: const SizedBox(),
          ),
        );

        await tester.pump();

        // Initial notification is disabled by default.
        expect(states, isEmpty);

        // Normal notifications must still be delivered.
        source.increment();
        await tester.pump();

        expect(states, [1]);

        await tester.pumpWidget(const SizedBox());
        source.dispose();
      },
    );

    testWidgets('overrides debugFillProperties correctly', (tester) async {
      final CounterSource source = CounterSource();

      final StateListener<List<int>> widget = StateListener.combine(
        source: (_) => [source.watch],
        listener: (_, _) {},
        listenWhen: (previous, current) => previous != current,
        callListenerOnInit: true,
        child: const SizedBox(),
      );

      final DiagnosticPropertiesBuilder builder = DiagnosticPropertiesBuilder();

      widget.debugFillProperties(builder);

      final List<String> description = builder.properties
          .where((node) => !node.isFiltered(DiagnosticLevel.info))
          .map((node) => node.toString())
          .toList();

      expect(description, contains('has source'));

      expect(description.any((value) => value.contains('listener')), isTrue);

      expect(description.any((value) => value.contains('listenWhen')), isTrue);

      expect(
        description.any(
          (value) =>
              value.contains('callListenerOnInit') && value.contains('true'),
        ),
        isTrue,
      );
    });
  });
}
