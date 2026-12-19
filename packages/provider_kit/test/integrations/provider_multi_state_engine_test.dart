// ignore_for_file: invalid_use_of_internal_member
// ignore_for_file: invalid_use_of_protected_member

import 'dart:async';

import 'package:change_notifier_kit/change_notifier_kit.dart';
import 'package:change_notifier_kit/src/state/multi_state/multi_state.dart'
    show MultiStateEngine;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:provider_kit/src/state/multi_state/provider_lookup.dart';

MultiStateEngine<T> _engine<T>({
  required T Function() listenables,
  Widget Function(BuildContext context, T state, Widget? child)? builder,
  void Function(BuildContext context, T state)? listener,
  bool Function(T previous, T current)? listenWhen,
  bool Function(T previous, T current)? rebuildWhen,
  bool callListenerOnInit = false,
  Widget? child,
}) {
  return MultiStateEngine<T>(
    listenables: listenables,
    builder: builder,
    listener: listener,
    listenWhen: listenWhen,
    rebuildWhen: rebuildWhen,
    callListenerOnInit: callListenerOnInit,
    widgetName: 'MultiStateEngine',
    child: child,
  );
}

Widget _host(Widget child) {
  return Directionality(textDirection: TextDirection.ltr, child: child);
}

/// Keeps [child] unchanged when the provided notifier is replaced.
Widget _switchableMediaProvider({
  required _MediaNotifier Function() value,
  required ValueChanged<StateSetter> onStateSetter,
  required Widget child,
}) {
  return StatefulBuilder(
    builder: (context, setState) {
      onStateSetter(setState);
      return ListenableProvider<_MediaNotifier>.value(
        value: value(),
        child: child,
      );
    },
  );
}

/// Keeps [child] unchanged while exposing a replaceable ChangeNotifier.
Widget _switchableChangeNotifierMediaProvider({
  required _MediaNotifier Function() value,
  required ValueChanged<StateSetter> onStateSetter,
  required Widget child,
}) {
  return StatefulBuilder(
    builder: (context, setState) {
      onStateSetter(setState);
      return ChangeNotifierProvider<_MediaNotifier>.value(
        value: value(),
        child: child,
      );
    },
  );
}

class _CounterProvider extends StateNotifier<int> {
  _CounterProvider(super.initialState);

  void increment() => state++;
}

abstract class _MediaNotifier extends StateNotifier<String> {
  _MediaNotifier(super.initialState)
    : saveMutation = Mutation<void>(),
      rating = StateField<int>(0);

  final Mutation<void> saveMutation;
  final StateField<int> rating;

  void disposeResources() {
    saveMutation.dispose();
    rating.dispose();
    dispose();
  }
}

class _MovieNotifier extends _MediaNotifier {
  _MovieNotifier() : super('Movie');
}

class _SeriesNotifier extends _MediaNotifier {
  _SeriesNotifier() : super('Series');
}

class _ProfileNotifier extends StateNotifier<int> {
  _ProfileNotifier() : profile = StateField<int>(10), super(0);

  final StateField<int> profile;

  void disposeResources() {
    profile.dispose();
    dispose();
  }
}

/// A minimal StateNotifier for ChangeNotifierProxyProvider tests.
class _ProxyNotifier extends StateNotifier<int> {
  _ProxyNotifier() : super(0);

  int sourceValue = 0;

  void updateSource(int value) {
    sourceValue = value;
  }
}

class _ChangeNotifierWithField extends ChangeNotifier {
  final count = StateField<int>(0);

  @override
  void dispose() {
    count.dispose();
    super.dispose();
  }
}

class _MediaSelection {
  const _MediaSelection(this.index);

  final int index;
}

