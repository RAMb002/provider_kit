// ignore_for_file: invalid_use_of_internal_member
// ignore_for_file: invalid_use_of_protected_member

import 'dart:async';

import 'package:change_notifier_kit/change_notifier_kit.dart';
import 'package:change_notifier_kit/src/state/widgets/state_engine.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:provider_kit/src/integration/provider_resolver.dart';
import 'package:provider_kit/src/state/type_defs/state_callbacks.dart'
    show SelectStateListenable;

/// Composes the Provider resolver with the ChangeNotifierKit StateEngine.
///
/// ProviderStateListenableBuilder owns Provider lookup and replacement
/// detection. StateEngine receives only the resolved StateListenable and
/// remains responsible for state subscriptions, comparisons, callbacks,
/// scheduling, and lifecycle.
Widget _engine<P extends Object, T>({
  StateListenable<T>? listenable,
  SelectStateListenable<P, T>? selector,
  StateWidgetBuilder<T>? builder,
  ListenerCallback<T>? listener,
  ListenWhen<T>? listenWhen,
  RebuildWhen<T>? rebuildWhen,
  bool callListenerOnInit = false,
  Widget? child,
}) {
  return ProviderResolver<P, T>(
    listenable: listenable,
    selector: selector,
    builder: (context, resolvedListenable) {
      return StateEngine<T>(
        listenable: resolvedListenable,
        builder: builder,
        listener: listener,
        listenWhen: listenWhen,
        rebuildWhen: rebuildWhen,
        callListenerOnInit: callListenerOnInit,
        widgetName: 'StateEngine',
        child: child,
      );
    },
  );
}

Widget _host(Widget child) {
  return Directionality(textDirection: TextDirection.ltr, child: child);
}

class _TestListenable<T> implements StateListenable<T> {
  _TestListenable(this._state);

  T _state;
  final List<VoidCallback> _listeners = <VoidCallback>[];

  @override
  T get state => _state;

  int get listenerCount => _listeners.length;

  void emit(T value) {
    _state = value;
    notify();
  }

  void notify() {
    for (final listener in List<VoidCallback>.of(_listeners)) {
      listener();
    }
  }

  @override
  void addListener(VoidCallback listener) {
    _listeners.add(listener);
  }

  @override
  void removeListener(VoidCallback listener) {
    _listeners.remove(listener);
  }
}

/// A minimal Provider-owned StateListenable used to test direct resolution.
class _TestStateNotifier<T> extends ChangeNotifier
    implements StateListenable<T> {
  _TestStateNotifier(this._state);

  T _state;

  @override
  T get state => _state;

  set state(T value) {
    _state = value;
    notifyListeners();
  }
}

abstract class _MediaNotifier extends StateNotifier<String> {
  _MediaNotifier(super.initialState)
    : saveMutation = Mutation<void>(),
      rating = StateField<int>(0);

  Mutation<void> saveMutation;
  final StateField<int> rating;

  Mutation<void> replaceSaveMutation() {
    final previous = saveMutation;
    saveMutation = Mutation<void>();
    notifyListeners();
    return previous;
  }

