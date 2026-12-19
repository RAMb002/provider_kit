
// ignore_for_file: invalid_use_of_protected_member

import 'package:change_notifier_kit/change_notifier_kit.dart'
    as core
    show StateListenable;
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:provider_kit/provider_kit.dart';

void main() {
  Widget wrap(Widget child) {
    return Directionality(
      textDirection: TextDirection.ltr,
      child: child,
    );
  }

  group('WatchBuilder - Provider integration', () {
    testWidgets('resolves and watches a provider using of', (tester) async {
      final counter = _TestStateNotifier<int>(5);
      var buildCount = 0;

      await tester.pumpWidget(
        wrap(
          ChangeNotifierProvider<_TestStateNotifier<int>>.value(
            value: counter,
            child: WatchBuilder(
              builder: (context, child) {
                buildCount++;

                final value = of<_TestStateNotifier<int>>().watch;

                return Text('$value');
              },
            ),
          ),
        ),
      );

      expect(buildCount, 1);
      expect(find.text('5'), findsOneWidget);
      expect(counter.hasListeners, isTrue);

      counter.state = 6;
      await tester.pump();

      expect(buildCount, 2);
      expect(find.text('6'), findsOneWidget);

      await tester.pumpWidget(const SizedBox());

      expect(counter.hasListeners, isFalse);

      counter.dispose();
    });

    testWidgets('resolves multiple provider types using of', (tester) async {
      final counter = _TestStateNotifier<int>(10);
      final name = _TestStateNotifier<String>('initial');

      var buildCount = 0;

      await tester.pumpWidget(
        wrap(
          ChangeNotifierProvider<_TestStateNotifier<int>>.value(
            value: counter,
            child: ChangeNotifierProvider<_TestStateNotifier<String>>.value(
              value: name,
              child: WatchBuilder(
                builder: (context, child) {
                  buildCount++;

                  final count = of<_TestStateNotifier<int>>().watch;
                  final currentName =
                      of<_TestStateNotifier<String>>().watch;

                  return Text('$count $currentName');
                },
              ),
            ),
          ),
        ),
      );

      expect(buildCount, 1);
      expect(find.text('10 initial'), findsOneWidget);
      expect(counter.hasListeners, isTrue);
      expect(name.hasListeners, isTrue);

      counter.state = 20;
      await tester.pump();

      expect(buildCount, 2);
      expect(find.text('20 initial'), findsOneWidget);

      name.state = 'updated';
      await tester.pump();

      expect(buildCount, 3);
      expect(find.text('20 updated'), findsOneWidget);

      await tester.pumpWidget(const SizedBox());

      expect(counter.hasListeners, isFalse);
      expect(name.hasListeners, isFalse);

      counter.dispose();
      name.dispose();
    });

    testWidgets(
      'watches nested listenables resolved through a provider using of',
      (tester) async {
        final owner = _NestedStateOwner(count: 10, rating: 20);
        var buildCount = 0;

        await tester.pumpWidget(
          wrap(
            ChangeNotifierProvider<_NestedStateOwner>.value(
              value: owner,
              child: WatchBuilder(
                builder: (context, child) {
                  buildCount++;

                  final count = of<_NestedStateOwner>().count.watch;
                  final rating = of<_NestedStateOwner>().rating.watch;

                  return Text('$count $rating');
                },
              ),
            ),
          ),
        );

        expect(buildCount, 1);
        expect(find.text('10 20'), findsOneWidget);
        expect(owner.count.hasListeners, isTrue);
        expect(owner.rating.hasListeners, isTrue);

        owner.count.state = 11;
        await tester.pump();

        expect(buildCount, 2);
        expect(find.text('11 20'), findsOneWidget);

        owner.rating.state = 21;
        await tester.pump();

        expect(buildCount, 3);
        expect(find.text('11 21'), findsOneWidget);

        await tester.pumpWidget(const SizedBox());

        expect(owner.count.hasListeners, isFalse);
        expect(owner.rating.hasListeners, isFalse);

        owner.dispose();
      },
    );

    testWidgets(
      'rebinds nested listenables when the provider instance changes',
      (tester) async {
        final first = _NestedStateOwner(count: 1, rating: 10);
        final second = _NestedStateOwner(count: 5, rating: 50);

        var activeOwner = first;
        late StateSetter updateOwner;

        final states = <int>[];

        await tester.pumpWidget(
          wrap(
            StatefulBuilder(
              builder: (context, setState) {
                updateOwner = setState;

                return ChangeNotifierProvider<_NestedStateOwner>.value(
                  value: activeOwner,
                  child: WatchBuilder(
                    builder: (context, child) {
                      final count = of<_NestedStateOwner>().count.watch;
                      states.add(count);

                      return Text('$count');
                    },
                  ),
                );
              },
            ),
          ),
        );

        expect(states, [1]);
        expect(first.count.hasListeners, isTrue);
        expect(second.count.hasListeners, isFalse);

        first.count.state = 2;
        await tester.pump();

        expect(states, [1, 2]);
        expect(find.text('2'), findsOneWidget);

        updateOwner(() {
          activeOwner = second;
        });
        await tester.pump();

        expect(states, [1, 2, 5]);
        expect(find.text('5'), findsOneWidget);
        expect(first.count.hasListeners, isFalse);
        expect(second.count.hasListeners, isTrue);

        // The previous provider's nested listenable is no longer observed.
        first.count.state = 3;
        await tester.pump();

        expect(states, [1, 2, 5]);
        expect(find.text('5'), findsOneWidget);

        // The new provider's nested listenable is observed.
        second.count.state = 6;
        await tester.pump();

        expect(states, [1, 2, 5, 6]);
        expect(find.text('6'), findsOneWidget);

        await tester.pumpWidget(const SizedBox());

        expect(first.count.hasListeners, isFalse);
        expect(second.count.hasListeners, isFalse);

        first.dispose();
        second.dispose();
      },
    );

    test('of throws when used outside dependency collection', () {
      expect(
        () => of<_TestStateNotifier<int>>(),
        throwsA(isA<StateError>()),
      );
    });
  });
}

// =============================================================================
// TEST HELPERS
// =============================================================================

class _TestStateNotifier<T> extends ChangeNotifier
    implements core.StateListenable<T> {
  _TestStateNotifier(this._state);

  T _state;

  @override
  T get state => _state;

  set state(T value) {
    _state = value;
    notifyListeners();
  }
}

class _NestedStateOwner extends ChangeNotifier {
  _NestedStateOwner({
    required int count,
    required int rating,
  }) : count = _TestStateNotifier<int>(count),
       rating = _TestStateNotifier<int>(rating);

  final _TestStateNotifier<int> count;
  final _TestStateNotifier<int> rating;

  @override
  void dispose() {
    count.dispose();
    rating.dispose();
    super.dispose();
  }
}
