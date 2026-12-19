// ignore_for_file: invalid_use_of_protected_member

import 'package:change_notifier_kit/change_notifier_kit.dart'
    as core
    show StateField, StateListenable, StateListenableWatch;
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

class _ProfileOwner extends ChangeNotifier {
  _ProfileOwner() : profile = core.StateField<int>(10);

  final core.StateField<int> profile;

  @override
  void dispose() {
    profile.dispose();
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
  group('StateBuilder.multi Provider integration', () {
    testWidgets(
      'resolves multiple provider dependencies and rebuilds combined state',
      (tester) async {
        final counter = _CounterNotifier(5);
        final profile = _ProfileOwner();
        final buildStates = <({int count, int profile})>[];

        const builderKey = Key('multi_builder');
        const childKey = Key('multi_builder_child');

        await tester.pumpWidget(
          _host(
            ChangeNotifierProvider<_CounterNotifier>.value(
              value: counter,
              child: ChangeNotifierProvider<_ProfileOwner>.value(
                value: profile,
                child: StateBuilder<({int count, int profile})>.multi(
                  key: builderKey,
                  listenables: () => (
                    count: of<_CounterNotifier>().watch,
                    profile: of<_ProfileOwner>().profile.watch,
                  ),
                  builder: (context, state, child) {
                    buildStates.add(state);
                    return Column(
                      children: [
                        Text('Count: ${state.count}'),
                        Text('Profile: ${state.profile}'),
                        ?child,
                      ],
                    );
                  },
                  child: const SizedBox(key: childKey),
                ),
              ),
            ),
          ),
        );

        expect(buildStates, [(count: 5, profile: 10)]);
        expect(find.byKey(builderKey), findsOneWidget);
        expect(find.byKey(childKey), findsOneWidget);
        expect(find.text('Count: 5'), findsOneWidget);
        expect(find.text('Profile: 10'), findsOneWidget);

        counter.increment();
        await tester.pump();

        expect(buildStates, [(count: 5, profile: 10), (count: 6, profile: 10)]);
        expect(find.text('Count: 6'), findsOneWidget);

        profile.profile.state = 11;
        await tester.pump();

        expect(buildStates, [
          (count: 5, profile: 10),
          (count: 6, profile: 10),
          (count: 6, profile: 11),
        ]);
        expect(find.text('Profile: 11'), findsOneWidget);

        await tester.pumpWidget(const SizedBox());
        expect(counter.hasListeners, isFalse);
        expect(profile.profile.hasListeners, isFalse);
        counter.dispose();
        profile.dispose();
      },
    );

    testWidgets(
      'forwards rebuildWhen and rebuilds only for accepted combined-state changes',
      (tester) async {
        final counter = _CounterNotifier();
        final buildStates = <int>[];
        final transitions = <(int, int)>[];

        await tester.pumpWidget(
          _host(
            ChangeNotifierProvider<_CounterNotifier>.value(
              value: counter,
              child: StateBuilder<int>.multi(
                listenables: () => of<_CounterNotifier>().watch,
                rebuildWhen: (previous, current) {
                  transitions.add((previous, current));
                  return current.isEven;
                },
                builder: (context, state, child) {
                  buildStates.add(state);
                  return Text('$state');
                },
                child: const SizedBox(),
              ),
            ),
          ),
        );

        expect(buildStates, [0]);

        counter.increment();
        await tester.pump();

        // The odd state is rejected.
        expect(transitions, [(0, 1)]);
        expect(buildStates, [0]);
        expect(find.text('0'), findsOneWidget);

        counter.increment();
        await tester.pump();

        // The next transition is evaluated against the latest state baseline.
        expect(transitions, [(0, 1), (1, 2)]);
        expect(buildStates, [0, 2]);
        expect(find.text('2'), findsOneWidget);

        await tester.pumpWidget(const SizedBox());
        expect(counter.hasListeners, isFalse);
        counter.dispose();
      },
    );

    testWidgets(
      'passes the same child through state-driven rebuilds without rebuilding it',
      (tester) async {
        final counter = _CounterNotifier();
        final childKey = GlobalKey();
        var childBuildCount = 0;
        final buildStates = <int>[];

        final child = Builder(
          key: childKey,
          builder: (context) {
            childBuildCount++;
            return const Text('Stable child');
          },
        );

        await tester.pumpWidget(
          _host(
            ChangeNotifierProvider<_CounterNotifier>.value(
              value: counter,
              child: StateBuilder<int>.multi(
                listenables: () => of<_CounterNotifier>().watch,
                builder: (context, state, child) {
                  buildStates.add(state);
                  return Column(children: [Text('State: $state'), ?child]);
                },
                child: child,
              ),
            ),
          ),
        );

        expect(childBuildCount, 1);
        expect(find.text('Stable child'), findsOneWidget);

        counter.increment();
        await tester.pump();

        expect(buildStates, [0, 1]);
        expect(childBuildCount, 1);
        expect(find.text('State: 1'), findsOneWidget);
        expect(find.text('Stable child'), findsOneWidget);

        await tester.pumpWidget(const SizedBox());
        expect(counter.hasListeners, isFalse);
        counter.dispose();
      },
    );

    test(
      'multi returns a StateBuilder with the requested combined-state type',
      () {
        final StateBuilder<int> builder = StateBuilder<int>.multi(
          listenables: () => 0,
          builder: (context, state, child) => Text('$state'),
        );

        expect(builder, isA<StateBuilder<int>>());
      },
    );

    test('exposes multi-builder configuration diagnostics', () {
      final counter = _CounterNotifier();
      final widget = StateBuilder<int>.multi(
        listenables: () => counter.watch,
        builder: (context, state, child) => Text('$state'),
        rebuildWhen: (previous, current) => previous != current,
        child: const SizedBox(),
      );

      final builder = DiagnosticPropertiesBuilder();
      widget.debugFillProperties(builder);

      final description = _diagnosticDescription(builder);

      expect(description.any((value) => value.contains('listenables')), isTrue);
      expect(description.any((value) => value.contains('builder')), isTrue);
      expect(description.any((value) => value.contains('rebuildWhen')), isTrue);
      expect(description.any((value) => value.contains('child')), isTrue);

      counter.dispose();
    });
  });
}
