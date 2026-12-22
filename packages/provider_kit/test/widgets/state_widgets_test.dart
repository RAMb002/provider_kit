import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:provider_kit/provider_kit.dart';

import '../helpers/swappable_provider.dart';
import '../helpers/test_notifiers.dart';

/// Builds the widget under test, looking the counter up through
/// `context.source`. It reports what it builds to [built] and what it hears
/// to [heard].
typedef _WidgetFactory = Widget Function(List<int> built, List<int> heard);

/// The value the widget under test shows or hears for a state.
typedef _ValueOf = int Function(int state);

/// The value the `.select` widgets select from a state.
int _selected(int state) => state + 100;

final List<({String name, _WidgetFactory build, _ValueOf value})> _widgets = [
  (
    name: 'StateBuilder',
    value: (state) => state,
    build: (built, heard) => StateBuilder(
      source: (context) => context.source<CounterNotifier>(),
      builder: (_, state, _) {
        built.add(state);
        return Text('$state');
      },
    ),
  ),
  (
    name: 'StateBuilder.select',
    value: _selected,
    build: (built, heard) => StateBuilder.select(
      source: (context) => context.source<CounterNotifier>(),
      selector: _selected,
      builder: (_, value, _) {
        built.add(value);
        return Text('$value');
      },
    ),
  ),
  (
    name: 'StateListener',
    value: (state) => state,
    build: (built, heard) => StateListener(
      source: (context) => context.source<CounterNotifier>(),
      listener: (_, state) => heard.add(state),
      child: const SizedBox(),
    ),
  ),
  (
    name: 'StateListener.select',
    value: _selected,
    build: (built, heard) => StateListener.select(
      source: (context) => context.source<CounterNotifier>(),
      selector: _selected,
      listener: (_, value) => heard.add(value),
      child: const SizedBox(),
    ),
  ),
  (
    name: 'StateConsumer',
    value: (state) => state,
    build: (built, heard) => StateConsumer(
      source: (context) => context.source<CounterNotifier>(),
      builder: (_, state, _) {
        built.add(state);
        return Text('$state');
      },
      listener: (_, state) => heard.add(state),
    ),
  ),
  (
    name: 'StateConsumer.select',
    value: _selected,
    build: (built, heard) => StateConsumer.select(
      source: (context) => context.source<CounterNotifier>(),
      selector: _selected,
      builder: (_, value, _) {
        built.add(value);
        return Text('$value');
      },
      listener: (_, value) => heard.add(value),
    ),
  ),
];

