import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:provider_kit/provider_kit.dart';

import '../helpers/swappable_provider.dart';
import '../helpers/test_notifiers.dart';

/// What a `.combine` widget runs, builds and hears.
final class _Log<T> {
  /// How many times the `source` callback ran.
  int runs = 0;

  final List<T> built = [];

  final List<T> heard = [];
}

/// A `StateConsumer.combine` that records into [log].
Widget _consumer<T>(_Log<T> log, T Function(BuildContext context) source) {
  return StateConsumer<T>.combine(
    source: (context) {
      log.runs++;
      return source(context);
    },
    builder: (_, state, _) {
      log.built.add(state);
      return const SizedBox();
    },
    listener: (_, state) => log.heard.add(state),
  );
}

typedef _MediaKey = GlobalKey<SwappableProviderState<MediaNotifier>>;

typedef _ProfileKey = GlobalKey<SwappableProviderState<ProfileNotifier>>;

void main() {
  group('Every .combine widget with context.source', () {
    final List<
      ({
        String name,
        Widget Function(List<String> built, List<String> heard) build,
      })
    >
    widgets = [
      (
        name: 'StateBuilder.combine',
        build: (built, heard) => StateBuilder.combine(
          source: (context) => context.source<MediaNotifier>().watch,
          builder: (_, title, _) {
            built.add(title);
            return Text(title);
          },
        ),
      ),
      (
        name: 'StateListener.combine',
        build: (built, heard) => StateListener.combine(
          source: (context) => context.source<MediaNotifier>().watch,
          listener: (_, title) => heard.add(title),
          child: const SizedBox(),
        ),
      ),
      (
        name: 'StateConsumer.combine',
        build: (built, heard) => StateConsumer.combine(
          source: (context) => context.source<MediaNotifier>().watch,
          builder: (_, title, _) {
            built.add(title);
            return Text(title);
          },
          listener: (_, title) => heard.add(title),
        ),
      ),
    ];

    for (final (:String name, :build) in widgets) {
      final bool builds = !name.startsWith('StateListener');
      final bool hears = !name.startsWith('StateBuilder');

      testWidgets('$name follows a swap without a listener call', (
        tester,
      ) async {
        final _MediaKey provider = GlobalKey();
        final MediaNotifier movie = MediaNotifier('Movie');
        final MediaNotifier series = MediaNotifier('Series');
        final List<String> built = [];
        final List<String> heard = [];

        await tester.pumpWidget(
          host(
            SwappableProvider<MediaNotifier>(
              key: provider,
              initialValue: movie,
              child: build(built, heard),
            ),
          ),
        );

        provider.currentState!.swap(series);
        await tester.pump();

        expect(built, builds ? ['Movie', 'Series'] : isEmpty);
        expect(heard, isEmpty);
        expect(movie.subscriberCount, 0);
        expect(series.subscriberCount, 1);

        movie.rename('Movie, renamed');
        series.rename('Series, renamed');
        await tester.pump();

        expect(
          built,
          builds ? ['Movie', 'Series', 'Series, renamed'] : isEmpty,
        );
        expect(heard, hears ? ['Series, renamed'] : isEmpty);

        await tester.pumpWidget(const SizedBox());

        expect(series.subscriberCount, 0);

        movie.dispose();
        series.dispose();
      });
    }
  });

  group('A .combine widget with context.source', () {
    testWidgets('combines several provided types, and hears each of them', (
      tester,
    ) async {
      final CounterNotifier counter = CounterNotifier(5);
      final ProfileNotifier profile = ProfileNotifier();
      final _Log<({int count, int level})> log = _Log();

      await tester.pumpWidget(
        ChangeNotifierProvider<CounterNotifier>.value(
          value: counter,
          child: ChangeNotifierProvider<ProfileNotifier>.value(
            value: profile,
            child: _consumer(
              log,
              (context) => (
                count: context.source<CounterNotifier>().watch,
                level: context.source<ProfileNotifier>().level.watch,
              ),
            ),
          ),
        ),
      );

      expect(log.built, [(count: 5, level: 10)]);
      expect(log.heard, isEmpty);

      counter.increment();
      await tester.pump();

      profile.level.state = 11;
      await tester.pump();

      expect(log.built, [
        (count: 5, level: 10),
        (count: 6, level: 10),
        (count: 6, level: 11),
      ]);
      expect(log.heard, [(count: 6, level: 10), (count: 6, level: 11)]);

      await tester.pumpWidget(const SizedBox());

      expect(counter.subscriberCount, 0);
      expect(profile.level.subscriberCount, 0);

      counter.dispose();
      profile.dispose();
    });

    testWidgets('watches a field that a plain ChangeNotifier holds', (
      tester,
    ) async {
      final SettingsNotifier settings = SettingsNotifier();
      final _Log<bool> log = _Log();

      await tester.pumpWidget(
        ChangeNotifierProvider<SettingsNotifier>.value(
          value: settings,
          child: _consumer(
            log,
            (context) => context.source<SettingsNotifier>().darkMode.watch,
          ),
        ),
      );

      // The holder notifying isn't a change of anything the widget reads.
      settings.touch();
      await tester.pump();

      expect(log.runs, 1);
      expect(log.built, [false]);

      settings.darkMode.state = true;
      await tester.pump();

      expect(log.runs, 2);
      expect(log.built, [false, true]);

      await tester.pumpWidget(const SizedBox());

      expect(settings.darkMode.subscriberCount, 0);

      settings.dispose();
    });

    testWidgets(
      'runs again on a swap of a notifier it reads without watching',
      (tester) async {
        final _MediaKey provider = GlobalKey();
        final MediaNotifier movie = MediaNotifier('Movie');
        final MediaNotifier series = MediaNotifier('Series');
        final _Log<String> log = _Log();

        await tester.pumpWidget(
          SwappableProvider<MediaNotifier>(
            key: provider,
            initialValue: movie,
            listenable: true,
            child: _consumer(log, (context) {
              final MediaNotifier media = context.source<MediaNotifier>();
              // A field read keeps the widget running, without watching
              // the notifier itself.
              media.rating.watch;
              return media.state;
            }),
          ),
        );

        // Reading .state doesn't subscribe to the notifier.
        movie.rename('Movie, renamed');
        await tester.pump();

        expect(log.runs, 1);
        expect(log.built, ['Movie']);

        provider.currentState!.swap(series);
        await tester.pump();

        expect(log.runs, 2);
        expect(log.built, ['Movie', 'Series']);
        expect(log.heard, isEmpty);

        await tester.pumpWidget(const SizedBox());
        movie.dispose();
        series.dispose();
      },
    );

    testWidgets('follows the changes and the swaps of a notifier it watches', (
      tester,
    ) async {
      final _MediaKey provider = GlobalKey();
      final MediaNotifier movie = MediaNotifier('Movie');
      final MediaNotifier series = MediaNotifier('Series');
      final _Log<String> log = _Log();

      await tester.pumpWidget(
        SwappableProvider<MediaNotifier>(
          key: provider,
          initialValue: movie,
          listenable: true,
          child: _consumer(
            log,
            (context) => context.source<MediaNotifier>().watch,
          ),
        ),
      );

      movie.rename('Movie, renamed');
      await tester.pump();

      expect(log.runs, 2);
      expect(log.built, ['Movie', 'Movie, renamed']);

      provider.currentState!.swap(series);
      await tester.pump();

      expect(log.runs, 3);
      expect(log.built, ['Movie', 'Movie, renamed', 'Series']);
      expect(log.heard, ['Movie, renamed']);

      movie.rename('Movie, stale');
      await tester.pump();

      expect(log.runs, 3);

      series.rename('Series, renamed');
      await tester.pump();

      expect(log.runs, 4);
      expect(log.built, [
        'Movie',
        'Movie, renamed',
        'Series',
        'Series, renamed',
      ]);
      expect(log.heard, ['Movie, renamed', 'Series, renamed']);

      await tester.pumpWidget(const SizedBox());
      movie.dispose();
      series.dispose();
    });

    testWidgets('a swap to equal state rebuilds without a listener call', (
      tester,
    ) async {
      final _MediaKey provider = GlobalKey();
      final MediaNotifier movie = MediaNotifier('Same');
      final MediaNotifier series = MediaNotifier('Same');
      final _Log<String> log = _Log();

      await tester.pumpWidget(
        SwappableProvider<MediaNotifier>(
          key: provider,
          initialValue: movie,
          child: _consumer(
            log,
            (context) => context.source<MediaNotifier>().watch,
          ),
        ),
      );

      provider.currentState!.swap(series);
      await tester.pump();

      expect(log.runs, 2);
      expect(log.built, ['Same', 'Same']);
      expect(log.heard, isEmpty);

      series.rename('Series');
      await tester.pump();

      expect(log.built, ['Same', 'Same', 'Series']);
      expect(log.heard, ['Series']);

      await tester.pumpWidget(const SizedBox());
      movie.dispose();
      series.dispose();
    });

    testWidgets(
      'follows a swap of its holder, even while a mutation of it runs',
      (tester) async {
        final _MediaKey provider = GlobalKey();
        final MediaNotifier movie = MediaNotifier('Movie');
        final MediaNotifier series = MediaNotifier('Series');
        final _Log<MutationState<void>> log = _Log();

        await tester.pumpWidget(
          SwappableProvider<MediaNotifier>(
            key: provider,
            initialValue: movie,
            listenable: true,
            child: _consumer(
              log,
              (context) => context.source<MediaNotifier>().save.watch,
            ),
          ),
        );

        final PendingRun movieSave = PendingRun(movie.save);
        await tester.pump();

        expect(log.built.last, isA<MutationLoading<void>>());
        expect(log.runs, 2);

        provider.currentState!.swap(series);
        await tester.pump();

        expect(log.built.last, isA<MutationIdle<void>>());
        expect(log.runs, 3);

        final PendingRun seriesSave = PendingRun(series.save);
        await tester.pump();

        expect(log.built.last, isA<MutationLoading<void>>());
        expect(log.runs, 4);

        // Back on the movie, its mutation is still running.
        provider.currentState!.swap(movie);
        await tester.pump();

        expect(log.built.last, isA<MutationLoading<void>>());
        expect(log.runs, 5);

        final int builds = log.built.length;
        final int heard = log.heard.length;

        await seriesSave.finish();
        await tester.pump();

        expect(log.runs, 5);
        expect(log.built, hasLength(builds));
        expect(log.heard, hasLength(heard));

        await movieSave.finish();
        await tester.pump();

        expect(log.runs, 6);
        expect(log.built.last, isA<MutationSuccess<void>>());
        expect(log.heard.last, isA<MutationSuccess<void>>());

        await tester.pumpWidget(const SizedBox());
        movie.dispose();
        series.dispose();
      },
    );

    testWidgets('follows a swap of the holder of a field it watches', (
      tester,
    ) async {
      final _MediaKey provider = GlobalKey();
      final MediaNotifier movie = MediaNotifier('Movie');
      final MediaNotifier series = MediaNotifier('Series');
      final _Log<int> log = _Log();

      await tester.pumpWidget(
        SwappableProvider<MediaNotifier>(
          key: provider,
          initialValue: movie,
          child: _consumer(
            log,
            (context) => context.source<MediaNotifier>().rating.watch,
          ),
        ),
      );

      movie.rating.state = 1;
      await tester.pump();

      provider.currentState!.swap(series);
      await tester.pump();

      expect(log.built, [0, 1, 0]);
      expect(log.runs, 3);
      expect(movie.rating.subscriberCount, 0);
      expect(series.rating.subscriberCount, 1);

      movie.rating.state = 2;
      await tester.pump();

      expect(log.runs, 3);

      series.rating.state = 3;
      await tester.pump();

      expect(log.built, [0, 1, 0, 3]);
      expect(log.heard, [1, 3]);
      expect(log.runs, 4);

      await tester.pumpWidget(const SizedBox());
      movie.dispose();
      series.dispose();
    });

    testWidgets('keeps one provided type when another one is swapped', (
      tester,
    ) async {
      final _MediaKey media = GlobalKey();
      final MediaNotifier movie = MediaNotifier('Movie');
      final MediaNotifier series = MediaNotifier('Series');
      final ProfileNotifier profile = ProfileNotifier();
      final _Log<({int rating, int level})> log = _Log();

      await tester.pumpWidget(
        SwappableProvider<MediaNotifier>(
          key: media,
          initialValue: movie,
          listenable: true,
          child: ChangeNotifierProvider<ProfileNotifier>.value(
            value: profile,
            child: _consumer(log, (context) {
              final MediaNotifier current = context.source<MediaNotifier>();
              final ProfileNotifier user = context.source<ProfileNotifier>();

              return (rating: current.rating.watch, level: user.level.watch);
            }),
          ),
        ),
      );

      movie.rating.state = 1;
      await tester.pump();

      profile.level.state = 11;
      await tester.pump();

      media.currentState!.swap(series);
      await tester.pump();

      expect(log.built.last, (rating: 0, level: 11));
      expect(log.runs, 4);
      expect(profile.level.subscriberCount, 1);

      movie.rating.state = 2;
      await tester.pump();

      expect(log.runs, 4);

      profile.level.state = 12;
      await tester.pump();

      series.rating.state = 3;
      await tester.pump();

      expect(log.built.last, (rating: 3, level: 12));
      expect(log.runs, 6);

      await tester.pumpWidget(const SizedBox());
      movie.dispose();
      series.dispose();
      profile.dispose();
    });

    testWidgets(
      'keeps a ChangeNotifierProxyProvider notifier it reuses, without '
      'running again',
      (tester) async {
        int input = 1;
        late StateSetter updateInput;
        late ProxyNotifier notifier;
        int updates = 0;
        final _Log<int> log = _Log();
        final Widget shown = _consumer(
          log,
          (context) => context.source<ProxyNotifier>().watch,
        );

        await tester.pumpWidget(
          StatefulBuilder(
            builder: (context, setState) {
              updateInput = setState;

              return Provider<int>.value(
                value: input,
                child: ChangeNotifierProxyProvider<int, ProxyNotifier>(
                  create: (_) => notifier = ProxyNotifier(),
                  update: (_, value, previous) {
                    updates++;
                    return previous!..input = value;
                  },
                  child: shown,
                ),
              );
            },
          ),
        );

        final int initialUpdates = updates;

        updateInput(() => input = 2);
        await tester.pump();

        expect(updates, greaterThan(initialUpdates));
        expect(notifier.input, 2);
        expect(log.runs, 1);
        expect(log.built, [0]);

        notifier.set(1);
        await tester.pump();

        expect(log.built, [0, 1]);
        expect(log.runs, 2);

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
        final List<ProxyNotifier> created = [];
        final _Log<int> log = _Log();
        final Widget shown = _consumer(
          log,
          (context) => context.source<ProxyNotifier>().watch,
        );

        await tester.pumpWidget(
          StatefulBuilder(
            builder: (context, setState) {
              updateInput = setState;

              return Provider<int>.value(
                value: input,
                child: ChangeNotifierProxyProvider<int, ProxyNotifier>(
                  create: (_) => ProxyNotifier(-1),
                  update: (_, value, previous) {
                    final ProxyNotifier next = ProxyNotifier(value * 10);
                    created.add(next);
                    return next;
                  },
                  child: shown,
                ),
              );
            },
          ),
        );

        expect(log.built, [10]);

        for (int value = 2; value <= 4; value++) {
          updateInput(() => input = value);
          await tester.pump();
        }

        // Each replacement ran the callback and built once, and the
        // notifiers the provider disposed were let go without errors.
        expect(tester.takeException(), isNull);
        expect(log.runs, 4);
        expect(log.built, [10, 20, 30, 40]);
        expect(log.heard, isEmpty);
        expect(
          created.take(3).every((notifier) => notifier.isDisposed),
          isTrue,
        );

        created.last.set(41);
        await tester.pump();

        expect(log.built, [10, 20, 30, 40, 41]);
        expect(log.heard, [41]);

        await tester.pumpWidget(const SizedBox());

        expect(created.last.isDisposed, isTrue);
      },
    );

    testWidgets('follows a ListenableProxyProvider fed by a ProxyProvider', (
      tester,
    ) async {
      final MediaNotifier movie = MediaNotifier('Movie');
      final MediaNotifier series = MediaNotifier('Series');
      int selection = 0;
      late StateSetter select;
      final _Log<int> log = _Log();
      final Widget shown = _consumer(
        log,
        (context) => context.source<MediaNotifier>().rating.watch,
      );

      await tester.pumpWidget(
        StatefulBuilder(
          builder: (context, setState) {
            select = setState;

            return Provider<int>.value(
              value: selection,
              child: ProxyProvider<int, _Selection>(
                update: (_, index, _) => _Selection(index),
                child: ListenableProxyProvider<_Selection, MediaNotifier>(
                  update: (_, selected, _) =>
                      selected.index == 0 ? movie : series,
                  // The test owns these notifiers.
                  dispose: (_, _) {},
                  child: shown,
                ),
              ),
            );
          },
        ),
      );

      movie.rating.state = 1;
      await tester.pump();

      select(() => selection = 1);
      await tester.pump();

      expect(log.built, [0, 1, 0]);
      expect(log.runs, 3);

      movie.rating.state = 2;
      await tester.pump();

      expect(log.runs, 3);

      series.rating.state = 3;
      await tester.pump();

      expect(log.built, [0, 1, 0, 3]);
      expect(log.runs, 4);

      await tester.pumpWidget(const SizedBox());
      movie.dispose();
      series.dispose();
    });

    testWidgets('throws ProviderNotFoundException when nothing provides it', (
      tester,
    ) async {
      await tester.pumpWidget(
        _consumer(_Log<String>(), (context) {
          return context.source<MediaNotifier>().watch;
        }),
      );

      expect(tester.takeException(), isA<ProviderNotFoundException>());
    });

    testWidgets('leaves no lookup scope behind when its callback throws', (
      tester,
    ) async {
      final CountedField<int> field = CountedField(0);
      final CounterNotifier counter = CounterNotifier();

      await tester.pumpWidget(
        StateBuilder<int>.combine(
          source: (context) {
            field.watch;
            throw StateError('The callback failed.');
          },
          builder: (_, state, _) => const SizedBox(),
        ),
      );

      expect(tester.takeException(), isA<StateError>());
      expect(field.subscriberCount, 0);

      // A lookup in a plain build afterwards isn't taken for a tracked one.
      final List<CounterNotifier> found = [];

      await tester.pumpWidget(
        ChangeNotifierProvider<CounterNotifier>.value(
          value: counter,
          child: Builder(
            builder: (context) {
              found.add(context.source<CounterNotifier>());
              return const SizedBox();
            },
          ),
        ),
      );

      expect(found, [same(counter)]);

      await tester.pumpWidget(const SizedBox());
      field.dispose();
      counter.dispose();
    });
  });

  group('A conditional lookup in a .combine widget', () {
    testWidgets('is added and removed, and subscribes again when it returns', (
      tester,
    ) async {
      final MediaNotifier movie = MediaNotifier('Movie');
      final CountedField<bool> include = CountedField(false);
      final _Log<({bool enabled, int? rating})> log = _Log();

      await tester.pumpWidget(
        ChangeNotifierProvider<MediaNotifier>.value(
          value: movie,
          child: _consumer(log, (context) {
            final bool enabled = include.watch;
            return (
              enabled: enabled,
              rating: enabled
                  ? context.source<MediaNotifier>().rating.watch
                  : null,
            );
          }),
        ),
      );

      expect(movie.rating.subscriberCount, 0);

      include.state = true;
      await tester.pump();

      expect(log.built.last, (enabled: true, rating: 0));
      expect(movie.rating.subscriberCount, 1);

      include.state = false;
      await tester.pump();

      expect(log.built.last, (enabled: false, rating: null));
      expect(movie.rating.subscriberCount, 0);

      // A change while it's removed is ignored.
      movie.rating.state = 1;
      await tester.pump();

      expect(log.runs, 3);
      expect(log.built, hasLength(3));

      include.state = true;
      await tester.pump();

      expect(log.built.last, (enabled: true, rating: 1));
      expect(movie.rating.subscriberCount, 1);

      // One change runs the callback exactly once.
      movie.rating.state = 2;
      await tester.pump();

      expect(log.runs, 5);
      expect(log.built, hasLength(5));
      expect(log.built.last, (enabled: true, rating: 2));

      await tester.pumpWidget(const SizedBox());

      expect(movie.rating.subscriberCount, 0);
      expect(include.subscriberCount, 0);

      include.dispose();
      movie.dispose();
    });

    testWidgets('is not followed when its provider is swapped after it was '
        'removed', (tester) async {
      final _MediaKey provider = GlobalKey();
      final MediaNotifier movie = MediaNotifier('Movie');
      final MediaNotifier series = MediaNotifier('Series');
      final CountedField<bool> include = CountedField(false);
      final _Log<({bool enabled, int? rating})> log = _Log();

      await tester.pumpWidget(
        SwappableProvider<MediaNotifier>(
          key: provider,
          initialValue: movie,
          listenable: true,
          child: _consumer(log, (context) {
            final bool enabled = include.watch;
            return (
              enabled: enabled,
              rating: enabled
                  ? context.source<MediaNotifier>().rating.watch
                  : null,
            );
          }),
        ),
      );

      include.state = true;
      await tester.pump();

      include.state = false;
      await tester.pump();

      expect(log.runs, 3);
      expect(log.built, [
        (enabled: false, rating: null),
        (enabled: true, rating: 0),
        (enabled: false, rating: null),
      ]);

      // The provider it no longer looks up is swapped.
      provider.currentState!.swap(series);
      await tester.pump();

      expect(log.runs, 3);
      expect(log.built, hasLength(3));
      expect(log.heard, hasLength(2));
      expect(movie.rating.subscriberCount, 0);
      expect(series.rating.subscriberCount, 0);

      movie.rating.state = 1;
      series.rating.state = 1;
      await tester.pump();

      expect(log.runs, 3);
      expect(log.built, hasLength(3));

      // Looked up again, it finds the series.
      include.state = true;
      await tester.pump();

      expect(log.built.last, (enabled: true, rating: 1));
      expect(series.rating.subscriberCount, 1);

      await tester.pumpWidget(const SizedBox());

      include.dispose();
      movie.dispose();
      series.dispose();
    });

    testWidgets('is removed while another lookup stays', (tester) async {
      final MediaNotifier movie = MediaNotifier('Movie');
      final ProfileNotifier profile = ProfileNotifier();
      final CountedField<bool> include = CountedField(false);
      final _Log<({int? rating, int level})> log = _Log();

      await tester.pumpWidget(
        ChangeNotifierProvider<ProfileNotifier>.value(
          value: profile,
          child: ChangeNotifierProvider<MediaNotifier>.value(
            value: movie,
            child: _consumer(log, (context) {
              final bool enabled = include.watch;
              final int level = context.source<ProfileNotifier>().level.watch;

              return (
                rating: enabled
                    ? context.source<MediaNotifier>().rating.watch
                    : null,
                level: level,
              );
            }),
          ),
        ),
      );

      include.state = true;
      await tester.pump();

      expect(log.built.last, (rating: 0, level: 10));

      include.state = false;
      await tester.pump();

      expect(log.built.last, (rating: null, level: 10));
      expect(movie.rating.subscriberCount, 0);
      expect(profile.level.subscriberCount, 1);

      movie.rating.state = 1;
      await tester.pump();

      expect(log.runs, 3);

      profile.level.state = 11;
      await tester.pump();

      expect(log.runs, 4);
      expect(log.built.last, (rating: null, level: 11));

      await tester.pumpWidget(const SizedBox());

      expect(profile.level.subscriberCount, 0);

      include.dispose();
      movie.dispose();
      profile.dispose();
    });

    testWidgets('rebuilds when it is added without changing the combined '
        'state', (tester) async {
      final MediaNotifier movie = MediaNotifier('Movie');
      final CountedField<bool> include = CountedField(false);
      final _Log<int> log = _Log();

      await tester.pumpWidget(
        ChangeNotifierProvider<MediaNotifier>.value(
          value: movie,
          child: _consumer(log, (context) {
            if (include.watch) {
              // The lookup and its field are read, but not returned.
              context.source<MediaNotifier>().rating.watch;
            }
            return 0;
          }),
        ),
      );

      include.state = true;
      await tester.pump();

      // The new lookup needs a build to depend on its provider.
      expect(log.runs, 2);
      expect(log.built, [0, 0]);
      expect(log.heard, isEmpty);
      expect(movie.rating.subscriberCount, 1);

      movie.rating.state = 1;
      await tester.pump();

      expect(log.runs, 3);
      expect(log.built, [0, 0]);
      expect(log.heard, isEmpty);

      await tester.pumpWidget(const SizedBox());

      expect(movie.rating.subscriberCount, 0);

      include.dispose();
      movie.dispose();
    });

    testWidgets('is swapped while two conditional lookups are active', (
      tester,
    ) async {
      final _MediaKey media = GlobalKey();
      final MediaNotifier movie = MediaNotifier('Movie');
      final MediaNotifier series = MediaNotifier('Series');
      final ProfileNotifier profile = ProfileNotifier();
      final CountedField<bool> includeMedia = CountedField(false);
      final CountedField<bool> includeProfile = CountedField(false);
      final _Log<({int? rating, int? level})> log = _Log();

      await tester.pumpWidget(
        SwappableProvider<MediaNotifier>(
          key: media,
          initialValue: movie,
          child: ChangeNotifierProvider<ProfileNotifier>.value(
            value: profile,
            child: _consumer(log, (context) {
              final bool withMedia = includeMedia.watch;
              final bool withProfile = includeProfile.watch;

              return (
                rating: withMedia
                    ? context.source<MediaNotifier>().rating.watch
                    : null,
                level: withProfile
                    ? context.source<ProfileNotifier>().level.watch
                    : null,
              );
            }),
          ),
        ),
      );

      includeMedia.state = true;
      await tester.pump();

      includeProfile.state = true;
      await tester.pump();

      expect(log.built.last, (rating: 0, level: 10));

      media.currentState!.swap(series);
      await tester.pump();

      expect(log.runs, 4);
      expect(log.built.last, (rating: 0, level: 10));
      expect(movie.rating.subscriberCount, 0);
      expect(series.rating.subscriberCount, 1);
      expect(profile.level.subscriberCount, 1);

      final int builds = log.built.length;

      movie.rating.state = 1;
      await tester.pump();

      expect(log.runs, 4);
      expect(log.built, hasLength(builds));

      profile.level.state = 11;
      await tester.pump();

      expect(log.runs, 5);
      expect(log.built.last, (rating: 0, level: 11));

      series.rating.state = 2;
      await tester.pump();

      expect(log.runs, 6);
      expect(log.built.last, (rating: 2, level: 11));

      await tester.pumpWidget(const SizedBox());

      expect(series.rating.subscriberCount, 0);
      expect(profile.level.subscriberCount, 0);

      includeMedia.dispose();
      includeProfile.dispose();
      movie.dispose();
      series.dispose();
      profile.dispose();
    });
  });

  group('Swapping providers under a .combine widget', () {
    testWidgets('one after the other, and both in one frame, in either order', (
      tester,
    ) async {
      final _MediaKey media = GlobalKey();
      final _ProfileKey profiles = GlobalKey();
      final MediaNotifier movie = MediaNotifier('Movie');
      final MediaNotifier series = MediaNotifier('Series');
      final ProfileNotifier guest = ProfileNotifier(1);
      final ProfileNotifier member = ProfileNotifier(2);
      final _Log<({String title, int profile})> log = _Log();

      await tester.pumpWidget(
        SwappableProvider<MediaNotifier>(
          key: media,
          initialValue: movie,
          child: SwappableProvider<ProfileNotifier>(
            key: profiles,
            initialValue: guest,
            child: _consumer(
              log,
              (context) => (
                title: context.source<MediaNotifier>().watch,
                profile: context.source<ProfileNotifier>().watch,
              ),
            ),
          ),
        ),
      );

      Future<void> expectOneRunAndBuild(
        void Function() swap,
        ({String title, int profile}) shown,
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

      await expectOneRunAndBuild(() => media.currentState!.swap(series), (
        title: 'Series',
        profile: 1,
      ));
      await expectOneRunAndBuild(() => profiles.currentState!.swap(member), (
        title: 'Series',
        profile: 2,
      ));
      // Both in one frame, the inner provider first.
      await expectOneRunAndBuild(() {
        profiles.currentState!.swap(guest);
        media.currentState!.swap(movie);
      }, (title: 'Movie', profile: 1));
      // Both in one frame, the outer provider first.
      await expectOneRunAndBuild(() {
        media.currentState!.swap(series);
        profiles.currentState!.swap(member);
      }, (title: 'Series', profile: 2));

      expect(movie.subscriberCount, 0);
      expect(guest.subscriberCount, 0);
      expect(series.subscriberCount, 1);
      expect(member.subscriberCount, 1);

      // Only the current notifiers reach the widget, once per change.
      movie.rename('Movie, stale');
      guest.set(-1);
      await tester.pump();

      expect(log.runs, 5);

      series.rename('Series, renamed');
      await tester.pump();

      member.set(3);
      await tester.pump();

      expect(log.runs, 7);
      expect(log.heard, [
        (title: 'Series, renamed', profile: 2),
        (title: 'Series, renamed', profile: 3),
      ]);

      await tester.pumpWidget(const SizedBox());

      expect(series.subscriberCount, 0);
      expect(member.subscriberCount, 0);

      for (final ChangeNotifier notifier in [movie, series, guest, member]) {
        notifier.dispose();
      }
    });

    testWidgets('when the callback reads the providers in another order', (
      tester,
    ) async {
      final _MediaKey media = GlobalKey();
      final _ProfileKey profiles = GlobalKey();
      final MediaNotifier movie = MediaNotifier('Movie');
      final MediaNotifier series = MediaNotifier('Series');
      final ProfileNotifier guest = ProfileNotifier(1);
      final ProfileNotifier member = ProfileNotifier(2);
      final CountedField<bool> reversed = CountedField(false);
      final _Log<List<Object>> log = _Log();

      await tester.pumpWidget(
        SwappableProvider<MediaNotifier>(
          key: media,
          initialValue: movie,
          child: SwappableProvider<ProfileNotifier>(
            key: profiles,
            initialValue: guest,
            child: _consumer(log, (context) {
              if (reversed.watch) {
                final int profile = context.source<ProfileNotifier>().watch;
                final String title = context.source<MediaNotifier>().watch;
                return [profile, title];
              }

              final String title = context.source<MediaNotifier>().watch;
              final int profile = context.source<ProfileNotifier>().watch;
              return [title, profile];
            }),
          ),
        ),
      );

      reversed.state = true;
      await tester.pump();

      expect(log.built.last, [1, 'Movie']);

      media.currentState!.swap(series);
      await tester.pump();

      expect(log.built.last, [1, 'Series']);

      reversed.state = false;
      await tester.pump();

      profiles.currentState!.swap(member);
      await tester.pump();

      expect(log.runs, 5);
      expect(log.built, [
        ['Movie', 1],
        [1, 'Movie'],
        [1, 'Series'],
        ['Series', 1],
        ['Series', 2],
      ]);
      expect(movie.subscriberCount, 0);
      expect(guest.subscriberCount, 0);
      expect(series.subscriberCount, 1);
      expect(member.subscriberCount, 1);

      movie.rename('Movie, stale');
      guest.set(-1);
      await tester.pump();

      expect(log.runs, 5);

      member.set(3);
      await tester.pump();

      expect(log.runs, 6);
      expect(log.built.last, ['Series', 3]);

      await tester.pumpWidget(const SizedBox());

      reversed.dispose();
      for (final ChangeNotifier notifier in [movie, series, guest, member]) {
        notifier.dispose();
      }
    });

    testWidgets('back and forth keeps one subscription to each notifier', (
      tester,
    ) async {
      final _MediaKey media = GlobalKey();
      final MediaNotifier movie = MediaNotifier('Movie');
      final MediaNotifier series = MediaNotifier('Series');
      final _Log<String> log = _Log();

      await tester.pumpWidget(
        SwappableProvider<MediaNotifier>(
          key: media,
          initialValue: movie,
          child: _consumer(
            log,
            (context) => context.source<MediaNotifier>().watch,
          ),
        ),
      );

      for (int round = 0; round < 3; round++) {
        media.currentState!.swap(series);
        await tester.pump();

        expect(movie.subscriberCount, 0);
        expect(series.subscriberCount, 1);

        media.currentState!.swap(movie);
        await tester.pump();

        expect(movie.subscriberCount, 1);
        expect(series.subscriberCount, 0);
      }

      expect(log.runs, 7);
      expect(log.built, hasLength(7));
      expect(log.heard, isEmpty);

      // A change reaches it exactly once.
      movie.rename('Movie, renamed');
      await tester.pump();

      expect(log.runs, 8);
      expect(log.built, hasLength(8));
      expect(log.heard, ['Movie, renamed']);

      await tester.pumpWidget(const SizedBox());
      movie.dispose();
      series.dispose();
    });

    testWidgets('that it read in another order, and no longer reads', (
      tester,
    ) async {
      final _MediaKey media = GlobalKey();
      final _ProfileKey profiles = GlobalKey();
      final MediaNotifier movie = MediaNotifier('Movie');
      final MediaNotifier series = MediaNotifier('Series');
      final ProfileNotifier guest = ProfileNotifier(1);
      final ProfileNotifier member = ProfileNotifier(2);
      final CountedField<int> step = CountedField(0);
      final _Log<String> log = _Log();

      await tester.pumpWidget(
        SwappableProvider<MediaNotifier>(
          key: media,
          initialValue: movie,
          child: SwappableProvider<ProfileNotifier>(
            key: profiles,
            initialValue: guest,
            child: _consumer(log, (context) {
              // Step 0 reads both, step 1 reads them in the other order, and
              // step 2 reads only the profile.
              return switch (step.watch) {
                0 =>
                  '${context.source<MediaNotifier>().watch} '
                      '${context.source<ProfileNotifier>().watch}',
                1 =>
                  '${context.source<ProfileNotifier>().watch} '
                      '${context.source<MediaNotifier>().watch}',
                _ => '${context.source<ProfileNotifier>().watch}',
              };
            }),
          ),
        ),
      );

      step.state = 1;
      await tester.pump();

      step.state = 2;
      await tester.pump();

      expect(log.built, ['Movie 1', '1 Movie', '1']);
      expect(movie.subscriberCount, 0);

      // The media provider it no longer reads is swapped, then the movie it
      // read is changed: neither reaches the widget.
      media.currentState!.swap(series);
      await tester.pump();

      movie.rename('Movie, stale');
      series.rename('Series, renamed');
      await tester.pump();

      expect(log.runs, 3);
      expect(log.built, hasLength(3));

      // The profile it still reads is followed once.
      profiles.currentState!.swap(member);
      await tester.pump();

      expect(log.runs, 4);
      expect(log.built, ['Movie 1', '1 Movie', '1', '2']);
      expect(log.heard, ['1 Movie', '1']);

      await tester.pumpWidget(const SizedBox());

      step.dispose();
      for (final ChangeNotifier notifier in [movie, series, guest, member]) {
        notifier.dispose();
      }
    });

    testWidgets('rebuilds each .combine widget that reads them once', (
      tester,
    ) async {
      final _MediaKey media = GlobalKey();
      final MediaNotifier movie = MediaNotifier('Movie');
      final MediaNotifier series = MediaNotifier('Series');
      final _Log<String> first = _Log();
      final _Log<String> second = _Log();

      await tester.pumpWidget(
        SwappableProvider<MediaNotifier>(
          key: media,
          initialValue: movie,
          child: Column(
            children: [
              _consumer(first, (context) {
                return context.source<MediaNotifier>().watch;
              }),
              _consumer(second, (context) {
                return context.source<MediaNotifier>().rating.watch > 0
                    ? 'rated'
                    : context.source<MediaNotifier>().state;
              }),
            ],
          ),
        ),
      );

      media.currentState!.swap(series);
      await tester.pump();

      expect(first.built, ['Movie', 'Series']);
      expect(second.built, ['Movie', 'Series']);
      expect(series.subscriberCount, 1);
      expect(series.rating.subscriberCount, 1);

      await tester.pumpWidget(const SizedBox());
      movie.dispose();
      series.dispose();
    });

    testWidgets('in the frame it is removed leaves no subscriptions', (
      tester,
    ) async {
      final _MediaKey media = GlobalKey();
      final MediaNotifier movie = MediaNotifier('Movie');
      final MediaNotifier series = MediaNotifier('Series');
      bool isShown = true;
      late StateSetter update;
      final _Log<String> log = _Log();

      await tester.pumpWidget(
        SwappableProvider<MediaNotifier>(
          key: media,
          initialValue: movie,
          child: StatefulBuilder(
            builder: (context, setState) {
              update = setState;

              return isShown
                  ? _consumer(
                      log,
                      (context) => context.source<MediaNotifier>().watch,
                    )
                  : const SizedBox();
            },
          ),
        ),
      );

      media.currentState!.swap(series);
      update(() => isShown = false);
      await tester.pump();

      expect(tester.takeException(), isNull);
      expect(movie.subscriberCount, 0);
      expect(series.subscriberCount, 0);

      movie.rename('Movie, renamed');
      series.rename('Series, renamed');
      await tester.pump();

      expect(log.heard, isEmpty);

      movie.dispose();
      series.dispose();
    });

    testWidgets(
      'and changing a notifier in the same frame hears only that change',
      (tester) async {
        final _MediaKey media = GlobalKey();
        final MediaNotifier movie = MediaNotifier('Movie');
        final MediaNotifier series = MediaNotifier('Series');
        final _Log<String> log = _Log();

        await tester.pumpWidget(
          SwappableProvider<MediaNotifier>(
            key: media,
            initialValue: movie,
            child: _consumer(
              log,
              (context) => context.source<MediaNotifier>().watch,
            ),
          ),
        );

        movie.rename('Movie, renamed');
        media.currentState!.swap(series);
        await tester.pump();

        // The change is heard, the swap isn't, and one frame shows the
        // series.
        expect(log.heard, ['Movie, renamed']);
        expect(log.built, ['Movie', 'Series']);
        expect(movie.subscriberCount, 0);
        expect(series.subscriberCount, 1);

        await tester.pumpWidget(const SizedBox());
        movie.dispose();
        series.dispose();
      },
    );

    testWidgets('while the parent rebuilds it, builds once without a '
        'listener call', (tester) async {
      final _MediaKey media = GlobalKey();
      final MediaNotifier movie = MediaNotifier('Movie');
      final MediaNotifier series = MediaNotifier('Series');
      late StateSetter rebuildParent;
      final _Log<String> log = _Log();

      await tester.pumpWidget(
        SwappableProvider<MediaNotifier>(
          key: media,
          initialValue: movie,
          child: StatefulBuilder(
            builder: (context, setState) {
              rebuildParent = setState;

              // A new widget on each build of the parent.
              return _consumer(
                log,
                (context) => context.source<MediaNotifier>().watch,
              );
            },
          ),
        ),
      );

      media.currentState!.swap(series);
      rebuildParent(() {});
      await tester.pump();

      expect(log.built, ['Movie', 'Series']);
      expect(log.heard, isEmpty);
      expect(movie.subscriberCount, 0);
      expect(series.subscriberCount, 1);

      await tester.pumpWidget(const SizedBox());
      movie.dispose();
      series.dispose();
    });
  });
}

/// A selection that a `ProxyProvider` derives from an index.
class _Selection {
  const _Selection(this.index);

  final int index;
}
