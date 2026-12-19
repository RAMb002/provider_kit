// ignore_for_file: invalid_use_of_protected_member

import 'package:flutter/foundation.dart'
    show ChangeNotifier, DiagnosticLevel, DiagnosticPropertiesBuilder;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nested/nested.dart';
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

  void increment() {
    _state++;
    notifyListeners();
  }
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

class _TestProviderStateListenerBase
    extends ProviderStateListenerBase<Object, int> {
  const _TestProviderStateListenerBase({super.listenable, super.selector});

  @override
  void onStateChange(BuildContext context, int state) {}
}

List<String> _diagnosticDescription(DiagnosticPropertiesBuilder builder) {
  return builder.properties
      .where((node) => !node.isFiltered(DiagnosticLevel.info))
      .map((node) => node.toString())
      .toList();
}

void main() {
  group('StateListener Provider integration', () {
    group('direct constructor', () {
      testWidgets(
        'uses the explicit listenable and forwards its public configuration',
        (tester) async {
          final notifier = _CounterNotifier();
          final states = <int>[];
          final transitions = <(int, int)>[];

          const listenerKey = Key('direct_listener');
          const childKey = Key('direct_child');

          // No Provider is installed above this widget. The direct facade
          // must use the supplied listenable without resolving a Provider.
          await tester.pumpWidget(
            _host(
              StateListener<int>(
                key: listenerKey,
                listenable: notifier,
                callListenerOnInit: true,
                listenWhen: (previous, current) {
                  transitions.add((previous, current));
                  return current.isEven;
                },
                listener: (_, state) => states.add(state),
                child: const SizedBox(key: childKey),
              ),
            ),
          );

          await tester.pump();

          expect(states, [0]);
          expect(find.byKey(listenerKey), findsOneWidget);
          expect(find.byKey(childKey), findsOneWidget);

          notifier.increment();
          await tester.pump();

          // Odd values are filtered by listenWhen.
          expect(states, [0]);

          notifier.increment();
          await tester.pump();

          expect(transitions, [(0, 1), (1, 2)]);
          expect(states, [0, 2]);

          await tester.pumpWidget(const SizedBox());

          // The ProviderKit facade must release the core subscription.
          expect(notifier.hasListeners, isFalse);
          notifier.dispose();
        },
      );

      test('exposes direct-listenable diagnostics', () {
        final notifier = _CounterNotifier();
        final builder = DiagnosticPropertiesBuilder();

        StateListener<int>(
          listenable: notifier,
          callListenerOnInit: true,
          listenWhen: (previous, current) => previous != current,
          listener: (_, _) {},
          child: const SizedBox(),
        ).debugFillProperties(builder);

        final description = _diagnosticDescription(builder);
        expect(
          description.any((value) => value.startsWith('listenable:')),
          isTrue,
        );

        expect(description, contains('has listener'));
        expect(description, contains('has listenWhen'));
        expect(description, contains('callListenerOnInit: true'));

        notifier.dispose();
      });
    });

    group('.of', () {
      testWidgets(
        'resolves the provider and forwards its public configuration',
        (tester) async {
          final notifier = _CounterNotifier();
          final states = <int>[];
          final transitions = <(int, int)>[];

          const listenerKey = Key('of_listener');
          const childKey = Key('of_child');

          await tester.pumpWidget(
            _host(
              ChangeNotifierProvider<_CounterNotifier>.value(
                value: notifier,
                child: StateListener.of<_CounterNotifier, int>(
                  key: listenerKey,
                  callListenerOnInit: true,
                  listenWhen: (previous, current) {
                    transitions.add((previous, current));
                    return current.isEven;
                  },
                  listener: (_, state) => states.add(state),
                  child: const SizedBox(key: childKey),
                ),
              ),
            ),
          );

          // The initial callback is delivered.
          await tester.pump();

          expect(states, [0]);
          expect(find.byKey(listenerKey), findsOneWidget);
          expect(find.byKey(childKey), findsOneWidget);

          notifier.increment();
          await tester.pump();

          // Odd values are rejected by listenWhen.
          expect(states, [0]);

          notifier.increment();
          await tester.pump();

          expect(transitions, [(0, 1), (1, 2)]);
          expect(states, [0, 2]);

          await tester.pumpWidget(const SizedBox());

          expect(notifier.hasListeners, isFalse);
          notifier.dispose();
        },
      );
    });

    group('.select', () {
      testWidgets(
        'resolves the selected listenable and forwards its public configuration',
        (tester) async {
          final owner = _SelectableOwner();
          final states = <int>[];
          final transitions = <(int, int)>[];

          const listenerKey = Key('select_listener');
          const childKey = Key('select_child');

          await tester.pumpWidget(
            _host(
              ChangeNotifierProvider<_SelectableOwner>.value(
                value: owner,
                child: StateListener.select<_SelectableOwner, int>(
                  key: listenerKey,
                  selector: (notifier) => notifier.selected,
                  callListenerOnInit: true,
                  listenWhen: (previous, current) {
                    transitions.add((previous, current));
                    return current.isEven;
                  },
                  listener: (_, state) => states.add(state),
                  child: const SizedBox(key: childKey),
                ),
              ),
            ),
          );

          await tester.pump();

          expect(states, [10]);
          expect(find.byKey(listenerKey), findsOneWidget);
          expect(find.byKey(childKey), findsOneWidget);

          owner.selected.state = 11;
          await tester.pump();

          // The odd value is filtered.
          expect(states, [10]);

          owner.selected.state = 12;
          await tester.pump();

          expect(transitions, [(10, 11), (11, 12)]);
          expect(states, [10, 12]);

          await tester.pumpWidget(const SizedBox());

          expect(owner.selected.hasListeners, isFalse);
          owner.dispose();
        },
      );
    });

    group('public API contract', () {
      test(
        'of and select return SingleChildWidget-compatible StateListeners',
        () {
          // Verify that optional configuration parameters can be omitted.
          final StateListener<int> ofListener =
              StateListener.of<_CounterNotifier, int>(
                listener: (_, _) {},
                child: const SizedBox(),
              );

          final StateListener<int> selectListener =
              StateListener.select<_SelectableOwner, int>(
                selector: (owner) => owner.selected,
                listener: (_, _) {},
                child: const SizedBox(),
              );

          expect(ofListener, isA<StateListener<int>>());
          expect(ofListener, isA<SingleChildWidget>());

          expect(selectListener, isA<StateListener<int>>());
          expect(selectListener, isA<SingleChildWidget>());
        },
      );
    });

    group('StateListenerBase', () {
      test('asserts when both listenable and selector are provided', () {
        final notifier = _CounterNotifier();

        StateListenable<int> selector(Object _) => notifier;

        expect(
          () => _TestProviderStateListenerBase(
            listenable: notifier,
            selector: selector,
          ),
          throwsAssertionError,
        );

        notifier.dispose();
      });
    });

    group('diagnostics', () {
      test('of exposes listener and configuration diagnostics', () {
        final builder = DiagnosticPropertiesBuilder();

        StateListener.of<_CounterNotifier, int>(
          callListenerOnInit: true,
          listenWhen: (previous, current) => previous != current,
          listener: (_, _) {},
          child: const SizedBox(),
        ).debugFillProperties(builder);

        final description = _diagnosticDescription(builder);

        expect(description, contains('has listener'));
        expect(description, contains('has listenWhen'));
        expect(description, contains('callListenerOnInit: true'));
      });

      test(
        'select exposes listener, selector and configuration diagnostics',
        () {
          final builder = DiagnosticPropertiesBuilder();

          StateListener.select<_SelectableOwner, int>(
            selector: (owner) => owner.selected,
            callListenerOnInit: true,
            listenWhen: (previous, current) => previous != current,
            listener: (_, _) {},
            child: const SizedBox(),
          ).debugFillProperties(builder);

          final description = _diagnosticDescription(builder);

          expect(description, contains('has listener'));
          expect(description, contains('has selector'));
          expect(description, contains('has listenWhen'));
          expect(description, contains('callListenerOnInit: true'));
        },
      );
    });
  });
}
