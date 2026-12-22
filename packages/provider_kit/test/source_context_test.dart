import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:provider_kit/provider_kit.dart';

import 'helpers/swappable_provider.dart';
import 'helpers/test_notifiers.dart';

/// A provided object that isn't a `Listenable`.
class _Repository {
  _Repository(this.name);

  final String name;
}

void main() {
  group('context.source in a build', () {
    testWidgets('returns the nearest provided object', (tester) async {
      final CounterNotifier outer = CounterNotifier(1);
      final CounterNotifier inner = CounterNotifier(2);
      final List<CounterNotifier> found = [];

      await tester.pumpWidget(
        ChangeNotifierProvider<CounterNotifier>.value(
          value: outer,
          child: ChangeNotifierProvider<CounterNotifier>.value(
            value: inner,
            child: Builder(
              builder: (context) {
                found.add(context.source<CounterNotifier>());
                return const SizedBox();
              },
            ),
          ),
        ),
      );

      expect(found, [same(inner)]);

      outer.dispose();
      inner.dispose();
    });

    testWidgets(
      'rebuilds when the provider replaces the object, not when it notifies',
      (tester) async {
        final GlobalKey<SwappableProviderState<CounterNotifier>> provider =
            GlobalKey();
        final CounterNotifier first = CounterNotifier();
        final CounterNotifier second = CounterNotifier();
        final List<CounterNotifier> found = [];

        await tester.pumpWidget(
          SwappableProvider<CounterNotifier>(
            key: provider,
            initialValue: first,
            child: Builder(
              builder: (context) {
                found.add(context.source<CounterNotifier>());
                return const SizedBox();
              },
            ),
          ),
        );

        first.increment();
        await tester.pump();

        expect(found, [same(first)]);

        provider.currentState!.swap(second);
        await tester.pump();

        expect(found, [same(first), same(second)]);

        // Neither the previous object nor the new one rebuilds it by
        // notifying.
        first.increment();
        second.increment();
        await tester.pump();

        expect(found, [same(first), same(second)]);

        first.dispose();
        second.dispose();
      },
    );

    testWidgets('rebuilds on replacement through a ListenableProvider', (
      tester,
    ) async {
      final GlobalKey<SwappableProviderState<CounterNotifier>> provider =
          GlobalKey();
      final CounterNotifier first = CounterNotifier();
      final CounterNotifier second = CounterNotifier();
      final List<CounterNotifier> found = [];

      await tester.pumpWidget(
        SwappableProvider<CounterNotifier>(
          key: provider,
          initialValue: first,
          listenable: true,
          child: Builder(
            builder: (context) {
              found.add(context.source<CounterNotifier>());
              return const SizedBox();
            },
          ),
        ),
      );

      first.increment();
      await tester.pump();

      provider.currentState!.swap(second);
      await tester.pump();

      expect(found, [same(first), same(second)]);

      first.dispose();
      second.dispose();
    });

    testWidgets('looks up an object that is not a Listenable', (tester) async {
      final _Repository first = _Repository('first');
      final _Repository second = _Repository('second');
      _Repository current = first;
      late StateSetter replace;
      final List<String> found = [];

      await tester.pumpWidget(
        StatefulBuilder(
          builder: (context, setState) {
            replace = setState;

            return Provider<_Repository>.value(
              value: current,
              child: Builder(
                builder: (context) {
                  found.add(context.source<_Repository>().name);
                  return const SizedBox();
                },
              ),
            );
          },
        ),
      );

      replace(() => current = second);
      await tester.pump();

      expect(found, ['first', 'second']);
    });

    testWidgets('works in the builder of a LayoutBuilder', (tester) async {
      final CounterNotifier counter = CounterNotifier(3);
      final List<CounterNotifier> found = [];

      await tester.pumpWidget(
        ChangeNotifierProvider<CounterNotifier>.value(
          value: counter,
          child: LayoutBuilder(
            builder: (context, constraints) {
              found.add(context.source<CounterNotifier>());
              return const SizedBox();
            },
          ),
        ),
      );

      expect(found, [same(counter)]);

      counter.dispose();
    });

    testWidgets('throws ProviderNotFoundException when nothing provides it', (
      tester,
    ) async {
      await tester.pumpWidget(
        Builder(
          builder: (context) {
            context.source<CounterNotifier>();
            return const SizedBox();
          },
        ),
      );

      expect(tester.takeException(), isA<ProviderNotFoundException>());
    });

    testWidgets('asserts outside a build, pointing to context.read', (
      tester,
    ) async {
      final CounterNotifier counter = CounterNotifier();
      late BuildContext captured;

      await tester.pumpWidget(
        ChangeNotifierProvider<CounterNotifier>.value(
          value: counter,
          child: Builder(
            builder: (context) {
              captured = context;
              return const SizedBox();
            },
          ),
        ),
      );

      expect(
        () => captured.source<CounterNotifier>(),
        throwsA(
          isA<AssertionError>().having(
            (error) => error.message,
            'message',
            allOf(
              contains('context.source<CounterNotifier>() was called outside'),
              contains('context.read<CounterNotifier>()'),
            ),
          ),
        ),
      );

      // context.read still works there.
      expect(captured.read<CounterNotifier>(), same(counter));

      counter.dispose();
    });
  });
}
