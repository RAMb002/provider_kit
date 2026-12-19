import 'package:change_notifier_kit/change_notifier_kit.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../shared/mocks/notifiers.dart';

void main() {
  group('StateConsumer', () {
    testWidgets(
      'accesses the listenable directly, passes initial state to builder, and nothing to listener',
      (tester) async {
        final counterProvider = CounterProvider();
        final listenerStates = <int>[];

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: StateConsumer<int>(
                listenable: counterProvider,
                builder: (context, state, child) {
                  return Text('State: $state');
                },
                listener: (_, state) {
                  listenerStates.add(state);
                },
              ),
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
        final counterProvider = CounterProvider();
        final listenerStates = <int>[];

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: StateConsumer<int>(
                listenable: counterProvider,
                callListenerOnInit: true,
                builder: (context, state, child) => const SizedBox(),
                listener: (_, state) {
                  listenerStates.add(state);
                },
              ),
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
        var builderBuildCount = 0;
        var childBuildCount = 0;
        final counterProvider = CounterProvider();

        await tester.pumpWidget(
          Directionality(
            textDirection: TextDirection.ltr,
            child: StateConsumer<int>(
              listenable: counterProvider,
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

        counterProvider.increment();
        await tester.pump();

        expect(find.text('State: 1'), findsOneWidget);
        expect(find.text('Static Performance Child'), findsOneWidget);
        expect(builderBuildCount, 2);

        expect(childBuildCount, 1);
      },
    );

    testWidgets('forwards listenWhen and rebuildWhen independently', (
      tester,
    ) async {
      final provider = CounterProvider();
      final builderStates = <int>[];
      final listenerStates = <int>[];

      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: StateConsumer<int>(
            listenable: provider,
            listenWhen: (_, current) => current.isOdd,
            rebuildWhen: (_, current) => current.isEven,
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
      provider.increment();
      await tester.pump();

      expect(builderStates, [0]);
      expect(listenerStates, [1]);
      expect(find.text('State: 0'), findsOneWidget);

      // Even state: builder accepts it, listener rejects it.
      provider.increment();
      await tester.pump();

      expect(builderStates, [0, 2]);
      expect(listenerStates, [1]);
      expect(find.text('State: 2'), findsOneWidget);
    });

    testWidgets(
      'Does not trigger a framework crash (markNeedsBuild error) when a side-effect listener '
      'runs inside the state builder loop and successfully executes the side-effect',
      (tester) async {
        final counterProvider = CounterProvider();

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: StateConsumer<int>(
                listenable: counterProvider,
                rebuildWhen: (previous, current) => true,
                listenWhen: (previous, current) => true,
                listener: (context, state) {
                  showModalBottomSheet<void>(
                    context: context,
                    builder: (context) => const Text('Popup Dialog'),
                  );
                },
                builder: (context, state, child) {
                  return Text('State: $state');
                },
              ),
            ),
          ),
        );

        expect(find.text('State: 0'), findsOneWidget);

        counterProvider.increment();

        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);

        expect(find.text('Popup Dialog'), findsOneWidget);
      },
    );

    testWidgets('overrides debugFillProperties with all properties populated', (
      tester,
    ) async {
      final builder = DiagnosticPropertiesBuilder();

      StateConsumer<int>(
        listenable: CounterProvider(),
        callListenerOnInit: true,
        listenWhen: (previous, current) => previous != current,
        listener: (context, state) {},
        rebuildWhen: (previous, current) => previous != current,
        builder: (context, state, child) => const SizedBox(),
        child: const Text('Static Child'),
      ).debugFillProperties(builder);

      final description = builder.properties
          .where((node) => !node.isFiltered(DiagnosticLevel.info))
          .map((node) => node.toString())
          .toList();

      expect(
        description.any((e) => e.startsWith('listenable: CounterProvider')),
        isTrue,
      );

      expect(description, contains('has builder'));
      expect(description, contains('has listener'));
      expect(description, contains('has rebuildWhen'));
      expect(description, contains('has listenWhen'));

      expect(description, contains('callListenerOnInit: true'));

      expect(description.any((e) => e.startsWith('child: Text')), isTrue);
    });
  });
}
