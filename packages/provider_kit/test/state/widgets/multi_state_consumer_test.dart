// ignore_for_file: invalid_use_of_protected_member

import 'package:change_notifier_kit/change_notifier_kit.dart'
    as core
    show StateField, StateListenable;
import 'package:flutter/foundation.dart'
    show ChangeNotifier, DiagnosticLevel, DiagnosticPropertiesBuilder;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:provider_kit/provider_kit.dart';

Widget _host(Widget child) {
  return Directionality(textDirection: TextDirection.ltr, child: child);
}

class _CounterNotifier extends ChangeNotifier
    implements core.StateListenable<int> {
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
  _SelectableOwner() : selected = core.StateField<int>(10);

  final core.StateField<int> selected;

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
  group('StateConsumer.multi Provider integration', () {
    testWidgets(
      'combines multiple Provider dependencies and filters rebuilds and listener notifications independently',
      (tester) async {
        final counter = _CounterNotifier(5);
        final owner = _SelectableOwner();
        final buildStates = <({int count, int selected})>[];
        final listenerStates = <({int count, int selected})>[];
        final rebuildTransitions =
            <(({int count, int selected}), ({int count, int selected}))>[];
        final listenTransitions =
            <(({int count, int selected}), ({int count, int selected}))>[];

        const consumerKey = Key('multi_consumer');
        const childKey = Key('multi_consumer_child');

        await tester.pumpWidget(
          _host(
            ChangeNotifierProvider<_CounterNotifier>.value(
              value: counter,
              child: ChangeNotifierProvider<_SelectableOwner>.value(
                value: owner,
                child: StateConsumer.multi(
                  key: consumerKey,
                  listenables: () => (
                    count: of<_CounterNotifier>().watch,
                    selected: of<_SelectableOwner>().selected.watch,
                  ),
                  callListenerOnInit: true,
                  rebuildWhen: (previous, current) {
                    rebuildTransitions.add((previous, current));
                    return previous.count != current.count;
                  },
                  listenWhen: (previous, current) {
                    listenTransitions.add((previous, current));
                    return previous.selected != current.selected;
                  },
                  builder: (_, state, child) {
                    buildStates.add(state);
                    return Column(
                      children: [
                        Text('count:${state.count}'),
                        Text('selected:${state.selected}'),
                        ?child,
                      ],
                    );
                  },
                  listener: (_, state) => listenerStates.add(state),
                  child: const SizedBox(key: childKey),
                ),
              ),
            ),
          ),
        );

        await tester.pump();

        expect(find.byKey(consumerKey), findsOneWidget);
        expect(find.byKey(childKey), findsOneWidget);
        expect(buildStates, [(count: 5, selected: 10)]);
        expect(listenerStates, [(count: 5, selected: 10)]);

        // The builder accepts this transition; the listener rejects it.
        counter.increment();
        await tester.pump();

        expect(buildStates, [
          (count: 5, selected: 10),
          (count: 6, selected: 10),
        ]);
        expect(listenerStates, [(count: 5, selected: 10)]);

        // The listener accepts this transition; the builder rejects it.
        owner.selected.state = 11;
        await tester.pump();

        expect(buildStates, [
          (count: 5, selected: 10),
          (count: 6, selected: 10),
        ]);
        expect(listenerStates, [
          (count: 5, selected: 10),
          (count: 6, selected: 11),
        ]);
        expect(rebuildTransitions, [
          ((count: 5, selected: 10), (count: 6, selected: 10)),
          ((count: 6, selected: 10), (count: 6, selected: 11)),
        ]);
        expect(listenTransitions, [
          ((count: 5, selected: 10), (count: 6, selected: 10)),
          ((count: 6, selected: 10), (count: 6, selected: 11)),
        ]);

        await tester.pumpWidget(const SizedBox());
        expect(counter.hasListeners, isFalse);
        expect(owner.selected.hasListeners, isFalse);
        counter.dispose();
        owner.dispose();
      },
    );

    testWidgets(
      'preserves the child subtree while the combined state rebuilds',
      (tester) async {
        final counter = _CounterNotifier(1);
        final owner = _SelectableOwner();
        var childBuildCount = 0;
        final buildStates = <({int count, int selected})>[];

        await tester.pumpWidget(
          _host(
            ChangeNotifierProvider<_CounterNotifier>.value(
              value: counter,
              child: ChangeNotifierProvider<_SelectableOwner>.value(
                value: owner,
                child: StateConsumer.multi(
                  listenables: () => (
                    count: of<_CounterNotifier>().watch,
                    selected: of<_SelectableOwner>().selected.watch,
                  ),
                  builder: (_, state, child) {
                    buildStates.add(state);
                    return Column(
                      children: [
                        Text('${state.count}:${state.selected}'),
                        ?child,
                      ],
                    );
                  },
                  listener: (_, _) {},
                  child: Builder(
                    builder: (_) {
                      childBuildCount++;
                      return const Text('static child');
                    },
                  ),
                ),
              ),
            ),
          ),
        );

        expect(childBuildCount, 1);
        expect(buildStates, [(count: 1, selected: 10)]);

        counter.increment();
        await tester.pump();

        owner.selected.state = 11;
        await tester.pump();

        expect(buildStates, [
          (count: 1, selected: 10),
          (count: 2, selected: 10),
          (count: 2, selected: 11),
        ]);
        expect(childBuildCount, 1);
        expect(find.text('static child'), findsOneWidget);

        await tester.pumpWidget(const SizedBox());
        counter.dispose();
        owner.dispose();
      },
    );

    test('multi returns the expected StateConsumer<T> public type', () {
      final StateConsumer<({int count, int selected})> consumer =
          StateConsumer.multi(
            listenables: () => (count: 0, selected: 0),
            builder: (_, state, child) => child ?? const SizedBox(),
            listener: (_, _) {},
            child: const SizedBox(),
          );

      expect(consumer, isA<StateConsumer<({int count, int selected})>>());
    });

    test('exposes multi-consumer configuration diagnostics', () {
      final counter = _CounterNotifier();
      final properties = DiagnosticPropertiesBuilder();

      StateConsumer.multi(
        listenables: () => of<_CounterNotifier>().watch,
        builder: (_, state, child) => child ?? Text('$state'),
        listener: (_, _) {},
        rebuildWhen: (previous, current) => previous != current,
        listenWhen: (previous, current) => previous != current,
        callListenerOnInit: true,
        child: const SizedBox(),
      ).debugFillProperties(properties);

      final description = _diagnosticDescription(properties);

      expect(description.any((value) => value.contains('listenables')), isTrue);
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

      counter.dispose();
    });
  });
}
