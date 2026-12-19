// ignore_for_file: invalid_use_of_protected_member

import 'package:flutter/foundation.dart'
    show ChangeNotifier, DiagnosticLevel, DiagnosticPropertiesBuilder;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:provider_kit/provider_kit.dart';

Widget _host(Widget child) {
  return Directionality(textDirection: TextDirection.ltr, child: child);
}

class _CounterNotifier extends ChangeNotifier implements StateListenable<int> {
  _CounterNotifier() : _state = 0;

  int _state;

  @override
  int get state => _state;

  void setState(int value) {
    _state = value;
    notifyListeners();
  }

  void increment() => setState(_state + 1);
}

class _SelectableOwner extends ChangeNotifier {
  _SelectableOwner() : selected = StateField<int>(10);

  final StateField<int> selected;

  @override
  void dispose() {
    selected.dispose();
    super.dispose();
  }
}

class _TestProviderStateConsumerBase
    extends ProviderStateConsumerBase<Object, int> {
  const _TestProviderStateConsumerBase({super.listenable, super.selector});

  @override
  void onStateChange(BuildContext context, int state) {}

  @override
  Widget build(BuildContext context, int state, Widget? child) {
    return Container();
  }
}

List<String> _diagnosticDescription(DiagnosticPropertiesBuilder builder) {
  return builder.properties
      .where((node) => !node.isFiltered(DiagnosticLevel.info))
      .map((node) => node.toString())
      .toList();
}

