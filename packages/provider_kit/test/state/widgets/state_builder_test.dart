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

class _TestProviderStateBuilderBase
    extends ProviderStateBuilderBase<Object, int> {
  const _TestProviderStateBuilderBase({super.listenable, super.selector});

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
  group('StateBuilder Provider integration', () {
    group('direct', () {
      testWidgets(
        'builds from the explicit listenable and forwards its public configuration',
        (tester) async {
          final notifier = _CounterNotifier();
          final states = <int>[];
          final transitions = <(int, int)>[];

          const builderKey = Key('direct_builder');
          const childKey = Key('direct_builder_child');

          await tester.pumpWidget(
            _host(
              StateBuilder<int>(
                key: builderKey,
                listenable: notifier,
                rebuildWhen: (previous, current) {
                  transitions.add((previous, current));
                  return current.isEven;
                },
                builder: (context, state, child) {
                  states.add(state);
                  return Column(children: [Text('$state'), ?child]);
                },
                child: const SizedBox(key: childKey),
              ),
            ),
          );

          expect(states, [0]);
          expect(find.byKey(builderKey), findsOneWidget);
          expect(find.byKey(childKey), findsOneWidget);
          expect(find.text('0'), findsOneWidget);

          notifier.increment();
          await tester.pump();

          // Odd values are rejected by rebuildWhen.
          expect(transitions, [(0, 1)]);
          expect(states, [0]);
          expect(find.text('0'), findsOneWidget);

          notifier.increment();
          await tester.pump();

          expect(transitions, [(0, 1), (1, 2)]);
          expect(states, [0, 2]);
          expect(find.text('2'), findsOneWidget);
          expect(find.byKey(childKey), findsOneWidget);

          await tester.pumpWidget(const SizedBox());
          expect(notifier.hasListeners, isFalse);
          notifier.dispose();
        },
      );
    });

    group('.of', () {
      testWidgets(
        'resolves the provider and forwards its public configuration',
        (tester) async {
          final notifier = _CounterNotifier();
          final states = <int>[];
          final transitions = <(int, int)>[];

          const builderKey = Key('of_builder');
          const childKey = Key('of_builder_child');

          await tester.pumpWidget(
            _host(
              ChangeNotifierProvider<_CounterNotifier>.value(
                value: notifier,
                child: StateBuilder.of<_CounterNotifier, int>(
                  key: builderKey,
                  rebuildWhen: (previous, current) {
                    transitions.add((previous, current));
                    return current.isEven;
                  },
                  builder: (context, state, child) {
                    states.add(state);
                    return Column(children: [Text('$state'), ?child]);
                  },
                  child: const SizedBox(key: childKey),
                ),
              ),
            ),
          );

          expect(states, [0]);
          expect(find.byKey(builderKey), findsOneWidget);
          expect(find.byKey(childKey), findsOneWidget);

          notifier.increment();
          await tester.pump();

          expect(transitions, [(0, 1)]);
          expect(states, [0]);

          notifier.increment();
          await tester.pump();

          expect(transitions, [(0, 1), (1, 2)]);
          expect(states, [0, 2]);
          expect(find.text('2'), findsOneWidget);

          await tester.pumpWidget(const SizedBox());
          expect(notifier.hasListeners, isFalse);
          notifier.dispose();
        },
      );
    });

    group('.select', () {
      testWidgets(
        'resolves the selected nested listenable and forwards its configuration',
        (tester) async {
          final owner = _SelectableOwner();
          final states = <int>[];
          final transitions = <(int, int)>[];

          const builderKey = Key('select_builder');
          const childKey = Key('select_builder_child');

          await tester.pumpWidget(
            _host(
              ChangeNotifierProvider<_SelectableOwner>.value(
                value: owner,
                child: StateBuilder.select<_SelectableOwner, int>(
                  key: builderKey,
                  selector: (notifier) => notifier.selected,
                  rebuildWhen: (previous, current) {
                    transitions.add((previous, current));
                    return current.isEven;
                  },
                  builder: (context, state, child) {
                    states.add(state);
                    return Column(children: [Text('$state'), ?child]);
                  },
                  child: const SizedBox(key: childKey),
                ),
              ),
            ),
          );

          expect(states, [10]);
          expect(find.byKey(builderKey), findsOneWidget);
          expect(find.byKey(childKey), findsOneWidget);

          owner.selected.state = 11;
          await tester.pump();

          // The odd value is rejected by rebuildWhen.
          expect(transitions, [(10, 11)]);
          expect(states, [10]);

          owner.selected.state = 12;
          await tester.pump();

          expect(transitions, [(10, 11), (11, 12)]);
          expect(states, [10, 12]);
          expect(find.text('12'), findsOneWidget);

          await tester.pumpWidget(const SizedBox());
          expect(owner.selected.hasListeners, isFalse);
          owner.dispose();
        },
      );
    });

    group('public API contract', () {
      test('direct, of and select return StateBuilder widgets', () {
        final notifier = _CounterNotifier();
        final StateBuilder<int> direct = StateBuilder<int>(
          listenable: notifier,
          builder: (_, state, child) => child ?? const SizedBox(),
        );

        final StateBuilder<int> of = StateBuilder.of<_CounterNotifier, int>(
          builder: (_, state, child) => child ?? const SizedBox(),
        );

        final StateBuilder<int> select =
            StateBuilder.select<_SelectableOwner, int>(
              selector: (owner) => owner.selected,
              builder: (_, state, child) => child ?? const SizedBox(),
            );

        expect(direct, isA<StateBuilder<int>>());
        expect(of, isA<StateBuilder<int>>());
        expect(select, isA<StateBuilder<int>>());

        notifier.dispose();
      });
    });

    group('StateBuilderBase', () {
      test('asserts when both listenable and selector are provided', () {
        final notifier = _CounterNotifier();

        StateListenable<int> selector(Object _) => notifier;

        expect(
          () => _TestProviderStateBuilderBase(
            listenable: notifier,
            selector: selector,
          ),
          throwsAssertionError,
        );

        notifier.dispose();
      });
    });

    group('diagnostics', () {
      test('direct exposes listenable, builder and rebuild configuration', () {
        final notifier = _CounterNotifier();
        final builder = DiagnosticPropertiesBuilder();

        StateBuilder<int>(
          listenable: notifier,
          rebuildWhen: (previous, current) => previous != current,
          builder: (_, state, child) => child ?? const SizedBox(),
          child: const SizedBox(),
        ).debugFillProperties(builder);

        final description = _diagnosticDescription(builder);

        expect(
          description.any((value) => value.startsWith('listenable:')),
          isTrue,
        );
        expect(description, contains('has builder'));
        expect(description, contains('has rebuildWhen'));
        expect(description.any((value) => value.startsWith('child:')), isTrue);

        notifier.dispose();
      });

      test('of exposes builder and rebuild configuration diagnostics', () {
        final builder = DiagnosticPropertiesBuilder();

        StateBuilder.of<_CounterNotifier, int>(
          rebuildWhen: (previous, current) => previous != current,
          builder: (_, state, child) => child ?? const SizedBox(),
        ).debugFillProperties(builder);

        final description = _diagnosticDescription(builder);

        expect(description, contains('has builder'));
        expect(description, contains('has rebuildWhen'));
      });

      test('select exposes builder, selector and rebuild diagnostics', () {
        final builder = DiagnosticPropertiesBuilder();

        StateBuilder.select<_SelectableOwner, int>(
          selector: (owner) => owner.selected,
          rebuildWhen: (previous, current) => previous != current,
          builder: (_, state, child) => child ?? const SizedBox(),
        ).debugFillProperties(builder);

        final description = _diagnosticDescription(builder);

        expect(description, contains('has builder'));
        expect(description, contains('has selector'));
        expect(description, contains('has rebuildWhen'));
      });
    });
  });
}
