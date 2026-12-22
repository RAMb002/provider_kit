import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:provider_kit/provider_kit.dart';

import 'helpers/swappable_provider.dart';
import 'helpers/test_notifiers.dart';

/// Notifiers from provider_kit work with provider's own widgets and lookups.
void main() {
  group('A provided notifier', () {
    testWidgets('rebuilds a Consumer when it changes', (tester) async {
      final CounterNotifier counter = CounterNotifier();

      await tester.pumpWidget(
        host(
          ChangeNotifierProvider<CounterNotifier>.value(
            value: counter,
            child: Consumer<CounterNotifier>(
              builder: (_, notifier, _) => Text('${notifier.state}'),
            ),
          ),
        ),
      );

      counter.increment();
      await tester.pump();

      expect(find.text('1'), findsOneWidget);

      await tester.pumpWidget(const SizedBox());
      counter.dispose();
    });

    testWidgets('rebuilds a Selector only when the selection changes', (
      tester,
    ) async {
      final CounterNotifier counter = CounterNotifier();
      final List<bool> built = [];

      await tester.pumpWidget(
        host(
          ChangeNotifierProvider<CounterNotifier>.value(
            value: counter,
            child: Selector<CounterNotifier, bool>(
              selector: (_, notifier) => notifier.state.isEven,
              builder: (_, isEven, _) {
                built.add(isEven);
                return Text('$isEven');
              },
            ),
          ),
        ),
      );

      counter.increment();
      await tester.pump();

      counter.set(3);
      await tester.pump();

      expect(built, [true, false]);

      await tester.pumpWidget(const SizedBox());
      counter.dispose();
    });

    testWidgets('rebuilds with context.watch and context.select', (
      tester,
    ) async {
      final CounterNotifier counter = CounterNotifier();
      final List<String> built = [];

      await tester.pumpWidget(
        host(
          ChangeNotifierProvider<CounterNotifier>.value(
            value: counter,
            child: Column(
              children: [
                Builder(
                  builder: (context) {
                    built.add(
                      'watch ${context.watch<CounterNotifier>().state}',
                    );
                    return const SizedBox();
                  },
                ),
                Builder(
                  builder: (context) {
                    final bool isEven = context.select(
                      (CounterNotifier notifier) => notifier.state.isEven,
                    );
                    built.add('select $isEven');
                    return const SizedBox();
                  },
                ),
              ],
            ),
          ),
        ),
      );

      counter.set(2);
      await tester.pump();

      expect(built, ['watch 0', 'select true', 'watch 2']);

      await tester.pumpWidget(const SizedBox());
      counter.dispose();
    });

    testWidgets('can be read in a callback', (tester) async {
      final CounterNotifier counter = CounterNotifier();
      late BuildContext captured;

      await tester.pumpWidget(
        host(
          ChangeNotifierProvider<CounterNotifier>.value(
            value: counter,
            child: Builder(
              builder: (context) {
                captured = context;
                return const SizedBox();
              },
            ),
          ),
        ),
      );

      captured.read<CounterNotifier>().increment();

      expect(counter.state, 1);
      expect(Provider.of<CounterNotifier>(captured, listen: false), counter);

      await tester.pumpWidget(const SizedBox());
      counter.dispose();
    });

    testWidgets('is disposed by the ChangeNotifierProvider that created it', (
      tester,
    ) async {
      late ProxyNotifier created;

      await tester.pumpWidget(
        host(
          ChangeNotifierProvider<ProxyNotifier>(
            create: (_) => created = ProxyNotifier(0),
            child: StateBuilder(
              source: (context) => context.source<ProxyNotifier>(),
              builder: (_, state, _) => Text('$state'),
            ),
          ),
        ),
      );

      expect(find.text('0'), findsOneWidget);

      await tester.pumpWidget(const SizedBox());

      expect(created.isDisposed, isTrue);
    });
  });

  group('NestedStateListener', () {
    testWidgets('listens through context.source in each kind of listener', (
      tester,
    ) async {
      final CounterNotifier counter = CounterNotifier();
      final FeedOwner owner = FeedOwner('first');
      final List<String> heard = [];

      await tester.pumpWidget(
        host(
          ChangeNotifierProvider<CounterNotifier>.value(
            value: counter,
            child: ChangeNotifierProvider<FeedOwner>.value(
              value: owner,
              child: NestedStateListener(
                listeners: [
                  StateListener(
                    source: (context) => context.source<CounterNotifier>(),
                    listener: (_, state) => heard.add('counter $state'),
                  ),
                  AsyncStateListener(
                    source: (context) => context.source<FeedOwner>().feed,
                    onData: (_, data) => heard.add('feed $data'),
                  ),
                  StateListener.select(
                    source: (context) => context.source<CounterNotifier>(),
                    selector: (state) => state.isEven,
                    listener: (_, isEven) => heard.add('even $isEven'),
                  ),
                  StateListener.combine(
                    source: (context) =>
                        context.source<CounterNotifier>().watch * 10,
                    listener: (_, state) => heard.add('combined $state'),
                  ),
                  AsyncStateListener.combine(
                    source: (context) => context.source<FeedOwner>().feed.watch,
                    onData: (_, state) => heard.add('combined ${state.data}'),
                  ),
                ],
                child: const Text('child'),
              ),
            ),
          ),
        ),
      );

      expect(find.text('child'), findsOneWidget);

      counter.increment();
      owner.feed.emit(const AsyncData('second'));
      await tester.pump();

      expect(heard, [
        'counter 1',
        'even false',
        'combined 10',
        'feed second',
        'combined second',
      ]);

      await tester.pumpWidget(const SizedBox());

      expect(counter.subscriberCount, 0);
      expect(owner.feed.subscriberCount, 0);

      counter.dispose();
      owner.dispose();
    });
  });
}