  void disposeResources({Mutation<void>? previousMutation}) {
    previousMutation?.dispose();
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

class _ProxyNotifier extends StateNotifier<int> {
  _ProxyNotifier() : super(0);

  int sourceValue = 0;

  void updateSource(int value) {
    sourceValue = value;
  }
}

class _MediaSelection {
  const _MediaSelection(this.index);

  final int index;
}

class _PlainSelectableOwner extends ChangeNotifier {
  _PlainSelectableOwner(int initialValue)
    : selected = StateField<int>(initialValue);

  final StateField<int> selected;

  @override
  void dispose() {
    selected.dispose();
    super.dispose();
  }
}

void main() {
  group('ProviderStateListenableBuilder', () {
    group('explicit listenable', () {
      testWidgets(
        'uses the explicit listenable without requiring or reading Provider',
        (tester) async {
          final source = _TestListenable<int>(7);
          final states = <int>[];
          final selectorError = StateError('selector must not be called');

          await tester.pumpWidget(
            _host(
              _engine<Object, int>(
                listenable: source,
                selector: (_) => throw selectorError,
                builder: (_, state, _) {
                  states.add(state);
                  return Text('$state');
                },
              ),
            ),
          );

          expect(states, [7]);
          expect(find.text('7'), findsOneWidget);
          expect(source.listenerCount, 1);

          source.emit(8);
          await tester.pump();

          expect(states, [7, 8]);
          expect(find.text('8'), findsOneWidget);

          await tester.pumpWidget(const SizedBox());
          expect(source.listenerCount, 0);
        },
      );
    });

    group('Provider integration', () {
      testWidgets('resolves the provider itself when no selector is supplied', (
        tester,
      ) async {
        final provider = _TestStateNotifier<int>(10);
        final buildStates = <int>[];
        final listenerStates = <int>[];

        await tester.pumpWidget(
          _host(
            ChangeNotifierProvider<_TestStateNotifier<int>>.value(
              value: provider,
              child: _engine<_TestStateNotifier<int>, int>(
                builder: (_, state, _) {
                  buildStates.add(state);
                  return Text('$state');
                },
                listener: (_, state) => listenerStates.add(state),
              ),
            ),
          ),
        );

        expect(buildStates, [10]);
        expect(find.text('10'), findsOneWidget);
        expect(provider.hasListeners, isTrue);

        provider.state = 11;
        await tester.pump();

        expect(buildStates, [10, 11]);
        expect(listenerStates, [11]);

        await tester.pumpWidget(const SizedBox());
        expect(provider.hasListeners, isFalse);
        provider.dispose();
      });

      testWidgets('resolves a ListenableProvider value', (tester) async {
        final provider = _TestListenable<int>(4);
        final states = <int>[];

        await tester.pumpWidget(
          _host(
            ListenableProvider<_TestListenable<int>>.value(
              value: provider,
              child: _engine<_TestListenable<int>, int>(
                builder: (_, state, _) {
                  states.add(state);
                  return Text('$state');
                },
              ),
            ),
          ),
        );

        expect(states, [4]);

        provider.emit(5);
        await tester.pump();

        expect(states, [4, 5]);

        await tester.pumpWidget(const SizedBox());
        expect(provider.listenerCount, 0);
      });

      testWidgets(
        'rebinds the provider listenable without dispatching a listener',
        (tester) async {
          final first = _MovieNotifier();
          final second = _SeriesNotifier()..state = 'Movie';
          _MediaNotifier active = first;
          final buildStates = <String>[];
          final listenerStates = <String>[];
          late StateSetter replaceProvider;

          final engine = _engine<_MediaNotifier, String>(
            builder: (_, state, _) {
              buildStates.add(state);
              return Text(state);
            },
            listener: (_, state) => listenerStates.add(state),
          );

          await tester.pumpWidget(
            _host(
              StatefulBuilder(
                builder: (_, setState) {
                  replaceProvider = setState;
                  return ChangeNotifierProvider<_MediaNotifier>.value(
                    value: active,
                    child: engine,
                  );
                },
              ),
            ),
          );

          expect(buildStates, ['Movie']);
          expect(listenerStates, isEmpty);

          replaceProvider(() => active = second);
          await tester.pump();

          expect(buildStates, ['Movie', 'Movie']);
          expect(listenerStates, isEmpty);

          first.state = 'Old provider';
          await tester.pump();
          expect(buildStates, ['Movie', 'Movie']);

          second.state = 'New provider';
          await tester.pump();
          expect(buildStates, ['Movie', 'Movie', 'New provider']);
          expect(listenerStates, ['New provider']);

          await tester.pumpWidget(const SizedBox());
          first.disposeResources();
          second.disposeResources();
        },
      );

      testWidgets(
        'maintains a single provider-resolved subscription across parent rebuilds',
        (tester) async {
          final provider = _TestStateNotifier<int>(0);
          final listenerStates = <int>[];
          var parentBuildCount = 0;
          late StateSetter rebuild;

          await tester.pumpWidget(
            _host(
              StatefulBuilder(
                builder: (_, setState) {
                  rebuild = setState;
                  parentBuildCount++;

                  return ChangeNotifierProvider<_TestStateNotifier<int>>.value(
                    value: provider,
                    child: _engine<_TestStateNotifier<int>, int>(
                      listener: (_, state) => listenerStates.add(state),
                      child: const SizedBox(),
                    ),
                  );
                },
              ),
            ),
          );

          expect(parentBuildCount, 1);

          rebuild(() {});
          await tester.pump();

          rebuild(() {});
          await tester.pump();

          expect(parentBuildCount, 3);

          provider.state = 1;
          await tester.pump();

          expect(listenerStates, [1]);

          await tester.pumpWidget(const SizedBox());
          expect(provider.hasListeners, isFalse);

          provider.dispose();
        },
      );

      testWidgets(
        'resolves the current Provider when the resolver is remounted',
        (tester) async {
          final first = _TestStateNotifier<int>(10);
          final second = _TestStateNotifier<int>(20);

          var active = first;
          var showEngine = true;

          late StateSetter updateParent;

          final buildStates = <int>[];
          final listenerStates = <int>[];

          final engine = _engine<_TestStateNotifier<int>, int>(
            builder: (_, state, _) {
              buildStates.add(state);
              return Text('$state');
            },
            listener: (_, state) => listenerStates.add(state),
          );

          await tester.pumpWidget(
            _host(
              StatefulBuilder(
                builder: (_, setState) {
                  updateParent = setState;

                  return ChangeNotifierProvider<_TestStateNotifier<int>>.value(
                    value: active,
                    child: showEngine ? engine : const SizedBox(),
                  );
                },
              ),
            ),
          );

          expect(buildStates, [10]);
          expect(listenerStates, isEmpty);
          expect(first.hasListeners, isTrue);

          // Remove ProviderResolver and its StateEngine from the tree.
          updateParent(() {
            showEngine = false;
          });
          await tester.pump();

          expect(buildStates, [10]);
          expect(listenerStates, isEmpty);

          // Replace the Provider while the resolver is absent.
          updateParent(() {
            active = second;
          });
          await tester.pump();

          expect(buildStates, [10]);
          expect(listenerStates, isEmpty);

          // Mount the resolver again. It must resolve the second Provider.
          updateParent(() {
            showEngine = true;
          });
          await tester.pump();

          expect(buildStates, [10, 20]);
          expect(listenerStates, isEmpty);

          // The old Provider must not trigger the remounted engine.
          first.state = 11;
          await tester.pump();

          expect(buildStates, [10, 20]);
          expect(listenerStates, isEmpty);

          // The new Provider must trigger the engine normally.
          second.state = 21;
          await tester.pump();

          expect(buildStates, [10, 20, 21]);
          expect(listenerStates, [21]);

          await tester.pumpWidget(const SizedBox());

          first.dispose();
          second.dispose();
        },
      );

      testWidgets('selects and observes a nested Mutation', (tester) async {
        final movie = _MovieNotifier();
        final mutationStates = <MutationState<void>>[];
        final listenerStates = <MutationState<void>>[];

        await tester.pumpWidget(
          _host(
            ChangeNotifierProvider<_MovieNotifier>.value(
              value: movie,
              child: _engine<_MovieNotifier, MutationState<void>>(
                selector: (provider) => provider.saveMutation,
                builder: (_, state, _) {
                  mutationStates.add(state);
                  return Text(state.runtimeType.toString());
                },
                listener: (_, state) => listenerStates.add(state),
              ),
            ),
          ),
        );

        expect(mutationStates, hasLength(1));
        expect(mutationStates.first, isA<MutationIdle<void>>());

        final completer = Completer<void>();
        final operation = movie.saveMutation.run(() => completer.future);
        await tester.pump();

        expect(mutationStates.last, isA<MutationLoading<void>>());
        expect(listenerStates.last, isA<MutationLoading<void>>());

        completer.complete();
        await operation;
        await tester.pump();

        expect(mutationStates.last, isA<MutationSuccess<void>>());
        expect(listenerStates.last, isA<MutationSuccess<void>>());

        await tester.pumpWidget(const SizedBox());
        movie.disposeResources();
      });

      testWidgets(
        'selects from a ChangeNotifierProvider and rebinds when its value changes',
        (tester) async {
          final first = _PlainSelectableOwner(10);
          final second = _PlainSelectableOwner(20);

          var active = first;
          late StateSetter replaceProvider;

          final buildStates = <int>[];
          final listenerStates = <int>[];

          await tester.pumpWidget(
            _host(
              StatefulBuilder(
                builder: (_, setState) {
                  replaceProvider = setState;

                  return ChangeNotifierProvider<_PlainSelectableOwner>.value(
                    value: active,
                    child: _engine<_PlainSelectableOwner, int>(
                      selector: (provider) => provider.selected,
                      builder: (_, state, _) {
                        buildStates.add(state);
                        return Text('$state');
                      },
                      listener: (_, state) => listenerStates.add(state),
                    ),
                  );
                },
              ),
            ),
          );

          // Initial state from the first provider.
          expect(buildStates, [10]);
          expect(first.selected.hasListeners, isTrue);

          // Observe changes from the first selected listenable.
          first.selected.state = 11;
          await tester.pump();

          expect(buildStates, [10, 11]);
          expect(listenerStates, [11]);

          // Replace the provider value.
          replaceProvider(() => active = second);
          await tester.pump();

          expect(buildStates, [10, 11, 20]);
          expect(listenerStates, [11]);

          // The previous selected listenable must be detached.
          expect(first.selected.hasListeners, isFalse);
          expect(second.selected.hasListeners, isTrue);

          first.selected.state = 12;
          await tester.pump();

          expect(buildStates, [10, 11, 20]);
          expect(listenerStates, [11]);

          // The new selected listenable must remain active.
          second.selected.state = 21;
          await tester.pump();

          expect(buildStates, [10, 11, 20, 21]);
          expect(listenerStates, [11, 21]);

          await tester.pumpWidget(const SizedBox());

          expect(second.selected.hasListeners, isFalse);

          first.dispose();
          second.dispose();
        },
      );

      testWidgets('rebinds a nested Mutation when the provider is replaced', (
        tester,
      ) async {
        final movie = _MovieNotifier();
        final series = _SeriesNotifier();
        _MediaNotifier active = movie;
        late StateSetter replaceProvider;
        final buildStates = <MutationState<void>>[];
        final listenerStates = <MutationState<void>>[];

        final engine = _engine<_MediaNotifier, MutationState<void>>(
          selector: (provider) => provider.saveMutation,
          builder: (_, state, _) {
            buildStates.add(state);
            return const SizedBox();
          },
          listener: (_, state) => listenerStates.add(state),
        );

        await tester.pumpWidget(
          _host(
            StatefulBuilder(
              builder: (_, setState) {
                replaceProvider = setState;
                return ChangeNotifierProvider<_MediaNotifier>.value(
                  value: active,
                  child: engine,
                );
              },
            ),
          ),
        );

        expect(buildStates.last, isA<MutationIdle<void>>());

        final movieCompleter = Completer<void>();
        final movieOperation = movie.saveMutation.run(
          () => movieCompleter.future,
        );
        await tester.pump();
        expect(buildStates.last, isA<MutationLoading<void>>());

        replaceProvider(() => active = series);
        await tester.pump();

        expect(buildStates.last, isA<MutationIdle<void>>());
        expect(listenerStates, hasLength(1));
        expect(listenerStates.single, isA<MutationLoading<void>>());

        final seriesCompleter = Completer<void>();
        final seriesOperation = series.saveMutation.run(
          () => seriesCompleter.future,
        );
        await tester.pump();
        expect(listenerStates, hasLength(2));

        replaceProvider(() => active = movie);
        await tester.pump();

        expect(buildStates.last, isA<MutationLoading<void>>());
        final listenerCountBeforeOldCompletion = listenerStates.length;

        seriesCompleter.complete();
        await seriesOperation;
        await tester.pump();
        expect(listenerStates, hasLength(listenerCountBeforeOldCompletion));

        movieCompleter.complete();
        await movieOperation;
        await tester.pump();

        expect(listenerStates.last, isA<MutationSuccess<void>>());

        await tester.pumpWidget(const SizedBox());
        movie.disposeResources();
        series.disposeResources();
      });

      testWidgets('rebinds a nested StateField when the provider is replaced', (
        tester,
      ) async {
        final movie = _MovieNotifier();
        final series = _SeriesNotifier();
        _MediaNotifier active = movie;
        late StateSetter replaceProvider;
        final states = <int>[];

        final engine = _engine<_MediaNotifier, int>(
          selector: (provider) => provider.rating,
          builder: (_, state, _) {
            states.add(state);
            return Text('$state');
          },
        );

        await tester.pumpWidget(
          _host(
            StatefulBuilder(
              builder: (_, setState) {
                replaceProvider = setState;
                return ChangeNotifierProvider<_MediaNotifier>.value(
                  value: active,
                  child: engine,
                );
              },
            ),
          ),
        );

        movie.rating.state = 1;
        await tester.pump();
        expect(states, [0, 1]);

        replaceProvider(() => active = series);
        await tester.pump();
        expect(states, [0, 1, 0]);

        movie.rating.state = 2;
        await tester.pump();
        expect(states, [0, 1, 0]);

        series.rating.state = 3;
        await tester.pump();
        expect(states, [0, 1, 0, 3]);

        await tester.pumpWidget(const SizedBox());
        movie.disposeResources();
        series.disposeResources();
      });

      testWidgets('reselects a nested listenable when its owner replaces it', (
        tester,
      ) async {
        final movie = _MovieNotifier();
        final oldMutation = movie.saveMutation;
        final listenerStates = <MutationState<void>>[];

        await tester.pumpWidget(
          _host(
            ChangeNotifierProvider<_MovieNotifier>.value(
              value: movie,
              child: _engine<_MovieNotifier, MutationState<void>>(
                selector: (provider) => provider.saveMutation,
                listener: (_, state) => listenerStates.add(state),
                child: const SizedBox(),
              ),
            ),
          ),
        );

        final replacedMutation = movie.replaceSaveMutation();
        await tester.pump();

        // Replacing the selected listenable is not itself a state event.
        expect(listenerStates, isEmpty);

        final oldCompleter = Completer<void>();
        final oldOperation = oldMutation.run(() => oldCompleter.future);
        await tester.pump();
        expect(listenerStates, isEmpty);

        final newCompleter = Completer<void>();
        final newOperation = movie.saveMutation.run(() => newCompleter.future);
        await tester.pump();
        expect(listenerStates, hasLength(1));
        expect(listenerStates.single, isA<MutationLoading<void>>());

        oldCompleter.complete();
        await oldOperation;
        await tester.pump();
        expect(listenerStates, hasLength(1));

        newCompleter.complete();
        await newOperation;
        await tester.pump();
        expect(listenerStates.last, isA<MutationSuccess<void>>());

        await tester.pumpWidget(const SizedBox());
        movie.disposeResources(previousMutation: replacedMutation);
      });

      testWidgets(
        'works with ChangeNotifierProxyProvider and reuses its notifier',
        (tester) async {
          var sourceValue = 1;
          late StateSetter updateSource;
          late _ProxyNotifier notifier;
          var proxyUpdateCount = 0;
          final buildStates = <int>[];
          final listenerStates = <int>[];

          final engine = _engine<_ProxyNotifier, int>(
            builder: (_, state, _) {
              buildStates.add(state);
              return Text('$state');
            },
            listener: (_, state) => listenerStates.add(state),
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
          expect(buildStates, [0]);

          final initialUpdateCount = proxyUpdateCount;
          updateSource(() => sourceValue = 2);
          await tester.pump();

          expect(proxyUpdateCount, greaterThan(initialUpdateCount));
          expect(notifier.sourceValue, 2);
          expect(buildStates, [0]);

          notifier.state = 1;
          await tester.pump();

          expect(buildStates, [0, 1]);
          expect(listenerStates, [1]);

          await tester.pumpWidget(const SizedBox());
        },
      );

      testWidgets('supports ProxyProvider feeding ListenableProxyProvider', (
        tester,
      ) async {
        final movie = _MovieNotifier();
        final series = _SeriesNotifier();
        var selection = 0;
        late StateSetter updateSelection;
        final states = <int>[];

        final engine = _engine<_MediaNotifier, int>(
          selector: (provider) => provider.rating,
          builder: (_, state, _) {
            states.add(state);
            return Text('$state');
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
                          dispose: (_, _) {},
                          child: engine,
                        ),
                  ),
                );
              },
            ),
          ),
        );

        expect(states, [0]);

        movie.rating.state = 1;
        await tester.pump();
        expect(states, [0, 1]);

        updateSelection(() => selection = 1);
        await tester.pump();
        expect(states, [0, 1, 0]);

        final countAfterReplacement = states.length;
        movie.rating.state = 2;
        await tester.pump();
        expect(states, hasLength(countAfterReplacement));

        series.rating.state = 3;
        await tester.pump();
        expect(states, [0, 1, 0, 3]);

        await tester.pumpWidget(const SizedBox());
        movie.disposeResources();
        series.disposeResources();
      });
    });