void main() {
  for (final (:String name, :_WidgetFactory build, :_ValueOf value)
      in _widgets) {
    final bool isListener = name.startsWith('StateListener');
    final bool isBuilder = !isListener;
    final bool hears = isListener || name.startsWith('StateConsumer');

    group('$name with context.source', () {
      testWidgets(
        'shows the provided notifier and lets go of it when removed',
        (tester) async {
          final CounterNotifier counter = CounterNotifier(1);
          final List<int> built = [];
          final List<int> heard = [];

          await tester.pumpWidget(
            host(
              ChangeNotifierProvider<CounterNotifier>.value(
                value: counter,
                child: build(built, heard),
              ),
            ),
          );

          expect(built, isBuilder ? [value(1)] : isEmpty);
          expect(counter.subscriberCount, 1);

          counter.increment();
          await tester.pump();

          expect(built, isBuilder ? [value(1), value(2)] : isEmpty);
          expect(heard, hears ? [value(2)] : isEmpty);

          await tester.pumpWidget(const SizedBox());

          expect(counter.subscriberCount, 0);

          counter.dispose();
        },
      );

      testWidgets(
        'follows a provider swap without a listener call, and ignores the '
        'previous notifier',
        (tester) async {
          final GlobalKey<SwappableProviderState<CounterNotifier>> provider =
              GlobalKey();
          final CounterNotifier first = CounterNotifier(1);
          final CounterNotifier second = CounterNotifier(10);
          final List<int> built = [];
          final List<int> heard = [];
          int parentBuilds = 0;

          await tester.pumpWidget(
            host(
              SwappableProvider<CounterNotifier>(
                key: provider,
                initialValue: first,
                child: Builder(
                  builder: (context) {
                    parentBuilds++;
                    return build(built, heard);
                  },
                ),
              ),
            ),
          );

          provider.currentState!.swap(second);
          await tester.pump();

          // The swap shows the new notifier, without a listener call.
          expect(built, isBuilder ? [value(1), value(10)] : isEmpty);
          expect(heard, isEmpty);
          expect(parentBuilds, 1);
          expect(first.subscriberCount, 0);
          expect(second.subscriberCount, 1);

          // The previous notifier no longer reaches the widget.
          first.increment();
          await tester.pump();

          expect(built, isBuilder ? [value(1), value(10)] : isEmpty);
          expect(heard, isEmpty);

          second.increment();
          await tester.pump();

          expect(built, isBuilder ? [value(1), value(10), value(11)] : isEmpty);
          expect(heard, hears ? [value(11)] : isEmpty);

          // Swapping back moves to the first notifier again, once.
          provider.currentState!.swap(first);
          await tester.pump();

          expect(
            built,
            isBuilder ? [value(1), value(10), value(11), value(2)] : isEmpty,
          );
          expect(heard, hears ? [value(11)] : isEmpty);
          expect(first.subscriberCount, 1);
          expect(second.subscriberCount, 0);
          expect(parentBuilds, 1);

          await tester.pumpWidget(const SizedBox());

          expect(first.subscriberCount, 0);

          first.dispose();
          second.dispose();
        },
      );

      testWidgets('keeps one subscription while its parent rebuilds', (
        tester,
      ) async {
        final CounterNotifier counter = CounterNotifier(1);
        final List<int> heard = [];
        late StateSetter rebuildParent;

        await tester.pumpWidget(
          host(
            StatefulBuilder(
              builder: (context, setState) {
                rebuildParent = setState;

                return ChangeNotifierProvider<CounterNotifier>.value(
                  value: counter,
                  child: build([], heard),
                );
              },
            ),
          ),
        );

        rebuildParent(() {});
        await tester.pump();
        rebuildParent(() {});
        await tester.pump();

        expect(counter.subscriberCount, 1);

        counter.increment();
        await tester.pump();

        expect(heard, hears ? [value(2)] : isEmpty);

        await tester.pumpWidget(const SizedBox());
        counter.dispose();
      });
    });
  }

  group('A state widget with context.source', () {
    testWidgets('looks up the current notifier when it is mounted again', (
      tester,
    ) async {
      final CounterNotifier first = CounterNotifier(1);
      final CounterNotifier second = CounterNotifier(10);
      CounterNotifier current = first;
      bool isShown = true;
      late StateSetter update;
      final List<int> built = [];
      final List<int> heard = [];

      await tester.pumpWidget(
        host(
          StatefulBuilder(
            builder: (context, setState) {
              update = setState;

              return ChangeNotifierProvider<CounterNotifier>.value(
                value: current,
                child: isShown
                    ? StateConsumer(
                        source: (context) => context.source<CounterNotifier>(),
                        builder: (_, state, _) {
                          built.add(state);
                          return Text('$state');
                        },
                        listener: (_, state) => heard.add(state),
                      )
                    : const SizedBox(),
              );
            },
          ),
        ),
      );

      update(() => isShown = false);
      await tester.pump();

      // The provider changes while the widget isn't there.
      update(() => current = second);
      await tester.pump();

      update(() => isShown = true);
      await tester.pump();

      expect(built, [1, 10]);
      expect(first.subscriberCount, 0);
      expect(second.subscriberCount, 1);

      first.increment();
      second.increment();
      await tester.pump();

      expect(built, [1, 10, 11]);
      expect(heard, [11]);

      await tester.pumpWidget(const SizedBox());
      first.dispose();
      second.dispose();
    });

    testWidgets('throws ProviderNotFoundException when nothing provides it', (
      tester,
    ) async {
      await tester.pumpWidget(
        host(
          StateBuilder(
            source: (context) => context.source<CounterNotifier>(),
            builder: (_, state, _) => Text('$state'),
          ),
        ),
      );

      expect(tester.takeException(), isA<ProviderNotFoundException>());
    });

    testWidgets('lets go of both notifiers when it is removed in the frame '
        'of a swap', (tester) async {
      final GlobalKey<SwappableProviderState<CounterNotifier>> provider =
          GlobalKey();
      final CounterNotifier first = CounterNotifier(1);
      final CounterNotifier second = CounterNotifier(10);
      bool isShown = true;
      late StateSetter update;
      final List<int> heard = [];

      await tester.pumpWidget(
        host(
          SwappableProvider<CounterNotifier>(
            key: provider,
            initialValue: first,
            child: StatefulBuilder(
              builder: (context, setState) {
                update = setState;

                return isShown
                    ? StateListener(
                        source: (context) => context.source<CounterNotifier>(),
                        listener: (_, state) => heard.add(state),
                        child: const SizedBox(),
                      )
                    : const SizedBox();
              },
            ),
          ),
        ),
      );

      provider.currentState!.swap(second);
      update(() => isShown = false);
      await tester.pump();

      expect(first.subscriberCount, 0);
      expect(second.subscriberCount, 0);

      first.increment();
      second.increment();
      await tester.pump();

      expect(heard, isEmpty);

      first.dispose();
      second.dispose();
    });
  });

  group('A source that a provided notifier holds', () {
    testWidgets('follows a swap of its holder, even while a mutation runs', (
      tester,
    ) async {
      final GlobalKey<SwappableProviderState<MediaNotifier>> provider =
          GlobalKey();
      final MediaNotifier movie = MediaNotifier('Movie');
      final MediaNotifier series = MediaNotifier('Series');
      final List<MutationState<void>> built = [];
      final List<MutationState<void>> heard = [];

      await tester.pumpWidget(
        host(
          SwappableProvider<MediaNotifier>(
            key: provider,
            initialValue: movie,
            child: StateConsumer(
              source: (context) => context.source<MediaNotifier>().save,
              builder: (_, state, _) {
                built.add(state);
                return const SizedBox();
              },
              listener: (_, state) => heard.add(state),
            ),
          ),
        ),
      );

      final PendingRun movieSave = PendingRun(movie.save);
      await tester.pump();

      expect(built.last, isA<MutationLoading<void>>());
      expect(heard, [isA<MutationLoading<void>>()]);

      // The series shows its own idle mutation, without a listener call.
      provider.currentState!.swap(series);
      await tester.pump();

      expect(built.last, isA<MutationIdle<void>>());
      expect(heard, hasLength(1));

      final PendingRun seriesSave = PendingRun(series.save);
      await tester.pump();

      expect(heard, hasLength(2));

      // Back on the movie, its mutation is still running.
      provider.currentState!.swap(movie);
      await tester.pump();

      expect(built.last, isA<MutationLoading<void>>());
      expect(heard, hasLength(2));

      // The series finishing no longer reaches the widget.
      await seriesSave.finish();
      await tester.pump();

      expect(heard, hasLength(2));

      await movieSave.finish();
      await tester.pump();

      expect(built.last, isA<MutationSuccess<void>>());
      expect(heard, hasLength(3));
      expect(heard.last, isA<MutationSuccess<void>>());

      await tester.pumpWidget(const SizedBox());
      movie.dispose();
      series.dispose();
    });

    testWidgets('does not rebuild when the holder notifies', (tester) async {
      final GlobalKey<SwappableProviderState<MediaNotifier>> provider =
          GlobalKey();
      final MediaNotifier movie = MediaNotifier('Movie');
      final MediaNotifier series = MediaNotifier('Series');
      final List<int> built = [];

      await tester.pumpWidget(
        host(
          SwappableProvider<MediaNotifier>(
            key: provider,
            initialValue: movie,
            child: StateBuilder(
              source: (context) => context.source<MediaNotifier>().rating,
              builder: (_, rating, _) {
                built.add(rating);
                return Text('$rating');
              },
            ),
          ),
        ),
      );

      movie.rename('Movie, renamed');
      await tester.pump();

      expect(built, [0]);

      movie.rating.state = 1;
      await tester.pump();

      expect(built, [0, 1]);

      provider.currentState!.swap(series);
      await tester.pump();

      expect(built, [0, 1, 0]);
      expect(movie.rating.subscriberCount, 0);
      expect(series.rating.subscriberCount, 1);

      movie.rating.state = 2;
      await tester.pump();

      expect(built, [0, 1, 0]);

      series.rating.state = 3;
      await tester.pump();

      expect(built, [0, 1, 0, 3]);

      await tester.pumpWidget(const SizedBox());
      movie.dispose();
      series.dispose();
    });

    testWidgets('works with a plain ChangeNotifier holder', (tester) async {
      final SettingsNotifier settings = SettingsNotifier();
      final List<bool> built = [];

      await tester.pumpWidget(
        host(
          ChangeNotifierProvider<SettingsNotifier>.value(
            value: settings,
            child: StateBuilder(
              source: (context) => context.source<SettingsNotifier>().darkMode,
              builder: (_, darkMode, _) {
                built.add(darkMode);
                return const SizedBox();
              },
            ),
          ),
        ),
      );

      settings.touch();
      await tester.pump();

      expect(built, [false]);

      settings.darkMode.state = true;
      await tester.pump();

      expect(built, [false, true]);

      await tester.pumpWidget(const SizedBox());

      expect(settings.darkMode.subscriberCount, 0);

      settings.dispose();
    });

    testWidgets(
      'follows a source its holder replaces, when looked up with select',
      (tester) async {
        final _DraftNotifier draft = _DraftNotifier();
        final Mutation<void> first = draft.submit;
        final List<MutationState<void>> heard = [];

        await tester.pumpWidget(
          host(
            ChangeNotifierProvider<_DraftNotifier>.value(
              value: draft,
              child: StateListener(
                source: (context) =>
                    context.select((_DraftNotifier draft) => draft.submit),
                listener: (_, state) => heard.add(state),
                child: const SizedBox(),
              ),
            ),
          ),
        );

        draft.replaceSubmit();
        await tester.pump();

        // The replacement isn't a state change of its own.
        expect(heard, isEmpty);

        final PendingRun oldRun = PendingRun(first);
        await tester.pump();

        expect(heard, isEmpty);

        final PendingRun newRun = PendingRun(draft.submit);
        await tester.pump();

        expect(heard, [isA<MutationLoading<void>>()]);

        await oldRun.finish();
        await newRun.finish();
        await tester.pump();

        expect(heard, [
          isA<MutationLoading<void>>(),
          isA<MutationSuccess<void>>(),
        ]);

        await tester.pumpWidget(const SizedBox());
        draft.dispose();
      },
    );
  });

  group('Proxy providers', () {
    testWidgets(
      'keeps a ChangeNotifierProxyProvider notifier it reuses, without '
      'rebuilding',
      (tester) async {
        int input = 1;
        late StateSetter updateInput;
        late ProxyNotifier notifier;
        int updates = 0;
        final List<int> built = [];

        // Built once, so it only rebuilds through its dependencies.
        final Widget shown = StateBuilder(
          source: (context) => context.source<ProxyNotifier>(),
          builder: (_, state, _) {
            built.add(state);
            return Text('$state');
          },
        );

        await tester.pumpWidget(
          host(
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
          ),
        );

        final int initialUpdates = updates;

        updateInput(() => input = 2);
        await tester.pump();

        expect(updates, greaterThan(initialUpdates));
        expect(notifier.input, 2);
        expect(built, [0]);

        notifier.set(1);
        await tester.pump();

        expect(built, [0, 1]);

        await tester.pumpWidget(const SizedBox());

        // The provider created the notifier, so it disposes it.
        expect(notifier.isDisposed, isTrue);
      },
    );

    testWidgets(
      'moves to the notifier a ChangeNotifierProxyProvider replaces and '
      'disposes',
      (tester) async {
        int input = 1;
        late StateSetter updateInput;
        final List<ProxyNotifier> created = [];
        final List<int> built = [];
        final List<int> heard = [];

        // Built once, so it only rebuilds through its dependencies.
        final Widget shown = StateConsumer(
          source: (context) => context.source<ProxyNotifier>(),
          builder: (_, state, _) {
            built.add(state);
            return Text('$state');
          },
          listener: (_, state) => heard.add(state),
        );

        await tester.pumpWidget(
          host(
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
          ),
        );

        expect(built, [10]);

        updateInput(() => input = 2);
        await tester.pump();

        // The provider disposed the notifier it replaced, and the widget let
        // go of it without errors.
        expect(created.first.isDisposed, isTrue);
        expect(tester.takeException(), isNull);
        expect(built, [10, 20]);
        expect(heard, isEmpty);

        created.last.set(21);
        await tester.pump();

        expect(built, [10, 20, 21]);
        expect(heard, [21]);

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
      final List<int> built = [];

      // Built once, so it only rebuilds through its dependencies.
      final Widget shown = StateBuilder(
        source: (context) => context.source<MediaNotifier>().rating,
        builder: (_, rating, _) {
          built.add(rating);
          return Text('$rating');
        },
      );

      await tester.pumpWidget(
        host(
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
        ),
      );

      movie.rating.state = 1;
      await tester.pump();

      select(() => selection = 1);
      await tester.pump();

      expect(built, [0, 1, 0]);
      expect(movie.rating.subscriberCount, 0);
      expect(series.rating.subscriberCount, 1);

      movie.rating.state = 2;
      series.rating.state = 3;
      await tester.pump();

      expect(built, [0, 1, 0, 3]);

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

/// A notifier that replaces the mutation it holds.
class _DraftNotifier extends ChangeNotifier {
  Mutation<void> submit = Mutation();

  final List<Mutation<void>> _replaced = [];

  void replaceSubmit() {
    _replaced.add(submit);
    submit = Mutation();
    notifyListeners();
  }

  @override
  void dispose() {
    for (final Mutation<void> mutation in _replaced) {
      if (!mutation.isDisposed) mutation.dispose();
    }
    submit.dispose();
    super.dispose();
  }
}
