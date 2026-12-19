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

class _CounterNotifier extends ChangeNotifier
    implements StateListenable<int> {
  _CounterNotifier([this._state = 0]);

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

List<String> _diagnosticDescription(DiagnosticPropertiesBuilder builder) {
  return builder.properties
      .where((node) => !node.isFiltered(DiagnosticLevel.info))
      .map((node) => node.toString())
      .toList();
}

void main() {
  group('StateListener.multi Provider integration', () {
    testWidgets('requires a child', (tester) async {
      final counter = _CounterNotifier();

      await tester.pumpWidget(
        _host(
          ChangeNotifierProvider<_CounterNotifier>.value(
            value: counter,
            child: StateListener.multi(
              listenables: () => of<_CounterNotifier>().watch,
              listener: (_, _) {},
            ),
          ),
        ),
      );

      expect(
        tester.takeException(),
        isA<AssertionError>().having(
          (error) => error.message,
          'message',
          'StateListener<int>.multi requires a child.',
        ),
      );

      await tester.pumpWidget(const SizedBox());
      counter.dispose();
    });

    test('multi returns a SingleChildWidget-compatible StateListener', () {
      final StateListener<int> listener = StateListener.multi(
        listenables: () => 0,
        listener: (_, _) {},
        child: const SizedBox(),
      );

      expect(listener, isA<StateListener<int>>());
      expect(listener, isA<SingleChildWidget>());
    });
    testWidgets(
      'resolves a provider dependency and forwards listener configuration',
      (tester) async {
        final counter = _CounterNotifier();
        final states = <int>[];
        final transitions = <(int, int)>[];

        const childKey = Key('multi_listener_child');

        const listenerKey = Key('multi_listener');

        await tester.pumpWidget(
          _host(
            ChangeNotifierProvider<_CounterNotifier>.value(
              value: counter,
              child: StateListener.multi(
                key: listenerKey,
                listenables: () => of<_CounterNotifier>().watch,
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

        // The initial combined state is delivered when explicitly enabled.
        expect(states, [0]);
        expect(find.byKey(childKey), findsOneWidget);
        expect(find.byKey(listenerKey), findsOneWidget);

        counter.increment();
        await tester.pump();

        // The odd state is filtered from the listener.
        expect(states, [0]);

        counter.increment();
        await tester.pump();

        expect(transitions, [(0, 1), (1, 2)]);
        expect(states, [0, 2]);

        await tester.pumpWidget(const SizedBox());
        expect(counter.hasListeners, isFalse);
        counter.dispose();
      },
    );

    testWidgets('combines dependencies resolved from multiple providers', (
      tester,
    ) async {
      final counter = _CounterNotifier(5);
      final owner = _SelectableOwner();
      final states = <({int count, int selected})>[];

      await tester.pumpWidget(
        _host(
          ChangeNotifierProvider<_CounterNotifier>.value(
            value: counter,
            child: ChangeNotifierProvider<_SelectableOwner>.value(
              value: owner,
              child: StateListener.multi(
                listenables: () => (
                  count: of<_CounterNotifier>().watch,
                  selected: of<_SelectableOwner>().selected.watch,
                ),
                listener: (_, state) => states.add(state),
                child: const SizedBox(),
              ),
            ),
          ),
        ),
      );

      expect(states, isEmpty);

      counter.increment();
      await tester.pump();

      expect(states, [(count: 6, selected: 10)]);

      owner.selected.state = 11;
      await tester.pump();

      expect(states, [(count: 6, selected: 10), (count: 6, selected: 11)]);

      await tester.pumpWidget(const SizedBox());
      expect(owner.selected.hasListeners, isFalse);
      counter.dispose();
      owner.dispose();
    });

    test('exposes multi-listener configuration diagnostics', () {
      final counter = _CounterNotifier();
      final widget = StateListener.multi(
        listenables: () => counter.watch,
        listener: (_, _) {},
        listenWhen: (previous, current) => previous != current,
        callListenerOnInit: true,
        child: const SizedBox(),
      );

      final builder = DiagnosticPropertiesBuilder();
      widget.debugFillProperties(builder);

      final description = _diagnosticDescription(builder);

      expect(description.any((value) => value.contains('listenables')), isTrue);
      expect(description.any((value) => value.contains('listener')), isTrue);
      expect(description.any((value) => value.contains('listenWhen')), isTrue);
      expect(
        description.any(
          (value) =>
              value.contains('callListenerOnInit') && value.contains('true'),
        ),
        isTrue,
      );

      counter.dispose();
    });
  });
}