    group('Provider resolution errors', () {
      testWidgets('reports a missing provider through Provider', (
        tester,
      ) async {
        await tester.pumpWidget(
          _host(
            _engine<_MovieNotifier, String>(
              builder: (_, state, _) => Text(state),
            ),
          ),
        );

        expect(tester.takeException(), isA<ProviderNotFoundException>());
      });

      testWidgets('propagates exceptions thrown by selector', (tester) async {
        final movie = _MovieNotifier();
        final selectionError = StateError('selector failed');

        await tester.pumpWidget(
          _host(
            ChangeNotifierProvider<_MovieNotifier>.value(
              value: movie,
              child: _engine<_MovieNotifier, MutationState<void>>(
                selector: (_) => throw selectionError,
                child: const SizedBox(),
              ),
            ),
          ),
        );

        expect(tester.takeException(), same(selectionError));

        await tester.pumpWidget(const SizedBox());
        movie.disposeResources();
      });
    });

    group('lifecycle', () {
      testWidgets('removes the selected listenable subscription on disposal', (
        tester,
      ) async {
        final movie = _MovieNotifier();
        final listenerStates = <MutationState<void>>[];

        await tester.pumpWidget(
          _host(
            ChangeNotifierProvider<_MovieNotifier>.value(
              value: movie,
              child: _engine<_MovieNotifier, MutationState<void>>(
                selector: (provider) => provider.saveMutation,
                listener: (_, state) => listenerStates.add(state),
                child: const SizedBox(),
              ),
            ),
          ),
        );

        expect(movie.hasListeners, isTrue);
        expect(movie.saveMutation.hasListeners, isTrue);

        await tester.pumpWidget(const SizedBox());

        expect(movie.hasListeners, isFalse);
        expect(movie.saveMutation.hasListeners, isFalse);

        final completer = Completer<void>();
        final operation = movie.saveMutation.run(() => completer.future);
        await tester.pump();
        expect(listenerStates, isEmpty);

        completer.complete();
        await operation;
        await tester.pump();
        expect(listenerStates, isEmpty);

        movie.disposeResources();
      });
    });
  });
}