void main() {
  group('Provider integration', () {
    testWidgets(
      'resolves multiple provider types using of for builder and listener',
      (tester) async {
        final counter = _CounterProvider(5);
        final rating = StateField<int>(10);

        final buildStates = <({int count, int rating})>[];
        final listenerStates = <(int, int)>[];

        await tester.pumpWidget(
          _host(
            ChangeNotifierProvider<_CounterProvider>.value(
              value: counter,
              child: ChangeNotifierProvider<StateField<int>>.value(
                value: rating,
                child: _engine<({int count, int rating})>(
                  listenables: () => (
                    count: of<_CounterProvider>().watch,
                    rating: of<StateField<int>>().watch,
                  ),
                  builder: (_, state, _) {
                    buildStates.add(state);
                    return const SizedBox();
                  },
                  listener: (_, state) {
                    listenerStates.add((state.count, state.rating));
                  },
                  child: const SizedBox(),
                ),
              ),
            ),
          ),
        );

        expect(buildStates, [(count: 5, rating: 10)]);
        expect(listenerStates, isEmpty);

        counter.increment();
        await tester.pump();

        expect(buildStates, [(count: 5, rating: 10), (count: 6, rating: 10)]);
        expect(listenerStates, [(6, 10)]);

        rating.state++;
        await tester.pump();

        expect(buildStates, [
          (count: 5, rating: 10),
          (count: 6, rating: 10),
          (count: 6, rating: 11),
        ]);
        expect(listenerStates, [(6, 10), (6, 11)]);

        await tester.pumpWidget(const SizedBox());

        counter.dispose();
        rating.dispose();
      },
    );

    testWidgets(
      'watches a nested StateField owned by ChangeNotifier using of in multi',
      (tester) async {
        final notifier = _ChangeNotifierWithField();
        final states = <int>[];

        await tester.pumpWidget(
          _host(
            ChangeNotifierProvider<_ChangeNotifierWithField>.value(
              value: notifier,
              child: StateBuilder<int>.multi(
                listenables: () => of<_ChangeNotifierWithField>().count.watch,
                builder: (_, state, _) {
                  states.add(state);
                  return Text('$state');
                },
              ),
            ),
          ),
        );

        expect(states, [0]);
        expect(find.text('0'), findsOneWidget);

        notifier.count.state = 1;
        await tester.pump();

        expect(states, [0, 1]);
        expect(find.text('1'), findsOneWidget);

        await tester.pumpWidget(const SizedBox());

        expect(notifier.count.hasListeners, isFalse);

        notifier.dispose();
      },
    );
    testWidgets('rebuilds from provider state when provider instance changes', (
      tester,
    ) async {
      final movie = _MovieNotifier();
      final series = _SeriesNotifier();
      _MediaNotifier active = movie;
      late StateSetter replaceProvider;
      final states = <String>[];
      var collectionCount = 0;

      // Reuse this exact engine widget when replacing the Provider value.
      final engine = _engine<String>(
        listenables: () {
          collectionCount++;
          return of<_MediaNotifier>().state;
        },
        builder: (_, state, _) {
          states.add(state);
          return Text(state);
        },
      );

      await tester.pumpWidget(
        _host(
          _switchableMediaProvider(
            value: () => active,
            onStateSetter: (setState) => replaceProvider = setState,
            child: engine,
          ),
        ),
      );

      expect(states, ['Movie']);
      expect(find.text('Movie'), findsOneWidget);
      expect(collectionCount, 1);

      // of().state reads the value; it does not subscribe to owner changes.
      movie.state = 'Movie updated';
      await tester.pump();
      expect(states, ['Movie']);
      expect(collectionCount, 1);

      replaceProvider(() => active = series);
      await tester.pump();
      expect(states, ['Movie', 'Series']);
      expect(find.text('Series'), findsOneWidget);
      expect(collectionCount, 2);

      await tester.pumpWidget(const SizedBox());
      movie.disposeResources();
      series.disposeResources();
    });
    testWidgets(
      'resubscribes to a conditional Provider dependency after it is added again',
      (tester) async {
        final movie = _MovieNotifier();
        final includeRating = StateField<bool>(false);

        var collectionCount = 0;
        final buildStates = <({bool enabled, int? rating})>[];

        final engine = _engine<({bool enabled, int? rating})>(
          listenables: () {
            collectionCount++;

            final enabled = includeRating.watch;

            return (
              enabled: enabled,
              rating: enabled ? of<_MediaNotifier>().rating.watch : null,
            );
          },
          builder: (_, state, _) {
            buildStates.add(state);
            return const SizedBox();
          },
        );

        await tester.pumpWidget(
          _host(
            _switchableMediaProvider(
              value: () => movie,
              onStateSetter: (_) {},
              child: engine,
            ),
          ),
        );

        expect(collectionCount, 1);
        expect(buildStates, [(enabled: false, rating: null)]);
        expect(movie.rating.hasListeners, isFalse);

        // Add the dependency.
        includeRating.state = true;
        await tester.pump();

        expect(collectionCount, 2);
        expect(buildStates.last, (enabled: true, rating: 0));
        expect(movie.rating.hasListeners, isTrue);

        // Remove it.
        includeRating.state = false;
        await tester.pump();

        expect(collectionCount, 3);
        expect(buildStates.last, (enabled: false, rating: null));
        expect(movie.rating.hasListeners, isFalse);

        // Changes while removed must be ignored.
        movie.rating.state = 1;
        await tester.pump();

        expect(collectionCount, 3);
        expect(buildStates, hasLength(3));

        // Add the same dependency again.
        includeRating.state = true;
        await tester.pump();

        expect(collectionCount, 4);
        expect(buildStates.last, (enabled: true, rating: 1));
        expect(movie.rating.hasListeners, isTrue);

        // One field change must produce exactly one recollection.
        movie.rating.state = 2;
        await tester.pump();

        expect(collectionCount, 5);
        expect(buildStates, hasLength(5));
        expect(buildStates.last, (enabled: true, rating: 2));

        // Disposal must detach both subscriptions.
        await tester.pumpWidget(const SizedBox());

        expect(movie.rating.hasListeners, isFalse);
        expect(includeRating.hasListeners, isFalse);

        includeRating.dispose();
        movie.disposeResources();
      },
    );
    testWidgets('of().watch subscribes to the provided notifier state', (
      tester,
    ) async {
      final movie = _MovieNotifier();
      final states = <String>[];
      var collectionCount = 0;
      late StateSetter replaceProvider;
      _MediaNotifier active = movie;
      final series = _SeriesNotifier();

      final engine = _engine<String>(
        listenables: () {
          collectionCount++;
          return of<_MediaNotifier>().watch;
        },
        builder: (_, state, _) {
          states.add(state);
          return Text(state);
        },
      );

      await tester.pumpWidget(
        _host(
          _switchableMediaProvider(
            value: () => active,
            onStateSetter: (setState) => replaceProvider = setState,
            child: engine,
          ),
        ),
      );

      expect(collectionCount, 1);

      movie.state = 'Movie updated';
      await tester.pump();
      expect(states, ['Movie', 'Movie updated']);
      expect(collectionCount, 2);

      replaceProvider(() => active = series);
      await tester.pump();
      expect(states, ['Movie', 'Movie updated', 'Series']);
      expect(collectionCount, 3);

      movie.state = 'Old movie';
      await tester.pump();
      expect(collectionCount, 3);

      series.state = 'Series updated';
      await tester.pump();
      expect(states, ['Movie', 'Movie updated', 'Series', 'Series updated']);
      expect(collectionCount, 4);

      await tester.pumpWidget(const SizedBox());
      movie.disposeResources();
      series.disposeResources();
    });

    testWidgets('rebinds nested Mutation subscriptions when provider swaps', (
      tester,
    ) async {
      final movie = _MovieNotifier();
      final series = _SeriesNotifier();
      _MediaNotifier active = movie;

      late StateSetter replaceProvider;

      final states = <MutationState<void>>[];
      var collectionCount = 0;

      // Keep the same engine widget throughout provider replacements.
      final engine = _engine<MutationState<void>>(
        listenables: () {
          collectionCount++;
          return of<_MediaNotifier>().saveMutation.watch;
        },
        builder: (_, state, _) {
          states.add(state);
          return const SizedBox();
        },
      );

      await tester.pumpWidget(
        _host(
          _switchableMediaProvider(
            value: () => active,
            onStateSetter: (setState) => replaceProvider = setState,
            child: engine,
          ),
        ),
      );

      expect(states, hasLength(1));
      expect(states.last, isA<MutationIdle<void>>());
      expect(collectionCount, 1);

      // Start Movie's mutation.
      final movieCompleter = Completer<void>();
      final movieOperation = movie.saveMutation.run(
        () => movieCompleter.future,
      );

      await tester.pump();

      expect(states.last, isA<MutationLoading<void>>());
      expect(collectionCount, 2);

      // Switch to Series while Movie's mutation is still running.
      replaceProvider(() => active = series);
      await tester.pump();

      expect(states.last, isA<MutationIdle<void>>());
      expect(collectionCount, 3);

      // Start Series' mutation too.
      final seriesCompleter = Completer<void>();
      final seriesOperation = series.saveMutation.run(
        () => seriesCompleter.future,
      );

      await tester.pump();

      expect(states.last, isA<MutationLoading<void>>());
      expect(collectionCount, 4);

      // Switch back to Movie. Its original mutation must still be Loading.
      replaceProvider(() => active = movie);
      await tester.pump();

      expect(states.last, isA<MutationLoading<void>>());
      expect(collectionCount, 5);

      // Complete Series' mutation while Movie is active.
      // The engine must no longer be subscribed to Series.
      final statesBeforeSeriesCompletion = states.length;

      seriesCompleter.complete();
      await seriesOperation;
      await tester.pump();

      expect(states, hasLength(statesBeforeSeriesCompletion));
      expect(collectionCount, 5);

      // Complete Movie's mutation while Movie is active.
      // The engine must still be subscribed to Movie.
      movieCompleter.complete();
      await movieOperation;
      await tester.pump();

      expect(states.last, isA<MutationSuccess<void>>());
      expect(collectionCount, 6);

      await tester.pumpWidget(const SizedBox());

      movie.disposeResources();
      series.disposeResources();
    });
    testWidgets('rebinds nested StateField subscriptions when provider swaps', (
      tester,
    ) async {
      final movie = _MovieNotifier();
      final series = _SeriesNotifier();
      _MediaNotifier active = movie;
      late StateSetter replaceProvider;
      final ratings = <int>[];
      var collectionCount = 0;

      final engine = _engine<int>(
        listenables: () {
          collectionCount++;
          return of<_MediaNotifier>().rating.watch;
        },
        builder: (_, state, _) {
          ratings.add(state);
          return Text('$state');
        },
      );

      await tester.pumpWidget(
        _host(
          _switchableMediaProvider(
            value: () => active,
            onStateSetter: (setState) => replaceProvider = setState,
            child: engine,
          ),
        ),
      );

      movie.rating.state = 1;
      await tester.pump();
      expect(ratings, [0, 1]);
      expect(collectionCount, 2);

      replaceProvider(() => active = series);
      await tester.pump();
      expect(ratings, [0, 1, 0]);
      expect(collectionCount, 3);

      movie.rating.state = 2;
      await tester.pump();
      expect(ratings, [0, 1, 0]);
      expect(collectionCount, 3);

      series.rating.state = 3;
      await tester.pump();
      expect(ratings, [0, 1, 0, 3]);
      expect(collectionCount, 4);

      await tester.pumpWidget(const SizedBox());
      movie.disposeResources();
      series.disposeResources();
    });

    testWidgets('works with ChangeNotifierProvider.value', (tester) async {
      final movie = _MovieNotifier();
      final series = _SeriesNotifier();
      _MediaNotifier active = movie;
      late StateSetter replaceProvider;
      final states = <String>[];
      var collectionCount = 0;

      final engine = _engine<String>(
        listenables: () {
          collectionCount++;
          return of<_MediaNotifier>().watch;
        },
        builder: (_, state, _) {
          states.add(state);
          return Text(state);
        },
      );

      await tester.pumpWidget(
        _host(
          _switchableChangeNotifierMediaProvider(
            value: () => active,
            onStateSetter: (setState) => replaceProvider = setState,
            child: engine,
          ),
        ),
      );

      expect(states, ['Movie']);
      expect(collectionCount, 1);

      movie.state = 'Movie updated';
      await tester.pump();
      expect(states, ['Movie', 'Movie updated']);
      expect(collectionCount, 2);

      replaceProvider(() => active = series);
      await tester.pump();
      expect(states, ['Movie', 'Movie updated', 'Series']);
      expect(collectionCount, 3);

      series.state = 'Series updated';
      await tester.pump();
      expect(states, ['Movie', 'Movie updated', 'Series', 'Series updated']);
      expect(collectionCount, 4);

      await tester.pumpWidget(const SizedBox());
      movie.disposeResources();
      series.disposeResources();
    });

    testWidgets('rebinds provider dependency when provider instance changes', (
      tester,
    ) async {
      final first = _CounterProvider(1);
      final second = _CounterProvider(5);

      var activeProvider = first;

      final buildStates = <int>[];
      final listenerStates = <int>[];

      const swapKey = Key('swap_provider');

      await tester.pumpWidget(
        _host(
          StatefulBuilder(
            builder: (_, setState) {
              return ChangeNotifierProvider<_CounterProvider>.value(
                value: activeProvider,
                child: _engine<int>(
                  listenables: () => of<_CounterProvider>().watch,
                  builder: (_, state, child) {
                    buildStates.add(state);

                    // Preserve the GestureDetector passed as the child.
                    return child ?? const SizedBox();
                  },
                  listener: (_, state) => listenerStates.add(state),
                  child: GestureDetector(
                    key: swapKey,
                    behavior: HitTestBehavior.opaque,
                    onTap: () {
                      setState(() {
                        activeProvider = second;
                      });
                    },
                    child: const SizedBox(width: 100, height: 100),
                  ),
                ),
              );
            },
          ),
        ),
      );

      expect(buildStates, [1]);
      expect(listenerStates, isEmpty);

      first.increment();
      await tester.pump();

      expect(buildStates, [1, 2]);
      expect(listenerStates, [2]);

      await tester.tap(find.byKey(swapKey));
      await tester.pump();

      // Provider replacement updates the builder, not the listener.
      expect(buildStates, [1, 2, 5]);
      expect(listenerStates, [2]);

      first.increment();
      await tester.pump();

      // The old provider must no longer trigger either callback.
      expect(buildStates, [1, 2, 5]);
      expect(listenerStates, [2]);

      second.increment();
      await tester.pump();

      expect(buildStates, [1, 2, 5, 6]);
      expect(listenerStates, [2, 6]);

      await tester.pumpWidget(const SizedBox());

      first.dispose();
      second.dispose();
    });
    testWidgets(
      'tracks multiple provider types independently when one is replaced',
      (tester) async {
        final movie = _MovieNotifier();
        final series = _SeriesNotifier();
        final profile = _ProfileNotifier();
        _MediaNotifier active = movie;
        late StateSetter replaceMedia;

        final states = <({int rating, int profile})>[];
        var collectionCount = 0;

        final engine = _engine<({int rating, int profile})>(
          listenables: () {
            collectionCount++;
            final media = of<_MediaNotifier>();
            final user = of<_ProfileNotifier>();

            return (rating: media.rating.watch, profile: user.profile.watch);
          },
          builder: (_, state, _) {
            states.add(state);
            return const SizedBox();
          },
        );

        await tester.pumpWidget(
          _host(
            _switchableMediaProvider(
              value: () => active,
              onStateSetter: (setState) => replaceMedia = setState,
              child: ChangeNotifierProvider<_ProfileNotifier>.value(
                value: profile,
                child: engine,
              ),
            ),
          ),
        );

        expect(states, [(rating: 0, profile: 10)]);
        expect(collectionCount, 1);

        movie.rating.state = 1;
        await tester.pump();
        expect(states.last, (rating: 1, profile: 10));

        profile.profile.state = 11;
        await tester.pump();
        expect(states.last, (rating: 1, profile: 11));

        // Replacing the media provider must retain the profile dependency.
        replaceMedia(() => active = series);
        await tester.pump();
        expect(states.last, (rating: 0, profile: 11));

        final countAfterReplacement = collectionCount;

        // The old media notifier is no longer observed.
        movie.rating.state = 2;
        await tester.pump();
        expect(collectionCount, countAfterReplacement);

        // The unchanged ProfileNotifier remains observed.
        profile.profile.state = 12;
        await tester.pump();
        expect(states.last, (rating: 0, profile: 12));

        // The replacement media notifier is observed as well.
        series.rating.state = 3;
        await tester.pump();
        expect(states.last, (rating: 3, profile: 12));

        expect(collectionCount, countAfterReplacement + 2);

        await tester.pumpWidget(const SizedBox());
        movie.disposeResources();
        series.disposeResources();
        profile.disposeResources();
      },
    );

    testWidgets(
      'works with ChangeNotifierProxyProvider and reuses its notifier',
      (tester) async {
        var sourceValue = 1;
        late StateSetter updateSource;
        late _ProxyNotifier notifier;
        var proxyUpdateCount = 0;
        var collectionCount = 0;
        final states = <int>[];

        final engine = _engine<int>(
          listenables: () {
            collectionCount++;
            return of<_ProxyNotifier>().watch;
          },
          builder: (_, state, _) {
            states.add(state);
            return const SizedBox();
          },
        );

        await tester.pumpWidget(
          _host(
            StatefulBuilder(
              builder: (_, setState) {
                updateSource = setState;
                return Provider<int>.value(
                  value: sourceValue,
                  child: ChangeNotifierProxyProvider<int, _ProxyNotifier>(
                    create: (_) => notifier = _ProxyNotifier(),
                    update: (_, value, previous) {
                      proxyUpdateCount++;
                      final current = previous!;
                      current.updateSource(value);
                      return current;
                    },
                    child: engine,
                  ),
                );
              },
            ),
          ),
        );

        expect(notifier.sourceValue, 1);
        expect(states, [0]);
        expect(collectionCount, 1);

        final initialProxyUpdateCount = proxyUpdateCount;

        // The proxy dependency changes, but the same notifier is reused.
        updateSource(() => sourceValue = 2);
        await tester.pump();

        expect(proxyUpdateCount, greaterThan(initialProxyUpdateCount));
        expect(notifier.sourceValue, 2);
        expect(collectionCount, 1);
        expect(states, [0]);

        // The engine remains subscribed to the reused notifier.
        notifier.state = 1;
        await tester.pump();

        expect(states, [0, 1]);
        expect(collectionCount, 2);

        // ChangeNotifierProxyProvider owns and disposes this notifier.
        await tester.pumpWidget(const SizedBox());
      },
    );

    testWidgets(
      'supports ProxyProvider values feeding ListenableProxyProvider notifiers',
      (tester) async {
        final movie = _MovieNotifier();
        final series = _SeriesNotifier();
        var selection = 0;
        late StateSetter updateSelection;
        final ratings = <int>[];
        var collectionCount = 0;

        final engine = _engine<int>(
          listenables: () {
            collectionCount++;
            return of<_MediaNotifier>().rating.watch;
          },
          builder: (_, state, _) {
            ratings.add(state);
            return const SizedBox();
          },
        );

        await tester.pumpWidget(
          _host(
            StatefulBuilder(
              builder: (_, setState) {
                updateSelection = setState;
                return Provider<int>.value(
                  value: selection,
                  child: ProxyProvider<int, _MediaSelection>(
                    update: (_, index, _) => _MediaSelection(index),
                    child:
                        ListenableProxyProvider<
                          _MediaSelection,
                          _MediaNotifier
                        >(
                          update: (_, selected, _) =>
                              selected.index == 0 ? movie : series,
                          // These notifiers are externally owned by this test.
                          dispose: (_, _) {},
                          child: engine,
                        ),
                  ),
                );
              },
            ),
          ),
        );

        expect(ratings, [0]);
        expect(collectionCount, 1);

        movie.rating.state = 1;
        await tester.pump();
        expect(ratings, [0, 1]);

        // ProxyProvider derives a new selection; ListenableProxyProvider
        // then exposes the corresponding StateNotifier.
        updateSelection(() => selection = 1);
        await tester.pump();

        expect(ratings, [0, 1, 0]);
        expect(collectionCount, 3);

        final countAfterReplacement = collectionCount;

        movie.rating.state = 2;
        await tester.pump();
        expect(collectionCount, countAfterReplacement);

        series.rating.state = 3;
        await tester.pump();
        expect(ratings, [0, 1, 0, 3]);
        expect(collectionCount, countAfterReplacement + 1);

        await tester.pumpWidget(const SizedBox());
        movie.disposeResources();
        series.disposeResources();
      },
    );

    testWidgets(
      'provider replacement rebuilds but does not dispatch the listener',
      (tester) async {
        final movie = _MovieNotifier();
        final series = _SeriesNotifier()..state = 'Movie';
        _MediaNotifier active = movie;
        late StateSetter replaceProvider;
        final buildStates = <String>[];
        final listenerStates = <String>[];
        var collectionCount = 0;

        final engine = _engine<String>(
          listenables: () {
            collectionCount++;
            return of<_MediaNotifier>().watch;
          },
          builder: (_, state, _) {
            buildStates.add(state);
            return Text(state);
          },
          listener: (_, state) => listenerStates.add(state),
        );

        await tester.pumpWidget(
          _host(
            _switchableMediaProvider(
              value: () => active,
              onStateSetter: (setState) => replaceProvider = setState,
              child: engine,
            ),
          ),
        );

        expect(buildStates, ['Movie']);
        expect(listenerStates, isEmpty);
        expect(collectionCount, 1);

        // A different provider instance with the same state still rebuilds
        // the engine, but replacement itself is not a listener event.
        replaceProvider(() => active = series);
        await tester.pump();

        expect(buildStates, ['Movie', 'Movie']);
        expect(listenerStates, isEmpty);
        expect(collectionCount, 2);

        // A later state notification from the replacement is a real event.
        series.state = 'Series updated';
        await tester.pump();

        expect(buildStates, ['Movie', 'Movie', 'Series updated']);
        expect(listenerStates, ['Series updated']);
        expect(collectionCount, 3);

        await tester.pumpWidget(const SizedBox());
        movie.disposeResources();
        series.disposeResources();
      },
    );

    testWidgets(
      'throws ProviderNotFoundException when of provider is missing',
      (tester) async {
        await tester.pumpWidget(
          _host(
            _engine<String>(
              listenables: () => of<_MediaNotifier>().watch,
              builder: (_, state, _) => Text(state),
            ),
          ),
        );

        expect(tester.takeException(), isA<ProviderNotFoundException>());

        expect(() => of<_MediaNotifier>(), throwsA(isA<StateError>()));
      },
    );

    testWidgets(
      'adds and removes a conditional Provider dependency during collection',
      (tester) async {
        final movie = _MovieNotifier();
        final includeRating = StateField<bool>(false);

        var collectionCount = 0;
        final buildStates = <({bool enabled, int? rating})>[];

        final engine = _engine<({bool enabled, int? rating})>(
          listenables: () {
            collectionCount++;

            final enabled = includeRating.watch;

            return (
              enabled: enabled,
              rating: enabled ? of<_MediaNotifier>().rating.watch : null,
            );
          },
          builder: (_, state, _) {
            buildStates.add(state);
            return const SizedBox();
          },
        );

        await tester.pumpWidget(
          _host(
            _switchableMediaProvider(
              value: () => movie,
              onStateSetter: (_) {},
              child: engine,
            ),
          ),
        );

        expect(collectionCount, 1);
        expect(buildStates, [(enabled: false, rating: null)]);
        expect(movie.rating.hasListeners, isFalse);

        // Enable the conditional Provider dependency.
        includeRating.state = true;
        await tester.pump();

        expect(collectionCount, 2);
        expect(buildStates, [
          (enabled: false, rating: null),
          (enabled: true, rating: 0),
        ]);
        expect(movie.rating.hasListeners, isTrue);

        // Remove the conditional Provider dependency.
        includeRating.state = false;
        await tester.pump();

        expect(collectionCount, 3);
        expect(buildStates, [
          (enabled: false, rating: null),
          (enabled: true, rating: 0),
          (enabled: false, rating: null),
        ]);
        expect(movie.rating.hasListeners, isFalse);

        // Changes from the removed nested StateField must be ignored.
        movie.rating.state = 1;
        await tester.pump();

        expect(collectionCount, 3);
        expect(buildStates, [
          (enabled: false, rating: null),
          (enabled: true, rating: 0),
          (enabled: false, rating: null),
        ]);

        await tester.pumpWidget(const SizedBox());

        includeRating.dispose();
        movie.disposeResources();
      },
    );

    testWidgets(
      'does not react when a Provider is replaced after its dependency was removed',
      (tester) async {
        final movie = _MovieNotifier();
        final series = _SeriesNotifier();
        final includeRating = StateField<bool>(false);

        _MediaNotifier active = movie;
        late StateSetter replaceProvider;

        var collectionCount = 0;
        final buildStates = <({bool enabled, int? rating})>[];

        final engine = _engine<({bool enabled, int? rating})>(
          listenables: () {
            collectionCount++;

            final enabled = includeRating.watch;

            return (
              enabled: enabled,
              rating: enabled ? of<_MediaNotifier>().rating.watch : null,
            );
          },
          builder: (_, state, _) {
            buildStates.add(state);
            return const SizedBox();
          },
        );

        await tester.pumpWidget(
          _host(
            _switchableMediaProvider(
              value: () => active,
              onStateSetter: (setState) => replaceProvider = setState,
              child: engine,
            ),
          ),
        );

        expect(collectionCount, 1);
        expect(buildStates, [(enabled: false, rating: null)]);

        // Add the Provider dependency.
        includeRating.state = true;
        await tester.pump();

        expect(collectionCount, 2);
        expect(movie.rating.hasListeners, isTrue);

        // Remove the Provider dependency.
        includeRating.state = false;
        await tester.pump();

        expect(collectionCount, 3);
        expect(buildStates, [
          (enabled: false, rating: null),
          (enabled: true, rating: 0),
          (enabled: false, rating: null),
        ]);
        expect(movie.rating.hasListeners, isFalse);

        // Replace the Provider while the collection no longer depends on it.
        replaceProvider(() => active = series);
        await tester.pump();

        // Neither the builder nor the collection callback should run again.
        expect(collectionCount, 3);
        expect(buildStates, [
          (enabled: false, rating: null),
          (enabled: true, rating: 0),
          (enabled: false, rating: null),
        ]);
        expect(movie.rating.hasListeners, isFalse);
        expect(series.rating.hasListeners, isFalse);

        // Neither the old nor replacement nested StateField is observed.
        movie.rating.state = 1;
        series.rating.state = 1;
        await tester.pump();

        expect(collectionCount, 3);
        expect(buildStates, [
          (enabled: false, rating: null),
          (enabled: true, rating: 0),
          (enabled: false, rating: null),
        ]);

        await tester.pumpWidget(const SizedBox());

        includeRating.dispose();
        movie.disposeResources();
        series.disposeResources();
      },
    );

    testWidgets(
      'removes one conditional Provider dependency while retaining another',
      (tester) async {
        final movie = _MovieNotifier();
        final profile = _ProfileNotifier();
        final includeMedia = StateField<bool>(false);

        final buildStates = <({int? rating, int profile})>[];
        var collectionCount = 0;

        final engine = _engine<({int? rating, int profile})>(
          listenables: () {
            collectionCount++;

            final enabled = includeMedia.watch;
            final profileValue = of<_ProfileNotifier>().profile.watch;

            return (
              rating: enabled ? of<_MediaNotifier>().rating.watch : null,
              profile: profileValue,
            );
          },
          builder: (_, state, _) {
            buildStates.add(state);
            return const SizedBox();
          },
        );

        await tester.pumpWidget(
          _host(
            ChangeNotifierProvider<_ProfileNotifier>.value(
              value: profile,
              child: _switchableMediaProvider(
                value: () => movie,
                onStateSetter: (_) {},
                child: engine,
              ),
            ),
          ),
        );

        expect(collectionCount, 1);
        expect(buildStates, [(rating: null, profile: 10)]);
        expect(movie.rating.hasListeners, isFalse);
        expect(profile.profile.hasListeners, isTrue);

        // Add the media dependency.
        includeMedia.state = true;
        await tester.pump();

        expect(collectionCount, 2);
        expect(buildStates.last, (rating: 0, profile: 10));
        expect(movie.rating.hasListeners, isTrue);
        expect(profile.profile.hasListeners, isTrue);

        // Remove media, but keep the profile dependency active.
        includeMedia.state = false;
        await tester.pump();

        expect(collectionCount, 3);
        expect(buildStates.last, (rating: null, profile: 10));
        expect(movie.rating.hasListeners, isFalse);
        expect(profile.profile.hasListeners, isTrue);

        final buildCountAfterRemoval = buildStates.length;

        // The removed media dependency must not trigger a collection.
        movie.rating.state = 1;
        await tester.pump();

        expect(collectionCount, 3);
        expect(buildStates, hasLength(buildCountAfterRemoval));

        // The retained profile dependency must continue working.
        profile.profile.state = 11;
        await tester.pump();

        expect(collectionCount, 4);
        expect(buildStates.last, (rating: null, profile: 11));
        expect(profile.profile.hasListeners, isTrue);

        await tester.pumpWidget(const SizedBox());

        expect(profile.profile.hasListeners, isFalse);

        includeMedia.dispose();
        movie.disposeResources();
        profile.disposeResources();
      },
    );

    testWidgets(
      'schedules a rebuild when a Provider dependency is added without changing combined state',
      (tester) async {
        final movie = _MovieNotifier();
        final includeRating = StateField<bool>(false);

        var collectionCount = 0;
        final buildStates = <int>[];
        final listenerStates = <int>[];

        final engine = _engine<int>(
          listenables: () {
            collectionCount++;

            if (includeRating.watch) {
              // Register the Provider and nested StateField dependencies,
              // but deliberately leave them out of the combined result.
              of<_MediaNotifier>().rating.watch;
            }

            return 0;
          },
          builder: (_, state, _) {
            buildStates.add(state);
            return const SizedBox();
          },
          listener: (_, state) => listenerStates.add(state),
        );

        await tester.pumpWidget(
          _host(
            _switchableMediaProvider(
              value: () => movie,
              onStateSetter: (_) {},
              child: engine,
            ),
          ),
        );

        expect(collectionCount, 1);
        expect(buildStates, [0]);
        expect(listenerStates, isEmpty);
        expect(movie.rating.hasListeners, isFalse);

        // Adding the Provider dependency changes the dependency graph,
        // even though the combined value remains 0.
        includeRating.state = true;
        await tester.pump();

        expect(collectionCount, 2);
        expect(buildStates, [0, 0]);
        expect(listenerStates, isEmpty);
        expect(movie.rating.hasListeners, isTrue);

        // A change to the newly tracked field recollects dependencies,
        // but the combined value remains unchanged.
        movie.rating.state = 1;
        await tester.pump();

        expect(collectionCount, 3);
        expect(buildStates, [0, 0]);
        expect(listenerStates, isEmpty);

        await tester.pumpWidget(const SizedBox());

        expect(movie.rating.hasListeners, isFalse);

        includeRating.dispose();
        movie.disposeResources();
      },
    );

    testWidgets(
      'replaces one Provider while multiple conditional Provider dependencies are active',
      (tester) async {
        final movie = _MovieNotifier();
        final series = _SeriesNotifier();
        final profile = _ProfileNotifier();

        final includeMedia = StateField<bool>(false);
        final includeProfile = StateField<bool>(false);

        _MediaNotifier activeMedia = movie;
        late StateSetter replaceMedia;

        var collectionCount = 0;
        final buildStates = <({int? rating, int? profile})>[];

        final engine = _engine<({int? rating, int? profile})>(
          listenables: () {
            collectionCount++;

            final watchMedia = includeMedia.watch;
            final watchProfile = includeProfile.watch;

            return (
              rating: watchMedia ? of<_MediaNotifier>().rating.watch : null,
              profile: watchProfile
                  ? of<_ProfileNotifier>().profile.watch
                  : null,
            );
          },
          builder: (_, state, _) {
            buildStates.add(state);
            return const SizedBox();
          },
        );

        await tester.pumpWidget(
          _host(
            StatefulBuilder(
              builder: (_, setState) {
                replaceMedia = setState;

                return ChangeNotifierProvider<_MediaNotifier>.value(
                  value: activeMedia,
                  child: ChangeNotifierProvider<_ProfileNotifier>.value(
                    value: profile,
                    child: engine,
                  ),
                );
              },
            ),
          ),
        );

        expect(collectionCount, 1);
        expect(buildStates, [(rating: null, profile: null)]);

        // Activate the first conditional Provider dependency.
        includeMedia.state = true;
        await tester.pump();

        expect(collectionCount, 2);
        expect(buildStates.last, (rating: 0, profile: null));
        expect(movie.rating.hasListeners, isTrue);

        // Activate the second conditional Provider dependency.
        includeProfile.state = true;
        await tester.pump();

        expect(collectionCount, 3);
        expect(buildStates.last, (rating: 0, profile: 10));
        expect(movie.rating.hasListeners, isTrue);
        expect(profile.profile.hasListeners, isTrue);

        // Replace the media Provider while both dependencies are active.
        replaceMedia(() => activeMedia = series);
        await tester.pump();

        expect(collectionCount, 4);
        expect(buildStates.last, (rating: 0, profile: 10));

        // The old media dependency is detached.
        expect(movie.rating.hasListeners, isFalse);

        // The replacement media and unchanged profile dependencies remain active.
        expect(series.rating.hasListeners, isTrue);
        expect(profile.profile.hasListeners, isTrue);

        final buildCountAfterReplacement = buildStates.length;

        movie.rating.state = 1;
        await tester.pump();

        expect(collectionCount, 4);
        expect(buildStates, hasLength(buildCountAfterReplacement));

        // The retained profile dependency must still notify the engine.
        profile.profile.state = 11;
        await tester.pump();

        expect(collectionCount, 5);
        expect(buildStates.last, (rating: 0, profile: 11));

        // The replacement media dependency must also notify the engine.
        series.rating.state = 2;
        await tester.pump();

        expect(collectionCount, 6);
        expect(buildStates.last, (rating: 2, profile: 11));

        await tester.pumpWidget(const SizedBox());

        expect(series.rating.hasListeners, isFalse);
        expect(profile.profile.hasListeners, isFalse);

        includeMedia.dispose();
        includeProfile.dispose();
        movie.disposeResources();
        series.disposeResources();
        profile.disposeResources();
      },
    );
  });

  group('Provider dependency scope', () {
    test('of throws outside a dependency collection', () {
      expect(() => of<_MediaNotifier>(), throwsA(isA<StateError>()));
    });

    testWidgets(
      'cleans the Provider dependency scope when listenables throws',
      (tester) async {
        final field = StateField<int>(0);

        await tester.pumpWidget(
          _engine<int>(
            listenables: () {
              field.watch;
              throw StateError('Collection failed');
            },
            builder: (_, state, _) => Text('$state'),
          ),
        );

        expect(tester.takeException(), isA<StateError>());
        expect(() => of<_MediaNotifier>(), throwsA(isA<StateError>()));

        // The failed collection must not leave a state subscription behind.
        expect(field.hasListeners, isFalse);

        await tester.pumpWidget(const SizedBox());
        field.dispose();
      },
    );
  });
}
