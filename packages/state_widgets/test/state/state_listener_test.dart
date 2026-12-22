import 'package:state_widgets/state_widgets.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/widgets.dart';

import '../helpers/test_sources.dart';
import '../helpers/test_widgets.dart';

const Key listenerResetButtonKey = Key('listener_reset_button');
const Key listenerNoopButtonKey = Key('listener_noop_button');
const Key listenerIncrementButtonKey = Key('listener_increment_button');

class MyApp extends StatefulWidget {
  const MyApp({
    super.key,
    required this.source,
    this.newSource,
    this.onListenerCalled,
  });

  final CounterSource source;
  final CounterSource? newSource;
  final StateWidgetListener<int>? onListenerCalled;

  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> {
  late CounterSource _currentSource;

  @override
  void initState() {
    super.initState();
    _currentSource = widget.source;
  }

  @override
  Widget build(BuildContext context) {
    return TestApp(
      home: StateListener<int>(
        source: (_) => _currentSource,
        listener: (context, state) {
          widget.onListenerCalled?.call(context, state);
        },
        child: Column(
          children: [
            TestButton(
              key: listenerResetButtonKey,
              onPressed: () {
                setState(() => _currentSource = widget.newSource!);
              },
              child: const SizedBox(),
            ),
            TestButton(
              key: listenerNoopButtonKey,
              onPressed: () {
                // ignore: no_self_assignments
                setState(() => _currentSource = _currentSource);
              },
              child: const SizedBox(),
            ),
            TestButton(
              key: listenerIncrementButtonKey,
              onPressed: () => _currentSource.increment(),
              child: const SizedBox(),
            ),
          ],
        ),
      ),
    );
  }
}

void main() {
  group('StateListener', () {
    testWidgets('throws AssertionError when child is not specified', (
      tester,
    ) async {
      final CounterSource counter = CounterSource();
      const String expectedMessage = 'StateListener<int> requires a child.';
      await tester.pumpWidget(
        StateListener<int>(
          source: (_) => counter,
          listener: (context, state) {},
        ),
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

    testWidgets('renders child when specified', (tester) async {
      final CounterSource counter = CounterSource();
      const Key targetKey = Key('listener_container');
      await tester.pumpWidget(
        StateListener<int>(
          source: (_) => counter,
          listener: (_, _) {},
          child: const SizedBox(key: targetKey),
        ),
      );
      expect(find.byKey(targetKey), findsOneWidget);
    });

    testWidgets('calls listener on initialization when flag is true', (
      tester,
    ) async {
      final CounterSource source = CounterSource();
      final List<int> states = [];

      await tester.pumpWidget(
        StateListener<int>(
          source: (_) => source,
          callListenerOnInit: true,
          listener: (_, state) => states.add(state),
          child: const SizedBox(),
        ),
      );

      // Verification needs post frame loop processing
      await tester.pump();
      expect(states, [0]);
    });

    testWidgets('calls listener on single state change', (tester) async {
      final CounterSource source = CounterSource();
      final List<int> states = [];
      const List<int> expectedStates = [1];
      await tester.pumpWidget(
        StateListener<int>(
          source: (_) => source,
          listener: (_, state) => states.add(state),
          child: const SizedBox(),
        ),
      );

      source.increment();
      await tester.pump();
      expect(states, expectedStates);
    });

    testWidgets(
      'updates when the source is changed at runtime to a different source '
      'and unsubscribes from old source',
      (tester) async {
        int listenerCallCount = 0;
        int? latestState;

        final CounterSource sourceOne = CounterSource();
        final CounterSource sourceTwo = CounterSource(10); // initial value 10

        final Finder incrementFinder = find.byKey(listenerIncrementButtonKey);
        final Finder resetFinder = find.byKey(listenerResetButtonKey);

        await tester.pumpWidget(
          MyApp(
            source: sourceOne,
            newSource: sourceTwo,
            onListenerCalled: (_, state) {
              listenerCallCount++;
              latestState = state;
            },
          ),
        );

        await tester.tap(incrementFinder);
        await tester.pump();
        expect(listenerCallCount, 1);
        expect(latestState, 1);

        await tester.tap(incrementFinder);
        await tester.pump();
        expect(listenerCallCount, 2);
        expect(latestState, 2);

        // Replace the source at runtime.
        await tester.tap(resetFinder);
        await tester.pump();

        // Incrementing new instance channel
        await tester.tap(incrementFinder);
        await tester.pump();
        expect(listenerCallCount, 3);
        expect(latestState, 11);
      },
    );

    testWidgets(
      'filters queued notifications with listenWhen while advancing the baseline',
      (tester) async {
        final TestSource<int> field = TestSource(0);
        final List<int> states = [];
        final List<int> previousStates = [];
        final List<int> currentStates = [];

        await tester.pumpWidget(
          StateListener<int>(
            source: (_) => field,
            callListenerOnInit: true,
            listenWhen: (previous, current) {
              previousStates.add(previous);
              currentStates.add(current);

              // Only accept even values.
              return current.isEven;
            },
            listener: (_, state) {
              states.add(state);
            },
            child: StateChangeDuringInit(
              onInit: () {
                field
                  ..state = 1
                  ..state = 2
                  ..state = 3;
              },
            ),
          ),
        );

        expect(states, [0, 2]);
        expect(previousStates, [0, 1, 2]);
        expect(currentStates, [1, 2, 3]);
      },
    );

    testWidgets(
      'Does not trigger a framework crash (markNeedsBuild error) when a side-effect listener '
      'runs inside the state builder loop and successfully executes the side-effect',
      (tester) async {
        final CounterSource counter = CounterSource();

        await tester.pumpWidget(
          TestApp(
            home: StateListener<int>(
              source: (_) => counter,
              listenWhen: (previous, current) => true,
              listener: (context, state) {
                showGeneralDialog<void>(
                  context: context,
                  pageBuilder: (_, _, _) => const Text('Popup Dialog'),
                );
              },
              child: const SizedBox(),
            ),
          ),
        );

        counter.increment();
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(find.text('Popup Dialog'), findsOneWidget);
      },
    );

    testWidgets('overrides debugFillProperties', (tester) async {
      final DiagnosticPropertiesBuilder builder = DiagnosticPropertiesBuilder();
      final CounterSource counter = CounterSource();

      StateListener(
        callListenerOnInit: true,
        source: (_) => counter,
        listener: (context, state) {},
        listenWhen: (previous, current) => previous != current,
        child: const SizedBox(),
      ).debugFillProperties(builder);

      final List<String> description = builder.properties
          .where((node) => !node.isFiltered(DiagnosticLevel.info))
          .map((node) => node.toString())
          .toList();

      expect(description, contains('has source'));

      expect(description, contains('has listener'));

      expect(description, contains('has listenWhen'));

      expect(description, contains('callListenerOnInit: true'));
    });
  });
}
