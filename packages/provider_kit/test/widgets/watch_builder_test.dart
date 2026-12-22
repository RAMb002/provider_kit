import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:provider_kit/provider_kit.dart';

import '../helpers/swappable_provider.dart';
import '../helpers/test_notifiers.dart';

typedef _CounterKey = GlobalKey<SwappableProviderState<CounterNotifier>>;

typedef _ProfileKey = GlobalKey<SwappableProviderState<ProfileNotifier>>;

void main() {
  group('WatchBuilder with context.source', () {
    testWidgets('watches several provided types', (tester) async {
      final CounterNotifier counter = CounterNotifier(1);
      final ProfileNotifier profile = ProfileNotifier();
      final List<String> built = [];

      await tester.pumpWidget(
        host(
          ChangeNotifierProvider<CounterNotifier>.value(
            value: counter,
            child: ChangeNotifierProvider<ProfileNotifier>.value(
              value: profile,
              child: WatchBuilder(
                builder: (context, child) {
                  final String shown =
                      '${context.source<CounterNotifier>().watch} '
                      '${context.source<ProfileNotifier>().level.watch}';
                  built.add(shown);
                  return Text(shown);
                },
              ),
            ),
          ),
        ),
      );

      counter.increment();
      await tester.pump();

      profile.level.state = 11;
      await tester.pump();

      // The profile itself isn't watched.
      profile.set(1);
      await tester.pump();

      expect(built, ['1 10', '2 10', '2 11']);
      expect(find.text('2 11'), findsOneWidget);

      await tester.pumpWidget(const SizedBox());

      expect(counter.subscriberCount, 0);
      expect(profile.level.subscriberCount, 0);

      counter.dispose();
      profile.dispose();
    });

    testWidgets('moves to the notifier a provider swaps in', (tester) async {
      final _CounterKey provider = GlobalKey();
      final CounterNotifier first = CounterNotifier(1);
      final CounterNotifier second = CounterNotifier(5);
      final List<int> built = [];

      await tester.pumpWidget(
        host(
          SwappableProvider<CounterNotifier>(
            key: provider,
            initialValue: first,
            child: WatchBuilder(
              builder: (context, child) {
                final int count = context.source<CounterNotifier>().watch;
                built.add(count);
                return Text('$count');
              },
            ),
          ),
        ),
      );

      first.increment();
      await tester.pump();

      provider.currentState!.swap(second);
      await tester.pump();

      expect(built, [1, 2, 5]);
      expect(first.subscriberCount, 0);
      expect(second.subscriberCount, 1);

      first.increment();
      await tester.pump();

      expect(built, [1, 2, 5]);

      second.increment();
      await tester.pump();

      expect(built, [1, 2, 5, 6]);

      await tester.pumpWidget(const SizedBox());

      expect(second.subscriberCount, 0);

      first.dispose();
      second.dispose();
    });

    testWidgets('moves to the field of a holder a provider swaps in', (
      tester,
    ) async {
      final _ProfileKey provider = GlobalKey();
      final ProfileNotifier first = ProfileNotifier();
      final ProfileNotifier second = ProfileNotifier();
      second.level.state = 50;
      final List<int> built = [];

      await tester.pumpWidget(
        host(
          SwappableProvider<ProfileNotifier>(
            key: provider,
            initialValue: first,
            child: WatchBuilder(
              builder: (context, child) {
                final int level = context.source<ProfileNotifier>().level.watch;
                built.add(level);
                return Text('$level');
              },
            ),
          ),
        ),
      );

      provider.currentState!.swap(second);
      await tester.pump();

      expect(built, [10, 50]);
      expect(first.level.subscriberCount, 0);
      expect(second.level.subscriberCount, 1);

      // Neither the old holder nor the new one is watched itself.
      first.level.state = 11;
      first.set(1);
      second.set(1);
      await tester.pump();

      expect(built, [10, 50]);

      second.level.state = 51;
      await tester.pump();

      expect(built, [10, 50, 51]);

      await tester.pumpWidget(const SizedBox());
      first.dispose();
      second.dispose();
    });

    testWidgets('ignores the swap of a provider it no longer reads', (
      tester,
    ) async {
      final _CounterKey provider = GlobalKey();
      final CounterNotifier first = CounterNotifier(1);
      final CounterNotifier second = CounterNotifier(2);
      final CounterNotifier toggle = CounterNotifier();
      final List<String> built = [];

      await tester.pumpWidget(
        host(
          SwappableProvider<CounterNotifier>(
            key: provider,
            initialValue: first,
            child: WatchBuilder(
              builder: (context, child) {
                final String shown = toggle.watch == 0
                    ? '${context.source<CounterNotifier>().watch}'
                    : 'off';
                built.add(shown);
                return Text(shown);
              },
            ),
          ),
        ),
      );

      toggle.increment();
      await tester.pump();

      expect(built, ['1', 'off']);
      expect(first.subscriberCount, 0);

      provider.currentState!.swap(second);
      await tester.pump();

      expect(built, ['1', 'off']);

      toggle.set(0);
      await tester.pump();

      expect(built, ['1', 'off', '2']);
      expect(second.subscriberCount, 1);

      await tester.pumpWidget(const SizedBox());
      first.dispose();
      second.dispose();
      toggle.dispose();
    });

    testWidgets('builds once per swap when swapped back and forth', (
      tester,
    ) async {
      final _CounterKey provider = GlobalKey();
      final CounterNotifier first = CounterNotifier(1);
      final CounterNotifier second = CounterNotifier(2);
      final List<int> built = [];

      await tester.pumpWidget(
        host(
          SwappableProvider<CounterNotifier>(
            key: provider,
            initialValue: first,
            child: WatchBuilder(
              builder: (context, child) {
                final int count = context.source<CounterNotifier>().watch;
                built.add(count);
                return Text('$count');
              },
            ),
          ),
        ),
      );

      for (final CounterNotifier next in [second, first, second, first]) {
        provider.currentState!.swap(next);
        await tester.pump();
      }

      expect(built, [1, 2, 1, 2, 1]);
      expect(first.subscriberCount, 1);
      expect(second.subscriberCount, 0);

      second.increment();
      await tester.pump();

      expect(built, [1, 2, 1, 2, 1]);

      await tester.pumpWidget(const SizedBox());
      first.dispose();
      second.dispose();
    });

    testWidgets('throws ProviderNotFoundException when nothing provides it', (
      tester,
    ) async {
      await tester.pumpWidget(
        host(
          WatchBuilder(
            builder: (context, child) {
              return Text('${context.source<CounterNotifier>().watch}');
            },
          ),
        ),
      );

      expect(tester.takeException(), isA<ProviderNotFoundException>());
    });
  });
}
