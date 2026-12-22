import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:provider_kit/provider_kit.dart';

import '../helpers/swappable_provider.dart';
import '../helpers/test_notifiers.dart';

/// What an async `.combine` widget runs, and the data it builds and hears.
final class _Log {
  /// How many times the `source` callback ran.
  int runs = 0;

  final List<String> built = [];

  final List<String> heard = [];
}

/// An `AsyncStateConsumer.combine` that records into [log], describing the
/// data with [describe].
Widget _consumer<T>(
  _Log log,
  T Function(BuildContext context) source,
  String Function(T value) describe,
) {
  return AsyncStateConsumer<T>.combine(
    source: (context) {
      log.runs++;
      return source(context);
    },
    dataBuilder: (_, value, _) {
      log.built.add(describe(value));
      return const SizedBox();
    },
    loadingBuilder: (_, _) => const SizedBox(),
    onData: (_, value) => log.heard.add(describe(value)),
  );
}

/// Reads the provided feed.
AsyncState<String> _feed(BuildContext context) {
  return context.source<FeedNotifier>().watch;
}

String _data(AsyncState<String> state) => state.data;

typedef _FeedKey = GlobalKey<SwappableProviderState<FeedNotifier>>;

typedef _OwnerKey = GlobalKey<SwappableProviderState<FeedOwner>>;

FeedNotifier _feedOf(String data) => FeedNotifier(AsyncData(data));