void main() {
  group('StateConsumer Provider integration', () {
    group('direct constructor', () {
      testWidgets(
        'forwards configuration and applies rebuildWhen and listenWhen independently',
        (tester) async {
          final notifier = _CounterNotifier();
          final buildStates = <int>[];
          final listenerStates = <int>[];
          final rebuildTransitions = <(int, int)>[];
          final listenTransitions = <(int, int)>[];

          const consumerKey = Key('direct_consumer');
          const childKey = Key('direct_consumer_child');

          await tester.pumpWidget(
            _host(
              StateConsumer<int>(
                key: consumerKey,
                listenable: notifier,
                callListenerOnInit: true,
                rebuildWhen: (previous, current) {
                  rebuildTransitions.add((previous, current));
                  return current == 1;
                },
                listenWhen: (previous, current) {
                  listenTransitions.add((previous, current));
                  return current == 2;
                },
                builder: (_, state, child) {
                  buildStates.add(state);
                  return Column(children: [Text('state:$state'), ?child]);
                },
                listener: (_, state) => listenerStates.add(state),
                child: const SizedBox(key: childKey),
              ),
            ),
          );

          await tester.pump();

          expect(find.byKey(consumerKey), findsOneWidget);
          expect(find.byKey(childKey), findsOneWidget);
          expect(buildStates, [0]);
          expect(listenerStates, [0]);

          // The builder accepts state 1; the listener rejects it.
          notifier.setState(1);
          await tester.pump();

          expect(buildStates, [0, 1]);
          expect(listenerStates, [0]);

          // The listener accepts state 2; the builder rejects it.
          notifier.setState(2);
          await tester.pump();

          expect(buildStates, [0, 1]);
          expect(listenerStates, [0, 2]);
          expect(rebuildTransitions, [(0, 1), (1, 2)]);
          expect(listenTransitions, [(0, 1), (1, 2)]);
          expect(find.text('state:1'), findsOneWidget);

          await tester.pumpWidget(const SizedBox());
          expect(notifier.hasListeners, isFalse);
          notifier.dispose();
        },
      );
    });

    group('.of', () {
      testWidgets(
        'resolves the provided StateListenable and forwards consumer configuration',
        (tester) async {
          final notifier = _CounterNotifier();
          final buildStates = <int>[];
          final listenerStates = <int>[];
          final rebuildTransitions = <(int, int)>[];
          final listenTransitions = <(int, int)>[];

          const consumerKey = Key('of_consumer');
          const childKey = Key('of_consumer_child');

          await tester.pumpWidget(
            _host(
              ChangeNotifierProvider<_CounterNotifier>.value(
                value: notifier,
                child: StateConsumer.of<_CounterNotifier, int>(
                  key: consumerKey,
                  callListenerOnInit: true,
                  rebuildWhen: (previous, current) {
                    rebuildTransitions.add((previous, current));
                    return current == 1;
                  },
                  listenWhen: (previous, current) {
                    listenTransitions.add((previous, current));
                    return current == 2;
                  },
                  builder: (_, state, child) {
                    buildStates.add(state);
                    return Column(children: [Text('of:$state'), ?child]);
                  },
                  listener: (_, state) => listenerStates.add(state),
                  child: const SizedBox(key: childKey),
                ),
              ),
            ),
          );

          await tester.pump();

          expect(find.byKey(consumerKey), findsOneWidget);
          expect(find.byKey(childKey), findsOneWidget);
          expect(buildStates, [0]);
          expect(listenerStates, [0]);

          notifier.setState(1);
          await tester.pump();

          expect(buildStates, [0, 1]);
          expect(listenerStates, [0]);

          notifier.setState(2);
          await tester.pump();

          expect(buildStates, [0, 1]);
          expect(listenerStates, [0, 2]);
          expect(rebuildTransitions, [(0, 1), (1, 2)]);
          expect(listenTransitions, [(0, 1), (1, 2)]);

          await tester.pumpWidget(const SizedBox());
          expect(notifier.hasListeners, isFalse);
          notifier.dispose();
        },
      );
    });

    group('.select', () {
      testWidgets(
        'selects a nested StateListenable and applies rebuild and listener filters',
        (tester) async {
          final owner = _SelectableOwner();
          final buildStates = <int>[];
          final listenerStates = <int>[];
          final rebuildTransitions = <(int, int)>[];
          final listenTransitions = <(int, int)>[];

          const consumerKey = Key('select_consumer');
          const childKey = Key('select_consumer_child');

          await tester.pumpWidget(
            _host(
              ChangeNotifierProvider<_SelectableOwner>.value(
                value: owner,
                child: StateConsumer.select<_SelectableOwner, int>(
                  key: consumerKey,
                  selector: (notifier) => notifier.selected,
                  callListenerOnInit: true,
                  rebuildWhen: (previous, current) {
                    rebuildTransitions.add((previous, current));
                    return current == 11;
                  },
                  listenWhen: (previous, current) {
                    listenTransitions.add((previous, current));
                    return current == 12;
                  },
                  builder: (_, state, child) {
                    buildStates.add(state);
                    return Column(children: [Text('selected:$state'), ?child]);
                  },
                  listener: (_, state) => listenerStates.add(state),
                  child: const SizedBox(key: childKey),
                ),
              ),
            ),
          );

          await tester.pump();

          expect(find.byKey(consumerKey), findsOneWidget);
          expect(find.byKey(childKey), findsOneWidget);
          expect(buildStates, [10]);
          expect(listenerStates, [10]);

          // The builder accepts 11; the listener rejects it.
          owner.selected.state = 11;
          await tester.pump();

          expect(buildStates, [10, 11]);
          expect(listenerStates, [10]);

          // The listener accepts 12; the builder rejects it.
          owner.selected.state = 12;
          await tester.pump();

          expect(buildStates, [10, 11]);
          expect(listenerStates, [10, 12]);
          expect(rebuildTransitions, [(10, 11), (11, 12)]);
          expect(listenTransitions, [(10, 11), (11, 12)]);

          await tester.pumpWidget(const SizedBox());
          expect(owner.selected.hasListeners, isFalse);
          owner.dispose();
        },
      );
    });

    group('public API contract', () {
      test('direct, of and select return StateConsumer<T>', () {
        final notifier = _CounterNotifier();
        final owner = _SelectableOwner();

        final StateConsumer<int> direct = StateConsumer<int>(
          listenable: notifier,
          builder: (_, state, child) => child ?? Text('$state'),
          listener: (_, _) {},
          child: const SizedBox(),
        );

        final StateConsumer<int> of = StateConsumer.of<_CounterNotifier, int>(
          builder: (_, state, child) => child ?? Text('$state'),
          listener: (_, _) {},
          child: const SizedBox(),
        );

        final StateConsumer<int> select =
            StateConsumer.select<_SelectableOwner, int>(
              selector: (value) => value.selected,
              builder: (_, state, child) => child ?? Text('$state'),
              listener: (_, _) {},
              child: const SizedBox(),
            );

        expect(direct, isA<StateConsumer<int>>());
        expect(of, isA<StateConsumer<int>>());
        expect(select, isA<StateConsumer<int>>());

        notifier.dispose();
        owner.dispose();
      });
    });

    group('StateConsumerBase', () {
      test('asserts when both listenable and selector are provided', () {
        final notifier = _CounterNotifier();

        StateListenable<int> selector(Object _) => notifier;

        expect(
          () => _TestProviderStateConsumerBase(
            listenable: notifier,
            selector: selector,
          ),
          throwsAssertionError,
        );

        notifier.dispose();
      });
    });
    group('diagnostics', () {
      test(
        'direct exposes listenable, builder, listener and configuration',
        () {
          final notifier = _CounterNotifier();
          final properties = DiagnosticPropertiesBuilder();

          StateConsumer<int>(
            listenable: notifier,
            builder: (_, state, child) => child ?? Text('$state'),
            listener: (_, _) {},
            rebuildWhen: (previous, current) => previous != current,
            listenWhen: (previous, current) => previous != current,
            callListenerOnInit: true,
            child: const SizedBox(),
          ).debugFillProperties(properties);

          final description = _diagnosticDescription(properties);

          expect(
            description.any((value) => value.contains('listenable')),
            isTrue,
          );
          expect(description, contains('has builder'));
          expect(description, contains('has listener'));
          expect(description, contains('has rebuildWhen'));
          expect(description, contains('has listenWhen'));
          expect(
            description.any(
              (value) =>
                  value.contains('callListenerOnInit') &&
                  value.contains('true'),
            ),
            isTrue,
          );

          notifier.dispose();
        },
      );

      test('of exposes builder, listener and configuration diagnostics', () {
        final properties = DiagnosticPropertiesBuilder();

        StateConsumer.of<_CounterNotifier, int>(
          builder: (_, state, child) => child ?? Text('$state'),
          listener: (_, _) {},
          rebuildWhen: (previous, current) => previous != current,
          listenWhen: (previous, current) => previous != current,
          callListenerOnInit: true,
          child: const SizedBox(),
        ).debugFillProperties(properties);

        final description = _diagnosticDescription(properties);

        expect(description, contains('has builder'));
        expect(description, contains('has listener'));
        expect(description, contains('has rebuildWhen'));
        expect(description, contains('has listenWhen'));
        expect(
          description.any(
            (value) =>
                value.contains('callListenerOnInit') && value.contains('true'),
          ),
          isTrue,
        );
      });

      test('select exposes selector, builder, listener and configuration', () {
        final owner = _SelectableOwner();
        final properties = DiagnosticPropertiesBuilder();

        StateConsumer.select<_SelectableOwner, int>(
          selector: (value) => value.selected,
          builder: (_, state, child) => child ?? Text('$state'),
          listener: (_, _) {},
          rebuildWhen: (previous, current) => previous != current,
          listenWhen: (previous, current) => previous != current,
          callListenerOnInit: true,
          child: const SizedBox(),
        ).debugFillProperties(properties);

        final description = _diagnosticDescription(properties);

        expect(description, contains('has selector'));
        expect(description, contains('has builder'));
        expect(description, contains('has listener'));
        expect(description, contains('has rebuildWhen'));
        expect(description, contains('has listenWhen'));
        expect(
          description.any(
            (value) =>
                value.contains('callListenerOnInit') && value.contains('true'),
          ),
          isTrue,
        );

        owner.dispose();
      });
    });
  });
}
