import 'package:state_widgets/state_widgets.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/widgets.dart';

import '../helpers/test_sources.dart';
import '../helpers/test_widgets.dart';

void main() {
  group('StateConsumer', () {
    testWidgets(
      'reads the source directly, passes initial state to builder, and nothing to listener',
      (tester) async {
        final CounterSource counter = CounterSource();
        final List<int> listenerStates = [];

        await tester.pumpWidget(
          TestApp(
            home: StateConsumer<int>(
              source: (_) => counter,
              builder: (context, state, child) {
                return Text('State: $state');
              },
              listener: (_, state) {
                listenerStates.add(state);
              },
            ),
          ),
        );

        expect(find.text('State: 0'), findsOneWidget);
        expect(listenerStates, isEmpty);
      },
    );

    testWidgets(
      'triggers listener immediately on initialization when callListenerOnInit is true',
      (tester) async {
        final CounterSource counter = CounterSource();
        final List<int> listenerStates = [];

        await tester.pumpWidget(
          TestApp(
            home: StateConsumer<int>(
              source: (_) => counter,
              callListenerOnInit: true,
              builder: (context, state, child) => const SizedBox(),
              listener: (_, state) {
                listenerStates.add(state);
              },
            ),
          ),
        );

        await tester.pump();

        expect(listenerStates, [0]);
      },
    );

    testWidgets(
      'preserves child asset architecture across iterations without triggering rebuild cycles',
      (tester) async {
        int builderBuildCount = 0;
        int childBuildCount = 0;
        final CounterSource counter = CounterSource();

        await tester.pumpWidget(
          Directionality(
            textDirection: TextDirection.ltr,
            child: StateConsumer<int>(
              source: (_) => counter,
              child: StatefulBuilder(
                builder: (context, setChildState) {
                  childBuildCount++;
                  return const Text('Static Performance Child');
                },
              ),
              listener: (_, _) {},
              builder: (context, state, child) {
                builderBuildCount++;
                return Column(children: [Text('State: $state'), child!]);
              },
            ),
          ),
        );

        expect(find.text('State: 0'), findsOneWidget);
        expect(find.text('Static Performance Child'), findsOneWidget);
        expect(builderBuildCount, 1);
        expect(childBuildCount, 1);

        counter.increment();
        await tester.pump();

        expect(find.text('State: 1'), findsOneWidget);
        expect(find.text('Static Performance Child'), findsOneWidget);
        expect(builderBuildCount, 2);

        expect(childBuildCount, 1);
      },
    );

    testWidgets('forwards listenWhen and buildWhen independently', (
      tester,
    ) async {
      final CounterSource source = CounterSource();
      final List<int> builderStates = [];
      final List<int> listenerStates = [];

      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: StateConsumer<int>(
            source: (_) => source,
            listenWhen: (_, current) => current.isOdd,
            buildWhen: (_, current) => current.isEven,
            builder: (_, state, _) {
              builderStates.add(state);
              return Text('State: $state');
            },
            listener: (_, state) => listenerStates.add(state),
          ),
        ),
      );

      expect(builderStates, [0]);
      expect(listenerStates, isEmpty);

      // Odd state: listener accepts it, builder rejects it.
      source.increment();
      await tester.pump();

      expect(builderStates, [0]);
      expect(listenerStates, [1]);
      expect(find.text('State: 0'), findsOneWidget);

      // Even state: builder accepts it, listener rejects it.
      source.increment();
      await tester.pump();

      expect(builderStates, [0, 2]);
      expect(listenerStates, [1]);
      expect(find.text('State: 2'), findsOneWidget);
    });

    testWidgets(
      'Does not trigger a framework crash (markNeedsBuild error) when a side-effect listener '
      'runs inside the state builder loop and successfully executes the side-effect',
      (tester) async {
        final CounterSource counter = CounterSource();

        await tester.pumpWidget(
          TestApp(
            home: StateConsumer<int>(
              source: (_) => counter,
              buildWhen: (previous, current) => true,
              listenWhen: (previous, current) => true,
              listener: (context, state) {
                showGeneralDialog<void>(
                  context: context,
                  pageBuilder: (_, _, _) => const Text('Popup Dialog'),
                );
              },
              builder: (context, state, child) {
                return Text('State: $state');
              },
            ),
          ),
        );

        expect(find.text('State: 0'), findsOneWidget);

        counter.increment();

        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);

        expect(find.text('Popup Dialog'), findsOneWidget);
      },
    );

    testWidgets('switches to a new source when the source parameter changes', (
      tester,
    ) async {
      final CounterSource first = CounterSource();
      final CounterSource second = CounterSource(10);
      final List<int> listenerStates = [];

      Widget buildFrame(CounterSource source) {
        return Directionality(
          textDirection: TextDirection.ltr,
          child: StateConsumer(
            source: (_) => source,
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

    testWidgets('overrides debugFillProperties with all properties populated', (
      tester,
    ) async {
      final DiagnosticPropertiesBuilder builder = DiagnosticPropertiesBuilder();
      final CounterSource counter = CounterSource();

      StateConsumer<int>(
        source: (_) => counter,
        callListenerOnInit: true,
        listenWhen: (previous, current) => previous != current,
        listener: (context, state) {},
        buildWhen: (previous, current) => previous != current,
        builder: (context, state, child) => const SizedBox(),
        child: const Text('Static Child'),
      ).debugFillProperties(builder);

      final List<String> description = builder.properties
          .where((node) => !node.isFiltered(DiagnosticLevel.info))
          .map((node) => node.toString())
          .toList();

      expect(description, contains('has source'));

      expect(description, contains('has builder'));
      expect(description, contains('has listener'));
      expect(description, contains('has buildWhen'));
      expect(description, contains('has listenWhen'));

      expect(description, contains('callListenerOnInit: true'));

      expect(description.any((e) => e.startsWith('child: Text')), isTrue);
    });
  });
}