void main() {
  group('Every async .combine widget with context.source', () {
    final List<
      ({
        String name,
        Widget Function(List<String> built, List<String> heard) build,
      })
    >
    widgets = [
      (
        name: 'AsyncStateBuilder.combine',
        build: (built, heard) => AsyncStateBuilder.combine(
          source: _feed,
          dataBuilder: (_, state, _) {
            built.add(state.data);
            return const SizedBox();
          },
        ),
      ),
      (
        name: 'AsyncStateListener.combine',
        build: (built, heard) => AsyncStateListener.combine(
          source: _feed,
          onData: (_, state) => heard.add(state.data),
          child: const SizedBox(),
        ),
      ),
      (
        name: 'AsyncStateConsumer.combine',
        build: (built, heard) => AsyncStateConsumer.combine(
          source: _feed,
          dataBuilder: (_, state, _) {
            built.add(state.data);
            return const SizedBox();
          },
          onData: (_, state) => heard.add(state.data),
        ),
      ),
    ];

    for (final (:String name, :build) in widgets) {
      final bool builds = !name.startsWith('AsyncStateListener');
      final bool hears = !name.startsWith('AsyncStateBuilder');

      testWidgets('$name follows a swap without a listener call', (
        tester,
      ) async {
        final _FeedKey provider = GlobalKey();
        final FeedNotifier first = _feedOf('first');
        final FeedNotifier second = _feedOf('second');
        final List<String> built = [];
        final List<String> heard = [];

        await tester.pumpWidget(
          host(
            SwappableProvider<FeedNotifier>(
              key: provider,
              initialValue: first,
              child: build(built, heard),
            ),
          ),
        );

        provider.currentState!.swap(second);
        await tester.pump();

        expect(built, builds ? ['first', 'second'] : isEmpty);
        expect(heard, isEmpty);
        expect(first.subscriberCount, 0);
        expect(second.subscriberCount, 1);

        first.emit(const AsyncData('first, stale'));
        second.emit(const AsyncData('second, new'));
        await tester.pump();

        expect(built, builds ? ['first', 'second', 'second, new'] : isEmpty);
        expect(heard, hears ? ['second, new'] : isEmpty);

        await tester.pumpWidget(const SizedBox());

        expect(second.subscriberCount, 0);

        first.dispose();
        second.dispose();
      });
    }
  });

  group('An async .combine widget with context.source', () {
    testWidgets('combines several provided types, and hears each of them', (
      tester,
    ) async {
      final FeedOwner owner = FeedOwner('first');
      final FeedNotifier feed = _feedOf('10');
      final _Log log = _Log();

      await tester.pumpWidget(
        ChangeNotifierProvider<FeedOwner>.value(
          value: owner,
          child: ChangeNotifierProvider<FeedNotifier>.value(
            value: feed,
            child: _consumer(
              log,
              (context) => (
                owner: context.source<FeedOwner>().feed.watch,
                feed: context.source<FeedNotifier>().watch,
              ),
              (state) => '${state.owner.data} ${state.feed.data}',
            ),
          ),
        ),
      );

      expect(log.built, ['first 10']);
      expect(log.heard, isEmpty);

      owner.feed.emit(const AsyncData('updated'));
      await tester.pump();

      feed.emit(const AsyncData('11'));
      await tester.pump();

      expect(log.built, ['first 10', 'updated 10', 'updated 11']);
      expect(log.heard, ['updated 10', 'updated 11']);

      await tester.pumpWidget(const SizedBox());

      expect(owner.feed.subscriberCount, 0);
      expect(feed.subscriberCount, 0);

      owner.dispose();
      feed.dispose();
    });

    testWidgets('follows the changes and the swaps of a notifier it watches', (
      tester,
    ) async {
      final _FeedKey provider = GlobalKey();
      final FeedNotifier first = _feedOf('first');
      final FeedNotifier second = _feedOf('second');
      final _Log log = _Log();

      await tester.pumpWidget(
        SwappableProvider<FeedNotifier>(
          key: provider,
          initialValue: first,
          listenable: true,
          child: _consumer(log, _feed, _data),
        ),
      );

      first.emit(const AsyncData('first, updated'));
      await tester.pump();

      expect(log.runs, 2);

      provider.currentState!.swap(second);
      await tester.pump();

      // The swap is a new baseline, not a listener event.
      expect(log.runs, 3);
      expect(log.built, ['first', 'first, updated', 'second']);
      expect(log.heard, ['first, updated']);

      first.emit(const AsyncData('first, stale'));
      await tester.pump();

      expect(log.runs, 3);

      second.emit(const AsyncData('second, updated'));
      await tester.pump();

      expect(log.runs, 4);
      expect(log.heard, ['first, updated', 'second, updated']);

      await tester.pumpWidget(const SizedBox());

      expect(first.subscriberCount, 0);
      expect(second.subscriberCount, 0);

      first.dispose();
      second.dispose();
    });

    testWidgets('a swap to equal state rebuilds without a listener call', (
      tester,
    ) async {
      final _FeedKey provider = GlobalKey();
      final FeedNotifier first = _feedOf('same');
      final FeedNotifier second = _feedOf('same');
      final _Log log = _Log();

      await tester.pumpWidget(
        SwappableProvider<FeedNotifier>(
          key: provider,
          initialValue: first,
          child: _consumer(log, _feed, _data),
        ),
      );

      provider.currentState!.swap(second);
      await tester.pump();

      expect(log.built, ['same', 'same']);
      expect(log.heard, isEmpty);

      first.emit(const AsyncData('old'));
      await tester.pump();

      expect(log.built, ['same', 'same']);

      second.emit(const AsyncData('new'));
      await tester.pump();

      expect(log.built, ['same', 'same', 'new']);
      expect(log.heard, ['new']);

      await tester.pumpWidget(const SizedBox());
      first.dispose();
      second.dispose();
    });

    testWidgets('follows a swap of the holder of an async notifier', (
      tester,
    ) async {
      final _OwnerKey provider = GlobalKey();
      final FeedOwner first = FeedOwner('same');
      final FeedOwner second = FeedOwner('same');
      final _Log log = _Log();

      await tester.pumpWidget(
        SwappableProvider<FeedOwner>(
          key: provider,
          initialValue: first,
          child: _consumer(
            log,
            (context) => context.source<FeedOwner>().feed.watch,
            _data,
          ),
        ),
      );

      provider.currentState!.swap(second);
      await tester.pump();

      expect(log.runs, 2);
      expect(log.built, ['same', 'same']);
      expect(log.heard, isEmpty);

      first.feed.emit(const AsyncData('stale'));
      await tester.pump();

      expect(log.runs, 2);

      second.feed.emit(const AsyncData('new'));
      await tester.pump();

      expect(log.runs, 3);
      expect(log.built, ['same', 'same', 'new']);
      expect(log.heard, ['new']);

      await tester.pumpWidget(const SizedBox());
      first.dispose();
      second.dispose();
    });

    testWidgets('keeps one provided type when another one is swapped', (
      tester,
    ) async {
      final _FeedKey feeds = GlobalKey();
      final FeedNotifier first = _feedOf('first');
      final FeedNotifier second = _feedOf('second');
      final FeedOwner owner = FeedOwner('owner');
      final _Log log = _Log();

      await tester.pumpWidget(
        SwappableProvider<FeedNotifier>(
          key: feeds,
          initialValue: first,
          child: ChangeNotifierProvider<FeedOwner>.value(
            value: owner,
            child: _consumer(
              log,
              (context) => (
                feed: context.source<FeedNotifier>().watch,
                owner: context.source<FeedOwner>().feed.watch,
              ),
              (state) => '${state.feed.data} ${state.owner.data}',
            ),
          ),
        ),
      );

      feeds.currentState!.swap(second);
      await tester.pump();

      expect(log.built, ['first owner', 'second owner']);
      expect(owner.feed.subscriberCount, 1);

      first.emit(const AsyncData('stale'));
      await tester.pump();

      expect(log.runs, 2);

      owner.feed.emit(const AsyncData('owner, updated'));
      await tester.pump();

      second.emit(const AsyncData('second, updated'));
      await tester.pump();

      expect(log.runs, 4);
      expect(log.built.last, 'second, updated owner, updated');

      await tester.pumpWidget(const SizedBox());
      first.dispose();
      second.dispose();
      owner.dispose();
    });

    testWidgets(
      'keeps a ChangeNotifierProxyProvider notifier it reuses, without '
      'running again',
      (tester) async {
        int input = 1;
        late StateSetter updateInput;
        late FeedNotifier notifier;
        final _Log log = _Log();
        final Widget shown = _consumer(log, _feed, _data);

        await tester.pumpWidget(
          StatefulBuilder(
            builder: (context, setState) {
              updateInput = setState;

              return Provider<int>.value(
                value: input,
                child: ChangeNotifierProxyProvider<int, FeedNotifier>(
                  create: (_) => notifier = _feedOf('initial'),
                  update: (_, value, previous) => previous!,
                  child: shown,
                ),
              );
            },
          ),
        );

        updateInput(() => input = 2);
        await tester.pump();

        expect(log.runs, 1);
        expect(log.built, ['initial']);

        notifier.emit(const AsyncData('updated'));
        await tester.pump();

        expect(log.runs, 2);
        expect(log.built, ['initial', 'updated']);

        await tester.pumpWidget(const SizedBox());

        expect(notifier.isDisposed, isTrue);
      },
    );

    testWidgets(
      'moves to each notifier a ChangeNotifierProxyProvider replaces and '
      'disposes',
      (tester) async {
        int input = 1;
        late StateSetter updateInput;
        final List<FeedNotifier> created = [];
        final _Log log = _Log();
        final Widget shown = _consumer(log, _feed, _data);

        await tester.pumpWidget(
          StatefulBuilder(
            builder: (context, setState) {
              updateInput = setState;

              return Provider<int>.value(
                value: input,
                child: ChangeNotifierProxyProvider<int, FeedNotifier>(
                  create: (_) => _feedOf('created'),
                  update: (_, value, previous) {
                    final FeedNotifier next = _feedOf('feed $value');
                    created.add(next);
                    return next;
                  },
                  child: shown,
                ),
              );
            },
          ),
        );

        for (int value = 2; value <= 3; value++) {
          updateInput(() => input = value);
          await tester.pump();
        }

        expect(tester.takeException(), isNull);
        expect(log.runs, 3);
        expect(log.built, ['feed 1', 'feed 2', 'feed 3']);
        expect(log.heard, isEmpty);
        expect(created[0].isDisposed, isTrue);
        expect(created[1].isDisposed, isTrue);

        created.last.emit(const AsyncData('feed 3, updated'));
        await tester.pump();

        expect(log.heard, ['feed 3, updated']);

        await tester.pumpWidget(const SizedBox());

        expect(created.last.isDisposed, isTrue);
      },
    );

    testWidgets('follows a ListenableProxyProvider fed by a ProxyProvider', (
      tester,
    ) async {
      final FeedNotifier first = _feedOf('first');
      final FeedNotifier second = _feedOf('second');
      int selection = 0;
      late StateSetter select;
      final _Log log = _Log();
      final Widget shown = _consumer(log, _feed, _data);

      await tester.pumpWidget(
        StatefulBuilder(
          builder: (context, setState) {
            select = setState;

            return Provider<int>.value(
              value: selection,
              child: ProxyProvider<int, _Selection>(
                update: (_, index, _) => _Selection(index),
                child: ListenableProxyProvider<_Selection, FeedNotifier>(
                  update: (_, selected, _) =>
                      selected.index == 0 ? first : second,
                  // The test owns these notifiers.
                  dispose: (_, _) {},
                  child: shown,
                ),
              ),
            );
          },
        ),
      );

      select(() => selection = 1);
      await tester.pump();

      expect(log.built, ['first', 'second']);
      expect(log.runs, 2);

      first.emit(const AsyncData('stale'));
      second.emit(const AsyncData('new'));
      await tester.pump();

      expect(log.runs, 3);
      expect(log.built, ['first', 'second', 'new']);

      await tester.pumpWidget(const SizedBox());
      first.dispose();
      second.dispose();
    });

    testWidgets('throws ProviderNotFoundException when nothing provides it', (
      tester,
    ) async {
      await tester.pumpWidget(_consumer(_Log(), _feed, _data));

      expect(tester.takeException(), isA<ProviderNotFoundException>());
    });

    testWidgets('retries the provided notifiers it moved to', (tester) async {
      final GlobalKey<SwappableProviderState<CatalogNotifier>> provider =
          GlobalKey();
      final CatalogNotifier first = CatalogNotifier(['Shoes'])
        ..failure = StateError('offline');
      final CatalogNotifier second = CatalogNotifier(['Hats'])
        ..failure = StateError('offline');
      VoidCallback? retry;

      await tester.pumpWidget(
        host(
          SwappableProvider<CatalogNotifier>(
            key: provider,
            initialValue: first,
            child: AsyncStateBuilder.combine(
              source: (context) => context.source<CatalogNotifier>().watch,
              dataBuilder: (_, state, _) => Text(state.data.join()),
              loadingBuilder: (_, _) => const SizedBox(),
              errorBuilder: (_, details) {
                retry = details.onRetry;
                return const SizedBox();
              },
            ),
          ),
        ),
      );
      await tester.pump();

      provider.currentState!.swap(second);
      await tester.pump();

      second.failure = null;
      retry!();
      await tester.pump();
      await tester.pump();

      expect(first.buildCount, 1);
      expect(second.buildCount, 2);
      expect(find.text('Hats'), findsOneWidget);

      await tester.pumpWidget(const SizedBox());
      first.dispose();
      second.dispose();
    });
  });

  group('A conditional lookup in an async .combine widget', () {
    testWidgets('rebuilds when it is added without changing the combined '
        'state', (tester) async {
      final FeedOwner owner = FeedOwner('owner');
      final FeedNotifier trigger = FeedNotifier(const AsyncData('off'));
      final _Log log = _Log();

      await tester.pumpWidget(
        ChangeNotifierProvider<FeedOwner>.value(
          value: owner,
          child: _consumer(log, (context) {
            final AsyncState<String> state = trigger.watch;
            if (state.data == 'on') {
              // The lookup and its notifier are read, but not returned.
              context.source<FeedOwner>().feed.watch;
            }
            return 0;
          }, (value) => '$value'),
        ),
      );

      trigger.emit(const AsyncData('on'));
      await tester.pump();

      expect(log.built, ['0', '0']);
      expect(log.heard, isEmpty);
      expect(owner.feed.subscriberCount, 1);

      await tester.pumpWidget(const SizedBox());

      expect(owner.feed.subscriberCount, 0);

      trigger.dispose();
      owner.dispose();
    });

    testWidgets('is not followed when its provider is swapped after it was '
        'removed', (tester) async {
      final _OwnerKey provider = GlobalKey();
      final FeedOwner first = FeedOwner('first');
      final FeedOwner second = FeedOwner('second');
      final FeedNotifier trigger = FeedNotifier(const AsyncData('off'));
      final _Log log = _Log();

      await tester.pumpWidget(
        SwappableProvider<FeedOwner>(
          key: provider,
          initialValue: first,
          child: _consumer(log, (context) {
            if (trigger.watch.data == 'off') return 'disabled';
            return context.source<FeedOwner>().feed.watch.data;
          }, (value) => value),
        ),
      );

      trigger.emit(const AsyncData('on'));
      await tester.pump();

      trigger.emit(const AsyncData('off'));
      await tester.pump();

      expect(log.runs, 3);
      expect(log.built, ['disabled', 'first', 'disabled']);
      expect(first.feed.subscriberCount, 0);

      provider.currentState!.swap(second);
      await tester.pump();

      // Neither the swap nor a notification of the new holder reaches it.
      second.touch();
      await tester.pump();

      expect(log.runs, 3);
      expect(log.built, ['disabled', 'first', 'disabled']);
      expect(log.heard, ['first', 'disabled']);
      expect(second.feed.subscriberCount, 0);

      trigger.emit(const AsyncData('on'));
      await tester.pump();

      expect(log.built.last, 'second');

      await tester.pumpWidget(const SizedBox());

      trigger.dispose();
      first.dispose();
      second.dispose();
    });
  });

  group('Swapping providers under an async .combine widget', () {
    testWidgets('one after the other, and both in one frame, in either order', (
      tester,
    ) async {
      final _FeedKey feeds = GlobalKey();
      final _OwnerKey owners = GlobalKey();
      final FeedNotifier news = _feedOf('news');
      final FeedNotifier sports = _feedOf('sports');
      final FeedOwner guest = FeedOwner('guest');
      final FeedOwner member = FeedOwner('member');
      final _Log log = _Log();

      await tester.pumpWidget(
        SwappableProvider<FeedNotifier>(
          key: feeds,
          initialValue: news,
          child: SwappableProvider<FeedOwner>(
            key: owners,
            initialValue: guest,
            child: _consumer(
              log,
              (context) => (
                feed: context.source<FeedNotifier>().watch,
                owner: context.source<FeedOwner>().feed.watch,
              ),
              (state) => '${state.feed.data} ${state.owner.data}',
            ),
          ),
        ),
      );

      Future<void> expectOneRunAndBuild(
        void Function() swap,
        String shown,
      ) async {
        final int runs = log.runs;
        final int builds = log.built.length;

        swap();
        await tester.pump();

        expect(log.runs, runs + 1);
        expect(log.built, hasLength(builds + 1));
        expect(log.built.last, shown);
        expect(log.heard, isEmpty);
      }

      await expectOneRunAndBuild(
        () => feeds.currentState!.swap(sports),
        'sports guest',
      );
      await expectOneRunAndBuild(
        () => owners.currentState!.swap(member),
        'sports member',
      );
      await expectOneRunAndBuild(() {
        owners.currentState!.swap(guest);
        feeds.currentState!.swap(news);
      }, 'news guest');
      await expectOneRunAndBuild(() {
        feeds.currentState!.swap(sports);
        owners.currentState!.swap(member);
      }, 'sports member');

      expect(news.subscriberCount, 0);
      expect(guest.feed.subscriberCount, 0);
      expect(sports.subscriberCount, 1);
      expect(member.feed.subscriberCount, 1);

      news.emit(const AsyncData('stale'));
      guest.feed.emit(const AsyncData('stale'));
      await tester.pump();

      expect(log.runs, 5);

      member.feed.emit(const AsyncData('member, updated'));
      await tester.pump();

      expect(log.runs, 6);
      expect(log.heard, ['sports member, updated']);

      await tester.pumpWidget(const SizedBox());

      for (final ChangeNotifier notifier in [news, sports, guest, member]) {
        notifier.dispose();
      }
    });

    testWidgets(
      'and changing a notifier in the same frame hears only that change',
      (tester) async {
        final _FeedKey provider = GlobalKey();
        final FeedNotifier first = _feedOf('first');
        final FeedNotifier second = _feedOf('second');
        final _Log log = _Log();

        await tester.pumpWidget(
          SwappableProvider<FeedNotifier>(
            key: provider,
            initialValue: first,
            child: _consumer(log, _feed, _data),
          ),
        );

        first.emit(const AsyncData('first, updated'));
        provider.currentState!.swap(second);
        await tester.pump();

        expect(log.heard, ['first, updated']);
        expect(log.built, ['first', 'second']);
        expect(first.subscriberCount, 0);
        expect(second.subscriberCount, 1);

        await tester.pumpWidget(const SizedBox());
        first.dispose();
        second.dispose();
      },
    );
  });
}

/// A selection that a `ProxyProvider` derives from an index.
class _Selection {
  const _Selection(this.index);

  final int index;
}
